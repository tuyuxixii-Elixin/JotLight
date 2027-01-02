extends SceneTree

var room
var state


func _initialize() -> void:
	check.call_deferred()


func reload_room() -> void:
	state.menu.open()
	assert(paused and state.menu.sheet.visible)
	var record: Dictionary = JSON.parse_string(JSON.stringify(state.records.snapshot()))
	await state.records.travel(record)
	room = current_scene
	assert(not paused and not state.menu.sheet.visible)
	assert(room.phase == record.data.phase)
	assert(state.cortisol == record.run.cortisol)
	if room.next.is_visible_in_tree():
		assert(room.dialogue.get_global_rect().encloses(room.next.get_global_rect()))
		assert(room.next.get_global_rect().end.x < room.skip.get_global_rect().position.x)
	assert(room.lamp.position.x >= 1190 and room.lamp.position.y > 150 and room.lamp.get_rect().end.x <= 1280)


func check() -> void:
	state = root.get_node("RunState")
	change_scene_to_file("res://scenes/prologue.tscn")
	await scene_changed
	room = current_scene
	for i in 3: room.advance()
	room._process(1.25)
	room.toggle_pause()
	await reload_room()
	assert(room.paused_story and room.reel.shot == "friend" and room.clock == 1.25)
	assert(room.dialogue.speaker.text == "阿泽" and room.words.text == room.INTRO[3][3])
	room.explore()
	room.toggle_pause()
	await reload_room()
	assert(room.paused_story and room.dialogue.visible and room.skip.disabled)
	assert(room.words.text.begins_with("天亮了。") and room.state.soundtrack.dialogue_paused)
	if room.voice.duration_for("linmo_04") > 0.0:
		assert(room.voice.has_stream_playback() and room.voice.stream_paused and room.voice.active_id == "linmo_04")
		room.toggle_pause()
		assert(room.voice.playing)
	room.next.pressed.emit()
	assert(not room.paused_story and not room.voice.playing and not room.dialogue.visible)
	room.dragging = true
	room.bucket.position.x += 40
	paused = true
	assert(not room.dragging and room.bucket.position == room.bucket_home)
	paused = false
	room.art.cleared = true
	room.locker()
	room.use_action()
	await reload_room()
	assert(room.page == "lamp" and room.has_lamp and room.art.cleared)
	room.use_action()
	assert(room.page == "lock_note")
	room.close()
	room.rules()
	room.close()
	room.toggle_lamp()
	room.letter()
	room.strip.sweep(Vector2(5, 25), Vector2(50, 25))
	var marks: Dictionary = room.coverage.letter.duplicate()
	assert(not marks.is_empty() and not room.strip.complete)
	room.strip.held = true
	paused = true
	assert(not room.strip.held)
	paused = false
	await reload_room()
	assert(room.page == "letter" and room.rules_read and room.lamp_on)
	assert(room.strip.marks == marks and room.strip.visible)
	room.strip.sweep(Vector2(0, 25), Vector2(252, 25))
	assert(room.strip.complete and state.cortisol == 5)
	await reload_room()
	assert(room.words.text == room.HINTS.letter and room.page == "letter")
	room.next.pressed.emit()
	await reload_room()
	assert(room.page == "letter" and room.overlay.visible and not room.dialogue.visible)
	assert(room.strip.complete and state.cortisol == 5)
	room.close()
	room.crate()
	room.strip.sweep(Vector2(0, 41), Vector2(721, 41))
	room.dial.turn(1, 5)
	room.unlock()
	var feedback: String = room.hint.text
	await reload_room()
	assert(room.dial.visible and room.dial.combination() == "050" and room.dial.windows[1].text == "5")
	assert(room.hint.text == feedback and room.strip.complete)
	room.dial.turn(2, -1)
	room.unlock()
	assert(room.page == "opened" and state.has_bell and not room.has_room_key)
	room.close()
	room.pick_key()
	assert(room.has_room_key)
	room.keyboard_focus = true
	room.crate()
	await reload_room()
	assert(room.lid_closed and not room.art.open and room.get_node("GrassButton").visible)
	room.record()
	room.use_action()
	await reload_room()
	assert(room.page == "record_back" and room.overlay.visible)
	room.close()
	room.grass()
	room.close()
	room.bed()
	room.close()
	assert(room.warned and state.cortisol == 15)
	room._process(1.5)
	var left: float = room.warning_left
	await reload_room()
	assert(room.dialogue.visible and room.words.text == room.Reel.WARNING)
	assert(not room.skip.disabled)
	assert(is_equal_approx(room.warning_left, left) and room.art.ready_door)
	room.toggle_pause()
	room._process(10.0)
	assert(is_equal_approx(room.warning_left, left))
	room.next.pressed.emit()
	assert(not room.paused_story and room.warning_left == 0.0)
	assert(room.dialogue.speaker.text == "林默" and "终审" in room.words.text)
	assert(room.skip.disabled)
	room.next.pressed.emit()
	assert(not room.dialogue.visible and room.art.ready_door and room.phase == "room")
	assert(state.has_wool and state.ate_fodder and state.has_bell)
	state.menu.bag.toggle()
	assert(not state.menu.bag.slots.wool.disabled and not state.menu.bag.slots.bell.disabled)
	assert(not state.menu.bag.slots.key.disabled and room.status.caption.get_line_count() == 1)
	assert(room.status.reading == state.cortisol and room.status.meter.get_line_count() == 1)
	state.menu.dismiss()
	room.door()
	await reload_room()
	assert(room.page == "leave" and room.action.visible)
	room.use_action()
	room._process(room.story_line_duration(room.EXIT[0])*0.74)
	room.toggle_pause()
	var framing: Transform2D = room.art.get_transform()
	await reload_room()
	assert(room.reel.shot == "threshold" and room.paused_story)
	assert(is_equal_approx(room.art.departure, 0.74) and room.art.get_transform().is_equal_approx(framing))
	room._process(1.0)
	assert(is_equal_approx(room.art.departure, 0.74))
	room.advance()
	room._process(room.story_line_duration(room.EXIT[1])*0.72)
	await reload_room()
	assert(room.reel.shot == "entry" and is_equal_approx(room.reel.t, room.EXIT[1][0]*0.72))
	room.advance()
	room._process(0.8)
	await reload_room()
	assert(room.reel.shot == "hand" and is_equal_approx(room.clock, 0.8))
	assert(not room.lamp.visible and not room.overlay.visible)
	# 删除的两段过场在旧存档中应直接接上工作间广播，不再闪现其配音或图片。
	var old := room.menu_snapshot() as Dictionary
	old.erase("exit_cue")
	for i in [1,2,3,4,7]:
		old.index = i
		room.restore_menu_snapshot(old)
		assert(room.reel.shot == {1:"entry",2:"entry",3:"entry",4:"hand",7:"waste"}[i])
		assert(is_equal_approx(room.clock,0.0 if i<3 else 0.8))
	while room.phase == "exit": room.advance()
	await reload_room()
	assert(room.phase == "door_wait" and room.workroom_handle.visible and room.reel.shot == "workshop_door")
	assert(room.has_room_key and room.has_lamp and room.found.has("letter"))
	assert(not room.skip.visible and not room.pause_btn.visible and not room.next.visible)
	unload_current_scene()
	# 固定帧率下，时钟会快于独立的音频线程。
	for i in 22:
		OS.delay_msec(10)
		await process_frame
	print("DORM SAVE PASS: story clock, lamp, UV marks, lock, clues, warning, exit and door")
	quit()
