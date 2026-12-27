extends CanvasLayer

const UI = preload("res://scripts/game_ui.gd")
const Tutorial = preload("res://scripts/workshop_tutorial.gd")
const FLOW_TITLES := ["取奶", "投料加工", "取成品", "交付"]
const FLOW_STATIONS := ["进料口", "按订单找机器", "绿灯亮后", "交付窗口"]
const FLOW_ICONS := ["milk_raw", "machine", "milk_plain", "icon_merit"]
enum Page { ORDERS, FLOW, MACHINES, CONTROLS }


var rhythm := true
var mode: Button
var instruction: Label
var timing: Label
var flow_page: Control
var orders_page: Panel
var machine_page: Panel
var controls_page: Panel
var machine_action_header: Label
var machine_time_header: Label
var machine_times: Array[Label] = []
var machine_actions: Array[Label] = []
var machines: Array[Node] = []
var machine_note: Label
var pickup_note: Label
var page_tabs := ButtonGroup.new()
var active_page := Page.ORDERS


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	var run_state = get_node("/root/RunState")
	if run_state.retry_mode >= 0:
		rhythm = run_state.retry_mode == 1
		run_state.retry_mode = -1
	var background := ColorRect.new()
	background.color = Color("081516eb")
	background.size = Vector2(1280,720)
	add_child(background)
	UI.image(self,"start_manual",Rect2(360,10,560,700))
	UI.image(self,"title",Rect2(481,102,342,75))
	var heading = line("编号 059  ·  第 1 / 3 关",172,28)
	heading.add_theme_font_override("font",UI.DOT_MATRIX_FONT)
	mode = Button.new()
	mode.position = Vector2(485,219)
	mode.size = Vector2(328,38)
	mode.add_theme_font_override("font",UI.DOT_MATRIX_FONT)
	mode.add_theme_font_size_override("font_size",23)
	for state in ["normal","hover","pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("193f36" if state == "normal" else "8e482b")
		style.set_border_width_all(2)
		style.border_color = Color("be8c46")
		style.set_corner_radius_all(8)
		mode.add_theme_stylebox_override(state,style)
	mode.add_theme_color_override("font_color",Color("fff0cc"))
	add_child(mode)
	mode.pressed.connect(switch_mode)
	make_page_tab("OrdersTab", "订单说明", Page.ORDERS)
	make_page_tab("FlowTab", "首单流程", Page.FLOW)
	make_page_tab("MachineTab", "机器操作", Page.MACHINES)
	make_page_tab("ControlsTab", "操作说明", Page.CONTROLS)
	flow_page = Control.new()
	flow_page.name = "FlowPage"
	flow_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flow_page)
	production_flow()
	movement_row()
	UI.image(flow_page, "key_q", Rect2(463, 456, 26, 26))
	manual_label(flow_page, "打翻并丢弃", Rect2(495, 453, 88, 30), 15)
	UI.image(flow_page, "key_space", Rect2(609, 457, 56, 25))
	manual_label(flow_page, "在棕色休息垫上长按", Rect2(674, 453, 174, 30), 15)
	instruction = manual_label(flow_page, "", Rect2(460, 483, 388, 25), 16)
	timing = manual_label(flow_page, "", Rect2(460, 507, 388, 24), 16)
	build_orders_page()
	build_machine_page()
	build_controls_page()
	show_page(Page.ORDERS)
	line("本关 %d 秒 · 皮质醇满 100 将终止考核" % ceili($"../GameManager".level_time_left()),530,17)
	refresh_mode()
	var button := Button.new()
	button.name = "BeginExam"
	button.text = "开始实操练习"
	button.position = Vector2(641,586)
	button.size = Vector2(204,60)
	UI.skin(button)
	add_child(button)
	button.pressed.connect(launch)
	button.grab_focus()
	var watch := Button.new()
	watch.name = "WatchTutorial"
	watch.text = "查看动图教学"
	watch.position = Vector2(450,586)
	watch.size = Vector2(176,60)
	UI.skin(watch)
	add_child(watch)
	watch.pressed.connect(show_tutorial)
	if not run_state.workshop_tutorial_seen:
		show_tutorial()
	run_state.unlock_chapter(1)


