extends Area2D
const MachineStateVisuals = preload("res://scripts/machine_state_visuals.gd")
var sign := TextureRect.new()
var available := true
var lock_label := Label.new()
const SIGNS := {
	"红枣": preload("res://assets/motion/sign_date.png"),
	"鸡蛋": preload("res://assets/motion/sign_egg.png"),
	"原味": preload("res://assets/motion/sign_plain.png"),
	"巧克力": preload("res://assets/motion/sign_chocolate.png"),
	"香蕉": preload("res://assets/motion/sign_banana.png"),
}

const MACHINE_ART := {
	"原味": [
		preload("res://assets/feishu/mixer_plain.png"),
		preload("res://assets/motion/mixer_plain_processing.png"),
		preload("res://assets/motion/mixer_plain_ready.png"),
		preload("res://assets/motion/mixer_plain_overload.png"),
	],
	"鸡蛋": [
		preload("res://assets/feishu/mixer_egg.png"),
		preload("res://assets/motion/mixer_egg_processing.png"),
		preload("res://assets/motion/mixer_egg_ready.png"),
		preload("res://assets/motion/mixer_egg_overload.png"),
	],
	"香蕉": [
		preload("res://assets/feishu/mixer_banana.png"),
		preload("res://assets/motion/mixer_banana_processing.png"),
		preload("res://assets/motion/mixer_banana_ready.png"),
		preload("res://assets/motion/mixer_banana_overload.png"),
	],
	"巧克力": [
		preload("res://assets/feishu/mixer_chocolate.png"),
		preload("res://assets/motion/mixer_chocolate_processing.png"),
		preload("res://assets/motion/mixer_chocolate_ready.png"),
		preload("res://assets/motion/mixer_chocolate_overload.png"),
	],
	"红枣": [
		preload("res://assets/feishu/mixer_date.png"),
		preload("res://assets/motion/mixer_date_processing.png"),
		preload("res://assets/motion/mixer_date_ready.png"),
		preload("res://assets/motion/mixer_date_overload.png"),
	],
}
var status_box: Rect2
var interaction_size: Vector2
var layout_height := 0.0
const MACHINE_HEIGHT := 166.0
const UPPER_MACHINE_HEIGHT := 162.0
# 裁去各套原图的透明画布，统一可见机身的高度和落地点。
const ART_BOUNDS := {
	"原味": Rect2(0.211, 0.082, 0.635, 0.887),
	"鸡蛋": Rect2(0.211, 0.078, 0.635, 0.891),
	"香蕉": Rect2(0.045, 0.022, 0.858, 0.956),
	"巧克力": Rect2(0.175, 0.016, 0.722, 0.959),
	"红枣": Rect2(0.175, 0.016, 0.722, 0.96),
}

# 机器配置
@export_enum("原味", "红枣", "巧克力", "鸡蛋", "香蕉")
var flavor: String = "原味"
@export_enum("下方", "上方", "左侧", "右侧")
var machine_side: String = "下方"
@export var art_offset := Vector2.ZERO
@export var uniform_sign := false
@export var facing_art: Texture2D
@export var facing_lamp_uv := Vector2.ZERO
@export var facing_glass_uv := Rect2()

@export var machine_color: Color = Color("#D8C7A3")
@export var process_time: float = 3.0
@export var pickup_time: float = 7.0

# 获取节点
@onready var player = $"../Player"
@onready var hand_label: Label = $"../HandLabel"
@onready var prompt: Label = $Prompt

# 机器状态
var player_near: bool = false
var has_milk: bool = false
var is_finished: bool = false
var overloaded: bool = false
var last_tenth := -1
enum { AUTO, TAP, HOLD, WHISK, DOUBLE }
# 节奏模式增加提前取货的操作，加工时长仍由各工位配置。
const RECIPES := {
	"原味": [AUTO, "自动装瓶"],
	"香蕉": [TAP, "单次切片"],
	"鸡蛋": [WHISK, "连续打蛋"],
	"巧克力": [HOLD, "控温融化"],
	"红枣": [DOUBLE, "两次压榨"],
}
const WHISK_COUNT := 4
const PRESS_ZONES := [Vector2(0.18,0.34),Vector2(0.47,0.63)]
var method := AUTO
var charging := false
var attempted := false
var charge_start := 0.0
var steps := 0
var rhythm_hud
var state_elapsed := 0.0
var level_art: Array[Texture2D] = []
var level_art_regions: Array[Rect2] = []


