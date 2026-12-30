extends Control

# WorkRoom 传入本局统计。独立运行本场景时才显示试玩入口。
const UI = preload("res://scripts/game_ui.gd")
const DialogueView = preload("res://scripts/dialogue_view.gd")
const Props = preload("res://scripts/props.gd")
const Art = preload("res://scripts/ending_art.gd")
const Strip = preload("res://scripts/uv_strip.gd")
const Cue = preload("res://scripts/cue.gd")
const GOLD := "efd095"
const PAPER := "ede3c9"
const INK := "342e28"
const RUST := "923f2c"
const BELL := Vector2(245, 541)
const SENSOR := Vector2(970, 334)
const GOAT := "山羊评委    /    广播"
const SAVE_LABELS := {
	"final": "最终定级", "papers": "核对评分单", "revealed": "评分单密信",
	"bell": "阿泽的铃铛", "recall": "复检广播", "gate": "终审门禁",
	"pass": "终审通道", "echo": "通道回声", "black": "通道回声",
	"end": "第一章 完", "failure": "考核失败", "archive": "标本档案",
}
var delivered := 0
var failed := 0
var rhythm_mode := true
var stage := ""
var elapsed := 0.0
var art
var page: Control
var dial: Label
var caption: Label
var dialogue: DialogueView
var archive_status: Label
var lamp: Button
var strip
var next_button: Button
var retry_button: Button
var title_button: Button
var dragging := false
var grab_offset := Vector2.ZERO
var switching := false
@onready var state = get_node("/root/RunState")
@onready var cue = Cue.new()


func _ready():
	if get_tree().current_scene == self:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cue)
	var backdrop := ColorRect.new()
	backdrop.color = Color("080f14")
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page = Control.new()
	page.size = Vector2(1280,720)
	add_child(page)
	resized.connect(center_stage)
	center_stage()
	if get_tree().current_scene == self:
		show_title(OS.is_debug_build() and scene_file_path == "res://scenes/ending.tscn")
		return
	if state.is_exam_failed():
		show_failure()
	elif state.specimen:
		show_archive()
	else:
		show_final_rating()
	state.unlock_chapter(4)


func menu_snapshot() -> Dictionary:
	var data := {
		"stage": stage, "label": SAVE_LABELS.get(stage, "标题画面"),
		"elapsed": elapsed, "art_time": art.time,
		"delivered": delivered, "failed": failed, "rhythm": rhythm_mode,
	}
	if stage in ["papers", "revealed"]:
		# 用数字数组保留已照过的格子，避免 JSON 把字典整型键转为字符串。
		data["marks"] = strip.marks.keys()
		data["lamp"] = strip.visible
	return data


func restore_menu_snapshot(data: Dictionary) -> void:
	delivered = int(data.get("delivered", 0))
	failed = int(data.get("failed", 0))
	rhythm_mode = bool(data.get("rhythm", true))
	var saved_stage := str(data.get("stage", "title"))
	match saved_stage:
		"failure": show_failure()
		"archive": show_archive()
		"final": show_final_rating()
		"papers", "revealed":
			show_papers()
			var marks := {}
			for cell in data.get("marks", []):
				marks[int(cell)] = true
			strip.prepare("", marks, saved_stage == "revealed")
			if saved_stage == "revealed" or data.get("lamp", false):
				enable_lamp()
			if saved_stage == "revealed":
				reveal()
		"bell", "recall":
			show_bell(false)
			if saved_stage == "recall":
				show_recall()
		"gate", "pass", "echo":
			show_gate()
			if saved_stage != "gate":
				unlock(false)
			if saved_stage == "echo":
				art.opening = 1.0
				show_echo(false)
		"black": set_stage("black")
		"end": show_end()
		_: show_title()
	elapsed = maxf(0.0, float(data.get("elapsed", 0.0)))
	art.time = maxf(0.0, float(data.get("art_time", 0.0)))
	# 立即定位动画、字幕和门缝，不额外推进时钟或重播转场音效。
	_process(0.0)


