extends "res://scripts/workshop_tutorial.gd"

const PAGES := ["新机器", "冲刺", "绿色禁区", "空手休息"]
const ADVANCED := [Diagram.Lesson.MACHINES, Diagram.Lesson.SPRINT, Diagram.Lesson.WARNING, Diagram.Lesson.REST]
var schedule := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	phase_index = 1
	build_lessons(PAGES, ADVANCED, "第二轮   ·   动图教学", schedule)