func set_level_art(frames: Array[Texture2D], regions: Array[Rect2]) -> void:
	level_art = frames
	level_art_regions = regions
	$MachineVisual.queue_redraw()


func enable_rhythm(hud):
	rhythm_hud = hud
	method = RECIPES[flavor][0]


func zone() -> Vector2:
	if method == DOUBLE: return PRESS_ZONES[steps]
	return Vector2(0.36,0.56) if method == TAP else Vector2(0.54,0.78)


func meter() -> float:
	if method != HOLD: return 1.0 - $ProcessTimer.time_left / process_time
	if not charging: return 0.0
	return clampf((charge_start - $ProcessTimer.time_left) / 3.2,0,1)


func in_zone() -> bool:
	var value := meter()
	return value >= zone().x and value <= zone().y


func judge():
	if attempted or not player_near or not player.held_item.is_empty(): return
	var hit := false
	if method == WHISK:
		# 一次真实按键只推进一格，长按的系统重复事件不计数。
		steps += 1
		if steps < WHISK_COUNT: return
		hit = true
	elif method == DOUBLE:
		# 第一段命中后忽略同一段内的多余按键，第二段必须再次按下。
		if steps == 1 and meter() <= PRESS_ZONES[0].y: return
		hit = in_zone()
		if hit and steps == 0:
			$"../GameManager".workshop_sounds.action("09_hit", -15.0)
			steps = 1
			return
	else:
		hit = in_zone()
	charging = false
	attempted = true
	$"../GameManager".workshop_sounds.action("09_hit" if hit else "09_miss", -15.0)
	if hit:
		$ProcessTimer.stop()
		$"../GameManager".workshop_sounds.action("08_stop")
		$"../GameManager".workshop_sounds.bottle_ready()
		take_bottle()
		rhythm_hud.flash("正好！  "+flavor+"牛奶已装好，去交付",true)
	else:
		rhythm_hud.flash("错过绿区  ·  已转自动，绿灯后按 E",false)


func take_bottle():
	$PickupTimer.stop()
	player.held_item = flavor + "牛奶"
	hand_label.text = "手持：" + player.held_item
	reset_machine()


func _ready() -> void:
	add_to_group("machines")
	prompt.add_theme_constant_override("outline_size", 5)
	prompt.add_theme_color_override("font_outline_color", Color("292726"))
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	$ProcessTimer.timeout.connect(_on_processing_finished)
	$PickupTimer.timeout.connect(_on_overload)

	$ProcessTimer.wait_time = process_time
	$PickupTimer.wait_time = pickup_time

	interaction_size = $CollisionShape2D.shape.size
	$MachineVisual.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	$MachineVisual.color = Color.TRANSPARENT
	# 食材牌独立于计时器，投料后依然能认出口味。
	sign.name = "IngredientSign"
	sign.texture = SIGNS[flavor]
	sign.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sign.size = Vector2(64,64)
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	$MachineVisual.add_child(sign)
	lock_label.size = Vector2(114, 29)
	lock_label.position = Vector2(59, 86)
	lock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lock_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lock_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lock_label.add_theme_font_size_override("font_size", 15)
	lock_label.add_theme_color_override("font_color", Color("eee5ca"))
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("1e2525df")
	panel.set_corner_radius_all(4)
	lock_label.add_theme_stylebox_override("normal", panel)
	lock_label.hide()
	$MachineVisual.add_child(lock_label)
	refresh_layout()
	$MachineVisual.draw.connect(draw_status)
	reset_machine()


