extends CanvasLayer


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS

	# 暂停游戏
	get_tree().paused = true

	# 全屏遮罩
	var background = ColorRect.new()
	background.color = Color("#101820F5")
	background.size = Vector2(1280, 720)
	add_child(background)

	# 中央面板
	var card = ColorRect.new()
	card.color = Color("#253444")
	card.size = Vector2(760, 600)
	card.position = Vector2(260, 60)
	add_child(card)

	# 标题
	create_label(
		"优畜评优手册",
		35, 38, "#F2D49B"
	)

	# 开场广播
	create_label(
		"编号059，请进入今日生产考核。",
		110, 24, "#FFFFFF"
	)

	create_label(
		"优秀的生产者，理应学会管理自己的疲惫。",
		155, 20, "#ABBBC9"
	)

	# 操作说明
	create_label(
		"————  操作说明  ————",
		220, 22, "#F2D49B"
	)

	create_label(
		"WASD / 方向键    移动",
		270, 20, "#FFFFFF"
	)

	create_label(
		"E    获取原奶、加工、取出、交付",
		310, 20, "#FFFFFF"
	)

	create_label(
		"Q    放下物品    |    E    捡回物品",
		350, 20, "#FFFFFF"
	)

	create_label(
		"空手站在休息垫上，长按空格5秒恢复",
		390, 20, "#73D6A3"
	)

	create_label(
		"考核时长160秒，皮质醇达到100将终止考核。",
		445, 19, "#FF8888"
	)

	# 开始按钮
	var button = Button.new()
	button.text = "开始考核"
	button.size = Vector2(240, 60)
	button.position = Vector2(520, 570)

	button.add_theme_font_size_override(
		"font_size", 24
	)

	add_child(button)
	button.pressed.connect(start_game)


# 创建文字
func create_label(
	content: String,
	y: float,
	font_size: int,
	font_color: String
) -> void:

	var label = Label.new()

	label.text = content
	label.size = Vector2(760, 50)
	label.position = Vector2(260, 60 + y)

	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	label.add_theme_font_size_override(
		"font_size", font_size
	)

	label.add_theme_color_override(
		"font_color", Color(font_color)
	)

	add_child(label)


# 正式开始游戏
func start_game() -> void:
	get_tree().paused = false
	queue_free()
