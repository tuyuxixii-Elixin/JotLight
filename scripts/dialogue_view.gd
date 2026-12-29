extends Control

const UI = preload("res://scripts/game_ui.gd")
const LINMO_TAG = preload("res://assets/ui/ui_name_linmo.png")
const BROADCAST_TAG = preload("res://assets/ui/ui_name_goat.png")
const BOUNDS := Rect2(66,559,1148,151)

var words: Label
var speaker: Label
var nameplate: TextureRect


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var parchment := Rect2(0,22,size.x,size.y-22)
	UI.image(self,"dialogue",parchment)
	nameplate = UI.image(self,"name_linmo",Rect2(32,0,158,42))
	speaker = Label.new()
	add_child(speaker)
	UI.ink(speaker,Rect2(32,0,158,42),17)
	speaker.add_theme_color_override("font_color",Color("f5dfb4"))
	if words == null:
		words = Label.new()
		add_child(words)
	else:
		words.reparent(self,false)
	# 正文从羊皮卷内边距计算，避免碰到角饰。UI.ink 同时居中对齐两轴。
	UI.ink(words,parchment.grow_individual(-76,-16,-76,-16),23)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_theme_constant_override("line_spacing",3)


func set_speaker(speaker_name: String, on_right := false) -> void:
	var tag_x := size.x - 190.0 if on_right else 32.0
	nameplate.position.x = tag_x
	speaker.position.x = tag_x
	speaker.text = speaker_name
	nameplate.texture = BROADCAST_TAG if "广播" in speaker_name else LINMO_TAG
	nameplate.visible = not speaker_name.is_empty()
