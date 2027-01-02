extends CanvasLayer

const Book = preload("res://scripts/menu_pages.gd")
const GearArt = preload("res://scripts/menu_book.gd")
const BUTTON := Rect2(1210, 10, 60, 60)

var gear := Button.new()
var sheet := ColorRect.new()
var book := Book.new()
var bag := preload("res://scripts/field_bag.gd").new()
var previous_focus: Control
var was_paused := false
var suspended: Array[Node] = []
var modes: Array[int] = []
const DEFAULT_VOLUME := 80
var volume := DEFAULT_VOLUME
var records
var owner_state
var opening: Tween
var jump: Button
var zoom: Button
const JUMP_HIT := Rect2(7,669,55,33)


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	owner_state = get_parent()
	records = owner_state.records
	sheet.name = "PauseSheet"
	sheet.color = Color("061412cc")
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheet.hide()
	add_child(sheet)
	book.name = "Handbook"
	book.host = self
	book.size = Vector2(950, 562)
	book.pivot_offset = book.size / 2
	sheet.add_child(book)
	book.set_anchors_and_offsets_preset(Control.PRESET_CENTER,Control.PRESET_MODE_KEEP_SIZE)
	gear.name = "Settings"
	gear.size = BUTTON.size
	gear.focus_mode = Control.FOCUS_NONE
	gear.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for style in ["normal", "hover", "pressed", "focus", "disabled"]:
		gear.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	gear.draw.connect(func(): GearArt.gear(gear, sheet.visible))
	gear.mouse_entered.connect(gear.queue_redraw)
	gear.mouse_exited.connect(gear.queue_redraw)
	gear.pressed.connect(toggle)
	add_child(gear)
	gear.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	gear.offset_left = -70
	gear.offset_right = -10
	gear.offset_top = 10
	gear.offset_bottom = 70
	if OS.has_feature("editor") and OS.is_debug_build() and not "--no-review" in OS.get_cmdline_user_args():
		jump = Button.new()
		jump.name = "SceneJump"
		jump.position = JUMP_HIT.position
		jump.size = JUMP_HIT.size
		jump.focus_mode = Control.FOCUS_NONE
		jump.text = "调试"
		jump.tooltip_text = "F8   场次与进度跳转"
		jump.add_theme_font_size_override("font_size",15)
		jump.add_theme_color_override("font_color",Color("eed49a"))
		jump.add_theme_stylebox_override("normal",GearArt.box(Color("102925df"),Color("c69f5baf"),1,7))
		jump.add_theme_stylebox_override("hover",GearArt.box(Color("326353"),GearArt.GOLD,1,7))
		jump.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		jump.pressed.connect(show_jump)
		add_child(jump)
	gear.tooltip_text = "设置与暂停  ·  Esc"
	bag.attach(self)
	apply_volume(initial_volume(records.settings))
	if records.settings.has_section_key("game", "fullscreen") and DisplayServer.get_name() != "headless":
		set_screen(records.settings.get_value("game", "fullscreen"))


static func initial_volume(settings: ConfigFile) -> int:
	# 旧联调版使用过静音与满音量。之后玩家调到这两个值也应照常保留。
	var saved := clampi(int(settings.get_value("game", "volume", DEFAULT_VOLUME)), 0, 100)
	if not settings.get_value("game", "audio_initialized", false) and saved in [0, 100]:
		return DEFAULT_VOLUME
	return saved


func _process(_delta: float) -> void:
	var location: String = records.location()
	var enabled: bool = not records.loading and not location.is_empty() and not is_instance_valid(zoom)
	gear.visible = enabled and (location != "title" or sheet.visible)
	if jump:
		jump.visible = enabled and not sheet.visible
		# 调试入口不能吃掉左下角木桶的点击。
		var barrel: bool = location == "ending" and records.target().stage == "review_bucket"
		jump.position.y = 305.0 if barrel else JUMP_HIT.position.y
		jump.modulate.a = 0.55 if location == "title" and not jump.is_hovered() else 1.0
	bag.sync(_delta)


func blocks_input(event: InputEvent) -> bool:
	if sheet.visible or records.loading:
		return true
	if event is InputEventMouse:
		if bag.opener.visible and bag.opener.get_global_rect().has_point(event.position): return true
		return (gear.visible and gear.get_global_rect().has_point(event.position)) or (jump != null and jump.visible and jump.get_global_rect().has_point(event.position))
	return false


