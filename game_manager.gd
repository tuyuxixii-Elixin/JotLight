extends Node
const UI = preload("res://scripts/game_ui.gd")
var held_image: TextureRect
var held_name: Label
var last_held := "*"
var warning: TextureRect

@onready var time_label: Label = $"../HUD/TimePanel/TimeLabel"
@onready var phase_label: Label = $"../HUD/TimePanel/PhaseLabel"
@onready var order_manager = $"../OrderManager"

# 共用车间，每关各有 100 秒正式考核。
const LEVEL_DURATION := 100.0
const LEVEL_ENDS := [LEVEL_DURATION * 2.0, LEVEL_DURATION, 0.0]
@export var total_time: float = LEVEL_DURATION * LEVEL_ENDS.size()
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
var score: int = RunState.START_SCORE:
	set(value):
		score = clampi(value, 0, RunState.SCORE_LIMIT)
signal cortisol_changed(value: int)
var triggered_levels: Array[int] = []

@onready var score_label = $"../HUD/ScoreLabel"
func _ready() -> void:
	add_child(workshop_sounds)
	$"../Player".item_discarded.connect(func(_item: String): workshop_sounds.play_effect("spill"))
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
	for machine in [$"../ChocolateMachine", $"../RedDateMachine"]:
		machine.visible = current_phase >= 2
		machine.process_mode = Node.PROCESS_MODE_INHERIT if machine.visible else Node.PROCESS_MODE_DISABLED
	if open_layout:
		$"../WorkshopFloor".open_advanced_layout()
	if level >= 2:
		$"../WorkshopFloor".apply_level_art(level)

	phase_label.text = "第 %d / %d 关" % [current_phase, LEVEL_ENDS.size()]
	order_manager.configure_phase(current_phase)
	$"../WorkshopFloor".queue_redraw()
	update_display()


func show_level_start() -> void:
	get_tree().paused = true
	level_transition = LevelTransition.new()
	level_transition.name = "LevelStart"
	level_transition.level = current_phase
	level_transition.duration = ceili(level_time_left())
	level_transition.order_seconds = int(order_manager.order_duration)
	level_transition.order_total = order_manager.order_limit()
	level_transition.practice_completed = practice_completed
	level_transition.continued.connect(begin_level)
	add_child(level_transition)
	update_display()


func begin_level() -> void:
	if not is_instance_valid(level_transition) or level_transition.is_result:
		return
	close_level_transition()
	var floor = $"../WorkshopFloor"
	var feet: Vector2 = $"../Player".global_position
	floor.on_mat = floor.warning_mat.has_point(feet)
	floor.on_tile = floor.loose_tile.has_point(feet)
	phase_running = true
	order_manager.fill_orders()
	get_tree().paused = false
	start_round_music()
	print("进入第%d关" % current_phase)


func end_level(play_result_voice := true) -> void:
	if not phase_running:
		return
	phase_running = false
	run_state.soundtrack.stop(0.5)
	workshop_sounds.stop_all()
	get_tree().paused = true
	order_manager.clear_orders()
	reset_production()
	$"../HUD/PhaseBroadcast".end_broadcast()
	level_transition = LevelTransition.new()
	level_transition.name = "LevelResult"
	level_transition.level = current_phase
	level_transition.is_result = true
	level_transition.play_stage_notice = play_result_voice
	level_transition.score = score
	level_transition.completed_orders = level_delivered
	level_transition.failed_orders = order_manager.level_failed
	level_transition.continued.connect(advance_level)
	add_child(level_transition)


func close_level_transition() -> void:
	level_transition.stop_result_voice()
	level_transition.hide()
	level_transition.queue_free()
	level_transition = null


func advance_level() -> void:
	close_level_transition()
	if current_phase == LEVEL_ENDS.size():
		finish_game()
		return
	setup_level(current_phase + 1)
	if current_phase == 3:
		show_level_start()
	else:
		show_level_briefing()
	run_state.unlock_chapter(current_phase)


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
	level_briefing.mat_penalty = $"../WorkshopFloor".mat_penalty
	level_briefing.mat_limit = $"../WorkshopFloor".MAT_PENALTY_LIMIT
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
func change_cortisol(amount: int) -> void:
	if game_finished or practicing:
		return

	cortisol = clampi(cortisol + amount, 0, run_state.CORTISOL_LIMIT)
	check_score_penalty()
	label.text = str(cortisol)
	warning.visible = cortisol >= 60 and cortisol < run_state.CORTISOL_LIMIT
	warning.modulate.a = 1.0 if cortisol >= 80 else 0.6
	bar.value = cortisol
	cortisol_changed.emit(cortisol)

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
	score_label.text = str(score)


# 成功交付奖励
func reward_delivery() -> void:
	if game_finished:
		return

	level_delivered += 1
	score += 3
	update_score()
	if phase_running and current_phase == 1 and level_delivered == 1:
		$"../HUD/PhaseBroadcast".first_delivery()


# 皮质醇超标扣分
func check_score_penalty() -> void:
	for level in PENALTIES:
		if cortisol >= level and level not in triggered_levels:
			triggered_levels.append(level)
			var before := score
			score = maxi(score - PENALTIES[level], 0)
			update_score()
			show_penalty(before-score,level)


# 阈值只在首次跨过时触发；同时跨档时错开，避免与提示和分数重叠。
const AMOUNTS := {5:"penalty_05",10:"penalty",15:"penalty_15"}
func show_penalty(amount: int, level: int):
	if amount <= 0 or cortisol >= run_state.CORTISOL_LIMIT: return
	var rect := Rect2(18 + [30,60,80].find(level)*71,189,72,41)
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
	tween.tween_property(pop,"position:y",174.0,1.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(pop,"modulate:a",0.0,0.48).set_delay(0.67)
	tween.chain().tween_callback(pop.queue_free)

func skin_hud():
	var hud := $"../HUD"
	warning = UI.image(hud,"cortisol_warning",Rect2(0,0,1280,720),true)
	var clock := $"../HUD/TimePanel"
	clock.position.x = 1034 # 右上角留给常驻设置按钮
	clock.color = Color.TRANSPARENT
	UI.image(clock,"timer",Rect2(-7,-5,174,66),true)
	UI.ink(time_label,Rect2(50,6,70,43),34,UI.DOT_MATRIX_FONT)
	UI.ink(phase_label,Rect2(19,56,128,32),17)
	phase_label.add_theme_color_override("font_color",Color("fff0cc"))
	var level_badge := StyleBoxFlat.new()
	level_badge.bg_color = Color("392d42")
	level_badge.border_color = Color("b99362")
	level_badge.set_border_width_all(1)
	level_badge.set_corner_radius_all(4)
	phase_label.add_theme_stylebox_override("normal",level_badge)
	panel.color = Color.TRANSPARENT
	UI.image(panel,"cortisol",Rect2(-4,2,247,76),true)
	UI.ink(label,Rect2(134,9,47,33),26,UI.DOT_MATRIX_FONT)
	bar.position = Vector2(56,48)
	bar.size = Vector2(162,15)
	bar.add_theme_stylebox_override("background",StyleBoxEmpty.new())
	UI.image(hud,"merit_points",Rect2(7,131,236,53),true)
	UI.ink(score_label,Rect2(138,136,62,42),34,UI.DOT_MATRIX_FONT)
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
