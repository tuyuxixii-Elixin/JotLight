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
	"leave":"bell", "feed":"feed", "bell":"bell", "key":"bell"
}
const PAPER_PAGES := ["letter", "back", "rules", "record", "record_back"]
const PAPER_ART := Rect2(436,72,408,489)
const RULES_ART := Rect2(433,47,414,576)
const ITEM_ART := Rect2(440,124,400,351)
const LAMP_USE := "紫光能照出纸上被刮掉的字，\n也能看清黑漆下的编号。"
const LETTER_INK := Rect2(492,234,173,42)
const CRATE_ART := Rect2(432,82,416,365)
const CRATE_INK := Rect2(574,307,148,49)
const Lantern = preload("res://scripts/dorm_lantern.gd")
const Hotspot = preload("res://scripts/dorm_hotspot.gd")
const Actors = preload("res://scripts/actor_states.gd")
var lantern := Lantern.new()
const FieldBag = preload("res://scripts/field_bag.gd")
var item_note: Label
var toast: Control
var toast_motion: Tween
var key_button: Button
const RulePaper = preload("res://scripts/rule_paper.gd")
var rule_paper: Control
var lamp_pressed := false
var lamp_dragging := false
var lamp_start := Vector2.ZERO
var prop_grab := ""
var grab_from := Vector2.ZERO
var exhibit: TextureRect
var paper_glow: TextureRect
var back_button: Button
var white_background_material := ShaderMaterial.new()
var crossed_out: Control
const Art = preload("res://scripts/shed_art.gd")
const Strip = preload("res://scripts/dorm_uv.gd")
const SECRETS := {"letter":"转入标准化处理","crate":"059","rules":"凡活体产出，皆含杂味"}
const HINTS := {
	"letter":"不是搬进暖棚吗？为什么要把这几个字刮掉？",
	"crate":"059……是我的编号。",
	"rules":"活着，就一定会有杂味。那怎样才算合格？"
}
@export_group("对话立绘")
@onready var portrait: TextureRect = $Portrait
@onready var bucket: Button = $Bucket
@onready var state = get_node("/root/RunState")
var next: Button
@onready var words: Label = $DialogueLabel
var art = Art.new()
var strip = Strip.new()
var phase := "intro"
var index := 0
var page := ""
var found := {}
var coverage := {"letter":{}, "crate":{}, "rules":{}}
var has_lamp := false
var grass_hint := false
var lid_closed := false
var spots := []
const Bulletin = preload("res://scripts/farm_bulletin.gd")
var status := Bulletin.new()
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
	"hand": "linmo_06",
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
var workroom_handle: Button
var door_prompt: Label
var dialogue := DialogueView.new()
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
	reel.room_art = art
	reel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialogue.words = words
	dialogue.with_controls = true
	dialogue.position = DialogueView.BOUNDS.position
	dialogue.size = DialogueView.BOUNDS.size
	add_child(dialogue)
	dialogue.sheet.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			dialogue.sheet.accept_event()
			next_room_line()
	)
	status.name = "FarmBulletin"
	status.position = Vector2(18,14)
	add_child(status)
	next = dialogue.next_button
	pause_btn = dialogue.pause_button
	skip = dialogue.skip_button
	workroom_handle = place(Button.new(), Reel.HANDLE_BOUNDS)
	workroom_handle.name = "WorkroomHandle"
	workroom_handle.set_script(Hotspot)
	workroom_handle.set("shape_test",Reel.Door.hit_handle)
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
	key_button = Button.new()
	key_button.name = "KeyButton"
	add_child(key_button)
	setup_spot(key_button,pick_key)
	key_button.mouse_default_cursor_shape = CURSOR_DRAG
	setup_spot($GrassButton,grass)
	$GrassButton.mouse_entered.connect(grass_hover)
	setup_spot(bucket)
	bucket_home = bucket.position
	bucket.mouse_default_cursor_shape = CURSOR_DRAG
	bucket.gui_input.connect(drag_bucket)
	_build_inventory()
	_build_overlay()
	lamp = FieldBag.make_lamp(self,toggle_lamp)
	place(lantern,Rect2(0,0,1280,720))
	lantern.hide()
	move_child(portrait,-1)
	move_child(dialogue,-1)
	move_child(lantern,-1)
	dial.changed.connect(check_dial)
	overlay.gui_input.connect(inspect_input)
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
	cancel_room_drag()


func cancel_room_drag() -> void:
	hovered_prop = null
	reset_gesture()
	if dragging:
		dragging = false
		art.grabbing = false
		bucket.position = bucket_home
		art.bucket_x = bucket_home.x
		art.queue_redraw()

