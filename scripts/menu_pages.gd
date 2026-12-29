extends "res://scripts/menu_book.gd"

const UI = preload("res://scripts/game_ui.gd")
const Manual = preload("res://scripts/key_manual.gd")
const NAV := ["操作说明", "选择章节", "存档与读档", "声音与显示", "开始新游戏", "返回标题"]
const CREAM := Color("fff0cf")
const SUB := Color("715333")
const RULE := Color("a17e4b88")
const PHOTOS := [
	preload("res://assets/feishu/sc_corridor.png"), preload("res://assets/feishu/sc_shed.png"),
	preload("res://assets/feishu/sc_workshop_floor.png"), preload("res://assets/workshop/round_2/floor.png"),
	preload("res://assets/workshop/round_3/floor.png"), preload("res://assets/feishu/gate_off.png"),
]
var host
var records
var page := Control.new()
var heading: Label
var footer: Label
var status: Label
var resume: Button
var nav: Array[Button] = []
var selected := 0
var help_tab := 0
var confirming := false
var screen_button: Button
var config_page := false


func _ready() -> void:
	records = host.records
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	UI.image(self,"title",Rect2(31,39,218,48))
	status = words(self,"",Rect2(28,91,224,28),17,GOLD,true)
	for i in NAV.size():
		var item := action(self, NAV[i], Rect2(29,140 + i * 49,221,44), select.bind(i), 20)
		item.name = ["Controls", "Chapters", "Saves", "Options", "NewGame", "Title"][i]
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		nav.append(item)
	resume = action(self,"继续游戏",Rect2(31,460,218,58),host.dismiss,22)
	resume.name = "Resume"
	UI.skin(resume)
	for key in ["normal","hover","pressed"]:
		resume.get_theme_stylebox(key).content_margin_bottom = 5
	resume.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, GOLD, 1, 22))
	words(self,"ESC   合上手册",Rect2(31,514,218,24),14,Color("d7c8a8"),true)
	heading = words(self, "", Rect2(338,26,405,54),33,COVER)
	heading.add_theme_font_override("font",UI.DOT_MATRIX_FONT)
	words(self, "059",Rect2(849,13,42,43),18,CREAM,true)
	words(self, "丰 饶 牧 场",Rect2(716,37,113,30),16,SUB,true)
	rule(self,336,83,548)
	rule(self,336,87,548)
	rule(self,336,486,548)
	footer = words(self,"",Rect2(337,491,548,38),16,SUB)
	page.position = Vector2(336,100)
	page.size = Vector2(548,380)
	page.name = "Page"
	add_child(page)


func words(parent: Control, text: String, rect: Rect2, px: int, tint: Color, center := false) -> Label:
	var l := Label.new()
	l.text = text
	parent.add_child(l)
	UI.ink(l, rect, px)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	l.add_theme_color_override("font_color", tint)
	return l


func action(parent: Control, caption: String, rect: Rect2, fn: Callable, px := 17) -> Button:
	var b := Button.new()
	b.text = caption
	b.position = rect.position
	b.size = rect.size
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", px)
	b.pressed.connect(fn)
	parent.add_child(b)
	button_colors(b)
	return b


func button_colors(b: Button, active := false) -> void:
	b.add_theme_stylebox_override("normal",box(COVER if active else Color("ead2a1"),COVER if active else Color("b18b51"),1,4))
	b.add_theme_stylebox_override("hover",box(Color("366351"),COVER,1,4))
	b.add_theme_stylebox_override("pressed",box(Color("112e26"),GOLD,1,4))
	b.add_theme_stylebox_override("disabled",box(Color("907b5722"),Color("99784877"),1,4))
	b.add_theme_stylebox_override("focus",box(Color.TRANSPARENT,Color("bf7737"),2,4))
	for key in ["font_color","font_focus_color"]:
		b.add_theme_color_override(key, CREAM if active else INK)
	for key in ["font_hover_color","font_pressed_color","font_hover_pressed_color"]:
		b.add_theme_color_override(key,CREAM)
	b.add_theme_color_override("font_disabled_color",Color("8c7451"))


func rule(parent: Control, x: int, y: int, w: int) -> void:
	var line := ColorRect.new()
	line.position = Vector2(x, y)
	line.size = Vector2(w,1)
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.color = RULE
	parent.add_child(line)


func photo(parent: Control, texture: Texture2D, bounds: Rect2) -> TextureRect:
	var texture_rect := TextureRect.new()
	texture_rect.texture = texture
	texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	texture_rect.position = bounds.position
	texture_rect.size = bounds.size
	texture_rect.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(texture_rect)
	return texture_rect


func open() -> void:
	var location: String = records.location()
	status.text = "—  游 戏 设 置  —" if location == "title" else "—  游 戏 暂 停  —"
	resume.text = "返回游戏" if location == "title" else "继续游戏"
	nav[5].disabled = location == "title"
	help_tab = 1 if location == "exam" else 0
	select(0)
	resume.grab_focus()


