extends Control

# 一本横向装订的图解。手册与教学共用同一张图，教学只推进图中的演示时间。
const UI = preload("res://scripts/game_ui.gd")
const Machine = preload("res://scripts/plain_machine.gd")
const Player = preload("res://scripts/player.gd")
const LevelArt = preload("res://scripts/workshop_level_art.gd")
const Orders = preload("res://scripts/order_manager.gd")
const TITLE := "res://assets/ui/title_scratched.svg"
const PAPER := Color("f4e0ba")
const INK := Color("3c291a")
const FIR := Color("174a3b")
const RED := Color("972f20")
const GOLD := Color("e8be7f")
const FAINT := Color("75482173")
const CENTER := 548.0
const FLAVORS := [["原味", "鸡蛋"], ["巧克力", "香蕉"], ["红枣"]]
enum Lesson { ORDERS, FLOW, MACHINES, CONTROLS, SPRINT, WARNING, REST }

var lesson: Lesson
var rhythm := true
var round_index := 0
var elapsed := 0.0
var order_goal: int
var order_total: int
var recoveries: Array
var phase_tabs: Array[Button] = []
var icons := {}
var stations := {}
var ports: Texture2D
var mattress: Texture2D


static func label(parent: Node, words: String, bounds: Rect2, px: int, tint := INK) -> Label:
	var item := Label.new()
	item.text = words
	parent.add_child(item)
	UI.ink(item, bounds, px)
	item.add_theme_color_override("font_color", tint)
	return item


static func button(parent: Node, id: String, caption: String, bounds: Rect2, action: Callable, px := 23) -> Button:
	var item := Button.new()
	item.name = id
	item.text = caption
	item.position = bounds.position
	item.size = bounds.size
	item.add_theme_font_size_override("font_size", px)
	UI.skin(item)
	item.pressed.connect(action)
	parent.add_child(item)
	return item


static func tab(parent: Node, id: String, caption: String, index: int, action: Callable) -> Button:
	var item := button(parent, id, caption, Rect2(92 + index * 276, 102, 268, 51), action.bind(index))
	item.toggle_mode = true
	item.button_down.connect(func():
		if not item.button_pressed:
			preload("res://scripts/game_audio.gd").effect(parent, "01_paper_flip", -21)
	)
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var active: bool = state in ["pressed", "hover_pressed"]
		var style := StyleBoxFlat.new()
		style.bg_color = PAPER if active else Color("203c35" if state == "normal" else "355549")
		style.border_color = GOLD if active or state == "focus" else Color("978259")
		style.set_border_width_all(1)
		style.border_width_bottom = 0
		style.corner_radius_top_left = 12
		style.corner_radius_top_right = 12
		style.draw_center = state != "focus"
		item.add_theme_stylebox_override(state, style)
		item.add_theme_color_override("font_" + state + "_color", FIR if active else PAPER)
	item.add_theme_color_override("font_color", PAPER)
	return item


static func cover(parent: Node, heading: String) -> void:
	var shade := ColorRect.new()
	shade.color = Color("0a1c19")
	shade.size = Vector2(1280, 720)
	parent.add_child(shade)
	var title := UI.image(parent, "title", Rect2(93, 14, 360, 74))
	if ResourceLoader.exists(TITLE):
		title.texture = load(TITLE)
	title.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	label(parent, heading, Rect2(478, 28, 360, 46), 25, GOLD)


func setup(kind: Lesson, mode: bool, phase := 0) -> void:
	lesson = kind
	rhythm = mode
	position = Vector2(92, 153)
	size = Vector2(1096, 450)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var game := get_tree().current_scene.get_node("GameManager")
	match lesson:
		Lesson.ORDERS:
			order_goal = game.goal()
			order_total = game.order_manager.order_limit()
			label(self, "第一关共 %d 单   ·   至少交对 %d 单   ·   每单加 3 分" % [order_total, order_goal], Rect2(0, 379, 1096, 52), 25)
		Lesson.FLOW:
			ports = LevelArt.prop_texture(2, "ports", LevelArt.PORTS_FRAME)
		Lesson.MACHINES:
			for station in get_tree().get_nodes_in_group("machines"):
				stations[station.flavor] = station
			for i in FLAVORS.size():
				var title := "第 %d 轮" % (i + 1)
				if i != phase:
					title += "预览"
				var item := button(self, "Round%d" % (i + 1), title, Rect2(295 + i * 174, 19, 158, 46), preview_round.bind(i), 20)
				item.toggle_mode = true
				item.add_theme_stylebox_override("pressed", item.get_theme_stylebox("hover"))
				item.add_theme_stylebox_override("hover_pressed", item.get_theme_stylebox("hover"))
				item.add_theme_color_override("font_pressed_color", INK)
				item.add_theme_color_override("font_hover_pressed_color", INK)
				phase_tabs.append(item)
			preview_round(phase)
		Lesson.REST, Lesson.WARNING:
			recoveries = game.REST_RECOVERY
			mattress = LevelArt.prop_texture(2, "rest_mat", LevelArt.REST_FRAME)
	queue_redraw()


