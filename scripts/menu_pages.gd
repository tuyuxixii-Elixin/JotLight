extends "res://scripts/menu_book.gd"

const UI = preload("res://scripts/game_ui.gd")
const Manual = preload("res://scripts/key_manual.gd")
const Paper = preload("res://scripts/rule_paper.gd")
const NAV := ["操作说明", "选择章节", "存档与读档", "声音与显示", "开始新游戏", "返回标题"]
const CREAM := Color("fff0cf")
const SUB := Color("715333")
const RULE := Color("a17e4b88")
const PHOTOS := [
	preload("res://assets/ui/title_059.png"), preload("res://assets/feishu/sc_shed.png"),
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
var confirm_from_title := false
var screen_button: Button
var config_page := false
var debug_open := false
var rule_index := 0


func _ready() -> void:
	records = host.records
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	UI.image(self,"title",Rect2(27,20,226,76))
	status = words(self,"",Rect2(28,91,224,28),17,GOLD,true)
	for i in NAV.size():
		var item := action(self, NAV[i], Rect2(29,140 + i * 49,221,44), select.bind(i), 20)
		item.name = ["Controls", "Chapters", "Saves", "Options", "NewGame", "Title"][i]
		item.alignment = HORIZONTAL_ALIGNMENT_CENTER
		nav.append(item)
	resume = action(self,"继续游戏",Rect2(31,460,218,58),host.dismiss,22)
	resume.name = "Resume"
	UI.skin(resume)
	resume.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, GOLD, 1, 22))
	words(self,"ESC   合上手册",Rect2(31,514,218,24),14,Color("d7c8a8"),true)
	# 页眉、内容和页脚共用纸面中线，牧场名和编号分列左右。
	heading = words(self, "", Rect2(448,26,324,54),33,COVER,true)
	heading.add_theme_font_override("font",UI.DOT_MATRIX_FONT)
	words(self, "059",Rect2(849,13,42,43),18,CREAM,true)
	words(self, "丰 饶 牧 场",Rect2(336,37,110,30),16,SUB,true)
	rule(self,336,83,548)
	rule(self,336,87,548)
	rule(self,336,486,548)
	footer = words(self,"",Rect2(336,491,548,38),16,SUB,true)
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
	resume.text = "合上手册" if location == "title" else "继续游戏"
	nav[5].disabled = location == "title"
	rule_index = unlocked_rules()
	help_tab = 1 if location == "exam" else 0
	select(0)
	resume.grab_focus()


func select(index: int) -> void:
	selected = index
	for i in nav.size():
		var item := nav[i]
		item.text = "◆   %s   ◆" % NAV[i] if i == index else NAV[i]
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
	confirm_from_title = false
	config_page = false
	debug_open = false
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
	clear_page("操作说明", Manual.HINTS[index] if index < 3 else "点击纸张可放大查看。旧条款在后续轮次继续生效。")
	for i in Manual.TABS.size():
		var b := action(page,Manual.TABS[i],Rect2(139*i,3,131,40),show_controls.bind(i),18)
		b.name = "Help%d" % i
		button_colors(b, index == i)
	if index == 3:
		show_rules()
		return
	for i in Manual.ROWS[index].size():
		var row: Array = Manual.ROWS[index][i]
		var top: int = 57 + 54*i
		var key := words(page,row[0],Rect2(0,top+6,131,35),16,CREAM,true)
		key.add_theme_stylebox_override("normal",box(COVER,Color("967345"),1,5))
		words(page,row[1],Rect2(147,top,398,46),17,INK)
		if i < 5:
			rule(page,0,top+50,548)


func unlocked_rules() -> int:
	match records.location():
		"exam": return clampi(int(records.target().current_phase),1,3)
		"ending": return 3
		"dorm": return 1 if records.target().phase == "door_wait" else 0
	return 0


