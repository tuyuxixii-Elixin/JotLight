extends Control

const UI = preload("res://scripts/game_ui.gd")
const Props = preload("res://scripts/props.gd")
const DialogueView = preload("res://scripts/dialogue_view.gd")
const WHITE_BACKGROUND_SHADER = preload("res://assets/props/prop_white_background.gdshader")
const DormLock = preload("res://scripts/dorm_lock.gd")
const ClueArt = preload("res://scripts/dorm_clue_art.gd")
const Entrance = preload("res://scripts/workroom_entrance.gd")
const CRATE_COMBINATION := "059"
const PICTURES := {
	"letter":"letter_front", "back":"letter_back", "rules":"rules",
	"bed":"wool", "locker":"uvlamp", "lamp":"uvlamp", "crate":"crate_close",
	"opened":"crate_open", "record":"note_book_front", "record_back":"note_book_back",
	"leave":"bell", "feed":"feed"
}
const PAPER_PAGES := ["letter", "back", "rules", "record", "record_back"]
const PAPER_ART := Rect2(405,31,470,425)
const ITEM_ART := Rect2(74,107,345,503)
const LETTER_INK := Rect2(514,167,252,59)
var exhibit: TextureRect
var item_frame: Control
var paper_glow: TextureRect
var paper_footer: TextureRect
var back_button: Button
var white_background_material := ShaderMaterial.new()
var crossed_out: Control
const Art = preload("res://scripts/shed_art.gd")
const Strip = preload("res://scripts/uv_strip.gd")
# 飞书第七章《丰饶牧场守则》。边角的观察文字不计入守则。
const RULES := [
	"每日产出品按分数定级。85 分及以上，录入《卓越培养名录》；低于 60 分，须于 24 小时内前往复检室。连续三日低于 60 分，予以清退。",
	"休息须在休息垫5秒才是有效休息",
	"禁止触碰绿色的物体。",
	"广播呼叫本人编号时，须立即前往复检室；未被呼叫者，不得前往。",
	"定级以主机显示为准，不接受复核。"
]
const SECRETS := {"letter":"转入标准化处理", "crate":"丨丨丨　丨丨丨　丨丨丨"}
const HINTS := {"letter":"原来还有一句「转入标准化处理」。暖棚的事，是真的吗？", "crate":"紫光下露出了对位线和一排刻痕。按维修签的顺序试试。"}
@export_group("对话立绘")
@export var goat_portrait: Texture2D
@export var aze_portrait: Texture2D
@onready var portrait: TextureRect = $Portrait
@onready var bucket: Button = $Bucket
@onready var state = get_node("/root/RunState")
@onready var next: Button = $EnterButton
@onready var words: Label = $DialogueLabel
var art = Art.new()
var strip = Strip.new()
var phase := "intro"
var index := 0
var page := ""
var found := {}
var coverage := {"letter":{}, "crate":{}}
var has_lamp := false
var grass_hint := false
var spots := []
var status: Label
var inventory: Label
var skip: Button
var overlay: ColorRect
var title: Label
var body: Label
var hint: Label
var action: Button
var dial := DormLock.new()
var clue_art := ClueArt.new()
var has_room_key := false
var lamp: Button
var rules_read := false
var lamp_on := false
var bucket_home: Vector2
var leaving := false
var dragging := false
var drag_anchor := Vector2.ZERO
const Reel = preload("res://scripts/prologue_reel.gd")
const INTRO = Reel.INTRO
const EXIT = Reel.EXIT
const Audio = preload("res://scripts/game_audio.gd")
const NARRATION := {
	"paper": "linmo_02", "friend": "aze_27", "grass": "aze_28",
	"anger": "linmo_03", "silence": "linmo_03", "promise": "aze_29",
	"empty": "linmo_19", "passage": "linmo_05", "hand": "linmo_06",
	"note": "linmo_07",
}
const Sound = preload("res://scripts/prologue_sound.gd")
const GoatVoice = preload("res://scripts/goat_voice.gd")
var sound := Sound.new()
var voice := GoatVoice.new()
var reel := Reel.new()
var elapsed := 0.0
var clock := 0.0
var paused_story := false
var pause_btn: Button
var gate_caption: Label
var workroom_handle: Button
var door_prompt: Label
var dialogue := DialogueView.new()
var header: ColorRect
var idle := 0.0
var warned := false
var warning_left := 0.0
var shot_tween: Tween
var inspect_tween: Tween
var hovered_prop: Button
var keyboard_focus := false

func place(node: Control, area: Rect2, parent: Node = self):
	parent.add_child(node)
	node.position = area.position
	node.size = area.size
	return node

func label_at(area, font_size, color, parent = self) -> Label:
	var l: Label = place(Label.new(), area, parent)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size",font_size)
	l.add_theme_color_override("font_color",Color(color))
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func skin(fill: String, edge: String) -> StyleBoxFlat:
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(fill)
	panel.border_color = Color(edge)
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(5)
	return panel

func style(b: Button, accent := false):
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",18)
	b.add_theme_color_override("font_color", Color("ffe6b4") if accent else Color("f2e8cf"))
	b.add_theme_stylebox_override("normal",skin("332719ec" if accent else "131b19dd","ae8553" if accent else "7a795e"))
	b.add_theme_stylebox_override("hover",skin("50432a","ecc985"))
	b.add_theme_stylebox_override("pressed",skin("392c1c","ebbf72"))
	b.add_theme_stylebox_override("focus",skin("00000000","d8b26e"))

