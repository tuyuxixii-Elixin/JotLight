extends CanvasLayer

signal continued

const Diagram = preload("res://scripts/workshop_diagram.gd")
const AdvancedTutorial = preload("res://scripts/advanced_tutorial.gd")
var duration: int
var order_seconds: int
var rhythm := true


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	var tutorial := AdvancedTutorial.new()
	tutorial.name = "AdvancedTutorial"
	tutorial.rhythm = rhythm
	tutorial.schedule = "%d 秒   ·   同时 2 单   ·   每单 %d 秒" % [duration, order_seconds]
	tutorial.practice_requested.connect(continued.emit)
	add_child(tutorial)
	Diagram.button(self, "BeginLevel", "跳过演示", Diagram.LEFT_ACTION, continued.emit)