func show_rules() -> void:
	var unlocked := unlocked_rules()
	rule_index = clampi(rule_index,0,unlocked)
	var zoom := action(page,"",Rect2(0,56,229,317),host.enlarge.bind(rule_index))
	zoom.name = "PaperZoom"
	for key in ["normal","hover","pressed"]:
		zoom.add_theme_stylebox_override(key,StyleBoxEmpty.new())
	Paper.place(zoom, Rect2(0,0,229,317),rule_index)
	zoom.tooltip_text = "放大原件"
	for i in 4:
		var title: String = ["序章","第一轮","第二轮","第三轮"][i] + "    " + Paper.CAPTIONS[i]
		if i > unlocked:
			title = ["","第一轮","第二轮","第三轮"][i] + "    尚未公示"
		var pick := action(page,title,Rect2(248,60+i*51,299,43),turn_rule.bind(i),17)
		pick.name = "Rule%d" % i
		button_colors(pick, i == rule_index)
		pick.disabled = i > unlocked
	var effect := words(page,Paper.EFFECTS[rule_index],Rect2(248,268,299,99),17,BRICK,true)
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	effect.add_theme_constant_override("line_spacing",3)


func turn_rule(idx: int) -> void:
	rule_index = idx
	show_controls(3)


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
		var lab := words(b,records.CHAPTERS[i],Rect2(4,75,188,38),18,INK,true)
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
		detail = "独立试跑从 %d 预估分、15 皮质醇开始。" % record.data.score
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
	if confirm_from_title:
		host.dismiss()
		return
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
	words(page,"减弱闪烁",Rect2(0,232,207,45),21,COVER)
	var flash := action(page,"已开启" if host.owner_state.reduce_flashes else "已关闭",Rect2(324,232,222,46),toggle_effects,18)
	flash.name = "ReduceFlashes"
	button_colors(flash,host.owner_state.reduce_flashes)
	words(page,"减轻高压警示和结局闪光，保留操作提示。",Rect2(0,292,548,38),17,SUB,true)
	words(page,"Esc   暂停或继续",Rect2(0,334,548,32),16,SUB,true)


func toggle_effects() -> void:
	host.owner_state.reduce_flashes = not host.owner_state.reduce_flashes
	if records.location() == "exam":
		records.target().update_warning()
	elif records.location() == "ending":
		records.target().art.reduce_flashes = host.owner_state.reduce_flashes
	records.settings.set_value("game","reduce_flashes",host.owner_state.reduce_flashes)
	host.save_preferences()
	show_options()


func sync_display() -> void:
	if config_page and is_instance_valid(screen_button):
		screen_button.text = "全屏  ·  切为窗口" if host.is_fullscreen() else "窗口  ·  切为全屏"



# 只在编辑器运行时由暂停菜单挂载，发行包里没有入口或快捷键。
const Jump = preload("res://scripts/review_jump.gd")
var section := 1
var checkpoint := 0
var edit_values := []
var use_rhythm := true


func show_debug() -> void:
	var here := records.location() as String
	var target = records.target()
	section = 1
	checkpoint = 0
	match here:
		"exam":
			section = [4,6,8][target.current_phase - 1]
			if target.phase_running: checkpoint = 1
		"dorm":
			if target.phase == "intro": checkpoint = 8+clampi(target.index,0,9)
			if target.phase == "exit":
				section = 2 if target.index == 0 else 3
				checkpoint = 0 if section == 2 else target.index - 1
			if target.phase == "door_wait":
				section = 3
				checkpoint = 5
		"ending":
			for i in Jump.END_KEYS.size():
				if target.stage in Jump.END_KEYS[i]:
					section = 9+i
					checkpoint = Jump.END_KEYS[i].find(target.stage)
					break
	choose_point(section,checkpoint)
	if here == "exam" and target.phase_running:
		use_rhythm = target.order_manager.rhythm
		for i in 4:
			edit_values[i].value = [ceili(target.level_time_left()),target.level_delivered,target.score,target.cortisol][i]


