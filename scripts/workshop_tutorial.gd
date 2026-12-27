extends Control

signal dismissed
signal practice_requested

const UI = preload("res://scripts/game_ui.gd")
const Machine = preload("res://scripts/plain_machine.gd")
const TABS := ["核心循环流程", "本关机器介绍", "订单系统介绍", "常见功能介绍"]
const INK := Color("ffeed0")
const GOLD := Color("ffda95")
const GREEN := Color("a2efb5")

var rhythm := true
var page: int
var tabs: Array[Button] = []
var demo: Panel
var animation: Tween
var animation_caption: Label
var next_button: Button


func _ready() -> void:
	size = Vector2(1280, 720)
	process_mode = Node.PROCESS_MODE_ALWAYS
	var shade := ColorRect.new()
	shade.color = Color("081715")
	shade.size = size
	add_child(shade)
	label(self, "第一关操作教学", Rect2(220, 27, 840, 50), 36, GOLD)
	label(self, "F11 / Alt + Enter 切换全屏", Rect2(940, 39, 292, 30), 16)
	for index in TABS.size():
		var tab := make_button(TABS[index], Rect2(88 + 280 * index, 98, 264, 46), show_page.bind(index))
		tab.name = "Lesson%d" % index
		tab.toggle_mode = true
		tabs.append(tab)
	var back := make_button("返回考核手册", Rect2(88, 631, 226, 52), close)
	back.name = "ReturnManual"
	next_button = make_button("", Rect2(954, 631, 238, 52), advance)
	next_button.name = "NextLesson"
	label(self, "选中板块可反复观看演示", Rect2(415, 638, 450, 37), 17)
	show_page(0)
	next_button.grab_focus()


func show_page(index: int) -> void:
	page = index
	if animation:
		animation.kill()
	if is_instance_valid(demo):
		demo.hide()
		demo.queue_free()
	for tab_index in tabs.size():
		tabs[tab_index].set_pressed_no_signal(tab_index == index)
		tabs[tab_index].modulate = Color.WHITE if tab_index == index else Color("bdc3ae")
	next_button.text = "开始实操练习" if page == TABS.size() - 1 else "下一板块"
	demo = board(self, Rect2(88, 164, 1104, 443), Color("142922"))
	demo.name = "LessonDemo"
	animation_caption = label(demo, "", Rect2(24, 370, 1056, 54), 24, GOLD)
	animation = create_tween().set_loops()
	match page:
		0: build_flow()
		1: build_machines()
		2: build_orders()
		3: build_controls()


func build_flow() -> void:
	label(demo, "靠近工位，按 E 操作", Rect2(24, 17, 1056, 50), 27)
	var cards: Array[Panel] = []
	var steps := ["取奶", "投料加工", "取成品", "交付"]
	var icons := ["milk_raw", "machine", "milk_plain", "icon_merit"]
	var stations := ["左侧进料口", "按订单找对应机器", "绿灯亮后 6 秒内取走", "右侧交付窗口"]
	var messages := [
		"到进料口按 E，拿一瓶原奶。", "到对应机器按 E 投料，等待绿灯。",
		"机器亮绿灯后，空手按 E 取成品。", "带成品到交付窗口，按 E 完成订单。",
	]
	for index in steps.size():
		var x := 40.0 + 265.0 * index
		var card := board(demo, Rect2(x, 92, 229, 248))
		cards.append(card)
		label(card, steps[index], Rect2(5, 12, 219, 38), 24, GOLD)
		art(card, UI.tex(icons[index]), Rect2(63, 59, 103, 88))
		art(card, UI.tex("key_e"), Rect2(96, 159, 37, 34))
		label(card, stations[index], Rect2(5, 207, 219, 29), 17)
		if index < steps.size() - 1:
			label(demo, "→", Rect2(x + 229, 183, 36, 40), 28, GOLD)
	var bottle := art(demo, UI.tex("milk_raw"), Rect2(137, 344, 31, 31))
	for index in steps.size():
		add_focus(cards, index, messages[index])
		var icon := "milk_raw" if index < 2 else "milk_plain"
		animation.tween_callback(func(): bottle.texture = UI.tex(icon))
		animation.tween_property(bottle, "position:x", 137.0 + 265.0 * index, 0.5).set_trans(Tween.TRANS_QUAD)
		animation.tween_interval(1.0)


