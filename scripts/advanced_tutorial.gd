extends "res://scripts/workshop_tutorial.gd"

const PAGES := ["新开放的机器", "Shift 冲刺", "绿色扣分垫", "休息垫"]
const RUN_EAST := preload("res://assets/motion/run_east.png")
const Player = preload("res://scripts/player.gd")
const RestPad = preload("res://scripts/rest_pad.gd")
var schedule := ""
var mat_penalty := 5
var mat_limit := 3


func _ready() -> void:
	size = Vector2(1280, 720)
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	swatch(self, Rect2(Vector2.ZERO, size), Color("081715"))
	label(self, "第二关新增系统", Rect2(220, 27, 840, 50), 36, GOLD)
	for index in PAGES.size():
		var tab := make_button(PAGES[index], Rect2(88 + 280 * index, 98, 264, 46), show_page.bind(index))
		tab.name = "Lesson%d" % index
		tab.toggle_mode = true
		tabs.append(tab)
	next_button = make_button("", Rect2(954, 631, 238, 52), advance)
	next_button.name = "NextLesson"
	label(self, schedule, Rect2(330, 638, 620, 37), 18)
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
	next_button.text = "开始实操练习" if page == PAGES.size() - 1 else "下一板块"
	demo = board(self, Rect2(88, 164, 1104, 443), Color("142922"))
	animation_caption = label(demo, "", Rect2(24, 365, 1056, 62), 23, GOLD)
	animation = create_tween().set_loops()
	match page:
		0: build_advanced_machines()
		1: build_sprint()
		2: build_warning_mat()
		3: build_rest_pad()


func build_advanced_machines() -> void:
	var mode_tip := "节奏模式 · 命中绿区可提前出瓶，错过会继续自动加工" if rhythm else "经典模式 · 按 E 投料后自动加工，绿灯亮后按 E 取货"
	label(demo, mode_tip, Rect2(24, 14, 1056, 48), 22)
	var flavors := ["巧克力", "红枣"]
	var positions := ["左上 · 自动加工约 5 秒", "上方靠中 · 自动加工约 5.6 秒"]
	var hints := ["按住 E 投料，进入绿区时松开。", "投料后，两个绿区各点按一次 E。"]
	var cards: Array[Panel] = []
	var sprites: Array[TextureRect] = []
	var cursors: Array[ColorRect] = []
	for index in flavors.size():
		var card := board(demo, Rect2(40 + index * 526, 77, 498, 268))
		cards.append(card)
		label(card, flavors[index] + "机", Rect2(14, 13, 470, 37), 26, GOLD)
		sprites.append(art(card, machine_texture(flavors[index], 0), Rect2(28, 57, 160, 176)))
		label(card, positions[index], Rect2(177, 98, 306, 39), 17)
		var guide: String = hints[index] if rhythm else "按 E 投料，绿灯亮后按 E 取出。"
		label(card, guide, Rect2(172, 145, 314, 44), 17)
		var track := swatch(card, Rect2(204, 213, 248, 10), Color("0c1b15"))
		if rhythm:
			var zones: Array = [Vector2(0.54, 0.78)] if index == 0 else Machine.PRESS_ZONES
			for zone: Vector2 in zones:
				swatch(track, Rect2(248 * zone.x, 0, 248 * (zone.y - zone.x), 10), GREEN)
		cursors.append(swatch(track, Rect2(0, -3, 5, 16), GOLD))
	for index in flavors.size():
		var flavor: String = flavors[index]
		var sprite := sprites[index]
		var cursor := cursors[index]
		add_focus(cards, index, hints[index] if rhythm else flavor + "机正在自动加工。")
		animation.tween_callback(set_icon.bind(sprite, machine_texture(flavor, 1)))
		animation.tween_callback(func(): cursor.position.x = 0)
		if rhythm and index == 1:
			animation.tween_property(cursor, "position:x", 64.0, 0.65)
			animation.tween_callback(animation_caption.set_text.bind("第一个绿区 · 按 E，再等指针进入下一格。"))
			animation.tween_interval(0.45)
			animation.tween_property(cursor, "position:x", 136.0, 0.55)
			animation.tween_callback(animation_caption.set_text.bind("第二个绿区 · 再按一次 E。"))
		else:
			animation.tween_property(cursor, "position:x", 161.0 if rhythm else 243.0, 1.1)
			if rhythm:
				animation.tween_callback(animation_caption.set_text.bind("指针进入绿区 · 松开 E。"))
		animation.tween_interval(0.75)
		animation.tween_callback(set_icon.bind(sprite, machine_texture(flavor, 2)))
		animation.tween_callback(animation_caption.set_text.bind("绿灯亮后，空手按 E，在 6 秒内取走成品。"))
		animation.tween_interval(1.25)
		animation.tween_callback(set_icon.bind(sprite, machine_texture(flavor, 0)))


