extends RefCounted

# 玩家手动存档和最近一次抵达各关时的状态分开保存。
const SCENES := {
	"title": "res://scenes/title.tscn", "dorm": "res://scenes/prologue.tscn",
	"exam": "res://scenes/workroom.tscn", "ending": "res://scenes/ending.tscn",
}
const FLAGS := ["from_prologue", "ate_fodder", "has_bell", "has_wool", "specimen",
	"tile_clue", "workshop_tutorial_seen", "exam_failed"]
const NUMBERS := ["estimated_score", "cortisol", "retry_mode"]
const FORMAT := 1
const CHAPTERS := ["深夜回忆", "宿舍调查", "第一关 · 初次上工", "第二关 · 新增工位",
	"第三关 · 最后冲刺", "本日定级"]
var state
var loading := false
var reviewing := false
var directory := "user://records/"
var settings := ConfigFile.new()
var message := ""


func _init(owner_node: Node) -> void:
	state = owner_node
	if DisplayServer.get_name() == "headless" or ("--capture" in OS.get_cmdline_user_args() and OS.has_feature("editor")):
		directory = "res://.godot/test_records/"
	DirAccess.make_dir_recursive_absolute(directory)
	settings.load(directory + "preferences.cfg")


func target():
	var scene = state.get_tree().current_scene
	if not is_instance_valid(scene):
		return null
	var game = scene.get_node_or_null("GameManager")
	if game != null:
		return game.ending if is_instance_valid(game.ending) else game
	return scene


func location() -> String:
	var node = target()
	if node == null:
		return ""
	if node.name == "GameManager":
		return "exam"
	if node.scene_file_path == SCENES.dorm:
		return "dorm"
	if node.scene_file_path in [SCENES.title, SCENES.ending]:
		return "title" if node.stage == "title" else "ending"
	return ""


func snapshot() -> Dictionary:
	var kind := location()
	if kind not in ["dorm", "exam", "ending"]:
		return {}
	var node = target()
	var progress: Dictionary = node.menu_snapshot()
	if progress.is_empty():
		return {}
	var flags := {}
	for key in FLAGS + NUMBERS:
		flags[key] = state.get(key)
	return {"kind": kind, "run": flags, "data": progress,
		"time": Time.get_datetime_string_from_system(false, true)}


func _write(key: String, record: Dictionary) -> bool:
	message = ""
	if record.is_empty():
		message = "当前画面无法保存，请稍后再试。"
		return false
	var path := directory + key + ".json"
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file != null:
		var body := JSON.stringify(record, "", true, true)
		file.store_string(JSON.stringify({"format": FORMAT, "body": body, "check": body.sha256_text()}))
		file.flush()
		var ok := file.get_error() == OK
		file.close()
		if ok and DirAccess.rename_absolute(path + ".tmp", path) == OK:
			return true
	message = "保存失败，请检查本机剩余空间。"
	return false


func _read(key: String) -> Dictionary:
	var path := directory + key + ".json"
	if not FileAccess.file_exists(path):
		return {}
	var envelope = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not envelope is Dictionary or envelope.get("format") != FORMAT:
		return {}
	var body = envelope.get("body")
	if not body is String or body.sha256_text() != envelope.get("check"):
		return {}
	var record = JSON.parse_string(body)
	if not record is Dictionary or record.get("kind") not in ["dorm", "exam", "ending"]:
		return {}
	if not record.get("data") is Dictionary or not record.get("run") is Dictionary:
		return {}
	return record


func slot(index: int) -> Dictionary:
	return _read("slot_%d" % index)


func latest_save() -> Dictionary:
	# 只读取真实存档。chapter() 还会为没到过的关卡生成试跑数据。
	var latest := {}
	for key in ["slot_1", "slot_2", "slot_3", "chapter_1", "chapter_2", "chapter_3", "chapter_4"]:
		var record := _read(key)
		var stamp = record.get("time")
		# 存档时间为固定宽度的本地日期时间。同秒优先手动存档。
		if stamp is String and stamp.length() == 19 and stamp > latest.get("time", ""):
			latest = record
	return latest


func slot_exists(index: int) -> bool:
	return FileAccess.file_exists(directory + "slot_%d.json" % index)


func save_slot(index: int) -> bool:
	return _write("slot_%d" % index, snapshot())


func remember_chapter(index: int) -> void:
	if loading or reviewing or index < 1 or index > 4:
		return
	var record := snapshot()
	if record.is_empty():
		return
	if not _write("chapter_%d" % index, record):
		push_warning(message)


func chapter(index: int) -> Dictionary:
	# 序章分为回忆和自由调查。未抵达的车间关卡可独立试跑。
	if index == 0:
		return {"kind": "dorm", "data": {}}
	if index == 1:
		return {"kind": "dorm", "data": {"phase": "room"}}
	var saved := _read("chapter_%d" % (index - 1))
	if not saved.is_empty() or index == 5:
		return saved
	return {"kind": "exam", "run":{"has_bell":true, "has_wool":true, "from_prologue":true},
		"data": {"phase":index - 1, "chapter_start":true, "delivered":[0,5,13][index-2],
		"penalties":[[],[30],[30,60]][index-2],
		"score":[state.START_SCORE, 45, 59][index - 2], "cortisol":15, "rhythm":true}}


func describe(record: Dictionary) -> String:
	var data: Dictionary = record.get("data", {})
	return str(data.get("label", {"dorm":"宿舍调查", "exam":"生产考核",
		"ending":"本日定级"}.get(record.get("kind", ""), "标题画面")))


func travel(record: Dictionary) -> void:
	if loading or record.is_empty() or not SCENES.has(record.get("kind")):
		return
	var tree: SceneTree = state.get_tree()
	loading = true
	var status := tree.change_scene_to_file(SCENES[record.kind])
	if status != OK:
		loading = false
		state.menu.notice("场景读取失败，请重新选择。")
		return
	reviewing = record.get("review_jump", false)
	state.menu.dismiss(false)
	state.soundtrack.stop()
	state.soundtrack.dialogue_paused = false
	tree.paused = false
	state.reset_run()
	# 车间会根据序章物品初始化，宿舍则会在 ready 里重置状态。
	_apply_run(record.get("run", {}))
	await tree.scene_changed
	_apply_run(record.get("run", {}))
	var data: Dictionary = record.get("data", {})
	if not data.is_empty():
		if reviewing: data["review_jump"] = true
		target().restore_menu_snapshot(data)
	loading = false


func _apply_run(run: Dictionary) -> void:
	for key in FLAGS:
		if run.has(key):
			state.set(key, bool(run[key]))
	for key in NUMBERS:
		if run.has(key):
			state.set(key, int(run[key]))