func make_button(area, caption, callback, parent = self) -> Button:
	var b: Button = place(Button.new(), area, parent)
	b.text = caption
	style(b)
	b.pressed.connect(callback)
	return b

func band(area: Rect2, tint: String, parent = self) -> ColorRect:
	var c: ColorRect = place(ColorRect.new(),area,parent)
	c.color = Color(tint)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func _ready():
	mouse_filter = MOUSE_FILTER_IGNORE
	state.reset_run()
	state.cortisol = 0
	add_child(sound)
	add_child(voice)
	$Background.hide()
	portrait.hide()
	place(art,Rect2(0,0,1280,720))
	art.mouse_filter = MOUSE_FILTER_IGNORE
	move_child(art,0)
	place(reel,Rect2(0,0,1280,720))
	reel.aze = aze_portrait
	reel.room_art = art
	reel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header = band(Rect2(0,0,1280,65),"0c1413e5")
	dialogue.words = words
	dialogue.position = DialogueView.BOUNDS.position
	dialogue.size = DialogueView.BOUNDS.size
	add_child(dialogue)
	status = label_at(Rect2(35,10,376,46),19,"efd39d")
	inventory = label_at(Rect2(416,10,508,46),16,"c4d6c7")
	inventory.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gate_caption = label_at(Rect2(375,618,530,58),26,"ffdda3")
	gate_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gate_caption.add_theme_stylebox_override("normal",skin("171c18ed","ccaa70"))
	gate_caption.text = "特邀终审  ·  凭铃通行"
	status.add_theme_color_override("font_outline_color",Color("121411bf"))
	status.add_theme_constant_override("outline_size",5)
	move_child(next,-1)
	next.position = Vector2(1060,17)
	next.size = Vector2(137,40)
	style(next)
	next.pressed.connect(advance)
	skip = make_button(Rect2(738,17,144,40),"跳过回忆",explore)
	pause_btn = make_button(Rect2(894,17,153,40),"暂停  ·  P",toggle_pause)
	next.tooltip_text = "也可按空格或左键点击画面"
	workroom_handle = place(Button.new(), Reel.HANDLE_BOUNDS)
	workroom_handle.name = "WorkroomHandle"
	workroom_handle.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	workroom_handle.focus_mode = FOCUS_NONE
	for variant in ["normal","hover","pressed","focus","disabled"]:
		workroom_handle.add_theme_stylebox_override(variant,StyleBoxEmpty.new())
	workroom_handle.mouse_entered.connect(reel.set_handle_highlight.bind(true))
	workroom_handle.mouse_exited.connect(reel.set_handle_highlight.bind(false))
	workroom_handle.pressed.connect(leave_room)
	workroom_handle.hide()
	door_prompt = label_at(Rect2(490,625,300,47),20,"f2e8cf")
	door_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	door_prompt.add_theme_stylebox_override("normal",skin("131b19dd","7a795e"))
	door_prompt.hide()
	setup_spot($BedButton,bed)
	setup_spot($DeskButton,letter)
	setup_spot($CabinetButton,locker)
	setup_spot($BoxButton,crate)
	setup_spot($DoorButton,door)
	setup_spot($RulesButton,rules)
	setup_spot($GrassButton,grass)
	$GrassButton.mouse_entered.connect(grass_hover)
	bucket_home = bucket.position
	setup_spot(bucket)
	bucket.mouse_default_cursor_shape = CURSOR_DRAG
	bucket.gui_input.connect(drag_bucket)
	_build_overlay()
	lamp = make_button(Rect2(1000,10,196,45),"紫光灯   ·   关",toggle_lamp)
	Props.put(lamp,"uvlamp",Rect2(-64,0,59,45))
	get_window().mouse_exited.connect(func(): hovered_prop = null)
	get_viewport().size_changed.connect(center_stage)
	center_stage()
	narrate()

func center_stage():
	position = ((get_viewport_rect().size-Vector2(1280,720))*0.5).round().max(Vector2.ZERO)

func _notification(what: int) -> void:
	if not is_node_ready(): return
	# Godot 会随场景树恢复声道。设置手册关闭后仍要尊重分镜自己的 P 暂停。
	if what == NOTIFICATION_UNPAUSED and paused_story:
		apply_story_audio_pause.call_deferred()
	# 菜单可能接走松开鼠标的事件，恢复时不要让料桶或紫光灯粘着鼠标走。
	if what != NOTIFICATION_PAUSED: return
	hovered_prop = null
	if dragging:
		dragging = false
		art.grabbing = false
		bucket.position = bucket_home
		art.bucket_x = bucket_home.x
		art.queue_redraw()
	if strip.held:
		strip.held = false
		strip.queue_redraw()