func preview_round(index: int) -> void:
	round_index = index
	for i in phase_tabs.size():
		phase_tabs[i].set_pressed_no_signal(i == index)
	queue_redraw()


func pose(seconds: float) -> void:
	elapsed = seconds
	queue_redraw()


func _draw() -> void:
	# 取手册纸页空白区域，留出整面空间给图示。
	var paper := art("start_manual")
	var dims := paper.get_size()
	draw_texture_rect_region(paper, Rect2(Vector2.ZERO, size), Rect2(dims * Vector2(0.22, 0.23), dims * Vector2(0.57, 0.5)))
	draw_rect(Rect2(1, 1, 1094, 448), Color("9e754b"), false, 2)
	draw_rect(Rect2(10, 10, 1076, 430), FAINT, false, 1)
	for x in [20, 1076]:
		for y in [20, 430]:
			var c := Vector2(x, y)
			draw_colored_polygon(PackedVector2Array([c + Vector2.UP*6, c + Vector2.RIGHT*5, c + Vector2.DOWN*6, c + Vector2.LEFT*5]), FIR)
	draw_line(Vector2(59, 368), Vector2(1037, 368), FAINT, 1.5)
	match lesson:
		Lesson.ORDERS: draw_order()
		Lesson.FLOW: draw_flow()
		Lesson.MACHINES: draw_machines()
		Lesson.CONTROLS: draw_keys()
		Lesson.SPRINT: draw_sprint()
		Lesson.WARNING: draw_rest(true)
		Lesson.REST: draw_rest(false)


func art(key: String) -> Texture2D:
	if not icons.has(key):
		icons[key] = UI.tex(key)
	return icons[key]


func words(content: String, x: float, y: float, px: int, color := INK) -> void:
	var font := get_theme_default_font()
	var baseline := y + (font.get_ascent(px) - font.get_descent(px)) * 0.5
	draw_string(font, Vector2(x - 548, baseline), content, HORIZONTAL_ALIGNMENT_CENTER, 1096, px, color)


func picture(texture: Texture2D, x: float, y: float, w: float, h: float, crop := Rect2(), tint := Color.WHITE) -> void:
	if crop.size == Vector2.ZERO:
		crop = Rect2(Vector2.ZERO, texture.get_size())
	var dims := crop.size * minf(w / crop.size.x, h / crop.size.y)
	draw_texture_rect_region(texture, Rect2(Vector2(x, y) - dims * 0.5, dims), crop, tint)


func arrow(start: float, end: float, y: float, tint := FIR) -> void:
	draw_dashed_line(Vector2(start, y), Vector2(end - 10, y), tint, 3, 6)
	draw_polyline(PackedVector2Array([Vector2(end-14, y-10), Vector2(end, y), Vector2(end-14, y+10)]), tint, 4, true)


func draw_order() -> void:
	var seconds := maxi(1, ceili(Orders.DURATIONS[0] * (1.0 - elapsed / 8.0)))
	var urgent := seconds <= 5
	var color := RED if urgent else INK
	var fill := "red" if urgent else ("orange" if seconds <= 10 else "green")
	var x := 128.0
	var scale_factor := 840.0 / 404.0
	draw_texture_rect(art("order_plain"), Rect2(x, 60, 840, 233), false)
	words(str(seconds), x + 330 * scale_factor, 177, 68, color)
	draw_texture_rect(art("fill_inner_" + fill), Rect2(x + 72 * scale_factor, 255, 665 * seconds / Orders.DURATIONS[0], 16), false)
	for i in 3:
		var at: float = [450, 613, 816][i]
		var tint := RED if urgent and i == 2 else FIR
		words(["口味", "数量", "红单优先" if urgent else "剩余秒数"][i], at, 48, 27, tint)
		draw_line(Vector2(at, 71), Vector2(at, 117), tint, 2)
		draw_circle(Vector2(at, 117), 5, tint)
	for i in order_total:
		var at := CENTER + (i - (order_total - 1) * 0.5) * 76
		draw_circle(Vector2(at, 324), 28, FAINT, false, 2, true)
		if i < order_goal:
			picture(art("hoof_stamp"), at, 324, 56, 56)


func machine(flavor: String, state: int, x: float, y: float, h: float) -> void:
	var texture: Texture2D = Machine.MACHINE_ART[flavor][state]
	var bounds: Rect2 = Machine.ART_BOUNDS[flavor]
	picture(texture, x, y, 208, h, Rect2(texture.get_size() * bounds.position, texture.get_size() * bounds.size))


