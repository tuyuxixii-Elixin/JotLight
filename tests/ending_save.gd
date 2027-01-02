extends SceneTree

const ENDING := "res://scenes/ending.tscn"
const Flow := preload("res://tests/level_flow.gd")


func _initialize() -> void:
	check.call_deferred()


func click_settings() -> void:
	var gear: Button = root.get_node("RunState/PauseMenu/Settings")
	assert(gear.is_visible_in_tree())
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = gear.get_global_rect().get_center()
		event.global_position = event.position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
		await process_frame


# 走一遍磁盘存档所用的 JSON 编解码，确保不依赖上一场景的节点或字典键类型。
func reload_ending() -> void:
	var store = root.get_node("RunState").records
	var record: Dictionary = JSON.parse_string(JSON.stringify(store.snapshot()))
	assert(record.kind == "ending")
	var saved: Dictionary = record.data
	await store.travel(record)
	assert(current_scene.scene_file_path == ENDING)
	assert(current_scene.stage == saved.stage)
	assert(is_equal_approx(current_scene.elapsed, float(saved.elapsed)))
	assert(is_equal_approx(current_scene.art.time, float(saved.art_time)))
	assert(current_scene.delivered == 12 and current_scene.failed == 2)
	assert(not current_scene.rhythm_mode and not current_scene.cue.playing)


func check() -> void:
	var run = root.get_node("RunState")
	run.records.directory += "ending_save_%s/" % Time.get_ticks_usec()
	assert(DirAccess.make_dir_recursive_absolute(run.records.directory) == OK)
	run.begin_exam(true, true, true)
	change_scene_to_file("res://scenes/workroom.tscn")
	await scene_changed
	current_scene.get_node("StartScreen").start_game()
	var game = current_scene.get_node("GameManager")
	Flow.begin(game)
	Flow.advance(game)
	Flow.advance(game)
	game.score = 70
	game.cortisol = 10
	current_scene.get_node("DeliveryWindow").delivered_count = 12
	game.order_manager.failed_count = 2
	game.order_manager.rhythm = false
	game.level_delivered = game.goal()
	game.time_left = 0
	game.end_level()
	Flow.confirm_result(game)
	assert(run.records.target() == game.ending)
	assert(run.records.chapter(5).data.stage == "final")
	game.ending._process(1.2)
	await reload_ending()
	assert(run.estimated_score == 70 and run.cortisol == 10 and run.has_bell)
	assert(current_scene.dial.text == "59.00")
	assert(current_scene.story_dialogue.speaker_name == "山羊广播")
	current_scene._process(current_scene.rating_hold())
	current_scene.enable_lamp()
	current_scene.strip.sweep(Vector2(10, 40), Vector2(80, 40))
	var mask: Dictionary = current_scene.strip.marks.duplicate()
	assert(not mask.is_empty() and not current_scene.strip.complete)
	current_scene.strip.held = true
	paused = true
	assert(not current_scene.strip.held)
	paused = false
	await reload_ending()
	assert(current_scene.strip.visible and current_scene.strip.marks == mask)
	assert(current_scene.story_dialogue.speaker_name == "林默")
	current_scene.enable_lamp()
	await reload_ending()
	assert(not current_scene.strip.visible and current_scene.strip.marks == mask)
	current_scene.enable_lamp()
	current_scene.strip.sweep(Vector2(60, 45), Vector2(412, 45))
	await reload_ending()
	assert(current_scene.stage == "revealed" and current_scene.strip.complete)
	assert(current_scene.next_button.visible and not current_scene.lamp.visible)
	current_scene.next_button.pressed.emit()
	await reload_ending()
	assert(current_scene.stage == "bell")
	current_scene._process(2.0)
	await reload_ending()
	assert("复检" in current_scene.caption.text)
	current_scene._process(current_scene.recall_hold() + 0.1)
	current_scene._process(3.5)
	current_scene.dialogue.pause_button.pressed.emit()
	assert(current_scene.paused_story)
	await reload_ending()
	assert(current_scene.paused_story and current_scene.dialogue.is_visible_in_tree())
	var stopped: float = current_scene.elapsed
	current_scene._process(5.0)
	assert(current_scene.elapsed == stopped)
	current_scene.dialogue.pause_button.pressed.emit()
	assert(not current_scene.paused_story)
	assert(current_scene.dialogue.skip_button.disabled)
	current_scene.dialogue.next_button.pressed.emit()
	await reload_ending()
	assert(current_scene.stage == "gate" and not current_scene.dialogue.is_visible_in_tree())
	# 场景切换时齿轮短暂隐藏，第一个渲染帧完成后才可点。
	await process_frame
	await process_frame
	await click_settings()
	assert(paused and run.menu.sheet.visible)
	var frozen: float = current_scene.elapsed
	await process_frame
	assert(current_scene.elapsed == frozen and not current_scene.art.unlocked)
	await click_settings()
	assert(not paused and current_scene.stage == "gate")
	current_scene.unlock()
	current_scene._process(0.58)
	await reload_ending()
	assert(current_scene.art.unlocked and current_scene.art.opening > 0 and current_scene.art.opening < 1)
	assert(current_scene.art.has_node("BeyondGate") and current_scene.art.beyond_gate)
	current_scene._process(0.65)
	current_scene._process(0.69)
	await reload_ending()
	assert(current_scene.art.opening == 1.0 and not current_scene.story_dialogue.visible)
	assert(current_scene.stage == "echo" and current_scene.art.entry_progress > 0.5)
	current_scene._process(0.8)
	await reload_ending()
	assert(current_scene.stage == "gallery" and current_scene.door_button.disabled)
	run.record_result(85, 100)
	current_scene.show_archive_notice(false)
	await reload_ending()
	assert(current_scene.stage == "archive_notice" and "校准度满值" in current_scene.caption.text)
	current_scene.finish_review_archive()
	await reload_ending()
	assert(current_scene.archive_status.visible)
	assert("No.032" in current_scene.archive_status.text and not current_scene.archive_from_review)
	assert(current_scene.late_ambience.playing and run.specimen and run.soundtrack.track == "archive")
	run.record_result(85, 30, true)
	current_scene.show_failure()
	assert(not current_scene.voice.playing)
	await reload_ending()
	assert("有效交付量" in current_scene.caption.text and current_scene.retry_button.visible)
	current_scene.title_button.pressed.emit()
	assert(current_scene.stage == "title" and run.records.location() == "title")
	assert(run.records.snapshot().is_empty())
	run.soundtrack.stop()
	unload_current_scene()
	var until := Time.get_ticks_msec() + 220
	while Time.get_ticks_msec() < until:
		OS.delay_msec(10)
		await process_frame
	print("ENDING SAVE PASS: UV marks, lamp, timed dialogue, gate, scores, archive, failure, title")
	quit()
