extends Control

const GOLD := Color("ffdb79")
const EDGE := Color("35261b")
const ARROW: Array[Vector2] = [
	Vector2(-8, -29), Vector2(8, -29), Vector2(8, -16),
	Vector2(16, -16), Vector2(0, 0), Vector2(-16, -16), Vector2(-8, -16),
]

@onready var player = $"../../Player"
@onready var source = $"../../MilkSource"
@onready var delivery = $"../../DeliveryWindow"
@onready var orders = $"../../OrderManager"
@onready var game = $"../../GameManager"
@onready var route = $"../../FirstOrderRoute"
@onready var pad = $"../../RestPad"

var machines: Dictionary = {}
var caption: Label
var arrow_tip := Vector2.ZERO
var arrow_angle := 0.0
var pulse_time := 0.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	for machine in get_tree().get_nodes_in_group("machines"):
		machines[machine.flavor + "牛奶"] = machine
	caption = Label.new()
	caption.mouse_filter = MOUSE_FILTER_IGNORE
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.size = Vector2(132, 28)
	caption.add_theme_font_size_override("font_size", 17)
	caption.add_theme_color_override("font_color", GOLD)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("18302bf2")
	panel.border_color = Color("b49154")
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(4)
	caption.add_theme_stylebox_override("normal", panel)
	add_child(caption)
	hide()


func _process(delta: float) -> void:
	if game.game_finished or not game.practicing:
		hide()
		route.hide()
		return
	pulse_time += delta
	if orders.orders.is_empty():
		var lesson = game.practice_overlay
		if lesson.step == lesson.Step.DISCARD and player.held_item.is_empty():
			point_at(source, source.badge, "E  取原奶", -1)
			return
		if lesson.step == lesson.Step.SPRINT:
			point_at(pad, pad.sign, "移动时按 Shift")
			return
		if lesson.step == lesson.Step.REST:
			var hint := "长按空格 5 秒" if pad.timer.is_stopped() else "保持按住空格"
			point_at(pad, pad.sign, hint)
			return
		hide()
		route.hide()
		return

	var order: Dictionary = orders.orders[0]
	var held: String = player.held_item
	if not held.is_empty() and held != "原奶":
		if orders.has_order_for(held):
			point_at(delivery, delivery.badge, "E  交付成品", 1)
		else:
			hide()
			route.hide()
		return

	var machine = machines.get(order.product)
	if not is_instance_valid(machine):
		hide()
		route.hide()
		return
	if machine.is_finished:
		point_at(machine, machine.sign, "E  取成品" if held.is_empty() else "需空手取成品")
	elif machine.overloaded:
		point_at(machine, machine.sign, "等待机器复位")
	elif machine.has_milk:
		point_at(machine, machine.sign, processing_hint(machine))
	elif held == "原奶":
		var load_hint := "按住 E 投料" if machine.method == machine.HOLD else "E  投入原奶"
		point_at(machine, machine.sign, load_hint)
	else:
		point_at(source, source.badge, "E  取原奶", -1)


func processing_hint(machine: Node) -> String:
	if machine.attempted:
		return "等待绿灯亮起"
	match machine.method:
		machine.TAP: return "进绿区时按 E"
		machine.WHISK: return "连按 E %d 次" % machine.WHISK_COUNT
		machine.HOLD: return "绿区松开 E" if machine.charging else "按住 E 蓄力"
		machine.DOUBLE: return "进第二绿区按 E" if machine.steps == 1 else "每个绿区各按 E"
		_: return "等待绿灯亮起"


func point_at(station: Node2D, marker: Control, instruction: String, caption_side := 0) -> void:
	var bounds := marker.get_global_rect()
	caption.text = instruction
	# 右侧香蕉机的食材牌已经移到机器左边，说明与箭头并排可避让右上广播。
	if caption_side == 0 and bounds.position.x > 1000.0 and bounds.position.y < 300.0:
		caption_side = -1
	if bounds.position.y < 155.0 and bounds.position.x < 420.0:
		# 进阶关的巧克力机贴近左侧 HUD，文字放在图标左下方。
		arrow_tip = Vector2(bounds.position.x - 6.0, bounds.get_center().y)
		arrow_angle = -PI / 2.0
		caption.position = Vector2(251, 188)
	elif bounds.position.y < 155.0:
		# 上方工位从左侧标记，避开顶部订单和机身。
		arrow_tip = Vector2(bounds.position.x - 6.0, bounds.get_center().y)
		arrow_angle = -PI / 2.0
		caption.position = arrow_tip + Vector2(-caption.size.x - 34.0, -14.0)
	else:
		arrow_angle = 0.0
		arrow_tip = Vector2(bounds.get_center().x, bounds.position.y - 6.0)
		if caption_side == 0:
			caption.position = arrow_tip + Vector2(-caption.size.x / 2.0, -65.0)
		else:
			# 岛台上方只留出一行高度，说明和箭头并排。
			var caption_x := 22.0 if caption_side > 0 else -caption.size.x - 22.0
			arrow_tip.y += 3.0
			var caption_y := -53.0 if station == delivery else -29.0
			caption.position = arrow_tip + Vector2(caption_x, caption_y)
	show()
	route.show_route(station)
	queue_redraw()


func _draw() -> void:
	if arrow_tip == Vector2.ZERO:
		return
	var bob := (1.0 + sin(pulse_time * TAU / 0.8)) * 2.5
	var shape := PackedVector2Array()
	for point in ARROW:
		shape.append(arrow_tip + (point - Vector2(0, bob)).rotated(arrow_angle))
	draw_colored_polygon(shape, GOLD)
	shape.append(shape[0])
	draw_polyline(shape, EDGE, 3.0, true)