func show_tutorial() -> void:
	get_node("/root/RunState").workshop_tutorial_seen = true
	var tutorial := Tutorial.new()
	tutorial.name = "WorkshopTutorial"
	tutorial.rhythm = rhythm
	tutorial.dismissed.connect($BeginExam.grab_focus)
	tutorial.practice_requested.connect(func(): start_game(rhythm, true))
	add_child(tutorial)


func manual_label(parent: Node, content: String, bounds: Rect2, px: int) -> Label:
	var lab := Label.new()
	lab.text = content
	parent.add_child(lab)
	UI.ink(lab, bounds, px)
	return lab


func line(content: String, y: int, px: int) -> Label:
	return manual_label(self, content, Rect2(427, y, 448, 40), px)


func manual_panel(parent: Node, panel_name: String, bounds: Rect2) -> Panel:
	var card := Panel.new()
	card.name = panel_name
	card.position = bounds.position
	card.size = bounds.size
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("d7b27f44")
	paper.border_color = Color("a68150")
	paper.set_border_width_all(1)
	paper.set_corner_radius_all(5)
	card.add_theme_stylebox_override("panel", paper)
	parent.add_child(card)
	return card


func make_page_tab(tab_name: String, title: String, page: Page) -> void:
	var tab := Button.new()
	tab.name = tab_name
	tab.text = title
	tab.position = Vector2(460 + 97 * page, 263)
	tab.size = Vector2(97, 30)
	tab.toggle_mode = true
	tab.button_group = page_tabs
	tab.set_pressed_no_signal(page == Page.ORDERS)
	tab.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tab.add_theme_font_size_override("font_size", 16)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var active: bool = state in ["pressed", "hover_pressed"]
		var style := StyleBoxFlat.new()
		style.bg_color = Color("25463b" if active else ("d7b27f" if state == "hover" else "f3ddb6"))
		style.border_color = Color("a68150")
		style.set_border_width_all(1)
		style.set_corner_radius_all(4)
		tab.add_theme_stylebox_override(state, style)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Color("995f28")
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(4)
	tab.add_theme_stylebox_override("focus", focus)
	for color_name in ["font_color", "font_hover_color", "font_focus_color"]:
		tab.add_theme_color_override(color_name, Color("3b291c"))
	for color_name in ["font_pressed_color", "font_hover_pressed_color"]:
		tab.add_theme_color_override(color_name, Color("fff0cc"))
	add_child(tab)
	tab.pressed.connect(show_page.bind(page))


func show_page(page: Page) -> void:
	active_page = page
	orders_page.visible = page == Page.ORDERS
	flow_page.visible = page == Page.FLOW
	machine_page.visible = page == Page.MACHINES
	controls_page.visible = page == Page.CONTROLS


func build_orders_page() -> void:
	orders_page = manual_panel(self, "OrdersPage", Rect2(460, 299, 388, 232))
	manual_label(orders_page, "订单从画面上方落入，响一声提示", Rect2(8, 7, 372, 27), 16)
	UI.image(orders_page, "order_plain", Rect2(64, 41, 260, 72))
	manual_label(orders_page, "30", Rect2(258, 56, 37, 44), 24).add_theme_font_override("font", UI.DOT_MATRIX_FONT)
	UI.image(orders_page, "fill_inner_green", Rect2(110, 101, 206, 6))
	manual_label(orders_page, "左边是口味和数量，右边是剩余秒数。", Rect2(10, 122, 368, 27), 16)
	manual_label(orders_page, "按口味找机器，做好后按 E 交到窗口。", Rect2(10, 151, 368, 27), 16)
	manual_label(orders_page, "倒计时变红时优先交付，超时会增加皮质醇。", Rect2(10, 174, 368, 24), 16)
	manual_label(orders_page, "第一关共 %d 单，交对每单加 3 分。" % $"../OrderManager".order_limit(), Rect2(10, 199, 368, 24), 15)