# 未开放工位仍占据地面，关闭交互和机器进程，保留清晰的启用轮次标记。
func configure_round(phase: int) -> void:
	var unlock := 3 if flavor == "红枣" else (2 if flavor in ["香蕉", "巧克力"] else 1)
	available = phase >= unlock
	pickup_time = 7.0 if phase == 1 else 3.0
	$PickupTimer.wait_time = pickup_time
	$MachineVisual.modulate = Color.WHITE if available else Color("abb4b8b8")
	lock_label.text = "第 %d 轮开放" % unlock
	lock_label.visible = not available
	if not available:
		player_near = false
		prompt.hide()
	# Area2D禁用进程会连同底座退出物理空间，单独禁用输入和监测。
	set_process(available)
	set_process_unhandled_input(available)
	monitoring = available
	$MachineVisual.queue_redraw()


func place_station(at: Vector2, facing: String, height: float, offset := Vector2.ZERO) -> void:
	position = at
	machine_side = facing
	layout_height = height
	art_offset = offset
	refresh_layout()


func refresh_layout() -> void:
	update_machine_position()
	var foot := Vector2($MachineVisual.size.x * 0.5, $MachineVisual.size.y)
	match machine_side:
		"下方": sign.position = foot + Vector2(45, 25 - $MachineVisual.size.y)
		"左侧": sign.position = foot + Vector2(-99, 16 - MACHINE_HEIGHT)
		"右侧": sign.position = foot + Vector2(56, 16 - MACHINE_HEIGHT)
		_: sign.position = foot + Vector2(-100, 18 - MACHINE_HEIGHT)
	var extra_depth := maxf(0.0, art_offset.y) if machine_side == "上方" else 0.0
	if extra_depth > 0.0:
		sign.position = Vector2(-88, -16) - $MachineVisual.position
	# 北侧站位仍是寻路终点，步行到实体底座时也能操作。
	var detector: CollisionShape2D = $CollisionShape2D
	var shape := RectangleShape2D.new()
	shape.size = interaction_size + Vector2(0, extra_depth)
	detector.position.y = extra_depth * 0.5
	detector.shape = shape
	if uniform_sign:
		var art := machine_art_rect(active_texture())
		sign.size = Vector2(62, 62)
		sign.position = Vector2(art.position.x - sign.size.x - 12, art.position.y + (art.size.y - sign.size.y) * 0.5)
	$MachineVisual.queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if body == player and available:
		player_near = true
		update_prompt()


func _on_body_exited(body: Node2D) -> void:
	if body == player:
		player_near = false
		charging = false
		update_prompt()


func _unhandled_input(event: InputEvent) -> void:
	if not available or not player_near or overloaded: return
	if event.is_action_released("interact") and charging:
		# 短按投料也允许重新按住，避免把普通投料当成失败。
		if charge_start - $ProcessTimer.time_left < 0.28:
			charging = false
		else:
			judge()
		get_viewport().set_input_as_handled()
		return
	if not event.is_action_pressed("interact"): return
	if not has_milk and player.held_item == "原奶":
		has_milk = true
		player.held_item = ""
		hand_label.text = "手持：空"
		$ProcessTimer.start()
		$"../GameManager".workshop_sounds.action("08_insert")
		if method == HOLD:
			charging = true
			charge_start = process_time
		update_prompt()
	elif is_finished and player.held_item.is_empty():
		take_bottle()
	elif has_milk and not attempted and player.held_item.is_empty() and method != AUTO:
		if method != HOLD: judge()
		elif not charging:
			charging = true
			charge_start = $ProcessTimer.time_left
	else:
		return
	get_viewport().set_input_as_handled()


# 加工完成
func _on_processing_finished() -> void:
	charging = false
	is_finished = true
	state_elapsed = 0.0

	$PickupTimer.start()
	$"../GameManager".workshop_sounds.action("08_stop")
	$"../GameManager".workshop_sounds.bottle_ready()

	update_prompt()


# 超时过载
func _on_overload() -> void:
	has_milk = false
	is_finished = false
	overloaded = true
	state_elapsed = 0.0

	update_prompt()

	# 机器过载增加皮质醇
	var game = $"../GameManager"
	game.workshop_sounds.play_effect("alarm")
	if game.phase_running:
		game.violations.overload += 1
	game.change_cortisol(10)
	if game.phase_running and game.current_phase == 2:
		$"../HUD/PhaseBroadcast".first_overload()


