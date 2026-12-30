extends Panel

const UI = preload("res://scripts/game_ui.gd")
const TIP_SIZE := Vector2(248, 58)
const TIP_POSITIONS: Array[Vector2] = [Vector2(12, 568), Vector2(12, 490), Vector2(12, 646)]
const GOLD := Color("ffdb79")

@onready var player = $"../../Player"
@onready var game = $"../../GameManager"
@onready var orders = $"../../OrderManager"
@onready var rest_pad = $"../../RestPad"
@onready var rest_area: CollisionShape2D = $"../../RestPad/CollisionShape2D"
@onready var route = $"../../FirstOrderRoute"

var key_caps: Dictionary = {}
var heading: Label
var detail: Label
var used_sprint := false
var current_tip := ""


func _ready() -> void:
	size = TIP_SIZE
	mouse_filter = MOUSE_FILTER_IGNORE
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("132723f2")
	panel.border_color = Color("b49154")
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(5)
	add_theme_stylebox_override("panel", panel)

	key_caps["discard"] = UI.image(self, "key_q", Rect2(19, 14, 30, 33))
	key_caps["rest"] = UI.image(self, "key_space", Rect2(8, 18, 50, 25))
	var shift := UI.image(self, "key_light", Rect2(10, 14, 48, 33))
	var shift_text := tip_label(Rect2(0, 0, 48, 27), 13, Color("3b291c"))
	shift_text.text = "Shift"
	shift_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shift.add_child(shift_text)
	key_caps["sprint"] = shift
	heading = tip_label(Rect2(64, 6, 177, 23), 17, GOLD)
	detail = tip_label(Rect2(64, 29, 177, 20), 14, Color("fbf0d6"))
	add_child(heading)
	add_child(detail)
	hide()


func tip_label(bounds: Rect2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	UI.ink(label, bounds, font_size)
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return label


func _process(_delta: float) -> void:
	if game.game_finished:
		clear_tip()
		set_process(false)
		return
	if game.phase_running and near_rest_pad() and rest_pad.timer.is_stopped() and game.cortisol > 0:
		if not player.held_item.is_empty():
			show_tip("discard", "先腾空双手", "按 Q 丢弃扣 3 分")
			return
		var cost := " · 扣 3 分" if game.current_phase >= 2 else ""
		show_tip("rest", "空手长按空格 5 秒", "皮质醇 −%d%s" % [game.next_recovery(), cost])
		return
	if game.current_phase > 2:
		clear_tip()
		return
	if player.boost_left > 0.0:
		used_sprint = true

	if game.current_phase == 2 and not game.practicing:
		if not used_sprint and player.get_real_velocity().length_squared() > 1600.0:
			show_tip("sprint", "长路可用冲刺", "移动时按 Shift 提速")
		else:
			clear_tip()
		return

	var held: String = player.held_item
	if game.practicing and game.practice_overlay.step == game.practice_overlay.Step.DISCARD and not held.is_empty():
		var title := "按 Q 打翻原奶" if held == "原奶" else "按 Q 打翻成品"
		show_tip("discard", title, "拿错时可用来腾空双手")
	elif not orders.orders.is_empty() and held not in ["", "原奶"] and not orders.has_order_for(held):
		show_tip("discard", "拿错成品 · 按 Q", "正式考核丢弃扣 3 分")

	else:
		clear_tip()


func near_rest_pad() -> bool:
	var shape := rest_area.shape as RectangleShape2D
	var local_feet: Vector2 = rest_area.to_local(player.global_position)
	return Rect2(-shape.size / 2.0, shape.size).grow(24.0).has_point(local_feet)


func show_tip(key: String, title: String, note: String) -> void:
	var origin := free_tip_position()
	if origin == Vector2.INF:
		clear_tip()
		return
	position = origin
	if current_tip != key:
		for name in key_caps:
			key_caps[name].visible = name == key
	current_tip = key
	heading.text = title
	detail.text = note
	show()


func free_tip_position() -> Vector2:
	var player_bounds := Rect2(player.global_position - Vector2(34, 52), Vector2(68, 74))
	for origin in TIP_POSITIONS:
		var box := Rect2(origin, TIP_SIZE)
		if game.practicing and box.intersects(game.practice_overlay.instructions.get_global_rect()):
			continue
		if not box.intersects(player_bounds) and not (route.visible and route.path_crosses_rect(route.path, box.grow(16.0))):
			return origin
	return Vector2.INF


func clear_tip() -> void:
	current_tip = ""
	hide()