func _input(event: InputEvent) -> void:
	if bag.unfolded and event is InputEventMouseButton and event.pressed and not bag.opener.get_global_rect().has_point(event.position):
		bag.fold_edge()
	if event is InputEventKey and event.pressed and not event.echo and not records.loading:
		if event.keycode == KEY_B and (bag.visible or (not sheet.visible and bag.permitted())):
			get_viewport().set_input_as_handled()
			bag.toggle()
			return
		if event.keycode == KEY_L and (not sheet.visible or bag.visible) and bag.can_light():
			get_viewport().set_input_as_handled()
			if bag.visible: dismiss()
			records.target().toggle_lamp()
			return
	if jump and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F8:
		get_viewport().set_input_as_handled()
		show_jump()
		return
	if not event.is_action_pressed("ui_cancel") or records.loading:
		return
	if bag.unfolded and not sheet.visible:
		bag.fold_edge()
		get_viewport().set_input_as_handled()
		return
	if sheet.visible:
		get_viewport().set_input_as_handled()
		if is_instance_valid(zoom):
			close_zoom()
		elif not bag.visible and book.confirming:
			book.cancel_confirmation()
		else:
			dismiss()
		return
	if records.location().is_empty():
		return
	# 查看线索时沿用原有的 Esc 收起行为。
	if records.location() == "dorm" and records.target().overlay.visible:
		return
	get_viewport().set_input_as_handled()
	open()


func show_jump() -> void:
	if records.loading or not jump or is_instance_valid(zoom) or records.location().is_empty(): return
	if bag.visible: dismiss()
	if sheet.visible and book.debug_open:
		dismiss()
		return
	if not sheet.visible: open()
	book.show_debug()


func enlarge(idx: int) -> void:
	if is_instance_valid(zoom): return
	zoom = Button.new()
	zoom.name = "ReadPaper"
	sheet.add_child(zoom)
	zoom.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for key in ["normal","pressed","hover","focus"]:
		zoom.add_theme_stylebox_override(key,GearArt.box(Color("090f10ee")))
	Book.Paper.place(zoom,Rect2(395,4,490,674),idx)
	book.words(zoom,"点击纸面或按 Esc 收起",Rect2(300,675,680,38),18,GearArt.GOLD,true)
	zoom.pressed.connect(close_zoom)
	zoom.grab_focus()


func close_zoom() -> void:
	if not is_instance_valid(zoom): return
	zoom.hide()
	zoom.queue_free()
	zoom = null


func toggle() -> void:
	if sheet.visible:
		dismiss()
	else:
		open()


func _suspend_overlays(node: Node) -> void:
	# 原教学、开考倒数等节点本来就在暂停时运行，必须同时冻结它们。
	if node.process_mode in [Node.PROCESS_MODE_ALWAYS, Node.PROCESS_MODE_WHEN_PAUSED]:
		suspended.append(node)
		modes.append(node.process_mode)
		node.process_mode = Node.PROCESS_MODE_DISABLED
	for child in node.get_children():
		_suspend_overlays(child)


func open(show_bag := false) -> void:
	if sheet.visible or records.loading or records.location().is_empty():
		return
	was_paused = get_tree().paused
	previous_focus = get_viewport().gui_get_focus_owner()
	if previous_focus:
		previous_focus.release_focus()
	_suspend_overlays(get_tree().current_scene)
	get_tree().paused = true
	sheet.show()
	bag.opener.hide()
	gear.tooltip_text = "收起背包  ·  B" if show_bag else "合上手册  ·  Esc"
	gear.queue_redraw()
	book.visible = not show_bag
	if show_bag:
		bag.open()
		return
	book.open()
	book.scale = Vector2(0.975, 0.975)
	book.modulate.a = 0.70
	opening = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	opening.tween_property(book, "scale", Vector2.ONE, 0.14)
	opening.tween_property(book, "modulate:a", 1.0, 0.14)


func dismiss(resume := true) -> void:
	if not sheet.visible:
		return
	close_zoom()
	if opening:
		opening.kill()
	bag.hide()
	sheet.hide()
	gear.tooltip_text = "设置与暂停  ·  Esc"
	gear.queue_redraw()
	if resume:
		get_tree().paused = was_paused
		for i in suspended.size():
			if is_instance_valid(suspended[i]):
				suspended[i].process_mode = modes[i]
		if is_instance_valid(previous_focus) and previous_focus.is_visible_in_tree():
			previous_focus.grab_focus()
	suspended.clear()
	modes.clear()
	previous_focus = null
	save_preferences()


func apply_volume(percent: float) -> void:
	volume = clampi(roundi(percent), 0, 100)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, volume / 100.0)))
	AudioServer.set_bus_mute(0, volume == 0)
	records.settings.set_value("game", "volume", volume)
	records.settings.set_value("game", "audio_initialized", true)


func is_fullscreen() -> bool:
	return get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]


func set_screen(fullscreen: bool) -> void:
	get_window().mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
	display_changed(fullscreen)


func display_changed(fullscreen: bool) -> void:
	records.settings.set_value("game", "fullscreen", fullscreen)
	save_preferences()
	if sheet.visible:
		book.sync_display()


func save_preferences() -> void:
	if records.settings.save(records.directory + "preferences.cfg") != OK:
		push_warning("无法写入设置。")


func notice(words: String) -> void:
	book.notice(words)