# 恢复空闲
func reset_machine() -> void:
	steps = 0
	attempted = false
	charging = false
	last_tenth = -1
	has_milk = false
	is_finished = false
	overloaded = false
	state_elapsed = 0.0

	update_prompt()


func clear_batch() -> void:
	$ProcessTimer.stop()
	$PickupTimer.stop()
	reset_machine()


func batch_snapshot() -> Dictionary:
	return {
		"state": state_index(), "elapsed": state_elapsed,
		"remaining": $PickupTimer.time_left if is_finished else $ProcessTimer.time_left,
		"steps": steps, "attempted": attempted, "charging": charging, "charge_start": charge_start,
	}


func restore_batch(data: Dictionary) -> void:
	clear_batch()
	var state := int(data.get("state", 0))
	state_elapsed = float(data.get("elapsed", 0.0))
	overloaded = state == 3
	is_finished = state == 2
	has_milk = state in [1, 2]
	if has_milk:
		steps = clampi(int(data.get("steps", 0)), 0, 1 if method == DOUBLE else WHISK_COUNT - 1)
		attempted = data.get("attempted", false)
		charging = data.get("charging", false)
		charge_start = float(data.get("charge_start", 0.0))
		var timer: Timer = $PickupTimer if is_finished else $ProcessTimer
		# 仅这批剩余时间缩短，保留进度条分母与下一批的原始用时。
		var duration := timer.wait_time
		timer.start(clampf(float(data.get("remaining", duration)), 0.001, duration))
		timer.wait_time = duration
	update_prompt()


# 两段进度都读取实际计时器，避免文字倒计时和过载判定不同步。
func _process(delta: float) -> void:
	# 过载复位使用同一个可存储的状态时钟，读档后不会再加一次皮质醇。
	if overloaded or (facing_art and has_milk):
		state_elapsed += delta
		$MachineVisual.queue_redraw()
		if overloaded and state_elapsed >= 1.0:
			$"../GameManager".workshop_sounds.action("10_reset")
			reset_machine()
	if not has_milk:
		if not overloaded and prompt.visible != (player_near and player.held_item == "原奶"):
			update_prompt()
		return
	if method in [TAP,HOLD,DOUBLE] and not attempted and not is_finished:
		var expired := meter() > zone().y
		var too_late: bool = method == HOLD and not charging and $ProcessTimer.time_left < zone().x * 3.2
		if expired or too_late:
			attempted = true
			charging = false
			if player_near: rhythm_hud.flash("已转自动  ·  绿灯后按 E 取走",false)
	var timer: Timer = $PickupTimer if is_finished else $ProcessTimer
	var tenth := ceili(timer.time_left * 10.0)
	if tenth != last_tenth:
		last_tenth = tenth
		update_prompt()


# 更新机器提示
func update_prompt() -> void:
	$MachineVisual.queue_redraw()
	var can_load: bool = player_near and player.held_item == "原奶"
	prompt.visible = overloaded or has_milk or can_load
	if overloaded:
		prompt.text = "过载 · 已清台"

	elif is_finished:
		var hint := "[E] 取出" if player_near and player.held_item == "" else "待取"
		prompt.text = "%s · %.1f 秒" % [hint,ceilf($PickupTimer.time_left*10)/10]
	elif has_milk:
		prompt.text = "加工 · %.1f 秒" % (ceilf($ProcessTimer.time_left*10)/10)
	elif can_load:
		prompt.text = "按住 E 投料" if method == HOLD else "[E] 投料"

func hit_test(point: Vector2) -> bool:
	if not visible or not available:
		return false
	var art := machine_art_rect(active_texture())
	var area := Rect2($MachineVisual.global_position + art.position, art.size)
	return area.has_point(point) or sign.get_global_rect().has_point(point) or (prompt.visible and prompt.get_global_rect().has_point(point))


func state_index() -> int:
	if overloaded: return 3
	if is_finished: return 2
	return 1 if has_milk else 0


