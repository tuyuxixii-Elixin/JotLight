extends Control

const UI = preload("res://scripts/game_ui.gd")
const Audio = preload("res://scripts/game_audio.gd")
const CENTER := 310.0
const ROW := Vector2(320, 52)
const IVORY := Color("efdfc0")
const LIT := Color("fff2cd")
const BRASS := Color("d8a860")
const DIM := Color("8a8073")

var preview := false
var choices: Array[Button] = []
var selected: Button
var marker := Control.new()
var detail := Label.new()
var transition: Tween
var current_save: Dictionary
@onready var state = get_node("/root/RunState")


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var backdrop := TextureRect.new()
	backdrop.name = "Backdrop"
	backdrop.texture = load("res://assets/ui/title_059.png")
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	backdrop.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	backdrop.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(backdrop)
	# 原画等比收进右下角，在左侧和顶部延续暗部纸纹。
	var extend := ShaderMaterial.new()
	extend.shader = preload("res://scripts/title_margin.gdshader")
	backdrop.material = extend
	backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

	# 标题和菜单共用中轴，不遮住右侧的 059 和奶瓶。
	UI.image(self, "title", Rect2(CENTER - 283, 38 if preview else 65, 566, 188))
	marker.mouse_filter = MOUSE_FILTER_IGNORE
	marker.name = "Highlight"
	marker.draw.connect(draw_highlight)
	add_child(marker)
	current_save = state.records.latest_save()
	var start := add_choice("Start", "开始游戏", start_new)
	var resume := add_choice("Continue", "继续存档", resume_latest)
	resume.disabled = current_save.is_empty()
	if resume.disabled:
		resume.mouse_default_cursor_shape = CURSOR_ARROW
		resume.tooltip_text = "暂无存档"
		resume.focus_mode = FOCUS_NONE
	add_choice("Load", "读取存档", open_book.bind(2))
	add_choice("Settings", "游戏设置", open_book.bind(3))
	add_choice("Quit", "退出游戏", request_exit)
	var active := choices.filter(func(b: Button) -> bool: return not b.disabled)
	for i in active.size():
		var item: Button = active[i]
		item.focus_neighbor_top = item.get_path_to(active[i - 1])
		item.focus_neighbor_bottom = item.get_path_to(active[(i + 1) % active.size()])
		item.focus_previous = item.focus_neighbor_top
		item.focus_next = item.focus_neighbor_bottom
	if not preview:
		var seal := Control.new()
		seal.position = Vector2(CENTER, 607)
		seal.mouse_filter = MOUSE_FILTER_IGNORE
		seal.draw.connect(draw_seal.bind(seal))
		add_child(seal)
		UI.image(self, "hoof_stamp", Rect2(CENTER - 15, 592, 30, 30))
	add_child(detail)
	UI.ink(detail, Rect2(CENTER - 234, 521 if preview else 629, 468, 30), 16)
	detail.add_theme_color_override("font_color", Color("d1b58b"))
	detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	(start if resume.disabled else resume).grab_focus()


func add_choice(id: String, caption: String, action: Callable) -> Button:
	var b := Button.new()
	b.name = id
	b.text = caption
	b.size = ROW
	b.position = Vector2(CENTER - ROW.x / 2, (242 if preview else 287) + choices.size() * 57)
	b.focus_mode = FOCUS_ALL
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for style in ["normal", "pressed", "hover", "focus", "disabled"]:
		b.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	var face := UI.DOT_MATRIX_FONT.duplicate() as FontVariation
	face.spacing_glyph = 5
	b.add_theme_font_override("font", face)
	b.add_theme_font_size_override("font_size", 25)
	b.add_theme_color_override("font_color", IVORY)
	b.add_theme_color_override("font_hover_color", IVORY)
	b.add_theme_color_override("font_focus_color", LIT)
	b.add_theme_color_override("font_pressed_color", BRASS)
	b.add_theme_color_override("font_disabled_color", DIM)
	b.add_theme_color_override("font_outline_color", Color("150d0ae0"))
	b.add_theme_constant_override("outline_size", 3)
	b.mouse_entered.connect(hover.bind(b))
	b.focus_entered.connect(highlight.bind(b))
	b.pressed.connect(action)
	add_child(b)
	choices.append(b)
	return b