func draw_flow() -> void:
	var points := [151, 408, 688, 945]
	var active := mini(3, int(elapsed * 0.5))
	var half := ports.get_size() * Vector2(0.5, 1.0)
	for i in 4:
		var x: float = points[i]
		if i == 0 or i == 3:
			var origin := Vector2.ZERO if i == 0 else Vector2(half.x, 0)
			picture(ports, x, 180, 202, 135, Rect2(origin, half))
			picture(art("station_source" if i == 0 else "station_delivery"), x, 89, 174, 50)
		else:
			machine("原味", i, x, 147, 219)
		if i < 3:
			arrow(x + 110 if i == 0 else x + 72, points[i+1] - (110 if i == 2 else 72), 178)
		draw_line(Vector2(x - 78, 267), Vector2(x + 78, 267), FIR if active == i else FAINT, 4 if active == i else 1)
		picture(art("key_e"), x - 49, 314, 55, 55)
		words(["取奶", "投料", "取成品", "交付"][i], x + 34, 310, 28, RED if active == i else INK)
	var progress := smoothstep(0.6, 1.0, fmod(elapsed * 0.5, 1.0))
	var stops := [151, 472, 752, 945]
	var bottle_x := lerpf(stops[active], stops[mini(active + 1, 3)], progress)
	var item := "milk_raw" if active < 2 else ("milk_plain" if active == 2 else "icon_merit")
	picture(art(item), bottle_x, 210 - sin(PI * progress) * 110, 72, 92)
	words("靠近按 E   ·   按口味选机器   ·   绿灯亮起 7 秒内取走", CENTER, 404, 25)


func draw_machines() -> void:
	var flavors: Array = FLAVORS[round_index]
	var single := flavors.size() == 1
	for i in flavors.size():
		var flavor: String = flavors[i]
		var x := 456.0 if single else 136.0 + i * 528
		var station = stations[flavor]
		var method: int = Machine.RECIPES[flavor][0] if rhythm else Machine.AUTO
		# 用真实工位时长推进指针，节奏命中时直接拿到成品。
		var duration: float = station.process_time
		if method == Machine.HOLD:
			duration = 3.2
		elif method == Machine.WHISK:
			duration = Machine.WHISK_COUNT * 0.5
		var tip := "自动装瓶"
		var stops := []
		match method:
			Machine.TAP:
				stops = [Vector2(0.36, 0.56)]
				tip = "绿区点按 E"
			Machine.HOLD:
				stops = [Vector2(0.54, 0.78)]
				tip = "按住 E，绿区松开"
			Machine.WHISK:
				tip = "连按 E × %d" % Machine.WHISK_COUNT
			Machine.DOUBLE:
				stops = Machine.PRESS_ZONES
				tip = "两个绿区各按一次 E"
		var target: float = (stops[-1].x + stops[-1].y) / 2.0 if stops else 1.0
		var progress := minf(1.0, fmod(elapsed, duration * target + 1.2) / duration)
		var ready := progress >= target
		var hit := ready and method != Machine.AUTO
		machine(flavor, 0 if hit else (2 if ready else 1), x, 210, 260)
		if hit:
			picture(art("milk_" + UI.FLAVORS[flavor]), x + 64, 294, 74, 100)
		picture(art("station_" + UI.FLAVORS[flavor]), x + 240, 118, 246, 68)
		words("自动  %s 秒" % String.num(station.process_time), x + 240, 188, 21)
		var start := x + 113
		if method == Machine.WHISK:
			for key in Machine.WHISK_COUNT:
				var at := start + 40 + 58 * key
				picture(art("key_e"), at, 243, 48, 48)
				if key < int(progress * Machine.WHISK_COUNT):
					draw_circle(Vector2(at, 271), 5, FIR)
		else:
			draw_rect(Rect2(start, 231, 254, 20), Color("3a2a1d"))
			for segment in stops:
				draw_rect(Rect2(start + 254 * segment.x, 231, 254 * (segment.y-segment.x), 20), Color("85d484"))
			if not stops:
				draw_rect(Rect2(start, 231, progress * 254, 20), Color("539349"))
			draw_rect(Rect2(start + minf(progress, target) * 250, 224, 5, 34), RED)
		words(tip, x + 240, 306, 26, FIR)
	if single:
		picture(art("icon_heart"), 164, 183, 117, 135)
		words("皮质醇 ≥ 60", 168, 282, 26, RED)
		words("暂停验收", 168, 320, 24, RED)
	else:
		draw_line(Vector2(548, 94), Vector2(548, 332), FAINT, 1)
	var cue := "命中直接到手" if rhythm else "自动加工"
	words("E 投料   ·   %s   ·   绿灯亮后 %d 秒内按 E 取走" % [cue, 7 if round_index == 0 else 3], CENTER, 404, 25)