func _input(event):
	if state.menu_blocks_input(event):
		if phase == "room" and event is InputEventMouseMotion:
			lantern.hide()
			hovered_prop = null
		if phase == "room" and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			cancel_room_drag()
		return
	if phase == "room":
		if dialogue.visible and event is InputEventKey and event.pressed and not event.echo:
			if event.keycode == KEY_SPACE:
				get_viewport().set_input_as_handled()
				next_room_line()
				return
			if event.keycode == KEY_P or (event.keycode == KEY_ESCAPE and paused_story):
				get_viewport().set_input_as_handled()
				toggle_pause()
				return
		if event is InputEventMouse:
			keyboard_focus = false
			if handle_tool(event):
				get_viewport().set_input_as_handled()
				return
			hovered_prop = prop_at(event.position) if not overlay.visible else null
		elif event is InputEventKey and event.pressed and event.keycode in [KEY_TAB, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
			keyboard_focus = true
	if leaving or phase not in ["intro","exit","door_wait"]: return
	if phase in ["intro","exit"] and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		skip_segment()
		return
	if not event is InputEventKey or not event.pressed or event.echo: return
	if event.keycode == KEY_SPACE:
		get_viewport().set_input_as_handled()
		if phase != "door_wait": advance()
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

func skip_segment() -> void:
	if leaving or (not dialogue.silent and skip.disabled): return
	if paused_story: toggle_pause()
	if phase == "intro": explore()
	elif phase == "exit": wait_at_workroom_door()


func toggle_pause():
	paused_story = not paused_story
	if paused_story and phase == "room": cancel_room_drag()
	dialogue.set_paused(paused_story)
	apply_story_audio_pause()

func apply_story_audio_pause() -> void:
	if not is_inside_tree(): return
	var pause_audio := paused_story or get_tree().paused
	sound.pause_story(pause_audio)
	voice.stream_paused = pause_audio
	state.soundtrack.dialogue_paused = paused_story

func narrate(play_cue := true, keep_morning_voice := false):
	for b in spots: b.hide()
	lantern.hide()
	toast.hide()
	art.hide()
	lamp.hide()
	reel.show()
	var lines := INTRO if phase == "intro" else EXIT
	var line: Array = lines[index]
	var more_dialogue := lines.slice(index+1).any(func(cue: Array): return not cue[3].is_empty())
	dialogue.sheet.mouse_filter = MOUSE_FILTER_IGNORE
	dialogue.bind_controls(advance,skip_segment if more_dialogue else Callable(),toggle_pause,paused_story,"下一句")
	var id: String = line[1]
	if phase == "intro" and index in range(2,8):
		state.soundtrack.start("memory", true, 1.0)
	elif id == "gone":
		state.soundtrack.stop(0.8)
	elif id in ["dawn", "threshold"]:
		state.soundtrack.stop()
	clock = 0.0
	reel.frame(id,clock,line[0],elapsed)
	set_actor(line[2],id)
	words.text = line[3]
	dialogue.show()
	dialogue.set_silent(words.text.is_empty())
	status.edition(phase == "intro" and index in range(2,9))
	words.modulate.a = 0.0
	if not play_cue: return
	if not keep_morning_voice: voice.stop()
	if NARRATION.has(id):
		if not keep_morning_voice:
			voice.speak(NARRATION[id], INTRO[5][0] if id == "silence" else 0.0)
	match id:
		"paper": Audio.effect(self, "01_paper_take", -16)
		"friend": sound.cue("bell_night", -22)
		"anger": sound.cue("breath",-21)
		"gone":
			sound.cue("bell_night",-6)
			sound.cue("door_departure",-8)
		"dawn":
			voice.speak("morning")
		"sun":
			if not keep_morning_voice:
				voice.speak("morning", Reel.MORNING_SECOND_LINE)
		"empty": sound.morning()
		"entry":
			sound.hall()
			voice.speak("workroom_call")
		"hand": sound.cue("watch",-10)
		"note": Audio.effect(self, "01_paper_flip", -16)
		"answer": voice.speak("two_procedures")
		"waste": Audio.effect(self,"05_locked",-17)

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
		"silence": return maxf(base, voice.duration_for("linmo_03") - INTRO[5][0])
	if NARRATION.has(line[1]):
		return maxf(base, voice.duration_for(NARRATION[line[1]]))
	return base

func draw_story_frame(line: Array, duration: float) -> void:
	# 配音决定停留时长，画面动作仍沿用原分镜进度和关键帧。
	var visual_clock := minf(clock / duration, 1.0) * float(line[0])
	# 按插入、旋转、解锁的动作时刻触发。在切换存档时不补放短音。
	if line[1] == "threshold" and not state.records.loading:
		if reel.t < 0.52 and visual_clock >= 0.52: Audio.effect(self,"05_dial",-14)
		if reel.t < 0.91 and visual_clock >= 0.91: Audio.effect(self,"05_unlock")
		if reel.t < 1.16 and visual_clock >= 1.16: sound.cue("door_departure",-15)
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
	if phase == "door_wait":
		clock += delta
		reel.frame("workshop_door",clock,1.0,elapsed)
		return
	if phase != "room" or paused_story: return
	update_prop_focus(delta)
	if overlay.visible: return
	idle += delta
	if warning_left > 0:
		warning_left -= delta
		if warning_left <= 0:
			answer_warning()
	elif idle > 24:
		idle = 0
		if not state.has_wool: speak("阿泽的草铺上，有一撮白色的东西。")
		elif not art.cleared: speak("左边的柜门被挡住了。把料桶往右拖试试。")
		elif not has_lamp: speak("质检用的灯……还在左边的柜子里吗？")
		elif not found.has("letter"): speak("用紫光灯照照桌上的终审函。")
		elif not state.has_bell: speak("铁皮料箱上的黑漆下面，好像有一串数字。")
		elif not rules_read: speak("门上的细则还没看。")
		elif not has_room_key: speak("钥匙就挂在门上，把它拖向门闩试试。")
		else: speak("该出门了。")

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
	portrait.hide()
	status.edition(false)
	skip.hide()
	clock = 0.0
	dialogue.hide()
	pause_btn.hide()
	next.hide()
	reel.set_handle_highlight(false)
	reel.frame("workshop_door",0.0,1.0,elapsed)
	door_prompt.hide()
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
	portrait.hide()
	state.soundtrack.start("dorm", true, 1.2)
	reel.hide()
	art.show()
	art.position = Vector2.ZERO
	art.pivot_offset = Vector2.ZERO
	art.scale = Vector2.ONE
	art.exploring = true
	art.modulate = Color("c8d6ce")
	sound.morning()
	for b in spots: b.show()
	status.edition(false)
	# 防止点在纸面文字上时，鼠标事件穿透至物品或下层场景。
	dialogue.sheet.mouse_filter = MOUSE_FILTER_STOP
	speak("天亮了。阿泽一夜没回，草铺早凉了。他走得急，先在棚里四处找找看落了什么东西。")
	if not state.records.loading: voice.speak("linmo_04")
	refresh()

func setup_spot(b: Button, callback := Callable()):
	b.set_script(Hotspot)
	b.set("shape_test",art.matches.bind(b.name))
	var bounds := art.hit_bounds(b.name)
	b.position = bounds.position
	b.size = bounds.size
	b.text = ""
	for mode in ["normal","hover","pressed","focus","disabled"]:
		b.add_theme_stylebox_override(mode, StyleBoxEmpty.new())
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.focus_mode = FOCUS_ALL if callback.is_valid() else FOCUS_NONE
	b.button_down.connect(func():
		if phase == "room" and not overlay.visible and (b != $GrassButton or (art.feed_available and not art.bare)):
			art.set_prop_focus(b.name, 1.0, true)
	)
	if callback.is_valid(): b.pressed.connect(callback)
	spots.append(b)

func prop_at(point: Vector2) -> Button:
	# 与按钮的绘制顺序一致，料桶和守则优先于背后的柜门。
	for index in range(spots.size() - 1, -1, -1):
		var spot: Button = spots[index]
		if spot.is_visible_in_tree() and spot.get_global_rect().has_point(point) and art.matches(point-global_position,spot.name):
			return spot
	return null

func update_prop_focus(delta: float) -> void:
	var target: Button = bucket if dragging else hovered_prop
	if keyboard_focus:
		var focused := get_viewport().gui_get_focus_owner()
		if focused in spots:
			target = focused as Button
	var active := not overlay.visible and is_instance_valid(target) and target.is_visible_in_tree()
	if target == $GrassButton and (not art.feed_available or art.bare):
		active = false
	art.set_prop_focus(target.name if active else &"", delta, active and (target.button_pressed or dragging))

func set_actor(who: String, id := "") -> void:
	dialogue.set_speaker(who)
	portrait.hide()
	match id:
		"friend","grass","promise": Actors.apply_pose(portrait,"aze_hurt",true)
		"anger","silence": Actors.apply_pose(portrait,"lin_anger")
		"hand","note": Actors.apply_pose(portrait,"lin_base")
		"answer": Actors.apply_pose(portrait,"judge")


func speak(line: String, who := "林默") -> void:
	if paused_story: toggle_pause()
	voice.stop()
	portrait.hide()
	dialogue.set_speaker(who)
	words.modulate.a = 1
	words.text = line
	dialogue.set_silent(line.is_empty())
	dialogue.visible = not line.is_empty()
	if dialogue.visible:
		var has_reply := not overlay.visible and warning_left > 0 and line == Reel.WARNING
		dialogue.bind_controls(next_room_line,skip_warning if has_reply else Callable(),toggle_pause,paused_story,"下一句")


func next_room_line() -> void:
	# 调查对白只影响字幕和语音，翻页、拾取和开门始终由各自的交互触发。
	if phase != "room" or not dialogue.visible: return
	idle = 0.0
	if not overlay.visible and warning_left > 0 and words.text == Reel.WARNING:
		answer_warning()
	else:
		speak("")


func answer_warning() -> void:
	warning_left = 0.0
	speak("要是能到 85，就能进终审——就能去找阿泽。")


func skip_warning() -> void:
	warning_left = 0.0
	next_room_line()


func _build_inventory() -> void:
	toast = place(Control.new(),Rect2(396,76,490,49))
	toast.mouse_filter = MOUSE_FILTER_IGNORE
	item_note = label_at(Rect2(0,0,490,49),18,"ffe0a4",toast)
	item_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item_note.add_theme_stylebox_override("normal",skin("1c291feb","a28557"))
	toast.hide()


func notify_item(message: String) -> void:
	item_note.text = message
	toast.show()
	if toast_motion: toast_motion.kill()
	toast.modulate.a = 0.0
	toast.position.y = 63
	toast_motion = create_tween()
	toast_motion.tween_property(toast,"position:y",76,0.19)
	toast_motion.parallel().tween_property(toast,"modulate:a",1.0,0.17)
	toast_motion.tween_interval(2.2)
	toast_motion.tween_property(toast,"modulate:a",0.0,0.35)
	toast_motion.tween_callback(toast.hide)


func inspect_slot(item: String) -> void:
	if overlay.visible or phase != "room": return
	match item:
		"wool": sheet("bed","打绺的羊毛","阿泽每天睡前都要把毛理顺……这撮毛怎么硬得像沾了胶？")
		"bell": sheet("bell","阿泽的旧铃铛","这是阿泽的……")
		"note_book_front": record()
		"feed": sheet("feed","未评级草料","……他留给我的。")
		"key":
			if art.ready_door: door()
			else: sheet("key","宿舍钥匙","")


func _build_overlay() -> void:
	overlay = place(ColorRect.new(),Rect2(0,0,1280,720))
	overlay.color = Color("0610148c")
	paper_glow = paper_light(Rect2(253,-16,774,665),true,Color("c9985a55"))
	exhibit = Props.put(overlay,"rules",PAPER_ART)
	white_background_material.shader = WHITE_BACKGROUND_SHADER
	rule_paper = RulePaper.place(overlay,RULES_ART,0)
	rule_paper.hide()
	crossed_out = place(Control.new(),Rect2(497,237,103,24),overlay)
	crossed_out.mouse_filter = MOUSE_FILTER_IGNORE
	# 盖住原画刮改的整行，未照过的位置不可读。
	crossed_out.draw.connect(func():
		for i in 7:
			crossed_out.draw_line(Vector2(-2.0+i%3,0.5+i*3.0),Vector2(100.0-i%2,5.5+i*2.8),Color("372b22" if i%2 else "433124"),4.8,true)
	)
	title = label_at(Rect2(390,473,500,43),22,"f1cd8e",overlay)
	body = label_at(Rect2(0,0,10,10),16,"edebd9",overlay)
	body.hide()
	place(strip,LETTER_INK,overlay)
	strip.revealed.connect(reveal)
	strip.progress.connect(show_progress)
	hint = label_at(Rect2(864,276,303,92),18,"fff0c9",overlay)
	for label in [title,hint]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_outline_color",Color("080c0b"))
		label.add_theme_constant_override("outline_size",5)
	place(dial,Rect2(472,445,336,110),overlay)
	dial.hide()
	place(clue_art,ITEM_ART,overlay)
	clue_art.mouse_filter = MOUSE_FILTER_IGNORE
	clue_art.hide()
	action = make_button(Rect2(893,375,216,49),"",use_action,overlay)
	back_button = make_button(Rect2(893,437,216,49),"Esc  ·  收起",close,overlay)
	back_button.name = "Back"
	UI.skin(action)
	UI.skin(back_button)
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


func refresh() -> void:
	var n := int(state.has_wool) + int(found.has("letter")) + int(state.has_bell)
	state.cortisol = n*5
	status.edition(false,state.cortisol)
	lamp.visible = has_lamp and phase == "room"
	FieldBag.update_lamp(lamp,lamp_on)
	bucket.visible = not art.cleared and not overlay.visible
	key_button.visible = not has_room_key and not overlay.visible
	art.wool = not state.has_wool
	art.ready_door = n == 3 and rules_read and has_room_key
	art.rule_glint = not rules_read
	art.key_taken = has_room_key
	art.bare = state.ate_fodder
	art.open = state.has_bell and not lid_closed
	art.feed_available = state.has_bell
	art.light = has_lamp
	$GrassButton.visible = art.feed_available and not art.bare and not overlay.visible
	art.queue_redraw()
	if not lamp_on: lantern.hide()


func toggle_lamp() -> void:
	if not has_lamp: return
	idle = 0
	lamp_on = not lamp_on
	Audio.effect(self,"04_uv_on" if lamp_on else "04_uv_off")
	refresh()
	if overlay.visible: update_light()
	elif warning_left <= 0: speak("光落在指尖，一片幽紫。" if lamp_on else "")


func update_light() -> void:
	strip.hide()
	if not SECRETS.has(page): return
	var done := found.has(page)
	strip.visible = has_lamp and (lamp_on or done)
	if strip.visible:
		strip.prepare(SECRETS[page], coverage[page], done)
	if done:
		hint.text = ""
		return
	if not has_lamp:
		hint.text = "左边的柜子里有一支质检灯。" if page == "crate" else ""
	elif not lamp_on: hint.text = "打开紫光灯，照出隐藏的字迹。"
	else: show_progress(floori(coverage[page].size()*100.0 / Strip.CELLS))


func reset_gesture() -> void:
	if strip.held:
		strip.held = false
		strip.queue_redraw()
	lantern.hide()
	lamp_dragging = false
	lamp_pressed = false
	if prop_grab == "leave": clue_art.position = ITEM_ART.position
	if prop_grab == "key": art.key_drag = false
	prop_grab = ""
	art.queue_redraw()


func trace_light(at: Vector2, begin: bool) -> void:
	if not strip.visible or strip.complete: return
	var local: Vector2 = at - strip.position
	strip.held = true
	strip.sweep(local if begin else strip.cursor,local)
	strip.cursor = local


func handle_tool(event: InputEventMouse) -> bool:
	var at := event.position - global_position
	var left: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	var moving := event is InputEventMouseMotion
	var on_lamp := lamp.visible and lamp.get_rect().has_point(at)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		# 单句的跳过键不可用，右键也不能穿透去关灯或收起物件。
		if dialogue.visible:
			if not skip.disabled: skip_warning()
			return true
		if lamp_on: toggle_lamp()
		elif overlay.visible: close()
		else: return false
		reset_gesture()
		return true
	if left and event.pressed and on_lamp:
		lamp_start = at
		lamp_pressed = true
		return true
	if lamp_pressed:
		if moving and not lamp_dragging and lamp_start.distance_to(at) > 7:
			lamp_dragging = true
			if not lamp_on: toggle_lamp()
			trace_light(at,true)
		if lamp_dragging:
			lantern.show()
			lantern.track(at,true)
			trace_light(at,false)
		if left and not event.pressed:
			if not lamp_dragging: toggle_lamp()
			elif not overlay.visible:
				var target := prop_at(event.position)
				if target == $DeskButton: letter()
				elif target == $RulesButton: rules()
				elif target == $BoxButton: crate()
			reset_gesture()
		return true
	if prop_grab == "key":
		if moving:
			art.key_drag = true
			art.key_at = at
			art.queue_redraw()
		if left and not event.pressed:
			var use_now := at.distance_to(Art.KEY_HOLE) < 85.0
			reset_gesture()
			pick_key()
			if use_now and art.ready_door:
				unlock_door(at)
		return true
	if left and event.pressed and not overlay.visible and key_button.visible and key_button.get_rect().has_point(at):
		prop_grab = "key"
		return true
	var blocking := on_lamp or (overlay.visible and (back_button.get_rect().has_point(at) or (action.visible and action.get_rect().has_point(at)) or (dial.visible and dial.get_rect().has_point(at))))
	if lamp_on and prop_grab == "" and not dragging:
		lantern.visible = not blocking and at.y > 67 and at.y < 565 and (not overlay.visible or SECRETS.has(page))
		if lantern.visible: lantern.track(at,strip.held)
	else: lantern.hide()
	if not overlay.visible: return false
	if strip.held:
		if moving or left: trace_light(at,false)
		if left and not event.pressed: strip.held = false
		if not moving and not left: return false
		return true
	if left and event.pressed and not blocking and strip.visible and not strip.complete and at.y > 64 and at.y < 563:
		trace_light(at,true)
		return true
	return false


func inspect_input(event: InputEvent) -> void:
	if not event is InputEventMouse: return
	var at: Vector2 = event.position
	if event is InputEventMouseMotion and not prop_grab.is_empty():
		if prop_grab == "leave": clue_art.position = ITEM_ART.position + at-grab_from
		return
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT: return
	if event.pressed:
		if page == "locker" and exhibit.get_rect().has_point(at): return
		if exhibit.get_rect().has_point(at) or (clue_art.visible and clue_art.get_rect().has_point(at)):
			prop_grab = page
			grab_from = at
		elif at.y > 65: close()
		return
	if prop_grab == "" or prop_grab != page: return
	prop_grab = ""
	var delta: Vector2 = at-grab_from
	if page == "leave":
		clue_art.position = ITEM_ART.position
		if delta.length() < 10 or at.distance_to(Art.KEY_HOLE)<120: use_action()
	elif page in ["letter","back","record","record_back"]:
		if delta.length() < 12 or absf(delta.x)>30: use_action()
	elif page in ["opened","lamp","crate"]: use_action()
	else: close()


func sheet(key: String, heading: String, line := "", footer := "", choice := "") -> void:
	idle = 0.0
	var previous := page
	if not state.records.loading:
		match key:
			"locker": Audio.effect(self,"03_cabinet")
			"lamp": Audio.effect(self,"03_flashlight")
			"lock_note","rules": Audio.effect(self,"01_paper_take")
			"back","record_back": Audio.effect(self,"01_paper_flip")
			"letter","record": Audio.effect(self,"01_paper_flip" if previous in ["record_back","back"] else "01_paper_take")
			"bell": sound.cue("bell",-13)
	reset_gesture()
	page = key
	if not overlay.visible:
		var focus := Vector2(640,360)
		match key:
			"bed": focus = Vector2(310,330)
			"letter","back": focus = Vector2(765,220)
			"rules","leave","key": focus = Vector2(1050,170)
			"locker","lamp","lock_note": focus = Vector2(119,379)
			"crate","opened","feed","record","record_back","bell": focus = Vector2(1110,446)
		art.pivot_offset = focus
		if shot_tween: shot_tween.kill()
		shot_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		if key != "leave": shot_tween.tween_property(art,"scale",Vector2(1.075,1.075),0.24)
		overlay.modulate.a = 0.0
		shot_tween.tween_property(overlay,"modulate:a",1.0,0.19)
	var bounds := ITEM_ART
	if key in PAPER_PAGES: bounds = PAPER_ART
	elif key == "crate": bounds = CRATE_ART
	elif key == "opened": bounds = Rect2(443,80,394,432)
	elif key == "bed": bounds = Rect2(498,168,284,260)
	exhibit.position = bounds.position
	exhibit.size = bounds.size
	exhibit.pivot_offset = bounds.size*0.5
	exhibit.scale = Vector2.ONE
	exhibit.rotation = 0.0
	if inspect_tween: inspect_tween.kill()
	var custom := key in ["lock_note","leave","key"]
	clue_art.position = ITEM_ART.position
	clue_art.show_subject("leave" if key=="key" else (key if custom else ""))
	rule_paper.visible = key == "rules"
	exhibit.visible = not custom and key != "rules"
	if exhibit.visible: exhibit.texture = Props.get_art(PICTURES[key])
	exhibit.material = white_background_material if key in ["crate","opened"] else null
	crossed_out.visible = key == "letter" and not found.has("letter")
	if exhibit.visible and key != "letter":
		exhibit.scale = Vector2(0.10,1.0) if key in PAPER_PAGES and previous in PAPER_PAGES else Vector2(0.86,0.86)
		inspect_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		inspect_tween.tween_property(exhibit,"scale",Vector2.ONE,0.20)
	for b in spots: b.hide()
	overlay.show()
	toast.hide()
	title.text = heading
	title.visible = key not in PAPER_PAGES and key not in ["lock_note","crate","opened"]
	body.text = line
	speak(line)
	hint.text = LAMP_USE if key == "locker" else footer
	action.text = choice
	action.visible = not choice.is_empty()
	dial.visible = key == "crate"
	strip.hide()
	var ink := LETTER_INK
	if key == "crate": ink = CRATE_INK
	elif key == "rules": ink = RulePaper.ink_bounds(RULES_ART)
	strip.position = ink.position
	strip.size = ink.size
	refresh()
	update_light()


func check_exit() -> bool:
	if not art.ready_door or warned: return false
	warned = true
	warning_left = 7.8
	sound.cue("watch",-12)
	speak(Reel.WARNING,"山羊广播")
	return true


func close() -> void:
	if not overlay.visible: return
	reset_gesture()
	idle = 0
	if shot_tween: shot_tween.kill()
	if inspect_tween: inspect_tween.kill()
	art.scale = Vector2.ONE
	art.pivot_offset = Vector2.ZERO
	dragging = false
	overlay.hide()
	strip.hide()
	page = ""
	for b in spots: b.show()
	refresh()
	if check_exit(): return
	if warning_left > 0: speak(Reel.WARNING,"山羊广播")
	elif art.ready_door: speak("该出门了。")
	elif not rules_read: speak("门上那张纸，边角都卷了。")
	else:
		speak("")
		sound.cue("door_wind",-15)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and overlay.visible:
		close()
		get_viewport().set_input_as_handled()


func bed() -> void:
	if state.has_wool:
		inspect_slot("wool")
		return
	idle = 0
	state.has_wool = true
	Audio.effect(self,"02_straw")
	refresh()
	notify_item("打绺的羊毛已收好    ·    皮质醇 +5")
	speak("阿泽每天睡前都要把毛理顺……这撮毛怎么硬得像沾了胶？")
	check_exit()


func letter() -> void:
	var line := "好像还有一层印子，似乎需要灯光才能看清。"
	if found.has("letter"): line = HINTS.letter
	sheet("letter","",line,"","翻到背面")


func rules() -> void:
	rules_read = true
	sheet("rules","","")


func locker() -> void:
	if not art.cleared:
		speak("得先把这些料桶挪开。")
		return
	if art.cabinet_open and has_lamp:
		art.cabinet_open = false
		Audio.effect(self,"03_cabinet")
		return
	art.cabinet_open = true
	if has_lamp: maintenance_tag()
	else:
		sheet("locker","紫光灯","",LAMP_USE,"拾取紫光灯")
		Audio.effect(self,"03_search",-17.0)


func maintenance_tag() -> void:
	sheet("lock_note","","")


func drag_bucket(event: InputEvent) -> void:
	idle = 0
	if phase != "room" or overlay.visible or art.cleared: return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed
		if dragging: drag_anchor = event.position
		else:
			art.cleared = bucket.position.x >= bucket_home.x + 190
			bucket.position.x = 315 if art.cleared else bucket_home.x
			bucket.visible = not art.cleared
			speak("铁皮擦过地板，柜门松了一点。" if art.cleared else "得先把这些料桶挪开。")
	elif event is InputEventMouseMotion and dragging:
		bucket.position.x = clampf(bucket.position.x+event.position.x-drag_anchor.x,bucket_home.x,460)
	else: return
	art.grabbing = dragging
	art.bucket_x = bucket.position.x
	art.queue_redraw()


func crate() -> void:
	if state.has_bell:
		if art.open and not keyboard_focus and Rect2(1093,356,71,74).has_point(get_local_mouse_position()):
			record()
			return
		lid_closed = not lid_closed
		Audio.effect(self,"03_cabinet",-12)
		refresh()
		return
	sheet("crate","","059……是我的编号。" if found.has("crate") else "","","试开料箱")


func check_dial() -> void:
	if page == "crate" and found.has(page) and dial.combination() == CRATE_COMBINATION:
		unlock()


func unlock() -> void:
	if page != "crate" or state.has_bell: return
	if not found.has("crate"):
		Audio.effect(self,"05_locked")
		hint.text = "黑漆底下，像是有字。"
		return
	if dial.combination() != CRATE_COMBINATION:
		Audio.effect(self,"05_locked")
		hint.text = "锁芯响了一声，又弹了回来。"
		dial.focus_first()
		return
	state.has_bell = true
	Audio.effect(self,"05_unlock")
	sound.cue("bell",-14)
	sheet("opened","","这是阿泽的……","旧铃铛已收好  ·  皮质醇 +5","查看手抄记录")


func record() -> void:
	sheet("record","","……他连这个都记着。","","翻到背面")


func use_action() -> void:
	match page:
		"letter": sheet("back","","他是为了替我作保才连夜去的？","","翻回正面")
		"back": letter()
		"locker":
			has_lamp = true
			sheet("lamp","紫光灯","去年质检退下来的紫外灯，居然还能亮。","","查看维修签")
		"lamp": maintenance_tag()
		"crate": unlock()
		"opened","record_back": record()
		"record": sheet("record_back","","","","翻回正面")
		"leave": unlock_door()


func unlock_door(tip := Art.KEY_HOLE + Vector2(-96,67)) -> void:
	if phase != "room" or not has_room_key or not art.ready_door: return
	if paused_story: toggle_pause()
	overlay.hide()
	page = ""
	if shot_tween: shot_tween.kill()
	art.exploring = false
	art.focus_strength = 0.0
	art.key_at = tip
	art.queue_redraw()
	phase = "exit"
	elapsed = 0.0
	index = 0
	narrate()


func show_progress(percent: int) -> void:
	if percent <= 0:
		hint.text = {"letter":"按住左键，扫过刮痕。","crate":"按住左键，扫过锁下的黑漆。","rules":"按住左键，扫过第二条。"}[page]
	else: hint.text = "显影    %d%%" % mini(100,roundi(percent/0.7))


func reveal() -> void:
	if found.has(page) or not lamp_on or not has_lamp or not SECRETS.has(page): return
	found[page] = true
	refresh()
	hint.text = ""
	speak(HINTS[page])
	if page == "letter":
		crossed_out.hide()
		hint.text = "皮质醇 +5"
	sound.cue("uv",-12)


func grass_hover() -> void:
	if phase == "room" and not paused_story and not overlay.visible and state.has_bell and not grass_hint and not state.ate_fodder:
		grass_hint = true
		sound.cue("bell",-14)
		if warning_left <= 0: speak("……叮。")


func grass() -> void:
	idle = 0
	if not state.has_bell or state.ate_fodder: return
	state.ate_fodder = true
	Audio.effect(self,"02_straw",-16)
	sheet("feed","未评级草料","……他留给我的。")


func pick_key() -> void:
	if has_room_key: return
	has_room_key = true
	refresh()
	Audio.effect(self,"05_dial",-12)
	notify_item("已取下宿舍钥匙")
	check_exit()


func door() -> void:
	idle = 0
	if not rules_read:
		speak("得先看看门上的定级细则。")
		return
	if not state.has_bell or not state.has_wool or not found.has("letter"):
		speak("好像还有什么东西……")
		return
	if not has_room_key:
		speak("钥匙挂在门边。把它拖到门闩上。")
		return
	sheet("leave","宿舍钥匙","","","用钥匙开门")


func menu_snapshot() -> Dictionary:
	var description := "深夜回忆" if index in range(2,9) else "清晨广播"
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
	if phase == "exit":
		data["exit_cue"] = EXIT[index][1]
		data["key_tip"] = [art.key_at.x,art.key_at.y]
	# 用编号数组追踪已扫过的格子，避免 JSON 把整数键变成字符串。
	data.merge({
		"cleared": art.cleared, "cabinet_open": art.cabinet_open, "has_lamp": has_lamp, "lamp_on": lamp_on,
		"rules_read": rules_read, "has_room_key": has_room_key, "grass_hint": grass_hint, "lid_closed": lid_closed,
		"found": found.keys(), "dial": dial.combination(),
		"coverage": {"letter": coverage.letter.keys(), "crate": coverage.crate.keys(), "rules": coverage.rules.keys()},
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
	var restart_cue := false
	if saved_phase == "exit":
		var tip: Array = data.get("key_tip", [972,300])
		if tip.size() == 2: art.key_at = Vector2(tip[0],tip[1])
		# 旧版在解锁和工作间之间有两个过场。旧档在其中一段时从进门广播接续。
		if data.has("exit_cue"):
			for j in EXIT.size():
				if EXIT[j][1] == data.exit_cue:
					data = data.duplicate()
					data.index = j
					break
		elif not data.get("review_jump",false):
			data = data.duplicate()
			var old_index := int(data.get("index",0))
			data.index = 0 if old_index == 0 else maxi(1,old_index-2)
			data.elapsed = 0.0
			for j in mini(data.index,EXIT.size()): data.elapsed += EXIT[j][0]
			if old_index < 3:
				data.clock = float(data.get("clock",0))*EXIT[0][0]/3.0 if old_index == 0 else 0.0
				data.erase("voice")
				data.erase("audio")
				restart_cue = true
	elapsed = maxf(0.0, float(data.get("elapsed", 0.0)))
	if saved_phase in ["room", "exit", "door_wait"]:
		index = clampi(int(data.get("index", 0)), 0, INTRO.size())
		clock = maxf(0.0, float(data.get("clock", 0.0)))
		_restore_room(data)
		# 在恢复物品页后再恢复对白，避免翻页前的原文覆盖显影提示或已收起的独白。
		if saved_phase == "room" and data.has("words"):
			speak(str(data.words),str(data.get("speaker", "林默")))
	if saved_phase == "door_wait":
		sound.hall()
		wait_at_workroom_door()
	elif saved_phase != "room":
		phase = "exit" if saved_phase == "exit" else "intro"
		var lines := EXIT if phase == "exit" else INTRO
		index = clampi(int(data.get("index", 0)), 0, lines.size() - 1)
		if phase == "exit":
			art.exploring = false
			if index > 0: sound.hall()
		elif index >= 9:
			sound.morning()
		narrate(restart_cue or data.get("review_jump", false))
		var line: Array = lines[index]
		var duration := story_line_duration(line)
		clock = clampf(float(data.get("clock", 0.0)), 0.0, duration)
		draw_story_frame(line, duration)
	if data.get("audio") is Dictionary:
		sound.restore_playback(data.audio)
	if data.get("voice") is Dictionary:
		voice.restore_playback(data.voice)
	if dialogue.visible and data.get("paused_story", false):
		toggle_pause()


func _restore_room(data: Dictionary) -> void:
	art.cleared = data.get("cleared", false)
	if art.cleared:
		bucket.position.x = 315
		art.bucket_x = bucket.position.x
	art.cabinet_open = data.get("cabinet_open",false)
	art.cabinet_angle = float(art.cabinet_open)
	lid_closed = data.get("lid_closed",false)
	art.lid_angle = float(state.has_bell and not lid_closed)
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
	var inspection = data.get("sheet")
	if not inspection is Dictionary: return
	var key := str(inspection.get("page", ""))
	if key != "lock_note" and not PICTURES.has(key): return
	sheet(key, str(inspection.get("title", "")), str(inspection.get("body", "")),
		str(inspection.get("hint", "")), str(inspection.get("action", "")))
	if key != "locker": hint.text = str(inspection.get("hint", hint.text))
	if key == "crate": dial.show()