func active_texture() -> Texture2D:
	if not level_art.is_empty():
		return level_art[state_index()]
	return facing_art if facing_art else MACHINE_ART[flavor][state_index()]


func machine_art_rect(texture: Texture2D) -> Rect2:
	var source := machine_art_source(texture)
	var height: float = $MachineVisual.size.y
	var width := height * source.size.x / source.size.y
	return Rect2(($MachineVisual.size.x - width) * 0.5, 0, width, height)


func machine_art_source(texture: Texture2D) -> Rect2:
	if not level_art_regions.is_empty():
		return level_art_regions[state_index()]
	if texture == facing_art:
		return Rect2(Vector2.ZERO, texture.get_size())
	var bounds: Rect2 = ART_BOUNDS[flavor]
	return Rect2(bounds.position * texture.get_size(), bounds.size * texture.get_size())


func draw_status() -> void:
	var plate: ColorRect = $MachineVisual
	var texture := active_texture()
	var art := machine_art_rect(texture)
	var foot := art.end.y
	plate.draw_set_transform(Vector2(plate.size.x * 0.5,foot-4),0,Vector2(1,0.20))
	plate.draw_circle(Vector2.ZERO,art.size.x * 0.5,Color("28160885"))
	plate.draw_set_transform(Vector2.ZERO)
	# 对齐机身，但保留加工灯和过载蒸汽伸出标定区域的像素。
	var source := machine_art_source(texture)
	var art_scale := art.size.y / source.size.y
	plate.draw_texture_rect(texture, Rect2(art.position - source.position * art_scale, texture.get_size() * art_scale), false)
	var led := Color("ff6954") if overloaded else (Color("9ef882") if is_finished else (Color("ffca51") if has_milk else machine_color))
	if facing_art and level_art.is_empty():
		MachineStateVisuals.draw_state(plate, art, facing_lamp_uv, state_index(), state_elapsed, facing_glass_uv)
	if prompt.visible:
		plate.draw_rect(status_box,Color("21170ee6"))
		plate.draw_rect(status_box,led,false,2)
	if has_milk:
		var timer: Timer = $PickupTimer if is_finished else $ProcessTimer
		var fraction := timer.time_left / timer.wait_time
		if not is_finished: fraction = 1.0 - fraction
		plate.draw_rect(Rect2(status_box.position + Vector2(2,27),Vector2(128*fraction,3)),Color("b2ff9e" if is_finished else "ffcb64"))


# 根据机器方位调整外观
func update_machine_position() -> void:
	var foot: Vector2
	match machine_side:
		"上方": foot = Vector2(0, 98)
		"左侧": foot = Vector2(95, 47)
		"右侧": foot = Vector2(-95, 47)
		_: foot = Vector2(0, -30)
	foot += art_offset
	var height := UPPER_MACHINE_HEIGHT if machine_side == "下方" and not uniform_sign else MACHINE_HEIGHT
	if layout_height > 0.0:
		height = layout_height
	$MachineVisual.size = Vector2(232, height)
	$MachineVisual.position = foot - Vector2(116, height)
	status_box = Rect2(50, height - 8, 132, 31)
	if machine_side == "左侧":
		status_box.position.x = 42
	elif machine_side == "下方" and flavor == "红枣":
		status_box.position = Vector2(174, height - 72)
	if machine_side == "上方" and art_offset != Vector2.ZERO:
		status_box.position = Vector2(164, height - 110)
	prompt.add_theme_font_size_override("font_size",15)
	prompt.add_theme_constant_override("line_spacing",0)
	prompt.size = status_box.size
	prompt.position = $MachineVisual.position + status_box.position
	prompt.z_index = 5

	# 实体碰撞覆盖落地底座，玩家可从机器前方经过。
	var body_shape := RectangleShape2D.new()
	var width := machine_art_rect(active_texture()).size.x
	body_shape.size = Vector2(width * 0.9, 62)
	$MachineBody.position = foot - Vector2(0, 36)
	$MachineBody/BodyShape.shape = body_shape
