extends Node

# 各轮只按有效交付量判定。生产预估值不决定公示分或结局。
const FINAL_SCORE := 59
const EXCELLENT_LINE := 85
const SCORE_LIMIT := 100
const START_SCORE := 35
const CORTISOL_LIMIT := 100

# 序章状态和结算快照。生产过程的实时数值由 GameManager 维护。
var from_prologue := false
var ate_fodder := false
var has_bell := false
var has_wool := false
var estimated_score := START_SCORE
var cortisol := 15
var specimen := false
var exam_failed := false
var reduce_flashes := false
var tile_clue := false
var retry_mode := -1
var workshop_tutorial_seen := false
var menu
var records
var soundtrack := preload("res://scripts/game_audio.gd").new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	ThemeDB.fallback_font = preload("res://assets/fonts/shiver.tres")
	add_child(preload("res://scripts/night_light.gd").new())
	add_child(soundtrack)
	records = preload("res://scripts/progress_store.gd").new(self)
	reduce_flashes = bool(records.settings.get_value("game", "reduce_flashes", false))
	menu = preload("res://scripts/pause_menu.gd").new()
	menu.name = "PauseMenu"
	add_child(menu)


func menu_blocks_input(event: InputEvent) -> bool:
	return menu != null and menu.blocks_input(event)


func unlock_chapter(index: int) -> void:
	records.remember_chapter(index)


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode != KEY_F11 and not (event.alt_pressed and event.keycode == KEY_ENTER):
		return
	toggle_fullscreen()
	get_viewport().set_input_as_handled()


func toggle_fullscreen() -> void:
	var window := get_window()
	var fullscreen := window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	window.mode = Window.MODE_WINDOWED if fullscreen else Window.MODE_FULLSCREEN
	menu.display_changed(not fullscreen)


func reset_run() -> void:
	from_prologue = false
	ate_fodder = false
	has_bell = false
	has_wool = false
	estimated_score = START_SCORE
	cortisol = 15
	specimen = false
	exam_failed = false
	tile_clue = false
	retry_mode = -1


func begin_exam(with_fodder: bool, with_bell: bool, with_wool := false) -> void:
	reset_run()
	from_prologue = true
	ate_fodder = with_fodder
	has_bell = with_bell
	has_wool = with_wool
	cortisol = 0 if ate_fodder else 15


func prepare_exam_retry() -> void:
	if from_prologue:
		begin_exam(ate_fodder, has_bell, has_wool)
	else:
		reset_run()


func record_result(points: int, pressure: int, failed := false) -> void:
	estimated_score = clampi(points, 0, SCORE_LIMIT)
	cortisol = clampi(pressure, 0, CORTISOL_LIMIT)
	specimen = cortisol >= CORTISOL_LIMIT
	exam_failed = failed and not specimen


func is_exam_failed() -> bool:
	return exam_failed