func build_machines() -> void:
	var mode := "节奏模式 · 按准时机可提前出瓶，错过仍能等自动加工" if rhythm else "经典模式 · 三台机器投料后自动加工"
	label(demo, mode, Rect2(24, 12, 1056, 42), 22)
	var descriptions := ["自动装瓶", "指针进入绿区时按 E", "投料后连按 E 四次"] if rhythm else ["自动加工", "自动加工", "自动加工"]
	var flavors := ["原味", "香蕉", "鸡蛋"]
	var locations := ["上方 · 3 秒", "右侧 · 3.8 秒", "下方 · 4.4 秒"]
	var cards: Array[Panel] = []
	var sprites: Array[TextureRect] = []
	var meters: Array[ColorRect] = []
	for index in flavors.size():
		var flavor: String = flavors[index]
		var card := board(demo, Rect2(42 + 348 * index, 64, 324, 284))
		cards.append(card)
		label(card, flavor + "机", Rect2(15, 7, 294, 32), 24, GOLD)
		label(card, locations[index], Rect2(15, 40, 294, 28), 16)
		sprites.append(art(card, machine_texture(flavor, 0), Rect2(82, 75, 160, 145)))
		label(card, descriptions[index], Rect2(15, 222, 294, 39), 22)
		var track := swatch(card, Rect2(38, 265, 248, 7), Color("10211c"))
		if rhythm and index == 1:
			swatch(track, Rect2(89, 0, 50, 7), GREEN)
		if rhythm and index == 2:
			for part in 3:
				swatch(track, Rect2(61 + 62 * part, 0, 2, 7), GOLD)
		meters.append(swatch(track, Rect2(0, 0, 0, 7), GOLD))
	for index in flavors.size():
		var flavor: String = flavors[index]
		var sprite := sprites[index]
		var meter := meters[index]
		add_focus(cards, index, flavor + "机 · 投料后开始加工")
		animation.tween_callback(set_icon.bind(sprite, machine_texture(flavor, 1)))
		if rhythm and index == 2:
			for press in 4:
				animation.tween_interval(0.22)
				animation.tween_property(meter, "size:x", 62.0 * (press + 1), 0.08)
		else:
			var target := 113.0 if rhythm and index == 1 else 248.0
			animation.tween_property(meter, "size:x", target, 1.1)
		animation.tween_callback(set_icon.bind(sprite, machine_texture(flavor, 2)))
		animation.tween_callback(func(): meter.color = GREEN)
		animation.tween_callback(animation_caption.set_text.bind(flavor + "机 · 绿灯亮了，按 E 取出成品"))
		animation.tween_interval(1.0)
		animation.tween_callback(set_icon.bind(sprite, machine_texture(flavor, 0)))
		animation.tween_callback(func():
			meter.size.x = 0.0
			meter.color = GOLD
		)


