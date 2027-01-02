extends Node
const UI = preload("res://scripts/game_ui.gd")
const WorkshopPrint = preload("res://scripts/workshop_print.gd")
var held_image: TextureRect
var held_name: Label
var last_held := "*"
var warning: TextureRect

@onready var time_label: Label = $"../HUD/TimePanel/TimeLabel"
@onready var phase_label: Label = $"../HUD/TimePanel/PhaseLabel"
@onready var order_manager = $"../OrderManager"

# 只在正式生产时扣秒。存档仍以三轮合计剩余时间表示。
const DURATIONS := [90.0, 120.0, 150.0]
const LEVEL_ENDS := [270.0, 150.0, 0.0]
const GOALS := [5, 8, 10]
const REST_RECOVERY := [15, 10, 5, 0]
const LOCK_THRESHOLD := 60
const BEHAVIOR_COST := 3
var total_time: float = LEVEL_ENDS[0] + DURATIONS[0]
var round_entry: Dictionary = {}
var rest_streak := 0
var violations := {"discard": 0, "rest": 0, "wrong": 0, "overload": 0}
var goal_label: Label
var acceptance_label: Label
var feedback: Label
var feedback_tween: Tween
const LevelBriefing = preload("res://scripts/level_briefing.gd")
const LevelTransition = preload("res://scripts/level_transition.gd")
const WorkshopPractice = preload("res://scripts/workshop_practice.gd")
const WorkshopSave = preload("res://scripts/workshop_save.gd")
const WorkshopSounds = preload("res://scripts/workshop_sounds.gd")
var workshop_sounds := WorkshopSounds.new()
var time_left: float
var current_phase: int = 0
var game_finished: bool = false
var level_briefing: CanvasLayer
var level_transition: CanvasLayer
var phase_running := false
var level_delivered := 0
var practice_completed := false
var practicing := false
var practice_overlay: CanvasLayer

# 皮质醇系统
@export var ate_fodder: bool = false
var cortisol: int = 15

@onready var panel: ColorRect = $"../HUD/CortisolPanel"
@onready var bar: ProgressBar = panel.get_node("CortisolBar")
@onready var label: Label = panel.get_node("CortisolLabel")
@onready var fill: StyleBoxFlat = bar.get_theme_stylebox("fill").duplicate()
const ENDING := preload("res://scenes/ending.tscn")
var ending

# 评优系统
const PENALTIES := {30: 5, 60: 10, 80: 15}
@onready var run_state = get_node("/root/RunState")
var raw_score: int = RunState.START_SCORE
var score: int:
	get: return clampi(raw_score, 0, RunState.SCORE_LIMIT)
	set(value): raw_score = value
signal cortisol_changed(value: int)
var triggered_levels: Array[int] = []

@onready var score_label = $"../HUD/ScoreLabel"
func _ready() -> void:
	add_child(workshop_sounds)
	$"../Player".item_discarded.connect(on_discard)
	time_left = total_time
	skin_hud()
	run_state.tile_clue = false

	bar.add_theme_stylebox_override("fill", fill)

	# 初始化皮质醇
	if run_state.from_prologue:
		ate_fodder = run_state.ate_fodder
	cortisol = 0 if ate_fodder else 15
	change_cortisol(0)

	setup_level(1)
	update_display()
	update_score()

func _process(delta: float) -> void:
	if game_finished:
		return
	update_hand()
	var near_panel := panel.get_global_rect().grow(24).has_point($"../Player".global_position)
	panel.modulate.a = 0.25 if near_panel else 1.0
	if not phase_running:
		return
	var elapsed := minf(delta, level_time_left())
	time_left = maxf(time_left - elapsed, LEVEL_ENDS[current_phase - 1])
	order_manager.tick(elapsed)
	update_display()
	if phase_running and level_time_left() <= 0.0:
		end_level()


func start_practice() -> void:
	practicing = true
	var product: String = order_manager.PRACTICE_PRODUCTS[0] if current_phase == 1 else order_manager.ADVANCED_PRODUCTS[0]
	order_manager.set_practice_product(product)
	practice_overlay = WorkshopPractice.new()
	practice_overlay.name = "WorkshopPractice"
	add_child(practice_overlay)
	update_display()


func complete_practice() -> void:
	if not practicing:
		return
	practicing = false
	practice_completed = true
	practice_overlay.hide()
	practice_overlay.queue_free()
	practice_overlay = null
	order_manager.set_practice_product("")
	reset_production()
	show_level_start()