func _notification(what: int) -> void:
	if what != NOTIFICATION_PAUSED:
		return
	# Esc 可能在拖铃铛或扫纸角的途中按下，菜单会接到后续的鼠标抬起事件。
	if dragging:
		dragging = false
		art.bell = BELL
		mouse_default_cursor_shape = CURSOR_ARROW
	if stage == "papers" and strip.held:
		strip.held = false
		strip.queue_redraw()


func center_stage():
	page.position = ((size - page.size) * 0.5).round()


func set_stage(key: String):
	stage = key
	elapsed = 0.0
	dragging = false
	dialogue = null
	for node in page.get_children():
		page.remove_child(node)
		node.queue_free()
	art = Art.new()
	art.size = page.size
	art.mouse_filter = MOUSE_FILTER_IGNORE
	art.mode = key
	art.sensor = SENSOR
	page.add_child(art)


func block(rect: Rect2, color: String, parent = page):
	var item := ColorRect.new()
	item.color = Color(color)
	item.position = rect.position
	item.size = rect.size
	item.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(item)
	return item


func label(content: String, rect: Rect2, px: int, color := PAPER, align := HORIZONTAL_ALIGNMENT_CENTER, parent = page) -> Label:
	var item := Label.new()
	item.text = content
	item.position = rect.position
	item.size = rect.size
	item.horizontal_alignment = align
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item.mouse_filter = MOUSE_FILTER_IGNORE
	item.add_theme_font_size_override("font_size",px)
	item.add_theme_color_override("font_color",Color(color))
	parent.add_child(item)
	return item


