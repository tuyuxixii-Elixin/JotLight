extends CanvasLayer

signal continued

const UI = preload("res://scripts/game_ui.gd")
const AdvancedTutorial = preload("res://scripts/advanced_tutorial.gd")
var duration: int
var order_seconds: int
var rhythm := true
var mat_penalty := 5
var mat_limit := 3


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	var tutorial := AdvancedTutorial.new()
	tutorial.name = "AdvancedTutorial"
	tutorial.rhythm = rhythm
	tutorial.mat_penalty = mat_penalty
	tutorial.mat_limit = mat_limit
	tutorial.schedule = "本关 %d 秒 · 最多同时 2 单 · 新单 %d 秒" % [duration, order_seconds]
	tutorial.practice_requested.connect(func(): continued.emit())
	add_child(tutorial)
	make_begin_button("跳过动图", Rect2(88, 631, 226, 52))


func make_begin_button(caption: String, bounds: Rect2) -> Button:
	var button := Button.new()
	button.name = "BeginLevel"
	button.text = caption
	button.position = bounds.position
	button.size = bounds.size
	button.add_theme_font_size_override("font_size", 21)
	UI.skin(button)
	add_child(button)
	button.pressed.connect(func(): continued.emit())
	return button
