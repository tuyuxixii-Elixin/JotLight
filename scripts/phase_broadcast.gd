extends Label
const UI = preload("res://scripts/game_ui.gd")

@onready var manager = $"../../GameManager"

const Cue = preload("res://scripts/cue.gd")
const LINES := ["", "059，考核开始。请按订单生产。", "第二关考核开始。请按新订单生产。", "第三关考核开始。注意交付时限。"]
var last_phase := 0
var countdown := 0.0
var warn_next := false
var rested := false
var rest_time := 0.0
var fade: Tween
var badge: TextureRect
var bell := Cue.new()


func _ready() -> void:
	add_child(bell)
	# 占用右上方计时和冲刺栏下方的提示位。
	position = Vector2(922,146)
	size = Vector2(350,60)
	badge = UI.emblem(self,Rect2(10,9,40,40))

	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("101b1af7")
	panel.border_color = Color("c8a36b")
	panel.set_border_width_all(1)
	panel.border_width_left = 3
	panel.set_corner_radius_all(5)
	panel.content_margin_left = 55.0
	panel.content_margin_right = 8.0
	add_theme_stylebox_override("normal",panel)
	horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_theme_font_size_override("font_size",19)
	add_theme_constant_override("line_spacing",2)
	clip_text = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	hide()


func _process(delta: float) -> void:
	if not manager.phase_running:
		hide()
		return
	if rest_time > 0:
		rest_time -= delta
		return
	if manager.current_phase != last_phase:
		last_phase = manager.current_phase
		announce(LINES[last_phase])
		countdown = 8.0
		warn_next = true
	elif last_phase == 3:
		countdown -= delta
		if countdown <= 0:
			var warning: bool = manager.cortisol >= 60 and warn_next
			announce("检出活体杂味上升，请立刻校准。" if warning else "还有订单未完成。")
			warn_next = not warning
			countdown = 3.0 + 5.0 * clampf(manager.level_time_left() / manager.LEVEL_DURATION,0,1)


func announce(line: String) -> void:
	caption("山羊评委  /  广播\n" + line, "f8e8ff", 2.3 if last_phase == 3 else 4.0)


func first_rest() -> void:
	if rested or manager.game_finished or manager.practicing: return
	rested = true
	bell.chime()
	rest_time = 2.4
	caption("……手没那么抖了。", "f1be84", 1.6)


func caption(message: String, colour: String, duration: float) -> void:
	if fade: fade.kill()
	badge.visible = message.begins_with("山羊评委")
	text = message
	add_theme_color_override("font_color",Color(colour))
	show()
	modulate.a = 0.0
	fade = create_tween()
	fade.tween_property(self, "modulate:a", 1.0, 0.2)
	fade.tween_interval(duration)
	fade.tween_property(self, "modulate:a", 0.0, 0.45)
	fade.tween_callback(hide)