func setup_level(level: int) -> void:
	var open_layout := current_phase < 2 and level >= 2
	current_phase = level
	level_delivered = 0
	$"../DeliveryWindow".update_prompt()
	practice_completed = false
	round_entry.clear()
	for reason in violations:
		violations[reason] = 0
	for machine in get_tree().get_nodes_in_group("machines"):
		machine.configure_round(level)
	if open_layout:
		$"../WorkshopFloor".open_advanced_layout()
	if level >= 2:
		$"../WorkshopFloor".apply_level_art(level)

	phase_label.text = "第 %d 轮" % current_phase
	order_manager.configure_phase(current_phase)
	update_quota()
	refresh_acceptance()
	$"../WorkshopFloor".queue_redraw()
	update_display()


func show_level_start() -> void:
	get_tree().paused = true
	$"../HUD".hide()
	level_transition = LevelTransition.new()
	level_transition.name = "LevelStart"
	level_transition.level = current_phase
	level_transition.duration = ceili(level_time_left())
	level_transition.order_seconds = int(order_manager.order_duration)
	level_transition.order_total = order_manager.order_limit()
	level_transition.practice_completed = practice_completed
	level_transition.required_orders = goal()
	level_transition.continued.connect(begin_level)
	add_child(level_transition)
	update_display()


func begin_level() -> void:
	if not is_instance_valid(level_transition) or level_transition.is_result:
		return
	close_level_transition()
	var floor = $"../WorkshopFloor"
	var feet: Vector2 = $"../Player".global_position
	floor.on_tile = floor.loose_tile.has_point(feet)
	# 截取正式开考前的状态，重试不可刷分，也不会让玩家重做整套操作教学。
	round_entry = WorkshopSave.capture(self)
	round_entry.stage = "ready"
	phase_running = true
	update_quota()
	refresh_acceptance()
	order_manager.fill_orders()
	get_tree().paused = false
	start_round_music()
	print("进入第%d关" % current_phase)


func end_level(play_result_voice := true, index := 0, voice_time := 0.0) -> void:
	if not phase_running:
		return
	phase_running = false
	feedback.hide()
	update_quota()
	refresh_acceptance()
	run_state.soundtrack.stop(0.5)
	workshop_sounds.stop_all()
	get_tree().paused = true
	order_manager.clear_orders()
	reset_production()
	$"../HUD/PhaseBroadcast".end_broadcast()
	# 结算只读纸面记录，切掉背后的倒计时、预估分和冲刺栏。
	$"../HUD".hide()
	level_transition = LevelTransition.new()
	level_transition.name = "LevelResult"
	level_transition.level = current_phase
	level_transition.is_result = true
	level_transition.play_stage_notice = play_result_voice
	level_transition.score = score
	level_transition.completed_orders = level_delivered
	level_transition.required_orders = goal()
	level_transition.violations = violations.duplicate()
	level_transition.pressure = cortisol
	level_transition.result_index = index
	level_transition.voice_time = voice_time
	level_transition.failed_orders = order_manager.level_failed
	level_transition.continued.connect(advance_level)
	add_child(level_transition)


func close_level_transition() -> void:
	level_transition.stop_result_voice()
	level_transition.hide()
	level_transition.queue_free()
	level_transition = null
	$"../HUD".show()


func advance_level() -> void:
	if not is_instance_valid(level_transition) or not level_transition.is_result:
		return
	close_level_transition()
	if level_delivered < goal():
		retry_level()
		return
	if current_phase == LEVEL_ENDS.size():
		finish_game()
		return
	time_left = LEVEL_ENDS[current_phase - 1]
	setup_level(current_phase + 1)
	if current_phase == 3:
		show_level_start()
	else:
		show_level_briefing()
	run_state.unlock_chapter(current_phase)


func retry_level() -> void:
	var saved := round_entry.duplicate(true)
	# 兼容缺少开考快照的外部调试跳转。旧关卡不沿用失败场次的交付。
	if saved.is_empty():
		saved = {"score": [RunState.START_SCORE, 45, 59][current_phase - 1],
			"cortisol": 0 if ate_fodder else 15, "phase": current_phase}
	reset_production()
	order_manager.configure_phase(current_phase)
	WorkshopSave.restore_values(self, saved, "ready")
	time_left = LEVEL_ENDS[current_phase - 1] + round_duration()
	level_delivered = 0
	for reason in violations:
		violations[reason] = 0
	var radio = $"../HUD/PhaseBroadcast"
	radio.end_broadcast()
	radio.rest_time = 0.0
	radio.last_phase = 0
	radio.overload_reported = false
	$"../WorkshopFloor".notify_player("", 0.0)
	for item in $"../HUD".get_children():
		if str(item.name).begins_with("Penalty"):
			item.hide()
			item.queue_free()
	update_display()
	update_quota()
	update_score()
	refresh_acceptance()
	show_level_start()


