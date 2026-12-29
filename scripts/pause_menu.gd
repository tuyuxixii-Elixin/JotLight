extends CanvasLayer

const Book = preload("res://scripts/menu_pages.gd")
const GearArt = preload("res://scripts/menu_book.gd")
const BUTTON := Rect2(1210, 10, 60, 60)

var gear := Button.new()
var sheet := ColorRect.new()
var book := Book.new()
var previous_focus: Control
var was_paused := false
var suspended: Array[Node] = []
var modes: Array[int] = []
var volume := 100
var records
var owner_state
var opening: Tween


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
	book.position = Vector2(165, 79)
	book.size = Vector2(950, 562)
	book.pivot_offset = book.size / 2
	sheet.add_child(book)
	gear.name = "Settings"
	gear.position = BUTTON.position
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
	gear.tooltip_text = "设置与暂停  ·  Esc"
	volume = clampi(int(records.settings.get_value("game", "volume", 100)), 0, 100)
	apply_volume(volume)
	if records.settings.has_section_key("game", "fullscreen") and DisplayServer.get_name() != "headless":
		set_screen(records.settings.get_value("game", "fullscreen"))


func _process(_delta: float) -> void:
	gear.visible = not records.loading and not records.location().is_empty()


func blocks_input(event: InputEvent) -> bool:
	if sheet.visible or records.loading:
		return true
	return gear.visible and event is InputEventMouse and BUTTON.has_point(event.position)


func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or records.loading:
		return
	if sheet.visible:
		get_viewport().set_input_as_handled()
		if book.confirming:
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


func open() -> void:
	if sheet.visible or records.loading or records.location().is_empty():
		return
	was_paused = get_tree().paused
	previous_focus = get_viewport().gui_get_focus_owner()
	if previous_focus:
		previous_focus.release_focus()
	_suspend_overlays(get_tree().current_scene)
	get_tree().paused = true
	sheet.show()
	gear.tooltip_text = "合上手册  ·  Esc"
	gear.queue_redraw()
	book.open()
	book.scale = Vector2(0.975, 0.975)
	book.modulate.a = 0.70
	opening = create_tween().set_parallel().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	opening.tween_property(book, "scale", Vector2.ONE, 0.14)
	opening.tween_property(book, "modulate:a", 1.0, 0.14)


func dismiss(resume := true) -> void:
	if not sheet.visible:
		return
	if opening:
		opening.kill()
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
