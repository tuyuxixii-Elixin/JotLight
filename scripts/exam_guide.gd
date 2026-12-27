extends Control

const UI = preload("res://scripts/game_ui.gd")
const GOLD := Color("ffdb79")
const INK := Color("35261b")
const ARROW: Array[Vector2] = [
	Vector2(12, 0), Vector2(-8, -8), Vector2(-4, 0), Vector2(-8, 8), Vector2(12, 0),
]

@onready var game = $"../../GameManager"
@onready var player = $"../../Player"
@onready var orders = $"../../OrderManager"
@onready var source = $"../../MilkSource"
@onready var delivery = $"../../DeliveryWindow"
@onready var rest_pad = $"../../RestPad"
@onready var lesson_guide = $"../FirstOrderGuide"
@onready var route = $"../../FirstOrderRoute"
@onready var floor_art = $"../../WorkshopFloor"

var machines: Dictionary = {}
var target: Node2D
var action: Label
var badge: TextureRect
var badge_scale: Vector2
var badge_pivot: Vector2
var badge_color: Color
var pulse_time := 0.0
var path_refresh := 0.0
var waypoint := Vector2.ZERO
var feet := Vector2.ZERO
var arrow_direction := Vector2.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for machine in get_tree().get_nodes_in_group("machines"):
		machines[machine.flavor + "牛奶"] = machine
	action = Label.new()
	action.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(action)
	UI.ink(action, Rect2(0, 0, 148, 26), 15)
	action.add_theme_color_override("font_color", Color("fff0c8"))
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("142721f0")
	plate.border_color = Color("a78049")
	plate.set_border_width_all(1)
	plate.set_corner_radius_all(4)
	action.add_theme_stylebox_override("normal", plate)
	hide()


func _process(delta: float) -> void:
	if get_tree().paused or not game.phase_running or game.current_phase > 2 or orders.orders.is_empty() or not rest_pad.timer.is_stopped():
		if visible:
			set_step(null, null, "")
			hide()
		return

	choose_step()
	show()
	pulse_time += delta
	if badge != null:
		var pulse := pow(0.5 + 0.5 * cos(pulse_time * TAU / 0.85), 3.0)
		badge.scale = badge_scale * (1.0 + 0.16 * pulse)
		badge.self_modulate = badge_color.lerp(Color(1.28, 1.17, 0.94), 0.52 * pulse)

	feet = get_global_transform_with_canvas().affine_inverse() * player.get_global_transform_with_canvas().origin
	arrow_direction = Vector2.ZERO
	if target != null and not target.player_near:
		path_refresh -= delta
		if path_refresh <= 0.0 or player.global_position.distance_squared_to(waypoint) < 400.0:
			update_waypoint()
		arrow_direction = player.global_position.direction_to(waypoint)
	var label_x := feet.x - action.size.x * 0.5
	if arrow_direction.y > 0.4:
		label_x = feet.x + 26.0 if feet.x < 640.0 else feet.x - action.size.x - 26.0
	action.position = Vector2(clampf(label_x, 10.0, 1270.0 - action.size.x), minf(feet.y + 35.0, 686.0))
	if target != null and target.player_near and target.prompt.visible:
		var bounds: Rect2 = target.prompt.get_global_rect().grow(6.0)
		if Rect2(action.position, action.size).intersects(bounds):
			action.position.y = bounds.end.y if bounds.end.y <= 686.0 else bounds.position.y - action.size.y
	queue_redraw()


func choose_step() -> void:
	var held: String = player.held_item
	if not held.is_empty() and held != "原奶":
		if orders.has_order_for(held):
			set_step(delivery, delivery.badge, "E  交付成品")
		else:
			set_step(null, null, "Q  丢弃错拿成品")
		return

	var ready: Node2D
	var working: Node2D
	var available: Node2D
	for order in orders.orders:
		var machine: Node2D = machines[order.product]
		if machine.is_finished:
			if ready == null:
				ready = machine
		elif machine.has_milk:
			if working == null:
				working = machine
		elif not machine.overloaded and available == null:
			available = machine

	if held == "原奶" and available != null:
		var text := "按住 E 投料" if available.method == available.HOLD else "E  投料"
		set_step(available, available.sign, "%s · %s" % [text, available.flavor])
	elif ready != null:
		var text := "E  取成品" if held.is_empty() else "Q  腾空双手再取"
		set_step(ready, ready.sign, text)
	elif working != null:
		var text: String = lesson_guide.processing_hint(working) if working.player_near else "加工中 · 等绿灯"
		set_step(working, working.sign, text)
	elif held.is_empty():
		if available != null:
			set_step(source, available.sign, "E  取原奶 · %s" % available.flavor)
		else:
			set_step(source, source.badge, "E  取原奶")
	else:
		set_step(null, null, "等待机器复位")


func set_step(station: Node2D, sign: TextureRect, words: String) -> void:
	action.text = words
	if target == station and badge == sign:
		return
	if badge != null:
		badge.scale = badge_scale
		badge.pivot_offset = badge_pivot
		badge.self_modulate = badge_color
	target = station
	badge = sign
	path_refresh = 0.0
	pulse_time = 0.0
	if badge != null:
		badge_scale = badge.scale
		badge_pivot = badge.pivot_offset
		badge_color = badge.self_modulate
		badge.pivot_offset = badge.size * Vector2(0.5, 1.0)


func update_waypoint() -> void:
	path_refresh = 0.14
	var origin: Vector2 = player.global_position
	waypoint = target.global_position
	var map := target.get_world_2d().navigation_map
	if NavigationServer2D.map_get_iteration_id(map) == 0:
		return
	var path := NavigationServer2D.map_get_path(map, origin, waypoint, true)
	var mat: Rect2 = floor_art.warning_mat.grow(9.0)
	if game.current_phase == 2 and not mat.has_point(origin) and not mat.has_point(waypoint) and route.path_crosses_rect(path, mat):
		path = route.detour_around_mat(map, origin, waypoint, mat, path)
	for point in path:
		if origin.distance_squared_to(point) >= 400.0:
			waypoint = point
			return


func _draw() -> void:
	if arrow_direction.is_zero_approx():
		return
	# 朝上时让开角色头部，并把箭头留在订单栏下方。
	var distance := lerpf(30.0, 60.0, smoothstep(0.25, 0.85, -arrow_direction.y))
	var center := feet + arrow_direction * (distance + 3.0 * sin(pulse_time * TAU / 0.85))
	center.y = maxf(85.0, center.y)
	var angle := arrow_direction.angle()
	var points := PackedVector2Array()
	for point in ARROW:
		points.append(center + point.rotated(angle))
	draw_colored_polygon(points, GOLD)
	draw_polyline(points, INK, 2.5, true)