func button(content: String, rect: Rect2, action: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = content
	b.position = rect.position
	b.size = rect.size
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",20)
	UI.skin(b,{"重新开始本日定级":"retry","返回标题":"title"}.get(content,"button"))
	b.pressed.connect(action)
	page.add_child(b)
	return b


func show_title(preview := false):
	set_stage("title")
	var lead := TextureRect.new()
	lead.name = "Linmo"
	lead.texture = preload("res://assets/cast/linmo.png")
	lead.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lead.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lead.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	lead.position = Vector2(743,46)
	lead.size = Vector2(428,642)
	lead.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(lead)
	UI.image(page,"title",Rect2(88,226,710,157))
	button("开始游戏", Rect2(100,435,235,58),start_over,true).grab_focus()
	label("F11 / Alt + Enter 切换全屏", Rect2(101,506,405,34),16,"dbc8a2",HORIZONTAL_ALIGNMENT_LEFT)
	if preview:
		label("编辑器试玩",Rect2(100,565,280,38),16,"94b2ae",HORIZONTAL_ALIGNMENT_LEFT)
		button("终审门禁",Rect2(100,610,165,48),show_final_rating)
		button("标本结局",Rect2(282,610,165,48),show_archive)


func summary(x: int,y: int,width: int):
	var line := "成功交付 %d 单    /    超时 %d 单    /    皮质醇 %d" % [delivered, failed, state.cortisol]
	label(line, Rect2(x,y,width,32),18,"b2c6bd")
	if state.tile_clue:
		label("已找到砖下纸条",Rect2(x,y+33,width,26),16,GOLD)


func show_final_rating():
	set_stage("final")
	label("丰 饶 牧 场      /      本 日 定 级      ·      0 5 9", Rect2(240,121,800,55),21,GOLD)
	label("最终定级", Rect2(480,190,320,39),22,"b4d2ca")
	dial = label("%.2f" % float(state.FINAL_SCORE),Rect2(420,243,440,158),80,"ff947a")
	summary(190,443,900)
	caption = label("编号 059，最终定级：%.2f。" % float(state.FINAL_SCORE),Rect2(180,582,920,56),29)
	UI.emblem(page,Rect2(508,541,40,40))
	label(GOAT,Rect2(330,545,620,32),18,GOLD)


const PAPER_COMPARISON := "阿泽记的每次都是 59.00。今天这张，连小数点后两位都没变。"


func show_papers():
	set_stage("papers")
	Props.put(page,"note_book_front",Rect2(329,50,295,402))
	Props.put(page,"score_slip",Rect2(640,35,306,418))
	label("阿泽的手抄记录",Rect2(329,457,295,30),20,GOLD)
	label("今天的评分单",Rect2(640,457,306,30),20,GOLD)
	caption = label(PAPER_COMPARISON,Rect2(104,500,1072,53),25,PAPER)
	lamp = button("紫光灯",Rect2(541,661,198,47),enable_lamp)
	Props.put(page,"uvlamp",Rect2(461,660,64,48))
	strip = Strip.new()
	strip.position = Vector2(426,561)
	strip.size = Vector2(428,91)
	strip.clip_contents = true
	strip.prepare("",{},false)
	strip.revealed.connect(reveal)
	strip.hide()
	page.add_child(strip)


func enable_lamp():
	strip.visible = not strip.visible
	strip.held = false
	lamp.text = "收起紫光灯" if strip.visible else "紫光灯"
	caption.text = "按住鼠标左键，扫过下方的评分单纸角。" if strip.visible else PAPER_COMPARISON


func reveal():
	stage = "revealed"
	lamp.hide()
	label("自动校准已启用。\n未满 60.00 分者，优先纳入复检队列。",Rect2(0,0,428,86),21,"241933",HORIZONTAL_ALIGNMENT_CENTER,strip)
	caption.text = "原来……机器能把我的分数改到六十分以下。"
	next_button = button("收起评分单",Rect2(541,661,198,47),show_bell,true)


func show_bell(play_sound := true):
	set_stage("bell")
	if play_sound:
		cue.chime()
	show_dialogue("阿泽的铃铛清响了一声，像在催我。")


func show_recall():
	stage = "recall"
	elapsed = 0
	dialogue.set_speaker("山羊广播")
	caption.text = "编号 059，已列入复检队列。请前往复检室。"


func show_gate():
	set_stage("gate")
	art.bell = BELL
	label("终 审 区",Rect2(412,22,466,60),33,GOLD)
	show_dialogue("我没有往复检室去。",Rect2(388,578,806,132))


func show_dialogue(text: String, bounds := DialogueView.BOUNDS) -> void:
	dialogue = DialogueView.new()
	dialogue.position = bounds.position
	dialogue.size = bounds.size
	page.add_child(dialogue)
	dialogue.set_speaker("林默")
	caption = dialogue.words
	caption.text = text


func _input(event: InputEvent):
	if stage != "gate" or not event is InputEventMouse:
		return
	if state.menu_blocks_input(event):
		return
	var point: Vector2 = page.get_global_transform_with_canvas().affine_inverse() * event.position
	var near: bool = point.distance_to(SENSOR) <= 79
	if event is InputEventMouseMotion:
		if dragging:
			art.bell = point + grab_offset
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if near or dragging or point.distance_to(art.bell) <= 73 else CURSOR_ARROW
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if near:
				unlock()
			elif point.distance_to(art.bell) <= 73:
				dragging = true
				grab_offset = art.bell - point
		elif dragging:
			dragging = false
			if near or art.bell.distance_to(SENSOR) <= 79:
				unlock()
			else:
				art.bell = BELL
	get_viewport().set_input_as_handled()


func unlock(play_sound := true):
	stage = "pass"
	dragging = false
	mouse_default_cursor_shape = CURSOR_ARROW
	elapsed = 0
	art.bell = BELL
	art.unlocked = true
	if play_sound:
		cue.chime()
	caption.text = ""
	dialogue.hide()


func show_echo(play_sound := true):
	stage = "echo"
	elapsed = 0
	cue.volume_db = -8.0
	if play_sound:
		cue.chime()
	dialogue.show()
	caption.text = "通道深处，传来一声一模一样的铃声。"


func _process(delta: float):
	elapsed += delta
	match stage:
		"final":
			if elapsed >= 2.1:
				show_papers()
		"bell":
			if elapsed >= 1.9:
				show_recall()
		"recall":
			if elapsed >= 3.1:
				show_gate()
		"gate":
			art.armed = elapsed > 0.45 or dragging
			if elapsed >= 3.0:
				caption.text = ""
				dialogue.hide()
			if elapsed >= 8.0 and not dragging:
				var pulse := fmod(elapsed - 8,3.0)
				art.bell = BELL + Vector2(5*sin(pulse*33)*maxf(0,1-pulse),0)
		"pass":
			art.opening = smoothstep(1.0,3.2,elapsed)
			if elapsed >= 4.0:
				show_echo()
		"echo":
			if elapsed >= 2.6:
				caption.text = "阿泽？"
			if elapsed >= 4.5:
				set_stage("black")
				cue.volume_db = 0
				cue.chime(1660.0,0.085)
		"black":
			if elapsed >= 1.0:
				show_end()


func show_failure() -> void:
	set_stage("failure")
	var panel := Panel.new()
	panel.position = Vector2(344,233)
	panel.size = Vector2(592,254)
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	var border := StyleBoxFlat.new()
	border.bg_color = Color("142320")
	border.border_color = Color("b8935b")
	border.set_border_width_all(2)
	border.set_corner_radius_all(12)
	panel.add_theme_stylebox_override("panel",border)
	page.add_child(panel)
	label("考核失败",Rect2(364,250,552,64),38,GOLD)
	var reason := "本日评优分未达到考核标准，请重新闯关。"
	if state.cortisol >= state.CORTISOL_LIMIT:
		reason = "皮质醇已达 %d，考核终止。请重新闯关。" % state.CORTISOL_LIMIT
	caption = label(reason,Rect2(364,321,552,43),23,PAPER)
	retry_button = button("重新闯关",Rect2(426,398,218,55),retry_exam,true)
	title_button = button("返回标题",Rect2(661,398,192,55),show_title)
	retry_button.grab_focus()


func show_archive():
	set_stage("archive")
	label("丰 饶 牧 场    /    标 本 档 案",Rect2(85,95,590,50),20,GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	label("标本结局",Rect2(81,163,590,91),63,PAPER,HORIZONTAL_ALIGNMENT_LEFT)
	archive_status = label("059（林默）— 归档号 No.32 — 状态：已标准化",Rect2(85,275,620,55),22,"edb17c",HORIZONTAL_ALIGNMENT_LEFT)
	label("本日评优分  %.2f    ·    已选入卓越培养名录" % float(state.estimated_score),Rect2(85,322,590,23),17,GOLD,HORIZONTAL_ALIGNMENT_LEFT)
	block(Rect2(85,350,550,1),"8f7353")
	
	label("你站在恒温玻璃柜里，胸牌崭新，毛色光亮。\n仪器再也测不出任何杂味了——\n你终于成了一头完美的优等畜。",Rect2(85,369,624,146),24,PAPER,HORIZONTAL_ALIGNMENT_LEFT)
	end_buttons(85,579)


func show_end():
	set_stage("end")
	UI.image(page,"hoof_stamp",Rect2(575,61,130,130))
	label("优畜评优手册 · 第一章 完",Rect2(100,193,1080,110),53,GOLD)
	label("已进入终审区",Rect2(180,303,920,34),20,GOLD)
	label("最终定级  %.2f" % float(state.FINAL_SCORE),Rect2(180,346,920,48),22)
	summary(180,408,920)
	end_buttons(408,545)


func end_buttons(x: int,y: int):
	retry_button = button("重新开始本日定级",Rect2(x,y,258,56),retry_exam,true)
	title_button = button("返回标题",Rect2(x+275,y,190,56),show_title)
	label("重新考核，探索林默的另一种结局。",Rect2(x,y+63,465,33),18,"dac69f")


func retry_exam():
	if switching:
		return
	switching = true
	state.prepare_exam_retry()
	state.retry_mode = int(rhythm_mode)
	get_tree().change_scene_to_file("res://scenes/workroom.tscn")


func start_over():
	if switching:
		return
	switching = true
	state.reset_run()
	get_tree().change_scene_to_file("res://scenes/prologue.tscn")