func draw_keys() -> void:
	var hand := mini(3, floori(elapsed / 2.0))
	for i in 4:
		var x := 158.0 + i * 260
		match i:
			0:
				var run: Texture2D = Player.RUN[2]
				var frame := run.get_size() / Vector2(4, 1)
				picture(run, x, 102, 155, 146, Rect2(frame.x * (int(elapsed * 8) % 4), 0, frame.x, frame.y))
				for j in 4:
					var key := "key_" + str(["w", "a", "s", "d"][j])
					picture(art(key), x + [0, -51, 0, 51][j], 193 if j == 0 else 241, 48, 48)
			1:
				picture(art("milk_raw"), x, 103, 127, 137)
				picture(art("key_e"), x, 227, 75, 75)
			2:
				picture(art("milk_raw"), x, 103, 127, 137)
				draw_line(Vector2(x - 46, 48), Vector2(x + 46, 155), RED, 8, true)
				picture(art("key_q"), x, 227, 75, 75)
			3:
				picture(art("icon_rest"), x, 103, 134, 137)
				picture(art("key_space"), x, 227, 141, 75)
		if i < 3:
			draw_line(Vector2(x + 130, 60), Vector2(x + 130, 330), FAINT, 1)
		words(["移动", "工位交互", "丢弃  −3 分", "空手长按 5 秒"][i], x, 312, 25, RED if i == 2 else FIR)
		if hand == i:
			draw_line(Vector2(x-74, 341), Vector2(x+74, 341), RED, 3)
	words("也能用方向键移动   ·   左键点工位牌自动寻路", CENTER, 404, 25)


func draw_sprint() -> void:
	var run: Texture2D = Player.RUN[2]
	var frame := run.get_size() / Vector2(4, 1)
	var t := fmod(elapsed, 4.0)
	var boosted := t >= 1 and t < 1.5
	var x := 146 + t * 133 + smoothstep(1.0, 1.5, t) * 275
	picture(art("key_d"), 408, 73, 78, 78)
	words("+", 471, 67, 40)
	words("Shift", 574, 66, 48, RED if boosted else FIR)
	words("冲刺", 728, 66, 35)
	arrow(114, 986, 305)
	if boosted:
		for i in 4:
			var end := Vector2(x - 112, 157 + i * 34)
			draw_line(end - Vector2(90 + i * 23, 0), end, RED, 5, true)
	picture(run, x, 206, 249, 187, Rect2(frame.x * (int(t*9) % 4), 0, frame.x, frame.y))
	var fill := 1.0 if t < 1.0 else (t - 1.0) / Player.RECHARGE
	draw_rect(Rect2(109, 335, 878, 11), FAINT)
	draw_rect(Rect2(109, 335, 878 * fill, 11), FIR)
	words("移动中按 Shift   ·   冷却 %d 秒" % Player.RECHARGE, CENTER, 404, 25)


func draw_rest(warning: bool) -> void:
	var ratio := minf(elapsed / 5.0, 1.0)
	words("禁止触碰绿色区域" if warning else "连续休息", CENTER, 55, 32, RED if warning else FIR)
	draw_set_transform(Vector2(296, 202), -PI / 2)
	picture(mattress, 0, 0, 202, 395)
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(109, 105, 374, 194), Color("16975d72"))
	draw_rect(Rect2(109, 105, 374, 194), FIR, false, 3)
	var cell := mini(15, int(ratio * 16))
	var frame := Player.REST_SHEET.get_size() / Vector2(8, 2)
	picture(Player.REST_SHEET, 296, 203, 188, 188, Rect2(Vector2(cell % 8, floorf(cell / 8.0)) * frame, frame))
	draw_rect(Rect2(109, 319, 374, 16), FAINT)
	draw_rect(Rect2(109, 319, 374 * ratio, 16), FIR)
	if warning:
		picture(art("key_space"), 660, 159, 177, 100)
		words("满 5 秒", 873, 156, 30)
		picture(art("icon_merit"), 660, 271, 92, 98)
		words("−3 分", 873, 264, 45, RED)
		words("提前松开不扣分   ·   休息时倒计时继续", CENTER, 404, 25)
	else:
		picture(art("icon_heart"), 666, 158, 105, 120)
		words("皮质醇", 852, 158, 33, RED)
		for i in recoveries.size():
			var x := 596 + 119 * i
			words(str(recoveries[i]), x, 255, 37, FIR)
			if i < recoveries.size() - 1:
				arrow(x + 37, x + 84, 255)
		words("每次恢复量", 775, 318, 22)
		words("空手长按空格 5 秒   ·   有效交付后重置", CENTER, 404, 25)
