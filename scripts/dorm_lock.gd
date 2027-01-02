extends Panel

const UI = preload("res://scripts/game_ui.gd")
const Audio = preload("res://scripts/game_audio.gd")
signal changed
var dragging := -1
var start_y := 0.0
var dragged := false
var digits := [0, 0, 0]
var windows: Array[Label] = []
var wheels: Array[Button] = []
var motion: Array[Tween] = [null, null, null]

func _ready() -> void:
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("423522")
	plate.border_color = Color("b29459")
	plate.set_border_width_all(2)
	plate.set_corner_radius_all(10)
	add_theme_stylebox_override("panel", plate)
	for index in 3:
		# 所属面板加入树后才设定大小。相对中心锚点布局，避免首帧 size.x 为 0。
		var x := (index - 1) * 99.0 - 39.0
		var wheel := Button.new()
		wheel.name = "Wheel%d" % index
		wheel.position = Vector2(x, 34)
		wheel.size = Vector2(78, 42)
		wheel.tooltip_text = "上下拖动转轮，也可滚动鼠标"
		wheel.clip_contents = true
		style_part(wheel,true)
		var window := Label.new()
		window.text = "0"
		wheel.add_child(window)
		UI.ink(window, Rect2(Vector2.ZERO,wheel.size), 30, UI.DOT_MATRIX_FONT)
		window.add_theme_color_override("font_color", Color("ffdea0"))
		wheel.pressed.connect(press_wheel.bind(index))
		wheel.gui_input.connect(wheel_input.bind(index))
		add_child(wheel)
		wheel.set_anchors_preset(Control.PRESET_CENTER_TOP,true)
		wheels.append(wheel)
		windows.append(window)
		add_arrow(index, 1, Vector2(x + 12, 5))
		add_arrow(index, -1, Vector2(x + 12, 80))


func style_part(part: Button, is_wheel: bool) -> void:
	part.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	part.add_theme_font_size_override("font_size",14)
	part.add_theme_color_override("font_color", Color("ffdda2"))
	for mode in ["normal","focus","hover","pressed"]:
		var inset := StyleBoxFlat.new()
		inset.bg_color = Color("211a15" if is_wheel else "5c4831")
		if mode == "focus": inset.bg_color = Color.TRANSPARENT
		if mode == "hover": inset.bg_color = Color("865027")
		if mode == "pressed": inset.bg_color = Color("19140f")
		inset.border_color = Color("927446" if mode == "normal" else "f8cd80")
		inset.set_border_width_all(2 if is_wheel else 1)
		inset.set_corner_radius_all(5)
		part.add_theme_stylebox_override(mode,inset)

func add_arrow(index: int, step: int, at: Vector2) -> void:
	var arrow := Button.new()
	arrow.name = "%s%d" % ["Up" if step > 0 else "Down", index]
	arrow.position = at
	arrow.size = Vector2(54, 25)
	arrow.text = "▲" if step > 0 else "▼"
	arrow.focus_mode = FOCUS_NONE
	style_part(arrow,false)
	arrow.pressed.connect(turn.bind(index, step))
	add_child(arrow)
	arrow.set_anchors_preset(Control.PRESET_CENTER_TOP,true)

func press_wheel(index: int) -> void:
	if not dragged: turn(index, 1)
	dragged = false


func wheel_input(event: InputEvent, index: int) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			dragging = index if event.pressed else -1
			if event.pressed:
				start_y = event.position.y
				dragged = false
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			turn(index, 1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and dragging == index and (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		var step := int((start_y-event.position.y)/18.0)
		if step != 0:
			dragged = true
			start_y -= step*18.0
			turn(index,step)

	if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
		turn(index, 1 if event.is_action_pressed("ui_up") else -1)
		get_viewport().set_input_as_handled()

func turn(index: int, step: int) -> void:
	Audio.effect(self, "05_dial", -14.0)
	digits[index] = posmod(digits[index] + step, 10)
	var window := windows[index]
	window.text = str(digits[index])
	if motion[index]: motion[index].kill()
	window.position.y = 8.0 * signi(step)
	motion[index] = create_tween()
	motion[index].tween_property(window, "position:y", 0.0, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	changed.emit()


func combination() -> String:
	return "%d%d%d" % digits

func restore_combination(value: String) -> void:
	if value.length() != digits.size(): return
	for i in digits.size():
		digits[i] = int(value[i])
		windows[i].text = str(digits[i])

func focus_first() -> void:
	wheels[0].grab_focus()
