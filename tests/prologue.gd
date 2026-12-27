extends SceneTree

const Flow = preload("res://tests/level_flow.gd")

var room
var state

func _initialize():
	check.call_deferred()

func mouse(pos: Vector2, kind: String):
	var e
	if kind == "move":
		e = InputEventMouseMotion.new()
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
	else:
		e = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = kind == "down"
	e.position = pos
	e.global_position = pos
	root.push_input(e,true)
	await process_frame

func click(pos: Vector2):
	await mouse(pos,"down")
	await mouse(pos,"up")

func press(b):
	assert(b.is_visible_in_tree())
	await click(b.get_global_rect().get_center())

func type_key(code: int):
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.unicode = code if code <= 127 else 0
		event.pressed = down
		root.push_input(event,true)
		await process_frame

func back():
	await press(room.overlay.get_node("Back"))
	assert(not room.overlay.visible)

func scan():
	var area: Rect2 = room.strip.get_global_rect()
	var start := area.position + Vector2(17,41)
	await mouse(start,"down")
	await mouse(start + Vector2(5,0),"move")
	await mouse(start + Vector2(5,0),"up")
	assert(not room.strip.complete)
	await mouse(start,"down")
	await mouse(area.end-Vector2(14,41),"move")
	await mouse(area.end-Vector2(14,41),"up")
	assert(room.strip.complete)