func select(index: int) -> void:
	selected = index
	for i in nav.size():
		var item := nav[i]
		item.text = ("  ◆   " if i == index else "  ◇   ") + NAV[i]
		item.add_theme_stylebox_override("normal",box(GOLD if i == index else Color.TRANSPARENT))
		item.add_theme_stylebox_override("hover",box(Color("efc886") if i == index else Color("33594b")))
		item.add_theme_stylebox_override("focus",box(Color.TRANSPARENT,GOLD,1))
		item.add_theme_stylebox_override("disabled",StyleBoxEmpty.new())
		item.add_theme_color_override("font_disabled_color",Color("a4b6a7"))
		for key in ["font_color","font_focus_color","font_hover_color"]:
			item.add_theme_color_override(key,INK if i == index else CREAM)
	match index:
		0: show_controls(help_tab)
		1: show_chapters()
		2: show_saves()
		3: show_options()
		4: confirm("开始新游戏", "从第六日深夜重新开始林默的故事。", "重新开始", records.travel.bind({"kind":"dorm"}), 0)
		5: confirm("返回标题", "结束当前游玩，回到游戏标题画面。", "返回标题", records.travel.bind({"kind":"title"}), 4)


func clear_page(title: String, note: String) -> void:
	confirming = false
	config_page = false
	heading.text = title
	footer.text = note
	footer.add_theme_color_override("font_color", SUB)
	for item in page.get_children():
		page.remove_child(item)
		item.queue_free()


func notice(message: String) -> void:
	footer.text = message
	footer.add_theme_color_override("font_color", BRICK)


func show_controls(index: int) -> void:
	help_tab = index
	clear_page("操作说明", Manual.HINTS[index])
	for i in Manual.TABS.size():
		var b := action(page,Manual.TABS[i],Rect2(186*i,3,175,40),show_controls.bind(i),18)
		b.name = "Help%d" % i
		button_colors(b, index == i)
	for i in Manual.ROWS[index].size():
		var row: Array = Manual.ROWS[index][i]
		var top: int = 57 + 54*i
		var key := words(page,row[0],Rect2(0,top+6,131,35),16,CREAM,true)
		key.add_theme_stylebox_override("normal",box(COVER,Color("967345"),1,5))
		words(page,row[1],Rect2(147,top,398,46),17,INK)
		if i < 5:
			rule(page,0,top+50,548)


func show_chapters() -> void:
	clear_page("选择章节","已抵达的关卡保留入场数值。未抵达的关卡可独立试跑。")
	for i in records.CHAPTERS.size():
		var record: Dictionary = records.chapter(i)
		var blocked := record.is_empty()
		var rect := Rect2((i % 2)*280, floori(i/2.0)*126,268,116)
		var b := action(page,"",rect,choose_chapter.bind(i,record))
		b.name = "Chapter%d" % i
		b.disabled = blocked
		b.tooltip_text = "完成考核后开放" if blocked else "前往" + records.CHAPTERS[i]
		var thumb := photo(b,PHOTOS[i],Rect2(4,4,260,70))
		if i == 2:
			for j in 3:
				var bottle := UI.image(b,["milk_raw","milk_plain","milk_egg"][j],Rect2(56+52*j,7,49,64))
				bottle.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if blocked:
			thumb.modulate = Color("7b7468")
		var number := words(b, "%02d" % (i+1),Rect2(4,4,41,26),16,CREAM,true)
		number.add_theme_stylebox_override("normal",box(COVER,Color.TRANSPARENT,0,0))
		var lab := words(b,records.CHAPTERS[i],Rect2(15,75,190,38),18,INK)
		var tag := "待解锁" if blocked else ("试跑" if i in [3,4] and not record.has("time") else "进入")
		var more := words(b,tag,Rect2(192,75,72,38),15,BRICK,true)
		b.mouse_entered.connect(func():
			lab.add_theme_color_override("font_color", CREAM)
			more.add_theme_color_override("font_color", GOLD))
		b.mouse_exited.connect(func():
			lab.add_theme_color_override("font_color", INK)
			more.add_theme_color_override("font_color", BRICK))


func choose_chapter(index: int, record: Dictionary) -> void:
	var detail := "从这一段的开头重新进入。"
	if record.has("time"):
		detail = "回到最近一次抵达这里的状态。"
	elif index in [3,4]:
		detail = "独立试跑从 %d 评优分、15 皮质醇开始。" % record.data.score
	confirm(records.CHAPTERS[index], detail, "进入章节", records.travel.bind(record), index)


func save_photo(record: Dictionary) -> int:
	match record.kind:
		"dorm": return 0 if record.data.get("phase") == "intro" else 1
		"exam": return 1 + clampi(int(record.data.phase),1,3)
		_: return 5


