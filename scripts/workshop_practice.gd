extends CanvasLayer

# 这里只管理实操步骤。练习订单与正式考核的切换统一交给 GameManager。
enum Step { ORDERS, SPRINT, REST, DISCARD, DONE }
const UI = preload("res://scripts/game_ui.gd")
const GOLD := Color("ffda95")
var instructions: Panel
var heading: Label
var detail: Label
var step := Step.ORDERS
var sprint_ready := false
var delivered := 0
var products: Array[String] = []
var total_steps := 0
@onready var game = get_parent()
@onready var player = $"../../Player"
@onready var pad = $"../../RestPad"


func _ready() -> void:
	layer = 10
	var orders = game.order_manager
	products.assign(orders.PRACTICE_PRODUCTS if game.current_phase == 1 else orders.ADVANCED_PRODUCTS)
	total_steps = products.size() + (2 if game.current_phase == 2 else 1)
	instructions = Panel.new()
	instructions.name = "PracticeInstructions"
	instructions.position = Vector2(14, 556)
	instructions.size = Vector2(282, 100)
	instructions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color("102621fa")
	style.border_color = Color("bc995f")
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	instructions.add_theme_stylebox_override("panel", style)
	add_child(instructions)
	heading = caption(Rect2(8, 5, 266, 30), 20, GOLD)
	detail = caption(Rect2(8, 36, 266, 28), 16, Color("ffeed0"))
	caption(Rect2(8, 65, 266, 26), 15, Color("aedcc1")).text = "练习不计时、不计分"
	show_product()


func caption(bounds: Rect2, font_size: int, tint: Color) -> Label:
	var label := Label.new()
	instructions.add_child(label)
	UI.ink(label, bounds, font_size)
	label.add_theme_color_override("font_color", tint)
	return label


func show_step(index: int, title: String, tip: String) -> void:
	heading.text = "练习 %d / %d  ·  %s" % [index, total_steps, title]
	detail.text = tip


func show_product() -> void:
	show_step(delivered + 1, products[delivered], "跟随金线，完成这瓶牛奶的交付")


func delivered_order() -> void:
	if step != Step.ORDERS:
		return
	delivered += 1
	if delivered < products.size():
		game.order_manager.set_practice_product(products[delivered])
		show_product()
	elif game.current_phase == 2:
		game.order_manager.set_practice_product("")
		step = Step.SPRINT
		sprint_ready = player.boost_left <= 0
		show_step(delivered + 1, "冲刺", "向左侧休息垫移动，途中按 Shift")
	else:
		game.order_manager.set_practice_product("")
		step = Step.DISCARD
		show_step(total_steps, "打翻练习", "跟随金线到进料口，按 E 取原奶")
		player.item_discarded.connect(on_item_discarded)


func on_item_discarded(item: String) -> void:
	# 只认可最后一步真正打翻的原奶，投料、清空手持和打翻成品都不计入。
	if step == Step.DISCARD and item == "原奶":
		finish()


func _physics_process(_delta: float) -> void:
	var near_card := instructions.get_global_rect().grow(40).has_point(player.global_position)
	instructions.modulate.a = 0.25 if near_card else 1.0
	if step == Step.DISCARD:
		match player.held_item:
			"": detail.text = "跟随金线到进料口，按 E 取原奶"
			"原奶": detail.text = "按 Q 打翻这瓶原奶，无法捡回"
			_: detail.text = "先按 Q 清空手中成品，再取原奶"
		return
	if step != Step.SPRINT:
		return
	# 交付前已经开始的冲刺、原地按键和冷却中按键均不算。
	if player.boost_left <= 0:
		sprint_ready = true
	if sprint_ready and player.boost_left > 0 and player.get_real_velocity().length_squared() > player.speed * player.speed:
		step = Step.REST
		show_step(total_steps, "休息", "空手站上左侧绿垫，按空格 5 秒")
	elif pad.player_near:
		detail.text = "在垫上移动并按 Shift，试一次冲刺"
	elif player.cooldown > 0:
		detail.text = "冲刺冷却中，稍后移动并按 Shift"
	else:
		detail.text = "向左侧休息垫移动，途中按 Shift"


func finish() -> void:
	if step == Step.DONE:
		return
	step = Step.DONE
	# 确认页会立即暂停节点，先收起实操提示，避免停留在背景里。
	$"../../HUD/PracticeControls".clear_tip()
	$"../../HUD/FirstOrderGuide".hide()
	$"../../FirstOrderRoute".hide()
	game.complete_practice()


func restore_step(data: Dictionary) -> void:
	# 依次推进已完成的练习单，让打翻、冲刺等后续教学仍按原流程绑定。
	for index in clampi(int(data.get("delivered", 0)), 0, products.size()):
		delivered_order()
	sprint_ready = data.get("sprint_ready", sprint_ready)
	if step == Step.SPRINT and int(data.get("step", 0)) == Step.REST:
		step = Step.REST
		show_step(total_steps, "休息", "空手站上左侧绿垫，按空格 5 秒")