func build_sprint() -> void:
	label(demo, "移动中按 Shift，长距离搬运时可以加速", Rect2(32, 19, 1040, 48), 25)
	var lane := board(demo, Rect2(109, 106, 886, 130))
	swatch(lane, Rect2(46, 104, 794, 3), Color("786943"))
	var runner := make_runner(lane, Vector2(48, 16))
	var badge := board(lane, Rect2(360, 15, 135, 40), Color("10211c"))
	var key := label(badge, "Shift", Rect2(0, 0, 135, 40), 23)
	var status := label(demo, "", Rect2(352, 251, 400, 34), 20)
	var track := swatch(demo, Rect2(352, 298, 400, 12), Color("0c1b15"))
	var fill := swatch(track, Rect2(0, 0, 400, 12), GREEN)
	animation.tween_callback(func():
		runner.position.x = 48.0
		key.modulate = Color.WHITE
		fill.size.x = 400.0
		status.text = "冲刺就绪"
		animation_caption.text = "先移动，再按 Shift。"
	)
	animation.tween_property(runner, "position:x", 245.0, 1.0)
	animation.tween_callback(func():
		key.modulate = GOLD
		fill.size.x = 0.0
		status.text = "冲刺恢复中"
		animation_caption.text = "冲刺后约 3 秒可再次使用，进度见右上角。"
	)
	animation.tween_property(runner, "position:x", 730.0, 0.65)
	animation.parallel().tween_property(fill, "size:x", 86.7, 0.65)
	animation.tween_property(fill, "size:x", 400.0, Player.RECHARGE - 0.65)
	animation.tween_interval(0.6)


func build_warning_mat() -> void:
	label(demo, "注意岛台正下方的绿色条纹垫", Rect2(32, 19, 1040, 48), 25)
	var lane := board(demo, Rect2(109, 91, 886, 221))
	var mat := board(lane, Rect2(370, 87, 146, 94), Color("276143"))
	for index in 6:
		swatch(mat, Rect2(16 + 20 * index, 11, 5, 72), Color("81aa72"))
	var runner := make_runner(lane, Vector2(142, 88))
	var score := label(demo, "", Rect2(260, 321, 584, 32), 20)
	animation.tween_callback(func():
		runner.position = Vector2(142, 88)
		score.text = "评优分 %d" % RunState.START_SCORE
		animation_caption.text = "直接穿过去会扣评优分。"
	)
	animation.tween_property(runner, "position:x", 373.0, 0.85)
	animation.tween_callback(func():
		score.text = "评优分 %d   −%d" % [RunState.START_SCORE - mat_penalty, mat_penalty]
		animation_caption.text = "每次踩入扣 %d 分，原地站着只扣一次，最多扣 %d 次。" % [mat_penalty, mat_limit]
	)
	animation.tween_property(runner, "position:x", 666.0, 0.8)
	animation.tween_interval(1.5)
	animation.tween_callback(func():
		runner.position = Vector2(142, 88)
		score.text = "评优分 %d" % RunState.START_SCORE
		animation_caption.text = "沿边绕过去，可以保住分数。"
	)
	animation.tween_property(runner, "position", Vector2(297, -2), 0.5)
	animation.tween_property(runner, "position:x", 548.0, 0.75)
	animation.tween_property(runner, "position", Vector2(666, 88), 0.5)
	animation.tween_interval(1.35)


