extends Label

@onready var manager = $"../../GameManager"

var last_phase: int = 0


func _ready() -> void:
	position = Vector2(470, 305)
	size = Vector2(580, 100)

	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	add_theme_font_size_override("font_size", 20)

	add_theme_color_override(
		"font_outline_color", Color("#18232B")
	)

	add_theme_constant_override("outline_size", 5)

	mouse_filter = Control.MOUSE_FILTER_IGNORE

	hide()


func _process(_delta: float) -> void:
	if manager.game_finished:
		hide()
		return

	if manager.current_phase != last_phase:
		last_phase = manager.current_phase
		play_broadcast(last_phase)


func play_broadcast(phase: int) -> void:

	match phase:
		1:
			text = "【生产广播】\n059，保持生产。每一份努力都将被记录。"
			add_theme_color_override(
				"font_color", Color("#FFFFFF")
			)

		2:
			text = "【生产广播】\n059，休息是你的权利。产量是你的义务。"
			add_theme_color_override(
				"font_color", Color("#FFD580")
			)

		3:
			text = "【生产广播】\n059，请坚持。距离成为优秀个体只差一点。"
			add_theme_color_override(
				"font_color", Color("#FF8888")
			)

		_:
			return

	show()
	modulate.a = 0.0

	# 广播淡入
	var tween = create_tween()

	tween.tween_property(
		self, "modulate:a", 1.0, 0.8
	)

	# 停留6秒
	tween.tween_interval(6.0)

	# 广播淡出
	tween.tween_property(
		self, "modulate:a", 0.0, 1.2
	)