func hover(b: Button) -> void:
	if not b.disabled and not state.menu.sheet.visible and not state.records.loading:
		b.grab_focus()


func highlight(b: Button) -> void:
	if selected == b: return
	if selected:
		selected.add_theme_font_size_override("font_size", 25)
		Audio.effect(self, "05_dial", -24.0)
	selected = b
	b.add_theme_font_size_override("font_size", 28)
	marker.position = b.position + ROW / 2
	if transition: transition.kill()
	if not state.reduce_flashes:
		marker.scale.x = 0.84
		transition = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		transition.tween_property(marker, "scale:x", 1.0, 0.16)
	detail.text = ""
	if b.name == "Continue" and not current_save.is_empty():
		detail.text = "%s   ·   %s" % [state.records.describe(current_save), str(current_save.time).left(16)]


func start_new() -> void:
	if state.records.latest_save().is_empty():
		state.records.travel({"kind": "dorm"})
	else:
		open_book(4)
		state.menu.book.confirm_from_title = true


func resume_latest() -> void:
	# 点击时重新读取。若文件已损坏或移走，回到可选的手动存档。
	current_save = state.records.latest_save()
	if current_save.is_empty():
		$Continue.disabled = true
		$Continue.focus_mode = FOCUS_NONE
		$Load.grab_focus()
		open_book(2)
		state.menu.book.notice("暂无可用存档。")
		return
	state.records.travel(current_save)


func open_book(section: int) -> void:
	state.menu.open()
	state.menu.book.select(section)
	if not state.menu.book.confirming:
		state.menu.book.nav[section].grab_focus()


func request_exit() -> void:
	state.menu.open()
	state.menu.book.confirm("退出游戏", "确定要离开丰饶牧场吗？", "确认退出", get_tree().quit, 1)
	state.menu.book.confirm_from_title = true


# 一条褪色的红绸，金线只在当前选项旁亮起。
func draw_highlight() -> void:
	for side in [-1, 1]:
		marker.draw_set_transform(Vector2.ZERO, 0, Vector2(side, 1))
		var fade := Color("60181600")
		var ink := Color("8b201ed9")
		var edge := Color("6114108c")
		marker.draw_polygon(PackedVector2Array([
			Vector2(0,-23), Vector2(110,-22), Vector2(170,0), Vector2(110,22), Vector2(0,23)
		]), PackedColorArray([ink,edge,fade,edge,ink]))
		for v in [-1, 1]:
			marker.draw_colored_polygon(PackedVector2Array([
				Vector2(0,22*v), Vector2(0,23*v), Vector2(129,22*v)
			]), Color("daa257c9"))
		marker.draw_line(Vector2(101,0), Vector2(151,0), Color("b78948"), 1, true)
		diamond(marker, 94, 10, 6, BRASS)
		diamond(marker, 94, 7, 4, Color("751810"))
		diamond(marker, 94, 3, 2, LIT)
		diamond(marker, 152, 4, 2, BRASS)
	marker.draw_set_transform(Vector2.ZERO)


func draw_seal(seal: Control) -> void:
	for side in [-1, 1]:
		seal.draw_set_transform(Vector2.ZERO, 0, Vector2(side, 1))
		seal.draw_line(Vector2(22,0), Vector2(105,0), Color("a57944cc"), 1, true)
		diamond(seal, 28, 5, 3, BRASS)
		diamond(seal, 107, 3, 2, BRASS)
	seal.draw_set_transform(Vector2.ZERO)


func diamond(canvas: Control, x: float, w: float, h: float, tint: Color) -> void:
	canvas.draw_colored_polygon(PackedVector2Array([
		Vector2(x-w, 0), Vector2(x, h), Vector2(x+w, 0), Vector2(x, -h)
	]), tint)