func build_rest_pad() -> void:
	label(demo, "车间左侧的棕色休息垫", Rect2(32, 16, 1040, 50), 26, GOLD)
	var lane := board(demo, Rect2(50, 78, 473, 269))
	var mattress := art(lane, RestPad.MATTRESS, Rect2(173, 4, 112, 192))
	mattress.pivot_offset = mattress.size * 0.5
	mattress.rotation = -PI / 2.0
	var sheet := Player.REST_SHEET
	var cell := sheet.get_size() / Vector2(8, 2)
	var pose := AtlasTexture.new()
	pose.atlas = sheet
	pose.region = Rect2(Vector2.ZERO, cell)
	art(lane, pose, Rect2(166, 35, 124, 124))
	var key := art(lane, UI.tex("key_space"), Rect2(169, 166, 118, 27))
	var track := swatch(lane, Rect2(61, 203, 352, 10), Color("0c1b15"))
	var fill := swatch(track, Rect2(0, 0, 0, 10), GREEN)
	var meter := label(lane, "", Rect2(15, 222, 443, 35), 19)
	label(demo, "站上棕色休息垫，长按空格", Rect2(545, 90, 508, 43), 21)
	label(demo, "拿着原奶或成品也能休息。", Rect2(545, 146, 508, 36), 19)
	label(demo, "每满 5 秒，皮质醇降低 15，最低为 0。", Rect2(545, 199, 508, 36), 19)
	label(demo, "松开空格或离开垫子，本轮进度清零。", Rect2(545, 240, 508, 36), 19)
	label(demo, "正式考核和订单的倒计时照常继续。", Rect2(545, 297, 508, 36), 19, GOLD)
	animation.tween_callback(func():
		fill.size.x = 0.0
		pose.region = Rect2(Vector2.ZERO, cell)
		key.position.y = 166.0
		key.modulate = Color.WHITE
		meter.text = "皮质醇 30  ·  准备休息"
		animation_caption.text = "站稳后按住空格，等进度条填满。"
	)
	animation.tween_interval(0.6)
	animation.tween_callback(func():
		key.position.y = 169.0
		key.modulate = GOLD
	)
	# 整段只按一次空格，进度条自动从第二轮起点继续。
	for start_value in [30, 15]:
		var cortisol: int = start_value
		animation.tween_method(func(seconds: float):
			fill.size.x = 352.0 * seconds / 5.0
			meter.text = "皮质醇 %d  ·  休息 %.1f / 5 秒" % [cortisol, seconds]
			var frame := mini(15, floori(seconds * 16.0 / 5.0))
			pose.region = Rect2(Vector2(frame % 8, floori(frame / 8.0)) * cell, cell)
		, 0.0, 5.0, 5.0)
		if cortisol == 30:
			animation.tween_callback(animation_caption.set_text.bind("皮质醇降到了 15。继续按住空格，再休息 5 秒。"))
	animation.tween_callback(func():
		meter.text = "皮质醇 0  ·  休息完成"
		key.position.y = 166.0
		key.modulate = Color.WHITE
		animation_caption.text = "连续休息 10 秒，皮质醇从 30 降到了 0。松开空格，继续工作。"
	)
	animation.tween_interval(2.1)


func make_runner(parent: Control, at: Vector2) -> TextureRect:
	var frame := AtlasTexture.new()
	frame.atlas = RUN_EAST
	frame.region = Rect2(Vector2.ZERO, RUN_EAST.get_size() / Vector2(4, 1))
	return art(parent, frame, Rect2(at, Vector2(86, 86)))


func advance() -> void:
	if page == PAGES.size() - 1:
		practice_requested.emit()
	else:
		show_page(page + 1)


func _input(_event: InputEvent) -> void:
	pass