func show_saves() -> void:
	var title: bool = records.location() == "title"
	clear_page("存档与读档", "在标题画面可读取已有存档。进入游戏后即可保存。" if title else "进度保存在本机。读取或覆盖存档前会再次确认。")
	for i in range(1,4):
		var y := 10 + (i-1)*126
		var record: Dictionary = records.slot(i)
		var used: bool = records.slot_exists(i)
		var available := not record.is_empty()
		if available:
			photo(page,PHOTOS[save_photo(record)],Rect2(0,y+5,112,83))
		else:
			var image_panel := words(page,"—",Rect2(0,y+5,112,83),24,SUB,true)
			image_panel.add_theme_stylebox_override("normal",box(Color("b69a622c"),RULE,1))
		var badge := words(page,"%02d" % i,Rect2(0,y+5,36,26),15,CREAM,true)
		badge.add_theme_stylebox_override("normal",box(COVER,Color.TRANSPARENT,0,0))
		var name_label := words(page,"",Rect2(127,y+10,245,34),18,INK)
		name_label.text = records.describe(record) if available else ("存档无法读取" if used else "空存档位")
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var time_text := str(record.time).left(16) if available else ("文件损坏或版本不匹配" if used else "尚无记录")
		words(page,time_text,Rect2(127,y+46,241,34),16,SUB)
		var save := action(page,"覆盖" if used else "存档",Rect2(378,y+24,78,43),request_save.bind(i))
		save.name = "Save%d" % i
		save.disabled = title
		var read := action(page,"读取",Rect2(466,y+24,80,43),request_load.bind(i))
		read.name = "Load%d" % i
		button_colors(read,true)
		read.disabled = not available
		if i < 3:
			rule(page,0,y+108,548)


func request_save(index: int) -> void:
	if records.slot_exists(index):
		confirm("覆盖存档 %02d" % index, "这个位置的旧记录将被当前进度替换。", "确认覆盖", save.bind(index), save_photo(records.snapshot()))
	else:
		save(index)


func save(index: int) -> void:
	var ok: bool = records.save_slot(index)
	show_saves()
	notice("已保存到存档 %02d  ·  %s" % [index,Time.get_time_string_from_system()] if ok else records.message)


func request_load(index: int) -> void:
	var record: Dictionary = records.slot(index)
	if record.is_empty():
		notice("这份记录已无法读取。")
		return
	confirm("读取存档 %02d" % index, records.describe(record) + "   /   " + str(record.time).left(16), "确认读取", records.travel.bind(record), save_photo(record))


func confirm(title: String, detail: String, verb: String, callback: Callable, picture: int) -> void:
	clear_page(title, "Esc 取消本次操作")
	confirming = true
	photo(page,PHOTOS[picture],Rect2(0,1,548,167))
	words(page,detail,Rect2(0,183,548,41),21,COVER,true)
	var warning := "未保存的进度会丢失。已有存档会保留。"
	if verb == "确认覆盖":
		warning = "覆盖后无法撤销。"
	elif records.location() == "title":
		warning = "已有存档会保留。"
	words(page,warning,Rect2(0,226,548,37),17,BRICK,true)
	var cancel := action(page,"取消",Rect2(49,297,207,51),cancel_confirmation,20)
	cancel.name = "Cancel"
	cancel.grab_focus()
	var yes := action(page,verb,Rect2(289,297,207,51),callback,20)
	yes.name = "Confirm"
	button_colors(yes,true)


func cancel_confirmation() -> void:
	select(selected if selected < 4 else 0)
	nav[selected].grab_focus()


func show_options() -> void:
	clear_page("声音与显示","设置自动保存在本机。按 F11 或 Alt + Enter 可随时切换全屏。")
	config_page = true
	words(page,"游戏音量",Rect2(0,14,208,40),21,COVER)
	var value := words(page,"%d%%" % host.volume,Rect2(422,14,126,40),22,BRICK)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var slider := HSlider.new()
	slider.name = "Volume"
	slider.position = Vector2(4,66)
	slider.size = Vector2(540,38)
	slider.max_value = 100
	slider.step = 1
	slider.value = host.volume
	var track := box(Color("cfb482"),Color("997448"),1,5)
	var fill := box(COVER,Color("265748"),1,5)
	for style in [track,fill]:
		style.content_margin_top = 5
		style.content_margin_bottom = 5
	slider.add_theme_stylebox_override("slider",track)
	slider.add_theme_stylebox_override("grabber_area",fill)
	slider.add_theme_stylebox_override("grabber_area_highlight",fill)
	slider.value_changed.connect(func(amount: float):
		value.text = "%d%%" % roundi(amount)
		host.apply_volume(amount))
	page.add_child(slider)
	rule(page,0,131,548)
	words(page,"显示模式",Rect2(0,150,180,46),21,COVER)
	screen_button = action(page,"",Rect2(324,149,222,46),host.owner_state.toggle_fullscreen,18)
	screen_button.name = "DisplayMode"
	sync_display()
	rule(page,0,218,548)
	words(page,"快捷键",Rect2(0,238,178,39),19,SUB)
	words(page,"Esc",Rect2(1,286,176,36),19,INK)
	words(page,"暂停或继续游戏",Rect2(208,286,340,36),18,INK)
	words(page,"F11 / Alt + Enter",Rect2(1,330,201,36),19,INK)
	words(page,"切换全屏与窗口",Rect2(208,330,340,36),18,INK)


func sync_display() -> void:
	if config_page and is_instance_valid(screen_button):
		screen_button.text = "全屏  ·  切为窗口" if host.is_fullscreen() else "窗口  ·  切为全屏"