func _input(event):
	if state.menu_blocks_input(event): return
	if phase == "room":
		if event is InputEventMouse:
			keyboard_focus = false
			hovered_prop = prop_at(event.position) if not overlay.visible else null
		elif event is InputEventKey and event.pressed and event.keycode in [KEY_TAB, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
			keyboard_focus = true
	if leaving or phase not in ["intro","exit","door_wait"]: return
	if not event is InputEventKey or not event.pressed or event.echo: return
	if event.keycode == KEY_SPACE:
		get_viewport().set_input_as_handled()
		if phase == "door_wait": leave_room()
		else: advance()
	elif (event.keycode == KEY_P or (event.keycode == KEY_ESCAPE and paused_story)) and phase != "door_wait":
		get_viewport().set_input_as_handled()
		toggle_pause()

func _unhandled_input(event: InputEvent) -> void:
	if state.menu_blocks_input(event): return
	if leaving or phase not in ["intro", "exit"]: return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if not Rect2(global_position, Vector2(1280, 720)).has_point(event.position): return
		get_viewport().set_input_as_handled()
		advance()

func toggle_pause():
	paused_story = not paused_story
	pause_btn.text = "播放  ·  P" if paused_story else "暂停  ·  P"
	apply_story_audio_pause()

func apply_story_audio_pause() -> void:
	if not is_inside_tree(): return
	var pause_audio := paused_story or get_tree().paused
	sound.pause_story(pause_audio)
	voice.stream_paused = pause_audio
	state.soundtrack.dialogue_paused = paused_story

func narrate(play_cue := true, keep_morning_voice := false):
	for b in spots: b.hide()
	art.hide()
	header.hide()
	lamp.hide()
	reel.show()
	inventory.hide()
	pause_btn.show()
	next.show()
	skip.visible = phase == "intro"
	var line = (INTRO if phase == "intro" else EXIT)[index]
	var id: String = line[1]
	if phase == "intro" and index < 6:
		state.soundtrack.start("memory", true, 1.0)
	elif id == "gone":
		state.soundtrack.stop(0.8)
	elif id in ["dawn", "threshold"]:
		state.soundtrack.stop()
	clock = 0.0
	reel.frame(id,clock,line[0],elapsed)
	dialogue.set_speaker(line[2])
	words.text = line[3]
	dialogue.visible = not words.text.is_empty()
	status.text = "丰饶牧场    /    第六日 · 深夜" if phase == "intro" and index < 7 else "丰饶牧场    /    第七日 · 059"
	gate_caption.visible = id == "gate"
	skip.text = "开始探索" if index >= 7 else "跳过回忆"
	next.text = "下一幕 · 空格" if id != "note" else "走近房门"
	words.modulate.a = 0.0
	if not play_cue: return
	if not keep_morning_voice: voice.stop()
	if NARRATION.has(id):
		if not keep_morning_voice:
			voice.speak(NARRATION[id], INTRO[3][0] if id == "silence" else 0.0)
	match id:
		"anger": sound.cue("breath",-21)
		"gone":
			sound.cue("bell_night",-6)
			sound.cue("door_departure",-8)
		"dawn":
			sound.morning()
			voice.speak("morning")
		"sun":
			if not keep_morning_voice:
				voice.speak("morning", Reel.MORNING_SECOND_LINE)
		"passage": sound.hall()
		"gate": sound.cue("bell",-16)
		"entry": voice.speak("workroom_call")
		"watch": sound.cue("watch",-10)
		"answer": voice.speak("two_procedures")

func story_line_duration(line: Array) -> float:
	var base: float = line[0]
	match line[1]:
		"dawn":
			if voice.duration_for("morning") > Reel.MORNING_SECOND_LINE:
				return Reel.MORNING_SECOND_LINE
		"sun": return maxf(base, voice.duration_for("morning") - Reel.MORNING_SECOND_LINE)
		"entry": return maxf(base, voice.duration_for("workroom_call"))
		"answer": return maxf(base, voice.duration_for("two_procedures"))
		"anger": return base
		"silence": return maxf(base, voice.duration_for("linmo_03") - INTRO[3][0])
	if NARRATION.has(line[1]):
		return maxf(base, voice.duration_for(NARRATION[line[1]]))
	return base

func draw_story_frame(line: Array, duration: float) -> void:
	# 配音决定停留时长，画面动作仍沿用原分镜进度和关键帧。
	var visual_clock := minf(clock / duration, 1.0) * float(line[0])
	reel.frame(line[1], visual_clock, line[0], elapsed + visual_clock)
	words.modulate.a = smoothstep(0.0, 0.27, clock)

func _process(delta):
	if leaving: return
	if phase in ["intro","exit"]:
		if paused_story:
			words.modulate.a = 1
			return
		var line: Array = (INTRO if phase == "intro" else EXIT)[index]
		var duration := story_line_duration(line)
		clock += delta
		draw_story_frame(line, duration)
		if clock >= duration: advance(true)
		return
	if phase != "room": return
	update_prop_focus(delta)
	if overlay.visible: return
	idle += delta
	if warning_left > 0:
		warning_left -= delta
		if warning_left <= 0:
			dialogue.set_speaker("林默")
			words.text = "要是能到 85，就能进终审——就能去找阿泽。"
	elif idle > 24:
		idle = 0
		if not state.has_wool: words.text = "阿泽的草铺上，有一撮白色的东西。"
		elif not art.cleared: words.text = "左边的柜门被挡住了。把料桶往右拖试试。"
		elif not has_lamp: words.text = "质检用的灯……还在左边的柜子里吗？"
		elif not found.has("letter"): words.text = "用紫光灯照照桌上的终审函。"
		elif not state.has_bell: words.text = "铁皮料箱上的黑漆下面，好像有一串数字。"
		else: words.text = "该出门了。"
	dialogue.visible = not words.text.is_empty()

func advance(automatic := false):
	if leaving or phase not in ["intro","exit"]: return
	var lines = INTRO if phase == "intro" else EXIT
	if paused_story: toggle_pause()
	var keep_morning_voice: bool = automatic and lines[index][1] in ["dawn","anger"]
	elapsed += lines[index][0]
	index += 1
	if index < lines.size():
		narrate(true, keep_morning_voice)
	elif phase == "intro":
		explore()
	else:
		wait_at_workroom_door()

func wait_at_workroom_door():
	voice.stop()
	phase = "door_wait"
	status.text = "丰饶牧场    /    第七日 · 059"
	skip.hide()
	gate_caption.hide()
	dialogue.hide()
	pause_btn.hide()
	next.hide()
	reel.set_handle_highlight(false)
	reel.frame("workshop_door",0.0,1.0,elapsed)
	door_prompt.text = "空格  ·  点击门把手"
	door_prompt.show()
	workroom_handle.show()

func leave_room():
	if phase != "door_wait" or leaving: return
	leaving = true
	workroom_handle.hide()
	door_prompt.hide()
	reel.set_handle_highlight(false)
	sound.cue("gate_open",-9)
	sound.fade()
	var entrance = Entrance.new()
	entrance.name = "WorkroomEntrance"
	entrance.source = self
	state.add_child(entrance)

func explore():
	if phase != "intro": return
	if paused_story: toggle_pause()
	voice.stop()
	phase = "room"
	state.soundtrack.start("dorm", true, 1.2)
	reel.hide()
	art.show()
	art.position = Vector2.ZERO
	art.pivot_offset = Vector2.ZERO
	art.scale = Vector2.ONE
	art.exploring = true
	art.modulate = Color("c8d6ce")
	sound.morning()
	gate_caption.hide()
	dialogue.show()
	header.show()
	inventory.show()
	skip.hide()
	next.hide()
	pause_btn.hide()
	for b in spots: b.show()
	words.modulate.a = 1.0
	dialogue.set_speaker("林默")
	words.text = "天亮了。阿泽一夜没回，草铺早凉了。他走得急，先在棚里四处找找看落了什么东西。"
	if not state.records.loading:
		voice.speak("linmo_04")
	refresh()

func setup_spot(b: Button, callback := Callable()):
	b.text = ""
	for mode in ["normal","hover","pressed","focus","disabled"]:
		b.add_theme_stylebox_override(mode, StyleBoxEmpty.new())
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.focus_mode = FOCUS_ALL if callback.is_valid() else FOCUS_NONE
	b.button_down.connect(func():
		if phase == "room" and not overlay.visible and (b != $GrassButton or (art.open and not art.bare)):
			art.set_prop_focus(b.name, 1.0, true)
	)
	if callback.is_valid(): b.pressed.connect(callback)
	spots.append(b)

func prop_at(point: Vector2) -> Button:
	# 与按钮的绘制顺序一致，料桶和守则优先于背后的柜门。
	for index in range(spots.size() - 1, -1, -1):
		var spot: Button = spots[index]
		if spot.is_visible_in_tree() and spot.get_global_rect().has_point(point):
			return spot
	return null

func update_prop_focus(delta: float) -> void:
	var target: Button = bucket if dragging else hovered_prop
	if keyboard_focus:
		var focused := get_viewport().gui_get_focus_owner()
		if focused in spots:
			target = focused as Button
	var active := not overlay.visible and is_instance_valid(target) and target.is_visible_in_tree()
	if target == $GrassButton and (not art.open or art.bare):
		active = false
	art.set_prop_focus(target.name if active else &"", delta, active and (target.button_pressed or dragging))

func _build_overlay():
	overlay = place(ColorRect.new(),Rect2(0,0,1280,720))
	overlay.color = Color("030e14ca")
	item_frame = place(Control.new(),Rect2(0,0,1280,720),overlay)
	item_frame.mouse_filter = MOUSE_FILTER_IGNORE
	band(Rect2(0,68,1280,580),"141d1aec",item_frame)
	band(Rect2(48,77,398,564),"10161488",item_frame)
	for area in [Rect2(59,89,376,1),Rect2(59,627,376,1),Rect2(59,89,1,539),Rect2(434,89,1,539)]:
		band(area,"ab8959",item_frame)
	for area in [Rect2(479,147,721,2), Rect2(479,460,721,1), Rect2(447,72,4,574)]:
		band(area,"96695280",item_frame)
	paper_glow = paper_light(Rect2(275,-38,730,550),true,Color("bda47044"))
	paper_footer = paper_light(Rect2(0,432,1280,288),false,Color("070d0cf4"))
	exhibit = Props.put(overlay,"rules",ITEM_ART)
	white_background_material.shader = WHITE_BACKGROUND_SHADER
	# 原画上的划线仍能读出答案，在玩家用灯之前将该行遮住。
	crossed_out = place(Control.new(),Rect2(514,174,100,21),overlay)
	crossed_out.scale = Vector2(0.88,0.88)
	crossed_out.mouse_filter = MOUSE_FILTER_IGNORE
	for i in 5:
		var stroke: ColorRect = place(ColorRect.new(),Rect2(i%3*2,2+i*3,96-i%2*5,5),crossed_out)
		stroke.color = Color("3d332d" if i%2 else "332a26")
		stroke.rotation = 0.045-i*0.009
		stroke.mouse_filter = MOUSE_FILTER_IGNORE
	title = label_at(Rect2(479,92,721,53),28,"f1cd8e",overlay)
	body = label_at(Rect2(479,152,721,212),21,"edebd9",overlay)
	body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	place(strip,Rect2(479,370,721,82),overlay)
	strip.clip_contents = true
	strip.revealed.connect(reveal)
	strip.progress.connect(show_progress)
	hint = label_at(Rect2(479,458,721,85),18,"cdbee8",overlay)
	action = make_button(Rect2(478,554,245,61),"",use_action,overlay)
	place(dial, Rect2(479,244,336,110), overlay)
	dial.hide()
	place(clue_art, ITEM_ART, overlay)
	clue_art.mouse_filter = MOUSE_FILTER_IGNORE
	clue_art.hide()
	back_button = make_button(Rect2(952,554,245,61),"返回宿舍",close,overlay)
	back_button.name = "Back"
	overlay.hide()

func paper_light(area: Rect2, radial: bool, tint: Color) -> TextureRect:
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([tint,Color(tint,0.0)] if radial else [Color(tint,0.0),tint])
	var texture := GradientTexture2D.new()
	texture.gradient = ramp
	texture.fill = GradientTexture2D.FILL_RADIAL if radial else GradientTexture2D.FILL_LINEAR
	texture.fill_from = Vector2(0.5,0.5) if radial else Vector2.ZERO
	texture.fill_to = Vector2(1.0,0.5) if radial else Vector2(0.0,0.76)
	var view := TextureRect.new()
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.texture = texture
	view.mouse_filter = MOUSE_FILTER_IGNORE
	return place(view,area,overlay)

func layout_inspection(is_paper: bool) -> void:
	item_frame.visible = not is_paper
	paper_glow.visible = is_paper
	paper_footer.visible = is_paper
	overlay.color = Color("060b0cc9") if is_paper else Color("030e14ca")
	var image_bounds := PAPER_ART if is_paper else ITEM_ART
	exhibit.position = image_bounds.position
	exhibit.size = image_bounds.size

	var is_rules := page == "rules"
	title.position = Vector2(145,450) if is_paper else Vector2(479,92)
	title.size = Vector2(990,34) if is_paper else Vector2(721,53)
	title.add_theme_font_size_override("font_size",23 if is_paper else 28)
	body.position = Vector2(54,484) if is_rules else (Vector2(113,490) if is_paper else Vector2(479,162))
	body.size = Vector2(1172,151) if is_rules else (Vector2(1054,106) if is_paper else Vector2(721,202))
	body.add_theme_font_size_override("font_size",18 if is_rules else (22 if is_paper else 21))
	body.add_theme_constant_override("line_spacing",3 if is_rules else 5)
	hint.position = Vector2(90,636 if is_rules else 606) if is_paper else Vector2(479,458)
	hint.size = Vector2(1100,34 if is_rules else 53) if is_paper else Vector2(721,85)
	for text_label in [title,body,hint]:
		text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if is_paper else HORIZONTAL_ALIGNMENT_LEFT
		text_label.add_theme_color_override("font_outline_color",Color("080c0b"))
		text_label.add_theme_constant_override("outline_size",4 if is_paper else 0)
	strip.position = LETTER_INK.position if is_paper else Vector2(479,370)
	strip.size = LETTER_INK.size if is_paper else Vector2(721,82)
	strip.on_paper = page == "letter"
	action.position = Vector2(528,674) if is_paper else Vector2(478,554)
	action.size = Vector2(224,38) if is_paper else Vector2(245,61)
	back_button.position = Vector2(1071,674) if is_paper else Vector2(952,554)
	back_button.size = Vector2(176,38) if is_paper else Vector2(245,61)
	back_button.text = "Esc  ·  收起" if is_paper else "返回宿舍"

func refresh():
	var n := int(state.has_wool) + int(found.has("letter")) + int(state.has_bell)
	state.cortisol = n * 5
	status.text = "第七日    /    059     ·     皮质醇  %d / 100" % state.cortisol
	var items := PackedStringArray()
	if state.has_wool: items.append("打绺的羊毛")
	if state.has_bell: items.append("旧铃铛 · 手抄记录")
	if has_room_key: items.append("钥匙")
	if state.ate_fodder: items.append("未评级草料")
	inventory.text = "随身    /    " + ("空" if items.is_empty() else "    ·    ".join(items))
	lamp.visible = has_lamp and (page.is_empty() or SECRETS.has(page) or page == "rules")
	lamp.text = "紫光灯   ·   " + ("开" if lamp_on else "关")
	lamp.modulate = Color("dbb4ff") if lamp_on else Color.WHITE
	bucket.visible = not art.cleared and not overlay.visible
	art.rule_glint = not rules_read and not art.ready_door
	art.wool = not state.has_wool
	art.ready_door = n == 3 and has_room_key
	if n == 3: art.rule_glint = false
	art.bare = state.ate_fodder
	art.open = state.has_bell
	art.light = has_lamp
	art.lamp_in_hand = lamp_on
	art.queue_redraw()

func toggle_lamp():
	idle = 0.0
	lamp_on = not lamp_on
	Audio.effect(self, "04_uv_on" if lamp_on else "04_uv_off")
	refresh()
	if not page.is_empty():
		update_light()
	elif warning_left <= 0:
		words.text = "光落在指尖，一片幽紫。" if lamp_on else "灯管暗了下去。"

func update_light():
	strip.hide()
	if page == "rules":
		hint.text = "纸边泛白了。信上的墨迹也能照出来吗？" if lamp_on else "纸角还剩两个褪色的小字「紫外」。"
		return
	if not SECRETS.has(page): return
	if page == "letter" and found.has(page) and not lamp_on:
		hint.text = HINTS[page]
		return
	if not has_lamp or (not lamp_on and not found.has(page)):
		hint.text = "墨迹底下有压痕，迎着光也看不清。" if page == "letter" else "黑漆下隐约透出几道压痕。"
		return
	strip.show()
	strip.prepare(SECRETS[page], coverage[page], found.has(page))
	if found.has(page):
		hint.text = HINTS[page]
	else:
		show_progress(floori(coverage[page].size() * 100.0 / Strip.CELLS))

func sheet(key, heading, content, footer = "", choice = ""):
	idle = 0
	var was_open := overlay.visible
	var previous := page
	if not state.records.loading:
		match key:
			"bed": Audio.effect(self, "02_straw")
			"locker": Audio.effect(self, "03_cabinet")
			"lamp": Audio.effect(self, "03_flashlight")
			"lock_note": Audio.effect(self, "01_paper_take")
			"back", "record_back": Audio.effect(self, "01_paper_flip")
			"letter":
				if previous == "back": Audio.effect(self, "01_paper_flip")
			"record":
				Audio.effect(self, "01_paper_flip" if previous == "record_back" else "01_paper_take")
	page = key
	if not was_open:
		var focus := Vector2(640,360)
		match key:
			"bed": focus = Vector2(310,330)
			"letter","back": focus = Vector2(765,220)
			"rules","leave": focus = Vector2(1050,170)
			"locker","lamp","lock_note": focus = Vector2(119,379)
			"crate","opened","feed","record","record_back": focus = Vector2(1110,446)
		art.pivot_offset = focus
		if shot_tween: shot_tween.kill()
		shot_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		shot_tween.tween_property(art,"scale",Vector2(1.16,1.16),0.33)
		overlay.modulate.a = 0
		shot_tween.tween_property(overlay,"modulate:a",1.0,0.26)
	title.text = ""
	body.text = ""
	hint.text = ""
	layout_inspection(key in PAPER_PAGES)
	if inspect_tween: inspect_tween.kill()
	exhibit.pivot_offset = exhibit.size*0.5
	exhibit.scale = Vector2(0.88,0.88)
	inspect_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	inspect_tween.tween_property(exhibit,"scale",Vector2.ONE,0.22)
	dialogue.hide()
	var custom_art: bool = key in ["lock_note", "leave"]
	clue_art.show_subject(key if custom_art or key == "crate" else "")
	exhibit.visible = not custom_art
	if not custom_art:
		exhibit.texture = Props.get_art(PICTURES[key])
	exhibit.material = white_background_material if key in ["crate","opened"] else null
	if key in ["letter","rules"]:
		inspect_tween.kill()
		exhibit.scale = Vector2.ONE
	crossed_out.visible = key == "letter" and not found.has("letter")
	for b in spots:
		b.hide()
	overlay.show()
	title.text = heading
	body.text = content
	hint.text = footer
	action.text = choice
	action.visible = choice != ""
	bucket.hide()
	dial.hide()
	strip.hide()
	refresh()
	update_light()

func close():
	if not overlay.visible: return
	idle = 0
	if shot_tween: shot_tween.kill()
	if inspect_tween: inspect_tween.kill()
	art.scale = Vector2.ONE
	art.pivot_offset = Vector2.ZERO
	dragging = false
	overlay.hide()
	page = ""
	for b in spots: b.show()
	refresh()
	if art.ready_door and not warned:
		warned = true
		warning_left = 7.8
		sound.cue("watch",-12)
	if warning_left > 0:
		dialogue.set_speaker("山羊广播")
		words.text = Reel.WARNING
	else:
		dialogue.set_speaker("林默")
		words.text = "门顶那盏红灯，亮了。" if art.ready_door else ""
		if not art.ready_door: sound.cue("door_wind",-15)
	if not rules_read and not art.ready_door:
		words.text = "门上那张纸，边角都卷了。"
	dialogue.visible = not words.text.is_empty()

func _unhandled_key_input(event):
	if event.is_action_pressed("ui_cancel") and overlay.visible:
		close()
		get_viewport().set_input_as_handled()

func bed():
	var first = not state.has_wool
	state.has_wool = true
	refresh()
	sheet("bed","空草铺    /    木板缝","阿泽每天睡前都要把毛理顺……这撮毛怎么硬得像沾了胶？","拾取了「打绺的羊毛」    皮质醇 +5" if first else "羊毛已经收好了。")

func letter():
	sheet("letter","特邀终审函    /    S-001","函上盖着「卓越培养计划」的章。\n正面有一行字被涂掉了，背面还透出几笔铅笔印。","","翻到背面")

func rules():
	rules_read = true
	var rows := PackedStringArray()
	for i in RULES.size():
		rows.append("%02d    %s" % [i+1,RULES[i]])
	sheet("rules","丰饶牧场守则","\n".join(rows))

func locker():
	if not art.cleared:
		words.text = "得先把这些料桶挪开。"
	elif has_lamp:
		maintenance_tag()
	else:
		sheet("locker","储物柜","柜子里有一支灯管带裂纹的旧手电筒。灯下还压着一张纸。","","拾取紫光灯")
		Audio.effect(self, "03_search", -17.0)

func maintenance_tag():
	sheet("lock_note", "柜底的旧维修签", "三轮归位，按签上顺序来。\n\nⅠ　首轮归零。\nⅡ　数门上那张守则列了几条。\nⅢ　用紫光照箱侧，数漆下的刻痕。", "纸背沾着一层机油。")

func drag_bucket(event):
	idle = 0
	if phase != "room" or overlay.visible or art.cleared: return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed
		if dragging:
			drag_anchor = event.position
		else:
			art.cleared = bucket.position.x >= bucket_home.x + 190
			bucket.position.x = 307 if art.cleared else bucket_home.x
			bucket.visible = not art.cleared
			words.text = "铁皮擦过地板，柜门松了一点。" if art.cleared else "得先把这些料桶挪开。"
	elif event is InputEventMouseMotion and dragging:
		bucket.position.x = clampf(bucket.position.x + event.position.x - drag_anchor.x,bucket_home.x,460)
	else:
		return
	art.grabbing = dragging
	art.bucket_x = bucket.position.x
	art.queue_redraw()

func crate():
	if state.has_bell:
		record()
		return
	sheet("crate","铁皮料箱    /    三位转轮锁","三只数字轮还能转，侧边的对位线却被黑漆盖住了。","","试开料箱")
	show_lock()

func show_lock():
	dial.show()

func unlock():
	if page != "crate" or state.has_bell: return
	if not found.has("crate"):
		Audio.effect(self, "05_locked")
		hint.text = "对位线被漆盖住了。左边储物柜可能有能用的东西。"
		return
	if dial.combination() != CRATE_COMBINATION:
		Audio.effect(self, "05_locked")
		hint.text = "锁芯响了一声，又弹了回来。"
		dial.focus_first()
		return
	state.has_bell = true
	has_room_key = true
	Audio.effect(self, "05_unlock")
	refresh()
	sheet("opened","铁皮料箱    /    锁开了","麻绳已经磨白，铜锈斑驳的铃舌上刻着 AZE。\n箱角还放着一枚黄铜钥匙，挂牌写着「宿舍」。","获得旧铃铛、手抄记录和宿舍钥匙    皮质醇 +5","查看手抄记录")

func record():
	sheet("record","阿泽的手抄记录","去年定级月 59.00     本月第五日 59.00     本月第六日 59.00\n出奶最多的那天、整天没出错的那天，分数也一样。\n……他把这些都记下来了。","","翻到背面")

func use_action():
	match page:
		"letter": sheet("back","终审函    /    背面","阿泽把话写在信背面。\n「别吵了。过了终审能拿同棚担保名额保你免复检，我去把名额拿回来。」\n……他是为了我才去的。","","翻回正面")
		"back": letter()
		"locker":
			has_lamp = true
			refresh()
			sheet("lamp","获得了紫光灯","去年质检退下来的紫外灯，居然还能亮。\n拿起灯后，柜底露出那张旧维修签。","开关有些涩。","查看维修签")
		"lamp": maintenance_tag()
		"crate": unlock()
		"opened","record_back": record()
		"record": sheet("record_back","手抄记录    /    背面","纸背只有一行铅笔字。\n「别信他们说的达标。」","","翻回正面")
		"leave":
			if not has_room_key or not art.ready_door: return
			sound.cue("door_departure", -15)
			Audio.effect(self, "05_unlock")
			overlay.hide()
			page = ""
			if shot_tween: shot_tween.kill()
			art.scale = Vector2.ONE
			art.exploring = false
			art.lamp_in_hand = false
			art.queue_redraw()
			phase = "exit"
			elapsed = 0.0
			index = 0
			narrate()

func show_progress(percent: int):
	hint.text = "按住左键扫过墨迹    ·    %d%%" % percent

func reveal():
	if found.has(page) or not lamp_on or not has_lamp or not SECRETS.has(page): return
	found[page] = true
	refresh()
	hint.text = HINTS[page]
	if page == "letter":
		crossed_out.hide()
		hint.text += "    皮质醇 +5"
	if page == "crate": show_lock()
	sound.cue("uv",-12)

func grass_hover():
	if phase == "room" and not overlay.visible and state.has_bell and not grass_hint and not state.ate_fodder:
		grass_hint = true
		sound.cue("bell",-14)
		if warning_left <= 0: words.text = "……叮。"

func grass():
	idle = 0
	if not state.has_bell:
		words.text = "草槽边只剩几根草屑。"
		return
	if not state.ate_fodder:
		state.ate_fodder = true
		refresh()
		sheet("feed","草槽    /    未评级草料","槽底压着半捆新割的草。草绳上没有评分章。\n\n……他留给我的。","已收好未评级草料。")
	elif warning_left <= 0:
		words.text = "草料已经收好了。"

func door():
	idle = 0
	if not art.ready_door:
		words.text = "好像还有什么东西……"
		return
	sheet("leave","房门    /    宿舍钥匙",Reel.WARNING + "\n\n黄铜钥匙正好合上锁孔。阿泽的铃铛还在口袋里。","考核初始皮质醇    %d / 100" % (0 if state.ate_fodder else 15),"用钥匙开门")


func menu_snapshot() -> Dictionary:
	var description := "深夜回忆" if index < 7 else "清晨广播"
	match phase:
		"room":
			var clues := int(state.has_wool) + int(found.has("letter")) + int(state.has_bell)
			description = "宿舍调查 · 线索 %d/3" % clues
		"exit": description = "前往工作间"
		"door_wait": description = "工作间门前"
	var data := {
		"label": description, "phase": phase, "index": index, "elapsed": elapsed,
		"clock": clock, "paused_story": paused_story, "audio": sound.playback_snapshot(),
		"voice": voice.playback_snapshot()
	}
	if phase == "intro": return data
	# 用编号数组追踪已扫过的格子，避免 JSON 把整数键变成字符串。
	data.merge({
		"cleared": art.cleared, "has_lamp": has_lamp, "lamp_on": lamp_on,
		"rules_read": rules_read, "has_room_key": has_room_key, "grass_hint": grass_hint,
		"found": found.keys(), "dial": dial.combination(),
		"coverage": {"letter": coverage.letter.keys(), "crate": coverage.crate.keys()},
		"warned": warned, "warning_left": warning_left, "idle": idle,
		"speaker": dialogue.speaker.text, "words": words.text
	})
	if overlay.visible:
		# 保存正在查看的那一页，读档不能再次触发拾取、开锁或计分。
		data["sheet"] = {"page": page, "title": title.text, "body": body.text,
			"hint": hint.text, "action": action.text}
	return data


func restore_menu_snapshot(data: Dictionary) -> void:
	# 在新场景就绪且 RunState 还原之后调用。开门淡出一律回到门把手处。
	var saved_phase := str(data.get("phase", "intro"))
	elapsed = maxf(0.0, float(data.get("elapsed", 0.0)))
	if saved_phase in ["room", "exit", "door_wait"]:
		index = clampi(int(data.get("index", 0)), 0, INTRO.size())
		clock = maxf(0.0, float(data.get("clock", 0.0)))
		_restore_room(data)
	if saved_phase == "door_wait":
		sound.hall()
		wait_at_workroom_door()
	elif saved_phase != "room":
		phase = "exit" if saved_phase == "exit" else "intro"
		var lines := EXIT if phase == "exit" else INTRO
		index = clampi(int(data.get("index", 0)), 0, lines.size() - 1)
		if phase == "exit":
			art.exploring = false
			art.lamp_in_hand = false
			if index > 0: sound.hall()
		elif index >= 7:
			sound.morning()
		narrate(false)
		var line: Array = lines[index]
		var duration := story_line_duration(line)
		clock = clampf(float(data.get("clock", 0.0)), 0.0, duration)
		draw_story_frame(line, duration)
	if data.get("audio") is Dictionary:
		sound.restore_playback(data.audio)
	if data.get("voice") is Dictionary:
		voice.restore_playback(data.voice)
	if phase in ["intro", "exit"] and data.get("paused_story", false):
		toggle_pause()


func _restore_room(data: Dictionary) -> void:
	art.cleared = data.get("cleared", false)
	if art.cleared:
		bucket.position.x = 307
		art.bucket_x = bucket.position.x
	has_lamp = data.get("has_lamp", false)
	lamp_on = has_lamp and data.get("lamp_on", false)
	rules_read = data.get("rules_read", false)
	has_room_key = data.get("has_room_key", state.has_bell)
	grass_hint = data.get("grass_hint", false)
	dial.restore_combination(str(data.get("dial", "000")))
	for key in SECRETS:
		if key in data.get("found", []): found[key] = true
		for cell in data.get("coverage", {}).get(key, []):
			if int(cell) >= 0 and int(cell) < Strip.CELLS:
				coverage[key][int(cell)] = true
	warned = data.get("warned", false)
	warning_left = clampf(float(data.get("warning_left", 0.0)), 0.0, 7.8)
	idle = clampf(float(data.get("idle", 0.0)), 0.0, 24.0)
	if data.get("phase") == "door_wait": return
	explore()
	if data.get("phase") == "exit": return
	dialogue.set_speaker(str(data.get("speaker", "林默")))
	words.text = str(data.get("words", words.text))
	dialogue.visible = not words.text.is_empty()
	var inspection = data.get("sheet")
	if not inspection is Dictionary: return
	var key := str(inspection.get("page", ""))
	if key != "lock_note" and not PICTURES.has(key): return
	sheet(key, str(inspection.get("title", "")), str(inspection.get("body", "")),
		str(inspection.get("hint", "")), str(inspection.get("action", "")))
	hint.text = str(inspection.get("hint", hint.text))
	if key == "crate": show_lock()