func menu_snapshot() -> Dictionary:
	return WorkshopSave.capture(self)


func restore_menu_snapshot(data: Dictionary) -> void:
	WorkshopSave.restore(self, data)


func show_level_briefing() -> void:
	get_tree().paused = true
	level_briefing = LevelBriefing.new()
	level_briefing.duration = ceili(level_time_left())
	level_briefing.order_seconds = int(order_manager.order_duration)
	level_briefing.rhythm = order_manager.rhythm
	level_briefing.continued.connect(continue_level)
	add_child(level_briefing)


func continue_level() -> void:
	if not is_instance_valid(level_briefing):
		return
	level_briefing.hide()
	level_briefing.queue_free()
	level_briefing = null
	get_tree().paused = false
	start_practice()


func reset_production() -> void:
	var player = $"../Player"
	player.stop_walk()
	player.velocity = Vector2.ZERO
	player.held_item = ""
	player.boost_left = 0.0
	player.cooldown = 0.0
	player.buffered = 0.0
	for machine in get_tree().get_nodes_in_group("machines"):
		machine.clear_batch()
	var rest_pad = $"../RestPad"
	rest_pad.cancel_rest()
	var gauge := $"../HUD".get_node_or_null("RhythmHUD")
	if gauge != null:
		gauge.remaining = 0.0
	$"../DeliveryWindow".update_prompt()
	update_hand()


func level_time_left() -> float:
	return maxf(0.0, time_left - LEVEL_ENDS[maxi(0, current_phase - 1)])


func start_round_music(offset := 0.0) -> void:
	run_state.soundtrack.dialogue_paused = false
	run_state.soundtrack.start("line_%d" % current_phase, true, 0.4, offset)


func update_display() -> void:
	var remaining := level_time_left()
	time_label.text = "—" if practicing else str(ceili(remaining))
	time_label.add_theme_color_override("font_color", Color("ba2416" if remaining <= 10 else ("a3551a" if remaining <= 20 else "3b291c")))


func finish_game() -> void:
	if game_finished:
		return

	game_finished = true
	phase_running = false
	feedback.hide()
	update_quota()
	refresh_acceptance()
	run_state.soundtrack.stop()
	workshop_sounds.stop_all()
	$"../HUD/PhaseBroadcast".end_broadcast()
	order_manager.clear_orders()
	get_tree().paused = false
	run_state.record_result(score, cortisol)

	update_display()


	# 停止玩家移动
	$"../Player".velocity = Vector2.ZERO
	$"../Player".stop_walk()

	# 停止所有生产活动
	var production_nodes = [
		$"../Player",
		$"../MilkSource",
		$"../DeliveryWindow",
		$"../RestPad",
		order_manager
	]

	production_nodes.append_array(
		get_tree().get_nodes_in_group("machines")
	)

	for node in production_nodes:
		node.process_mode = Node.PROCESS_MODE_DISABLED

	# 隐藏订单
	$"../HUD/OrderContainer".hide()
	score_label.hide()

	phase_label.text = "标本结局" if run_state.specimen else "考核结束"
	ending = ENDING.instantiate()
	ending.z_index = 110
	ending.delivered = $"../DeliveryWindow".delivered_count
	ending.failed = order_manager.failed_count
	ending.rhythm_mode = order_manager.rhythm
	$"../HUD".add_child(ending)


# 统一管理皮质醇变化
func update_warning() -> void:
	warning.visible = cortisol >= 60 and cortisol < run_state.CORTISOL_LIMIT
	warning.modulate.a = (1.0 if cortisol >= 80 else 0.6) * (0.38 if run_state.reduce_flashes else 1.0)


