extends CanvasLayer

const UI = preload("res://scripts/game_ui.gd")
const Tutorial = preload("res://scripts/workshop_tutorial.gd")
const Diagram = preload("res://scripts/workshop_diagram.gd")
enum Page { ORDERS, FLOW, MACHINES, CONTROLS }

var rhythm := true
var mode: Button
var pages: Array[Diagram] = []
var machine_page: Diagram
var page_tabs := ButtonGroup.new()
var active_page := Page.ORDERS


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	var run_state = get_node("/root/RunState")
	if run_state.retry_mode >= 0:
		rhythm = run_state.retry_mode == 1
		run_state.retry_mode = -1
	Diagram.cover(self, "第一轮   ·   %d 秒" % ceili($"../GameManager".level_time_left()))
	mode = Diagram.button(self, "Mode", "", Rect2(850, 24, 338, 56), switch_mode, 20)
	var ids := ["Orders", "Flow", "Machine", "Controls"]
	var captions := ["看订单", "做第一单", "认机器", "按键"]
	for i in ids.size():
		var tab := Diagram.tab(self, ids[i] + "Tab", captions[i], i, show_page)
		tab.button_group = page_tabs
		var sheet := Diagram.new()
		sheet.name = ids[i] + "Page"
		add_child(sheet)
		sheet.setup(i, rhythm)
		pages.append(sheet)
	machine_page = pages[Page.MACHINES]
	show_page(Page.ORDERS)
	refresh_mode()
	Diagram.button(self, "WatchTutorial", "观看演示", Rect2(92, 629, 234, 58), show_tutorial)
	Diagram.label(self, "皮质醇达到 100 将终止考核", Rect2(330, 634, 620, 46), 21, Diagram.GOLD)
	var begin := Diagram.button(self, "BeginExam", "开始实操练习", Rect2(934, 629, 254, 58), launch)
	begin.grab_focus()
	if not run_state.workshop_tutorial_seen:
		show_tutorial()
	run_state.unlock_chapter(1)


func show_tutorial() -> void:
	get_node("/root/RunState").workshop_tutorial_seen = true
	var tutorial := Tutorial.new()
	tutorial.name = "WorkshopTutorial"
	tutorial.rhythm = rhythm
	tutorial.dismissed.connect($BeginExam.grab_focus)
	tutorial.practice_requested.connect(func(): start_game(rhythm, true))
	add_child(tutorial)


func show_page(page: Page) -> void:
	active_page = page
	for i in pages.size():
		pages[i].visible = i == page
		page_tabs.get_buttons()[i].set_pressed_no_signal(i == page)


func refresh_mode() -> void:
	mode.text = "节奏模式   /   切换至经典" if rhythm else "经典模式   /   切换至节奏"
	machine_page.rhythm = rhythm
	machine_page.queue_redraw()


func switch_mode() -> void:
	preload("res://scripts/game_audio.gd").effect(self, "05_dial", -16)
	rhythm = not rhythm
	refresh_mode()


func launch() -> void:
	start_game(rhythm, true)


func start_game(use_rhythm := false, with_practice := false) -> void:
	prepare_workshop(use_rhythm)
	if with_practice:
		get_tree().paused = false
		$"../GameManager".start_practice()
	else:
		$"../GameManager".show_level_start()


func prepare_workshop(use_rhythm: bool) -> void:
	var gauge = preload("res://scripts/rhythm_hud.gd").new()
	gauge.name = "RhythmHUD"
	gauge.player = $"../Player"
	gauge.game = $"../GameManager"
	gauge.player.rhythm = use_rhythm
	$"../HUD".add_child(gauge)
	if use_rhythm:
		$"../OrderManager".enable_rhythm()
		for machine in get_tree().get_nodes_in_group("machines"):
			machine.enable_rhythm(gauge)
	hide()
	queue_free()


func restore_manual(data: Dictionary) -> void:
	rhythm = data.get("rhythm", rhythm)
	refresh_mode()
	var index := clampi(int(data.get("page", 0)), 0, Page.CONTROLS)
	show_page(index)
	var tutorial = get_node_or_null("WorkshopTutorial")
	if data.stage == "tutorial":
		if tutorial == null:
			show_tutorial()
			tutorial = get_node("WorkshopTutorial")
		tutorial.rhythm = rhythm
		tutorial.show_page(clampi(int(data.get("tutorial_page", 0)), 0, tutorial.TABS.size() - 1))
	elif tutorial != null:
		tutorial.close()