func check():
	state = root.get_node("RunState")
	for feed in [false,true]:
		change_scene_to_file("res://scenes/prologue.tscn")
		await scene_changed
		await process_frame
		room = current_scene
		if feed:
			await type_key(KEY_P)
			assert(room.paused_story)
			await type_key(KEY_SPACE)
			assert(not room.paused_story and room.reel.shot == "friend")
			await click(room.global_position + Vector2(625, 650))
			assert(room.index == 2)
			await type_key(KEY_P)
			await press(room.skip)
			assert(not room.paused_story)
			assert(not room.reel.visible and not room.art.night)
		else:
			for i in room.INTRO.size():
				assert(room.reel.shot == room.INTRO[i][1])
				assert(room.reel.visible and not room.portrait.visible)
				await press(room.next)
		assert(room.phase == "room" and not state.has_bell and state.cortisol == 0)
		await click(room.global_position+Vector2(1090,242))
		assert(not room.overlay.visible)
		assert(room.words.text == "好像还有什么东西……")
		await press(room.get_node("GrassButton"))
		assert(not state.ate_fodder)
		await press(room.get_node("DeskButton"))
		assert(not room.strip.is_visible_in_tree() and room.crossed_out.visible)
		await press(room.action)
		assert(room.page == "back" and room.exhibit.texture == room.Props.get_art("letter_back"))
		await press(room.action)
		await back()
		for spot in room.spots:
			assert(spot.text == "")
		if not feed:
			await press(room.get_node("RulesButton"))
			assert(room.page == "rules" and room.RULES.size() == 5)
			assert(room.exhibit.texture == room.Props.get_art("rules") and room.exhibit.material == null)
			assert("绿" in room.body.text and "06 " not in room.body.text)
			await type_key(KEY_ESCAPE)
			assert(not room.overlay.visible)
			assert(room.words.text.is_empty() and not room.dialogue.visible)
			assert(room.sound.tracks.door_wind.playing)
		await click(room.global_position+Vector2(114,316))
		assert(not room.overlay.visible and not room.has_lamp)
		await mouse(room.global_position+Vector2(110,450),"down")
		await mouse(room.global_position+Vector2(170,450),"move")
		await mouse(room.global_position+Vector2(170,450),"up")
		assert(not room.art.cleared and room.bucket.position == room.bucket_home)
		await mouse(room.global_position+Vector2(110,450),"down")
		await mouse(room.global_position+Vector2(395,450),"move")
		await mouse(room.global_position+Vector2(395,450),"up")
		assert(room.art.cleared and not room.overlay.visible and not room.has_lamp)
		await press(room.get_node("CabinetButton"))
		await press(room.action)
		assert(room.has_lamp and not room.lamp_on)
		await press(room.action)
		assert(room.page == "lock_note" and room.clue_art.visible and "059" not in room.body.text)
		assert("规则" in room.body.text or "守则" in room.body.text)
		await back()
		if feed:
			await press(room.get_node("RulesButton"))
			await press(room.lamp)
			assert(not room.strip.visible and state.cortisol == 0)
			await back()
		await press(room.get_node("BoxButton"))
		assert(room.dial.visible and room.dial.combination() == "000")
		await press(room.action)
		assert(not state.has_bell and not room.has_room_key)
		if not feed:
			assert(not room.strip.visible)
			await press(room.lamp)
		assert(room.lamp_on and room.strip.is_visible_in_tree())
		await scan()
		assert(room.dial.visible and "059" not in room.strip.message)
		assert(room.strip.message.count("丨") == 9)
		await press(room.action)
		assert(not state.has_bell)
		assert(room.dial.wheels[0].has_focus())
		for turn in 5:
			await press(room.dial.get_node("Up1"))
		await press(room.dial.get_node("Down2"))
		assert(room.dial.combination() == "059")
		await press(room.action)
		assert(state.has_bell and room.has_room_key and state.cortisol == 5)
		await press(room.action)
		await press(room.action)
		assert(room.page == "record_back" and room.exhibit.texture == room.Props.get_art("note_book_back"))
		await back()
		if feed:
			await press(room.get_node("GrassButton"))
			assert(state.ate_fodder)
			await back()
		await press(room.get_node("DeskButton"))
		await mouse(room.strip.global_position+Vector2(21,36),"down")
		await mouse(room.strip.global_position+Vector2(55,36),"move")
		await mouse(room.strip.global_position+Vector2(55,36),"up")
		var progress = room.coverage.letter.size()
		assert(progress > 0 and not room.strip.complete)
		await press(room.lamp)
		assert(not room.strip.visible)
		await back()
		await press(room.get_node("DeskButton"))
		await press(room.lamp)
		assert(room.strip.marks.size() == progress)
		await scan()
		await back()
		await press(room.get_node("DeskButton"))
		assert(room.strip.complete and state.cortisol == 10 and not room.crossed_out.visible)
		await back()
		await click(room.global_position+Vector2(1090,242))
		assert(not room.overlay.visible)
		assert(room.words.text == "好像还有什么东西……")
		for i in 2:
			await press(room.get_node("BedButton"))
			assert(state.cortisol == 15)
			await back()
		await click(room.global_position+Vector2(1090,242))
		await back()
		await click(room.global_position+Vector2(1090,242))
		assert(room.page == "leave" and room.clue_art.visible)
		await press(room.action)
		assert(room.phase == "exit")
		for i in room.EXIT.size()-1:
			if i == 0:
				await type_key(KEY_SPACE)
			elif i == 1:
				await click(room.global_position + Vector2(625, 284))
			else:
				await press(room.next)
			assert(room.index == i + 1)
		assert(room.reel.shot == "note")
		await press(room.next)
		assert(room.phase == "door_wait" and room.workroom_handle.visible)
		assert(not room.pause_btn.visible and not room.next.visible)
		await click(room.workroom_handle.global_position + room.workroom_handle.size * 0.5)
		assert(room.leaving and room.sound.tracks.gate_open.playing)
		await scene_changed
		assert(current_scene.name == "Workroom")
		assert(state.has_wool and state.has_bell and state.ate_fodder == feed)
		assert(current_scene.get_node("GameManager").cortisol == (0 if feed else 15))
		current_scene.get_node("StartScreen").start_game()
		var manager = current_scene.get_node("GameManager")
		manager.begin_level()
		manager.change_cortisol(100)
		assert(not paused and manager.level_transition == null and manager.game_finished)
		var failure = manager.ending
		assert(failure.stage == "failure" and failure.dial == null)
		failure.retry_button.pressed.emit()
		await scene_changed
		assert(state.has_bell and state.has_wool and not state.specimen)
		assert(current_scene.get_node("GameManager").cortisol == (0 if feed else 15))
		if feed:
			current_scene.get_node("StartScreen").start_game()
			manager = current_scene.get_node("GameManager")
			Flow.begin(manager)
			Flow.advance(manager)
			Flow.advance(manager)
			manager.score = 59
			manager.time_left = 0.01
			await process_frame
			await process_frame
			Flow.confirm_result(manager)
			var ending = manager.ending
			assert(state.has_bell and state.from_prologue and ending.stage == "final")
			await create_timer(2.2).timeout
			await press(ending.lamp)
			var strip: Vector2 = ending.strip.global_position + Vector2(12,45)
			await mouse(strip, "down")
			await mouse(strip + Vector2(390,0), "move")
			await mouse(strip + Vector2(390,0), "up")
			assert(ending.stage == "revealed")
			await press(ending.next_button)
			await create_timer(5.3).timeout
			assert(state.has_bell and ending.stage == "gate")
			await mouse(ending.page.global_position + ending.BELL, "down")
			await mouse(ending.page.global_position + ending.SENSOR, "move")
			await mouse(ending.page.global_position + ending.SENSOR, "up")
			assert(ending.stage == "pass" and ending.art.unlocked)
			# 快速模拟结束时铃声还在独立的音频线程中。
			ending.cue.stop()
			ending.cue.stream = null
			for i in 22:
				OS.delay_msec(10)
				await process_frame
			print("PROLOGUE BELL PASS: retry, 3 levels, 59 score, UV and gate")
		print("DORM PASS feed=",feed)
		paused = false
	quit()