func choose_point(s: int, step := 0) -> void:
	section = s
	checkpoint = posmod(step,Jump.POINTS[s].size())
	clear_page("场次跳转","仅联调版可用。跳转会替换当前进度，已有存档保留。")
	debug_open = true
	edit_values.clear()
	for i in 14:
		var b := action(page,"S%02d\n%s" % [i+1,Jump.SCENES[i]],Rect2(79*(i%7),floori(i/7.0)*64,74,59),choose_point.bind(i+1,0),15)
		b.name = "S%02d" % (i+1)
		button_colors(b, s == i+1)
	rule(page,0,137,548)
	action(page,"‹",Rect2(0,151,47,42),choose_point.bind(s,checkpoint-1),27)
	action(page,"›",Rect2(500,151,47,42),choose_point.bind(s,checkpoint+1),27)
	var list := OptionButton.new()
	list.name = "Point"
	list.position = Vector2(55,151)
	list.size = Vector2(437,42)
	list.alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_theme_font_size_override("font_size",19)
	list.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for j in Jump.POINTS[s].size():
		list.add_item("%02d / %02d     %s" % [j+1,Jump.POINTS[s].size(),Jump.POINTS[s][j]])
	list.select(checkpoint)
	button_colors(list,true)
	list.item_selected.connect(func(idx): choose_point(s,idx))
	page.add_child(list)
	var initial := Jump.defaults(s,checkpoint)
	var p := Jump.phase_for(s)-1
	var playing := s in [4,6,8] and (checkpoint == 1 or (s==8 and checkpoint == 4))
	var ending := s in [5,7] or (s in [4,6,8] and checkpoint == 2) or (s==8 and checkpoint == 3)
	var allowed := [playing,playing or ending,s>=4 and s<=9,s>=4 and s<=9]
	for i in 4:
		var field := ["剩余秒数","有效交付","累计预估分","皮质醇"][i] as String
		var x := 139*i
		var enabled: bool = allowed[i] and (i<2 or playing or ending or s==9 or checkpoint==0)
		words(page,field,Rect2(x,209,130,30),16,COVER if enabled else SUB,true)
		var box_input := SpinBox.new()
		box_input.name = "Number%d" % i
		box_input.position = Vector2(x,243)
		box_input.size = Vector2(130,40)
		box_input.min_value = 1 if i == 0 else 0
		box_input.max_value = [Jump.TIMES[p],Jump.TOTALS[p],100,99][i]
		box_input.value = initial[i]
		box_input.editable = enabled
		var line := box_input.get_line_edit()
		line.add_theme_font_size_override("font_size",19)
		line.add_theme_color_override("font_color",INK)
		line.add_theme_color_override("font_uneditable_color",Color("8c7c62"))
		line.add_theme_stylebox_override("normal",box(CREAM,Color("b18b51"),1))
		line.add_theme_stylebox_override("read_only",box(Color("e0cba6"),RULE,1))
		line.alignment = HORIZONTAL_ALIGNMENT_CENTER
		page.add_child(box_input)
		edit_values.append(box_input)
	var rhythm := action(page,"节奏加工" if use_rhythm else "经典加工",Rect2(0,309,135,46),toggle_game_mode,16)
	rhythm.name = "Mode"
	rhythm.disabled = s not in [4,5,6,7,8]
	var go := action(page,"跳至 S%02d" % s,Rect2(298,307,249,50),travel_debug,20)
	go.name = "Jump"
	button_colors(go,true)
	action(page,"恢复默认",Rect2(148,309,135,46),choose_point.bind(s,checkpoint),16)


func toggle_game_mode() -> void:
	use_rhythm = not use_rhythm
	page.get_node("Mode").text = "节奏加工" if use_rhythm else "经典加工"


func travel_debug() -> void:
	var data := []
	for entry in edit_values:
		entry.apply()
		data.append(int(entry.value))
	var destination := Jump.record(section,checkpoint,data,use_rhythm)
	destination["review_jump"] = true
	records.travel(destination)
