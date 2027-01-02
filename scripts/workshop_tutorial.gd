extends Control

signal dismissed
signal practice_requested
signal mode_selected(use_rhythm: bool)

const Diagram = preload("res://scripts/workshop_diagram.gd")
const TABS := ["做第一单", "认机器", "看订单", "按键"]
# 保存的教学页序为流程、机器、订单、按键，沿用旧顺序。
const FIRST := [Diagram.Lesson.FLOW, Diagram.Lesson.MACHINES, Diagram.Lesson.ORDERS, Diagram.Lesson.CONTROLS]

var rhythm := true
var page: int
var tabs: Array[Button] = []
var lessons: Array
var demo: Diagram
var cover: Diagram.Print
var animation: Tween
var next_button: Button
var phase_index := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	build_lessons(TABS, FIRST, "第一轮   ·   动图教学", "F11   /   Alt + Enter   切换全屏")
	Diagram.button(self, "ReturnManual", "返回手册", Diagram.LEFT_ACTION, close)


func build_lessons(titles: Array, kinds: Array, heading: String, footer: String) -> void:
	size = Vector2(1280, 720)
	lessons = kinds
	cover = Diagram.cover(self, heading, footer)
	for index in titles.size():
		tabs.append(Diagram.tab(self, "Lesson%d" % index, titles[index], index, show_page))
	next_button = Diagram.button(self, "NextLesson", "", Diagram.RIGHT_ACTION, advance)
	show_page(0)
	next_button.grab_focus()


func show_page(index: int) -> void:
	page = index
	if animation:
		animation.kill()
	if is_instance_valid(demo):
		remove_child(demo)
		demo.queue_free()
	for i in tabs.size():
		tabs[i].set_pressed_no_signal(i == page)
	next_button.text = "开始实操练习" if page == tabs.size() - 1 else "下一页"
	demo = Diagram.new()
	demo.name = "LessonDemo"
	add_child(demo)
	demo.setup(lessons[index], rhythm, phase_index)
	demo.mode_selected.connect(func(use_rhythm: bool):
		rhythm = use_rhythm
		mode_selected.emit(use_rhythm)
	)
	animation = create_tween().set_loops()
	animation.tween_method(demo.pose, 0.0, 8.0, 8.0)


func advance() -> void:
	if page == tabs.size() - 1:
		practice_requested.emit()
	else:
		show_page(page + 1)


func close() -> void:
	if animation:
		animation.kill()
	hide()
	dismissed.emit()
	queue_free()