func build_orders() -> void:
	var tray := board(demo, Rect2(38, 58, 488, 278))
	tray.clip_contents = true
	var face := Control.new()
	face.position = Vector2(42, 82)
	face.size = Vector2(404, 112)
	face.pivot_offset = face.size * 0.5
	tray.add_child(face)
	art(face, UI.tex("order_plain"), Rect2(0, 0, 404, 112))
	var number := label(face, "30", Rect2(301, 23, 58, 68), 42, Color("352419"))
	number.add_theme_font_override("font", UI.DOT_MATRIX_FONT)
	var bar := UI.image(face, "fill_inner_green", Rect2(72, 94, 320, 8))
	var arrival := label(face, "新订单", Rect2(143, -19, 118, 27), 18, GOLD)
	label(demo, "看口味和数量", Rect2(556, 60, 501, 50), 27, GOLD)
	label(demo, "原味牛奶 ×1，要交一瓶原味牛奶。", Rect2(543, 112, 525, 34), 20)
	label(demo, "看剩余秒数", Rect2(556, 183, 501, 50), 27, GOLD)
	label(demo, "第一关每单 30 秒，数字变红就优先交。", Rect2(543, 237, 525, 34), 20)
	label(demo, "超时会提高皮质醇。", Rect2(543, 279, 525, 34), 20)
	animation.tween_callback(animation_caption.set_text.bind("新订单从顶部落下，弹一下，并响一声提示。"))
	animation.tween_callback(func():
		face.position.y = -135
		face.scale = Vector2(0.88, 0.88)
		number.text = "30"
		number.add_theme_color_override("font_color", Color("352419"))
		bar.texture = UI.tex("fill_inner_green")
		bar.size.x = 320
		arrival.show()
	)
	animation.tween_property(face, "position:y", 90.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	animation.parallel().tween_property(face, "scale", Vector2(1.16, 1.16), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	animation.tween_property(face, "position:y", 82.0, 0.31).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	animation.parallel().tween_property(face, "scale", Vector2.ONE, 0.31).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	animation.tween_interval(1.45)
	animation.tween_callback(arrival.hide)
	animation.tween_callback(animation_caption.set_text.bind("同一张订单的剩余时间会不断减少。"))
	animation.tween_method(func(seconds: int):
		number.text = str(seconds)
		bar.size.x = 320.0 * seconds / 30.0
	, 30, 5, 1.8)
	animation.tween_callback(func():
		number.add_theme_color_override("font_color", Color("b02019"))
		bar.texture = UI.tex("fill_inner_red")
		animation_caption.text = "倒计时变红，优先完成这一单。"
	)
	animation.tween_interval(1.65)


func build_controls() -> void:
	var rows: Array[Panel] = []
	var keycaps: Array[Array] = []
	var copy := [
		["移动与寻路", "WASD / 方向键移动，左键点工位牌寻路。"],
		["工位交互", "靠近工位按 E 取奶、投料、取成品或交付。"],
		["拿错物品", "按 Q 腾空双手，丢弃的原奶或成品无法捡回。"],
		["降低皮质醇", "在左侧棕垫上长按空格，每 5 秒皮质醇降低 15。"],
	]
	var keys := [["key_w", "key_a", "key_s", "key_d"], ["key_e"], ["key_q"], ["key_space"]]
	for index in copy.size():
		var row := board(demo, Rect2(48, 29 + 82 * index, 1008, 68))
		rows.append(row)
		keycaps.append([])
		var row_keys: Array = keys[index]
		for key_index in row_keys.size():
			var width := 86 if index == 3 else 37
			keycaps[index].append(art(row, UI.tex(row_keys[key_index]), Rect2(24 + key_index * 42, 14, width, 40)))
		label(row, copy[index][0], Rect2(220, 11, 192, 46), 23, GOLD)
		label(row, copy[index][1], Rect2(419, 11, 567, 46), 19)
	var captions := ["练习时，可以沿金线点工位牌。", "遵循‘取奶 → 加工 → 取成品 → 交付’。", "手里拿错了，就先按 Q。", "拿着牛奶也能休息，长按可连续恢复。Shift 冲刺从第二关开放。"]
	for index in rows.size():
		add_focus(rows, index, captions[index])
		for keycap: TextureRect in keycaps[index]:
			animation.tween_property(keycap, "position:y", 18.0, 0.12)
			animation.tween_property(keycap, "modulate", GOLD, 0.09)
			animation.tween_property(keycap, "position:y", 14.0, 0.12)
			animation.tween_property(keycap, "modulate", Color.WHITE, 0.09)
		animation.tween_interval(0.8)


func add_focus(cards: Array[Panel], active: int, words: String) -> void:
	animation.tween_callback(func():
		for index in cards.size():
			var card := cards[index]
			var style := card.get_theme_stylebox("panel") as StyleBoxFlat
			style.border_color = GOLD if index == active else Color("786943")
			style.bg_color = Color("2d4b3c") if index == active else Color("20372d")
		animation_caption.text = words
	)


func machine_texture(flavor: String, status: int) -> AtlasTexture:
	var patch := AtlasTexture.new()
	patch.atlas = Machine.MACHINE_ART[flavor][status]
	var region: Rect2 = Machine.ART_BOUNDS[flavor]
	patch.region = Rect2(region.position * patch.atlas.get_size(), region.size * patch.atlas.get_size())
	return patch


func set_icon(icon: TextureRect, texture: AtlasTexture) -> void:
	icon.texture = texture


func swatch(parent: Node, bounds: Rect2, color: Color) -> ColorRect:
	var strip := ColorRect.new()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.color = color
	strip.position = bounds.position
	strip.size = bounds.size
	parent.add_child(strip)
	return strip


func board(parent: Node, bounds: Rect2, base := Color("20372d")) -> Panel:
	var panel := Panel.new()
	panel.position = bounds.position
	panel.size = bounds.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = base
	style.border_color = Color("786943")
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	return panel


func label(parent: Node, words: String, bounds: Rect2, font_size: int, tint := INK) -> Label:
	var item := Label.new()
	item.text = words
	parent.add_child(item)
	UI.ink(item, bounds, font_size)
	item.add_theme_color_override("font_color", tint)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return item


func art(parent: Node, texture: Texture2D, bounds: Rect2) -> TextureRect:
	var item := TextureRect.new()
	item.texture = texture
	item.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	item.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	item.position = bounds.position
	item.size = bounds.size
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(item)
	return item


func make_button(caption: String, bounds: Rect2, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.position = bounds.position
	button.size = bounds.size
	button.add_theme_font_size_override("font_size", 20)
	UI.skin(button)
	button.pressed.connect(action)
	add_child(button)
	return button


func advance() -> void:
	if page == TABS.size() - 1:
		practice_requested.emit()
	else:
		show_page(page + 1)


func close() -> void:
	if animation:
		animation.kill()
	hide()
	dismissed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
