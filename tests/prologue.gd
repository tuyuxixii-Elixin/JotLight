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

func check_room_controls():
	assert(room.dialogue.visible and not room.dialogue.silent)
	assert(room.next.is_visible_in_tree() and room.next.text == "下一句" and room.next.icon != null)
	assert(room.pause_btn.is_visible_in_tree() and room.pause_btn.icon != null)
	assert(room.skip.is_visible_in_tree() and room.skip.disabled)

func check_no_controls():
	assert(not room.dialogue.sheet.is_visible_in_tree())
	for b in [room.next,room.pause_btn,room.skip]:
		assert(not b.is_visible_in_tree())

func right_click():
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.position = room.skip.get_global_rect().get_center()
	for down in [true,false]:
		right.pressed = down
		root.push_input(right,true)
		await process_frame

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
			assert(not room.paused_story and room.reel.shot == "sun")
			await click(room.global_position + Vector2(625, 650))
			assert(room.index == 2)
			await type_key(KEY_P)
			await press(room.skip)
			assert(not room.paused_story)
			assert(not room.reel.visible and room.art.exploring)
		else:
			for i in room.INTRO.size():
				assert(room.reel.shot == room.INTRO[i][1])
				assert(room.reel.visible)
				if room.reel.shot in ["anger","silence","friend"]: assert(room.portrait.visible)
				if room.words.text.is_empty():
					check_no_controls()
					if i == room.INTRO.size()-1: await right_click()
					else: await type_key(KEY_SPACE)
				else:
					if room.reel.shot == "promise":
						assert(room.skip.disabled)
						await right_click()
						assert(room.index == i)
					await press(room.next)
		assert(room.phase == "room" and not state.has_bell and state.cortisol == 0)
		check_room_controls()
		await press(room.pause_btn)
		assert(room.paused_story and room.state.soundtrack.dialogue_paused)
		if room.voice.duration_for("linmo_04") > 0.0: assert(room.voice.stream_paused)
		var saved_idle: float = room.idle
		room._process(30.0)
		assert(room.idle == saved_idle)
		await type_key(KEY_P)
		assert(not room.paused_story)
		await press(room.next)
		check_no_controls()
		assert(not room.voice.playing and room.phase == "room" and not room.overlay.visible)
		room._process(25.0)
		check_room_controls()
		assert("草铺" in room.words.text)
		await click(room.global_position+Vector2(1090,242))
		assert(not room.overlay.visible)
		assert("细则" in room.words.text)
		assert(not room.get_node("GrassButton").visible)
		assert(not state.ate_fodder)
		for at in [Vector2(735,370),Vector2(790,355),Vector2(852,311)]:
			assert(room.art.matches(at,&"DeskButton"))
		assert(not room.art.matches(Vector2(769,339),&"DeskButton"))
		await click(room.global_position + Vector2(852,311))
		assert(not room.strip.is_visible_in_tree() and room.crossed_out.visible)
		check_room_controls()
		await press(room.skip)
		await right_click()
		assert(room.page == "letter" and room.dialogue.visible and room.overlay.visible)
		await type_key(KEY_P)
		assert(room.paused_story)
		await type_key(KEY_SPACE)
		check_no_controls()
		assert(room.page == "letter" and room.overlay.visible and not room.paused_story)
		var paper_center: Vector2 = room.exhibit.get_global_rect().get_center()
		await mouse(paper_center,"down")
		await mouse(paper_center-Vector2(80,0),"move")
		await mouse(paper_center-Vector2(80,0),"up")
		assert(room.page == "back" and room.exhibit.texture == room.Props.get_art("letter_back"))
		check_room_controls()
		await press(room.next)
		assert(room.page == "back" and room.overlay.visible)
		check_no_controls()
		await press(room.action)
		await click(room.words.get_global_rect().get_center())
		check_no_controls()
		assert(room.page == "letter" and room.overlay.visible)
		await back()
		for spot in room.spots:
			assert(spot.text == "")
		if not feed:
			await press(room.get_node("RulesButton"))
			assert(room.page == "rules" and room.rule_paper.visible)
			assert(room.rule_paper.texture.atlas == room.RulePaper.STOCK)
			assert(room.rule_paper.get_node("Print").index == 0)
			assert(room.strip.get_rect().get_center().distance_to(room.RulePaper.fit(room.RULES_ART) * room.RulePaper.MASKED_LINE.get_center()) < 1)
			assert(not room.body.visible and not room.dialogue.visible)
			await type_key(KEY_ESCAPE)
			assert(not room.overlay.visible)
			assert(room.words.text.is_empty() and not room.dialogue.visible)
			assert(room.sound.tracks.door_wind.playing)
		await click(room.global_position+Vector2(114,316))
		assert(not room.overlay.visible and not room.has_lamp)
		await mouse(room.global_position+Vector2(110,491),"down")
		await mouse(room.global_position+Vector2(170,491),"move")
		await mouse(room.global_position+Vector2(170,491),"up")
		assert(not room.art.cleared and room.bucket.position == room.bucket_home)
		await mouse(room.global_position+Vector2(110,491),"down")
		await mouse(room.global_position+Vector2(395,491),"move")
		await mouse(room.global_position+Vector2(395,491),"up")
		assert(room.art.cleared and not room.overlay.visible and not room.has_lamp)
		await press(room.get_node("CabinetButton"))
		await mouse(room.exhibit.get_global_rect().get_center(),"down")
		await mouse(room.global_position+Vector2(938,147),"move")
		await mouse(room.global_position+Vector2(938,147),"up")
		assert(not room.has_lamp and room.page == "locker" and room.hint.text == room.LAMP_USE)
		assert(room.exhibit.position == room.ITEM_ART.position)
		await press(room.action)
		assert(room.has_lamp and not room.lamp_on)
		await press(room.action)
		assert(room.page == "lock_note" and room.clue_art.visible and "059" not in room.body.text)
		assert(room.art.cabinet_open and room.art.light)
		await back()
		if feed:
			await press(room.get_node("RulesButton"))
			await mouse(room.lamp.get_global_rect().get_center(),"down")
			var line: Rect2 = room.strip.get_global_rect()
			await mouse(Vector2(line.position.x + 2, line.get_center().y),"move")
			await mouse(Vector2(line.end.x - 2, line.get_center().y),"move")
			await mouse(Vector2(line.end.x - 2, line.get_center().y),"up")
			assert(room.strip.visible and room.strip.complete and state.cortisol == 0)
			assert(room.strip.message == "凡活体产出，皆含杂味")
			await back()
		await press(room.get_node("BoxButton"))
		assert(room.dial.visible and room.dial.combination() == "000")
		var plate: Rect2 = room.dial.get_global_rect()
		for part in room.dial.get_children():
			assert(plate.encloses(part.get_global_rect()))
		assert(room.dial.wheels[1].get_global_rect().get_center() == plate.get_center())
		await press(room.action)
		assert(not state.has_bell and not room.has_room_key)
		if not feed:
			assert(not room.strip.visible)
			await press(room.lamp)
		assert(room.lamp_on and room.strip.is_visible_in_tree())
		await scan()
		assert(room.dial.visible and room.strip.message == "059")
		await press(room.action)
		assert(not state.has_bell)
		assert(room.dial.wheels[0].has_focus())
		var wheel: Vector2 = room.dial.wheels[1].get_global_rect().get_center()
		await mouse(wheel,"down")
		await mouse(wheel-Vector2(0,90),"move")
		await mouse(wheel-Vector2(0,90),"up")
		await press(room.dial.get_node("Down2"))
		assert(room.dial.combination() == "059")
		assert(state.has_bell and room.page == "opened" and not room.has_room_key and state.cortisol == 5)
		await press(room.action)
		await press(room.action)
		assert(room.page == "record_back" and room.exhibit.texture == room.Props.get_art("note_book_back"))
		await back()
		await click(room.global_position + Vector2(1118,470))
		assert(not room.overlay.visible and not room.art.open and room.get_node("GrassButton").visible)
		if feed:
			await press(room.get_node("GrassButton"))
			assert(state.ate_fodder)
			await back()
		await click(room.global_position + Vector2(1118,470))
		assert(room.art.open and not room.overlay.visible and state.cortisol == 5)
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
		await press(room.get_node("BedButton"))
		assert(state.cortisol == 15 and not room.overlay.visible)
		await press(state.menu.bag.opener)
		assert(state.menu.bag.unfolded and not paused)
		await create_timer(0.20).timeout
		await press(state.menu.bag.opener)
		await create_timer(0.25).timeout
		await press(state.menu.bag.slots.wool)
		await press(state.menu.bag.action)
		assert(room.page == "bed" and state.cortisol == 15)
		await back()
		if feed:
			await mouse(room.key_button.get_global_rect().get_center(),"down")
			await mouse(room.global_position+room.Art.KEY_HOLE,"move")
			assert(room.art.key_drag)
			await mouse(room.global_position+room.Art.KEY_HOLE,"up")
			assert(room.has_room_key and not room.art.key_drag)
		else:
			await press(room.key_button)
			assert(room.has_room_key and room.art.ready_door)
			await click(room.global_position+Vector2(1090,242))
			await back()
			await click(room.global_position+Vector2(1090,242))
			assert(room.page == "leave" and room.clue_art.visible)
			await press(room.action)
		assert(room.phase == "exit")
		check_no_controls()
		for i in room.EXIT.size()-1:
			if i == 0:
				await type_key(KEY_SPACE)
			elif i == 1:
				await click(room.global_position + Vector2(625, 284))
			else:
				await press(room.next)
			assert(room.index == i + 1)
			assert(room.skip.is_visible_in_tree() and room.skip.disabled == (room.index == room.EXIT.size()-1))
		await right_click()
		assert(room.reel.shot == "waste")
		await press(room.next)
		assert(room.phase == "door_wait" and room.workroom_handle.visible)
		assert(not room.pause_btn.visible and not room.next.visible and not room.door_prompt.visible)
		await type_key(KEY_SPACE)
		await click(room.global_position+Vector2(564,484))
		await click(room.global_position+Vector2(685,382))
		assert(room.phase == "door_wait" and not room.leaving)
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
		assert(failure.stage == "archive_notice" and failure.dial == null)
		failure._process(9)
		assert(failure.stage == "archive" and failure.retry_button.visible)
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
			manager.level_delivered = manager.goal()
			manager.score = 59
			manager.time_left = 0.01
			await process_frame
			await process_frame
			Flow.confirm_result(manager)
			var ending = manager.ending
			assert(state.has_bell and state.from_prologue and ending.stage == "final")
			await create_timer(ending.rating_hold()+0.12).timeout
			await press(ending.lamp)
			var strip: Vector2 = ending.strip.global_position + Vector2(12,45)
			await mouse(strip, "down")
			await mouse(strip + Vector2(390,0), "move")
			await mouse(strip + Vector2(390,0), "up")
			assert(ending.stage == "revealed")
			await press(ending.next_button)
			await create_timer(2.2+ending.recall_hold()).timeout
			assert(state.has_bell and ending.stage == "gate")
			await mouse(ending.page.global_position + ending.BELL, "down")
			await mouse(ending.page.global_position + ending.BELL, "up")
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
	unload_current_scene()
	for i in 12:
		OS.delay_msec(10)
		await process_frame
	quit()