func change_cortisol(amount: int) -> void:
	if game_finished or practicing:
		return

	var previously_locked := acceptance_paused()
	var first_high := 60 not in triggered_levels
	cortisol = clampi(cortisol + amount, 0, run_state.CORTISOL_LIMIT)
	check_score_penalty()
	label.text = str(cortisol)
	update_warning()
	bar.value = cortisol
	cortisol_changed.emit(cortisol)
	var bottle_tint := Color("8bacb3") if cortisol >= 60 else Color.WHITE
	held_image.self_modulate = bottle_tint
	$"../Player".carried.self_modulate = bottle_tint
	if phase_running and cortisol < run_state.CORTISOL_LIMIT:
		if current_phase == 2 and first_high and cortisol >= 60:
			$"../HUD/PhaseBroadcast".enqueue("strain")
		if previously_locked != acceptance_paused():
			refresh_acceptance()
			$"../HUD/PhaseBroadcast".switch_acceptance(acceptance_paused())

	if cortisol < 30:
		fill.bg_color = Color("#55B98A")

	elif cortisol < 60:
		fill.bg_color = Color("#EAC54E")

	elif cortisol < 80:
		fill.bg_color = Color("#EF8C35")

	elif cortisol < run_state.CORTISOL_LIMIT:
		fill.bg_color = Color("#E44D4D")

	else:
		fill.bg_color = Color("#A52735")
		finish_game()
# 更新评优分数
func update_score() -> void:
	score_label.text = "%.2f" % float(score)


# 成功交付奖励
func reward_delivery() -> void:
	if game_finished:
		return

	level_delivered += 1
	rest_streak = 0
	raw_score += 3
	update_score()
	update_quota()
	if level_delivered == goal() and phase_running:
		$"../HUD/PhaseBroadcast".enqueue("quota_final" if current_phase == 3 else "quota")
		show_feedback("本轮目标已完成  ·  可追加交付", true)
	else:
		show_feedback("有效交付  +3.00    皮质醇 +3", true)
	if phase_running and current_phase == 1 and level_delivered == 1:
		$"../HUD/PhaseBroadcast".first_delivery()


# 皮质醇超标扣分
func check_score_penalty() -> void:
	for level in PENALTIES:
		if cortisol >= level and level not in triggered_levels:
			triggered_levels.append(level)
			var before := score
			raw_score -= PENALTIES[level]
			update_score()
			show_penalty(before-score,level)