func production_flow() -> void:
	var card := manual_panel(flow_page, "ProductionFlow", Rect2(460, 299, 388, 126))

	UI.image(card, "key_e", Rect2(61, 4, 25, 26))
	manual_label(card, "靠近工位交互 · 练习跟金线", Rect2(88, 3, 249, 26), 16)
	var rule := ColorRect.new()
	rule.color = Color("a6815080")
	rule.position = Vector2(14, 33)
	rule.size = Vector2(360, 1)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(rule)

	for index in FLOW_TITLES.size():
		var x := 97.0 * index
		var icon := UI.image(card, FLOW_ICONS[index], Rect2(x + 27, 38, 42, 40))
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		manual_label(card, FLOW_TITLES[index], Rect2(x, 77, 97, 24), 18)
		manual_label(card, FLOW_STATIONS[index], Rect2(x, 101, 97, 20), 14)
		if index < FLOW_TITLES.size() - 1:
			var arrow := manual_label(card, "→", Rect2(x + 84, 47, 25, 26), 19)
			arrow.add_theme_color_override("font_color", Color("695031"))


func movement_row() -> void:
	var letters := ["key_w","key_a","key_s","key_d"]
	var arrows := ["key_up","key_down","key_left","key_right"]
	for i in letters.size():
		UI.image(flow_page, letters[i], Rect2(459 + i * 25, 429, 22, 22))
		UI.image(flow_page, arrows[i], Rect2(585 + i * 25, 429, 22, 22))
	manual_label(flow_page, "或", Rect2(558, 425, 26, 30), 14)
	var lab := manual_label(flow_page, "移动 · 左键点牌寻路", Rect2(690, 425, 163, 30), 15)
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT


func build_machine_page() -> void:
	machine_page = manual_panel(self, "MachinePage", Rect2(460, 299, 388, 232))
	manual_label(machine_page, "机器", Rect2(15, 3, 106, 26), 16)
	machine_time_header = manual_label(machine_page, "自动用时", Rect2(118, 3, 79, 26), 15)
	machine_action_header = manual_label(machine_page, "节奏操作", Rect2(204, 3, 178, 26), 16)
	machine_action_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

	machines = get_tree().get_nodes_in_group("machines")
	machines = machines.filter(func(station): return station.visible)
	machines.sort_custom(func(a, b): return a.process_time < b.process_time)
	for index in machines.size():
		var station = machines[index]
		var y := 30.0 + index * 31.0
		var divider := ColorRect.new()
		divider.color = Color("a6815060")
		divider.position = Vector2(12, y)
		divider.size = Vector2(364, 1)
		divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
		machine_page.add_child(divider)
		UI.image(machine_page, "milk_" + UI.FLAVORS[station.flavor], Rect2(18, y + 4, 23, 23))
		var name_label := manual_label(machine_page, station.flavor + "机", Rect2(46, y + 1, 79, 30), 15)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		machine_times.append(manual_label(machine_page, "%.1f 秒" % station.process_time, Rect2(118, y + 1, 79, 30), 15))
		var action := manual_label(machine_page, machine_action(station), Rect2(204, y + 1, 174, 30), 15)
		action.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		machine_actions.append(action)
	machine_note = manual_label(machine_page, "", Rect2(12, 159, 364, 21), 15)
	pickup_note = manual_label(machine_page, "", Rect2(12, 180, 364, 21), 15)
	manual_label(machine_page, "巧克力机与红枣机在第二关开放。", Rect2(12, 201, 364, 21), 15)


func machine_action(station: Node) -> String:
	match station.RECIPES[station.flavor][0]:
		station.TAP: return "指针进绿区，点按 E"
		station.WHISK: return "投料后连按 E %d 次" % station.WHISK_COUNT
		station.HOLD: return "按住 E 投料，绿区松开"
		station.DOUBLE: return "两个绿区各按一次 E"
		_: return "自动装瓶，绿灯后取"


