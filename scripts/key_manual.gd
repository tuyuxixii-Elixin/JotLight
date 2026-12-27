extends CanvasLayer

const UI = preload("res://scripts/game_ui.gd")
const CHAPTERS := [
	["WASD / 方向键", "移动角色"],
	["鼠标左键", "点击地面或工位牌自动寻路"],
	["E", "靠近工位取奶、投料、取成品或交付"],
	["Q", "丢弃手持原奶或成品，丢掉后无法捡回"],
	["空格", "在左侧棕垫上长按，每 5 秒皮质醇降低 15"],
]

@onready var game = $"../GameManager"
var open_button: Button
var sheet: Control
var sprint_help: Label
var close_button: Button


func _ready() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	open_button = button(self, "按键手册", Rect2(1115, 209, 150, 37), open)
	open_button.name = "ManualButton"
	open_button.focus_mode = Control.FOCUS_NONE

	sheet = Control.new()
	sheet.size = Vector2(1280, 720)
	add_child(sheet)
	var shade := ColorRect.new()
	shade.color = Color("081615e8")
	shade.size = sheet.size
	sheet.add_child(shade)

	var card := Panel.new()
	card.position = Vector2(300, 96)
	card.size = Vector2(680, 528)
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color("f1ddb4")
	paper.border_color = Color("b78c51")
	paper.set_border_width_all(3)
	paper.set_corner_radius_all(12)
	card.add_theme_stylebox_override("panel", paper)
	sheet.add_child(card)
	label(card, "按键手册", Rect2(0, 22, 680, 48), 32)
	label(card, "Esc 继续  ·  F11 或 Alt + Enter 切换全屏", Rect2(0, 76, 680, 28), 16)
	for index in CHAPTERS.size():
		add_row(card, CHAPTERS[index][0], CHAPTERS[index][1], index)
	sprint_help = add_row(card, "Shift", "", CHAPTERS.size())
	close_button = button(card, "继续考核", Rect2(230, 449, 220, 50), close)
	close_button.name = "ResumeExam"
	sheet.hide()


func label(parent: Control, text: String, bounds: Rect2, px: int) -> Label:
	var item := Label.new()
	item.text = text
	parent.add_child(item)
	UI.ink(item, bounds, px)
	return item


func add_row(card: Control, key: String, detail: String, index: int) -> Label:
	var y := 121 + 51 * index
	var keycap := label(card, key, Rect2(42, y, 166, 34), 17)
	keycap.add_theme_color_override("font_color", Color("fff0cb"))
	var badge := StyleBoxFlat.new()
	badge.bg_color = Color("23473c")
	badge.set_corner_radius_all(4)
	keycap.add_theme_stylebox_override("normal", badge)
	var help := label(card, detail, Rect2(225, y, 418, 34), 19)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return help


func button(parent: Node, text: String, bounds: Rect2, action: Callable) -> Button:
	var item := Button.new()
	item.text = text
	item.position = bounds.position
	item.size = bounds.size
	item.add_theme_font_size_override("font_size", 17)
	UI.skin(item)
	item.pressed.connect(action)
	parent.add_child(item)
	return item


func _process(_delta: float) -> void:
	open_button.visible = not game.game_finished and not get_tree().paused


func blocks_walk(point: Vector2) -> bool:
	return open_button.visible and open_button.get_global_rect().has_point(point)


func open() -> void:
	if game.game_finished or get_tree().paused:
		return
	sprint_help.text = "移动时冲刺，约 3 秒冷却" if game.current_phase >= 2 else "第二关开放冲刺"
	close_button.text = "继续练习" if game.practicing else "继续考核"
	get_tree().paused = true
	sheet.show()
	close_button.grab_focus()


func close() -> void:
	if not sheet.visible:
		return
	sheet.hide()
	get_tree().paused = false


func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if sheet.visible:
		get_viewport().set_input_as_handled()
		close()
	elif not game.game_finished and not get_tree().paused:
		get_viewport().set_input_as_handled()
		open()
