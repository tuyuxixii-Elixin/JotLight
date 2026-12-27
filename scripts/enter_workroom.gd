extends Button

# 序章入口。挂在 Button 上即可，后续由调查事件设置这两个值。
@export var ate_fodder := false
@export var has_bell := false
@export var dialogue_label: Label
@export_multiline var dialogue_text: String = ""
var lines: PackedStringArray
var current_line := 0
var enter_caption: String
var bed: Button
var has_wool := false


func _ready() -> void:
	pressed.connect(_advance)
	enter_caption = text if not text.is_empty() else "进入工作间"
	lines = dialogue_text.strip_edges().split("\n", false)
	_show_line()
	if get_parent().scene_file_path == "res://scenes/prologue.tscn" and dialogue_label != null:
		_prepare_bed()


func _prepare_bed() -> void:
	var state = get_node("/root/RunState")
	state.reset_run()
	state.cortisol = 0
	bed = get_node_or_null("../BedButton") as Button
	if bed == null:
		bed = Button.new()
		bed.name = "BedButton"
		bed.position = Vector2(160, 94)
		bed.size = Vector2(280, 100)
		bed.add_theme_font_size_override("font_size", 22)
		get_parent().add_child.call_deferred(bed)
	bed.text = "阿泽的空草铺\n点击调查"
	bed.hide()
	bed.pressed.connect(_inspect_bed)


func _inspect_bed() -> void:
	if has_wool or not bed.visible:
		return
	has_wool = true
	var state = get_node("/root/RunState")
	state.has_wool = true
	state.cortisol += 5
	bed.disabled = true
	bed.text = "空草铺  ·  已调查"
	dialogue_label.text = "木板缝里卡着一撮羊毛。怎么硬得像沾了胶？\n拾取了「打绺的羊毛」   皮质醇 +5"
	text = enter_caption
	show()
	grab_focus()


func _show_line() -> void:
	text = enter_caption
	if dialogue_label != null and current_line < lines.size():
		dialogue_label.text = lines[current_line].strip_edges()
		if current_line + 1 < lines.size() or (bed != null and not has_wool):
			text = "继续"


func _advance() -> void:
	if bed != null and current_line + 1 >= lines.size() and not has_wool:
		dialogue_label.text = "阿泽的被子只掀开了一半。\n点击左上方的空草铺，看看他留下了什么。"
		bed.show()
		bed.grab_focus()
		hide()
		return
	if dialogue_label != null and current_line + 1 < lines.size():
		current_line += 1
		_show_line()
	else:
		_enter_workroom()


func _enter_workroom() -> void:
	disabled = true
	var state = get_node("/root/RunState")
	state.begin_exam(ate_fodder, has_bell)
	state.has_wool = has_wool
	var error := get_tree().change_scene_to_file("res://scenes/workroom.tscn")
	if error != OK:
		state.reset_run()
		disabled = false
		push_error("无法进入工作间：" + error_string(error))