func build_controls_page() -> void:
	controls_page = manual_panel(self, "ControlsPage", Rect2(460, 299, 388, 232))
	var rest_time: float = $"../RestPad/RestTimer".wait_time

	UI.image(controls_page, "key_e", Rect2(24, 25, 34, 32))
	control_text("靠近工位操作", 9, 18)
	control_text("按 E 取奶、投料、取成品或交付。", 36, 15)

	UI.image(controls_page, "key_space", Rect2(12, 103, 62, 29))
	control_text("左侧棕色休息垫", 85, 18)
	control_text("手里有东西也能休息，长按空格。", 108, 15)
	control_text("每 %s 秒皮质醇降低 15，最低为 0。" % String.num(rest_time).trim_suffix(".0"), 128, 15)

	UI.image(controls_page, "key_q", Rect2(27, 176, 32, 34))
	control_text("打翻手中物品", 161, 18)
	control_text("按 Q 丢弃手里的原奶或成品，腾空双手。", 184, 15)
	control_text("打翻后无法捡回。", 204, 15)

	for y in [77.0, 153.0]:
		var divider := ColorRect.new()
		divider.color = Color("a6815060")
		divider.position = Vector2(14, y)
		divider.size = Vector2(360, 1)
		divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
		controls_page.add_child(divider)


func control_text(content: String, y: float, font_size: int) -> Label:
	var label := manual_label(controls_page, content, Rect2(89, y, 288, 22), font_size)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return label


func refresh_mode():
	mode.text = "节奏模式    /    切换至经典" if rhythm else "经典模式    /    切换至节奏"
	instruction.text = "实操练习可跟随金色路线。" if rhythm else "本关加工用时 3–4.4 秒，投料后可离开。"
	timing.text = "本关守则：绿灯亮后，6 秒内取走成品。"
	machine_action_header.visible = rhythm
	var time_x := 118.0 if rhythm else 264.0
	machine_time_header.position.x = time_x
	for label in machine_times:
		label.position.x = time_x
	for label in machine_actions:
		label.visible = rhythm
	machine_note.text = "节奏操作成功可提前出瓶，错过就等自动加工。" if rhythm else "靠近机器按 E 投料，机器会自动加工。"
	var pickup_seconds: float = machines[0].pickup_time if not machines.is_empty() else 6.0
	pickup_note.text = "绿灯亮后，%s 秒内按 E 取走。" % String.num(pickup_seconds)


func switch_mode():
	rhythm = not rhythm
	refresh_mode()


func launch():
	start_game(rhythm, true)


func start_game(use_rhythm := false, with_practice := false) -> void:
	prepare_workshop(use_rhythm)
	if with_practice:
		get_tree().paused = false
		$"../GameManager".start_practice()
	else:
		$"../GameManager".show_level_start()


func prepare_workshop(use_rhythm: bool) -> void:
	var gauge = preload("res://scripts/rhythm_hud.gd").new()
	gauge.name = "RhythmHUD"
	gauge.player = $"../Player"
	gauge.game = $"../GameManager"
	gauge.player.rhythm = use_rhythm
	$"../HUD".add_child(gauge)
	if use_rhythm:
		$"../OrderManager".enable_rhythm()
		for machine in get_tree().get_nodes_in_group("machines"):
			machine.enable_rhythm(gauge)
	hide()
	queue_free()


func restore_manual(data: Dictionary) -> void:
	rhythm = data.get("rhythm", rhythm)
	refresh_mode()
	var index := clampi(int(data.get("page", 0)), 0, Page.CONTROLS)
	page_tabs.get_buttons()[index].set_pressed_no_signal(true)
	show_page(index)
	var tutorial = get_node_or_null("WorkshopTutorial")
	if data.stage == "tutorial":
		if tutorial == null:
			show_tutorial()
			tutorial = get_node("WorkshopTutorial")
		tutorial.rhythm = rhythm
		tutorial.show_page(clampi(int(data.get("tutorial_page", 0)), 0, tutorial.TABS.size() - 1))
	elif tutorial != null:
		tutorial.close()