# 阈值只在首次跨过时触发；同时跨档时错开，避免与提示和分数重叠。
const AMOUNTS := {5:"penalty_05",10:"penalty",15:"penalty_15"}
func show_penalty(amount: int, level: int):
	if amount <= 0 or cortisol >= run_state.CORTISOL_LIMIT: return
	var rect := Rect2(18 + [30,60,80].find(level)*71,237,72,41)
	var pop: Control
	if AMOUNTS.has(amount):
		pop = UI.image($"../HUD",AMOUNTS[amount],rect)
		pop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	else:
		# 分数保底为 0，实际扣分不足一个档时用准确的数字。
		var number := Label.new()
		number.text = "−%d" % amount
		number.add_theme_font_size_override("font_size",25)
		number.add_theme_color_override("font_color",Color("ff6956"))
		number.add_theme_constant_override("outline_size",4)
		number.position = rect.position
		number.mouse_filter = Control.MOUSE_FILTER_IGNORE
		$"../HUD".add_child(number)
		pop = number
	pop.name = "Penalty%d" % level
	var tween := pop.create_tween().set_parallel()
	tween.tween_property(pop,"position:y",224.0,1.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(pop,"modulate:a",0.0,0.48).set_delay(0.67)
	tween.chain().tween_callback(pop.queue_free)

func skin_hud():
	var hud := $"../HUD"
	warning = UI.image(hud,"cortisol_warning",Rect2(0,0,1280,720),true)
	var clock := $"../HUD/TimePanel"
	clock.position.x = 1034 # 右上角留给常驻设置按钮
	clock.color = Color.TRANSPARENT
	UI.image(clock,"timer",Rect2(-7,-5,174,66),true)
	UI.number(time_label, Rect2(45, 3, 78, 43), 31)
	UI.ink(phase_label, Rect2(-7, 60, 174, 32), 17)
	phase_label.add_theme_color_override("font_color",Color("fff0cc"))
	WorkshopPrint.backing(phase_label, WorkshopPrint.METER)
	panel.color = Color.TRANSPARENT
	UI.image(panel,"cortisol",Rect2(-4,2,247,76),true)
	UI.number(label, Rect2(122, 6, 65, 38), 24)
	bar.position = Vector2(56,48)
	bar.size = Vector2(162,15)
	bar.add_theme_stylebox_override("background",StyleBoxEmpty.new())
	UI.image(hud,"merit_points",Rect2(7,131,236,53),true)
	UI.number(score_label, Rect2(108, 138, 106, 42), 24)
	goal_label = hud_tag("Quota", Rect2(12,188,232,37), 18)
	acceptance_label = hud_tag("Acceptance", Rect2(12,457,282,37), 17)
	feedback = hud_tag("Change", Rect2(12,503,282,48), 16, WorkshopPrint.METER)
	feedback.hide()
	$"../HandLabel".hide()
	UI.image(hud,"hand_panel",Rect2(7,3,245,51))
	held_image = UI.image(hud,"icon_hand_empty",Rect2(107,12,32,32))
	held_name = Label.new()
	hud.add_child(held_name)
	UI.ink(held_name,Rect2(132,8,94,40),16)
	update_hand()


func update_hand():
	var item: String = $"../Player".held_item
	if item == last_held: return
	last_held = item
	held_name.text = "空" if item.is_empty() else item
	var key: String = UI.FLAVORS.get(item.trim_suffix("牛奶"),"raw")
	held_image.visible = not item.is_empty()
	if held_image.visible: held_image.texture = UI.tex("milk_"+key)

func hud_tag(node_name: String, bounds: Rect2, font_size: int, art := WorkshopPrint.GREEN_BANNER) -> Label:
	var tag := Label.new()
	tag.name = node_name
	$"../HUD".add_child(tag)
	UI.ink(tag, bounds, font_size)
	WorkshopPrint.backing(tag, art)
	tag.add_theme_color_override("font_color", Color("ffe4af"))
	return tag


func goal() -> int:
	return GOALS[maxi(0, current_phase - 1)]


func round_duration() -> float:
	return DURATIONS[maxi(0, current_phase - 1)]


func update_quota() -> void:
	goal_label.visible = phase_running
	var done := level_delivered >= goal()
	goal_label.text = "%s    %d / %d" % ["✓ 已达标" if done else "有效交付", level_delivered, goal()]
	goal_label.add_theme_color_override("font_color", Color("a2efb5" if done else "ffe4af"))


func acceptance_paused() -> bool:
	return current_phase == 3 and cortisol >= LOCK_THRESHOLD


func refresh_acceptance() -> void:
	acceptance_label.visible = phase_running and current_phase == 3
	var locked := acceptance_paused()
	acceptance_label.text = "暂停验收 · 需皮质醇 < 60" if locked else "正常验收 · 皮质醇 < 60"
	acceptance_label.add_theme_color_override("font_color", Color("ff8878" if locked else "91f4ac"))
	$"../DeliveryWindow".update_prompt()


func on_discard(item: String) -> void:
	workshop_sounds.play_effect("spill")
	if item.is_empty() or not phase_running:
		return
	violations.discard += 1
	raw_score -= BEHAVIOR_COST
	update_score()
	show_feedback("主动丢弃  −3.00")


func next_recovery() -> int:
	if acceptance_paused():
		return REST_RECOVERY[0]
	return REST_RECOVERY[mini(rest_streak, REST_RECOVERY.size() - 1)]


func complete_rest() -> void:
	if not phase_running or game_finished:
		return
	var before := cortisol
	var amount := next_recovery()
	rest_streak += 1
	change_cortisol(-amount)
	$"../HUD/PhaseBroadcast".first_rest()
	var recovered := "皮质醇 −%d" % (before - cortisol)
	if current_phase >= 2:
		violations.rest += 1
		raw_score -= BEHAVIOR_COST
		update_score()
		show_feedback("非生产行为 −3.00    " + recovered)
		if current_phase == 2 and violations.rest == 1:
			$"../HUD/PhaseBroadcast".enqueue("idle")
			$"../HUD/PhaseBroadcast".enqueue("breath")
	else:
		show_feedback(recovered, true)


func show_feedback(message: String, good := false) -> void:
	if feedback_tween:
		feedback_tween.kill()
	feedback.text = message
	feedback.modulate.a = 1.0
	feedback.add_theme_color_override("font_color", Color("a2efb5" if good else "ffb39d"))
	feedback.show()
	feedback_tween = feedback.create_tween()
	feedback_tween.tween_interval(2.0)
	feedback_tween.tween_property(feedback, "modulate:a", 0.0, 0.4)
	feedback_tween.tween_callback(feedback.hide)
