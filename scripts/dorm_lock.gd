extends Panel

const UI = preload("res://scripts/game_ui.gd")
const Audio = preload("res://scripts/game_audio.gd")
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
		var x := 20.0 + index * 99.0
		var wheel := Button.new()
		wheel.name = "Wheel%d" % index
		wheel.position = Vector2(x, 33)
		wheel.size = Vector2(78, 42)
		wheel.tooltip_text = "第 %d 位 · 点击或用上下键转动" % (index + 1)
		UI.skin(wheel)
		var window := Label.new()
		window.text = "0"
		wheel.add_child(window)
		UI.ink(window, Rect2(0, 0, 78, 40), 30, UI.DOT_MATRIX_FONT)
		window.add_theme_color_override("font_color", Color("ffdea0"))
		wheel.pressed.connect(turn.bind(index, 1))
		wheel.gui_input.connect(wheel_input.bind(index))
		add_child(wheel)
		wheels.append(wheel)
		windows.append(window)
		add_arrow(index, 1, Vector2(x + 12, 4))
		add_arrow(index, -1, Vector2(x + 12, 76))

func add_arrow(index: int, step: int, at: Vector2) -> void:
	var arrow := Button.new()
	arrow.name = "%s%d" % ["Up" if step > 0 else "Down", index]
	arrow.position = at
	arrow.size = Vector2(54, 25)
	arrow.text = "▲" if step > 0 else "▼"
	arrow.focus_mode = FOCUS_NONE
	UI.skin(arrow)
	arrow.pressed.connect(turn.bind(index, step))
	add_child(arrow)

func wheel_input(event: InputEvent, index: int) -> void:
	if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
		turn(index, 1 if event.is_action_pressed("ui_up") else -1)
		get_viewport().set_input_as_handled()

func turn(index: int, step: int) -> void:
	Audio.effect(self, "05_dial", -14.0)
	digits[index] = posmod(digits[index] + step, 10)
	var window := windows[index]
	window.text = str(digits[index])
	if motion[index]: motion[index].kill()
	window.position.y = 8.0 * step
	motion[index] = create_tween()
	motion[index].tween_property(window, "position:y", 0.0, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func combination() -> String:
	return "%d%d%d" % digits

func restore_combination(value: String) -> void:
	if value.length() != digits.size(): return
	for i in digits.size():
		digits[i] = int(value[i])
		windows[i].text = str(digits[i])

func focus_first() -> void:
	wheels[0].grab_focus()
