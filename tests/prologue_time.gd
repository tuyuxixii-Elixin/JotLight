extends SceneTree

func _initialize():
	check.call_deferred()

func check():
	change_scene_to_file("res://scenes/prologue.tscn")
	await scene_changed
	var room = current_scene
	await process_frame
	assert(room.reel.shot == "dawn" and room.dialogue.speaker.text == "牧场广播")
	var intro_time := 0.0
	for cue in ["door_departure","door_wind","gate_open"]:
		assert(room.sound.tracks[cue].stream.get_length() > 0.0)
	room.toggle_pause()
	var saved: float = room.clock
	await create_timer(0.4).timeout
	assert(room.clock == saved)
	room.toggle_pause()
	var seen := {}
	var duration := 0.0
	var intro_target := 45.5 + maxf(0.0, room.voice.duration_for("morning") - 8.5)
	while room.phase == "intro" and duration < intro_target + 1.5:
		if room.reel.shot == "gone" and not seen.has("gone"):
			assert(room.sound.tracks.door_departure.playing)
		if room.reel.shot == "dawn" and not seen.has("dawn") and room.voice.duration_for("morning") > 0.0:
			assert(room.voice.active_id == "morning" and room.voice.playing)
			room.toggle_pause()
			room.state.menu.open()
			assert(paused and room.voice.stream_paused)
			room.state.menu.dismiss()
			await process_frame
			assert(not paused and room.paused_story and room.voice.stream_paused)
			room.toggle_pause()
			assert(not room.voice.stream_paused)
		seen[room.reel.shot] = true
		duration += root.get_process_delta_time()
		await process_frame
	assert(seen.size() == room.INTRO.size())
	assert(absf(duration - intro_target) < 1.5)
	intro_time = duration
	assert(room.phase == "room" and not room.reel.visible)
	assert(room.art.scale == Vector2.ONE and room.art.position == Vector2.ZERO)
	room.bed()
	room.close()
	room.bed()
	room.close()
	assert(room.state.cortisol == 5 and room.art.scale == Vector2.ONE)
	room.found["letter"] = true
	room.state.has_bell = true
	room.has_room_key = true
	room.rules_read = true
	room.refresh()
	room.bed()
	room.close()
	assert(room.warned and room.warning_left > 0)
	room.door()
	room.use_action()
	assert(room.art.visible and not room.art.exploring)
	seen.clear()
	duration = 0
	var exit_target := 0.0
	for line in room.EXIT:
		exit_target += room.story_line_duration(line)
	while room.phase == "exit" and duration < exit_target + 1.5:
		if room.reel.shot == "entry" and not seen.has("entry") and room.voice.duration_for("workroom_call") > 0.0:
			assert(room.voice.active_id == "workroom_call" and room.voice.playing)
		seen[room.reel.shot] = true
		if room.reel.shot == "threshold":
			assert(room.art.get_transform() == Transform2D.IDENTITY)
		duration += root.get_process_delta_time()
		await process_frame
	assert(absf(duration - exit_target) < 1.5)
	assert(seen.keys() == ["threshold","entry","hand","answer","note","waste"])
	await create_timer(1.2).timeout
	assert(current_scene == room and room.phase == "door_wait" and not room.door_prompt.visible)
	var space := InputEventKey.new()
	space.keycode = KEY_SPACE
	space.pressed = true
	root.push_input(space)
	await process_frame
	assert(not room.leaving and room.workroom_handle.visible)
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.position = room.workroom_handle.get_global_rect().get_center()
		click.global_position = click.position
		click.pressed = down
		root.push_input(click,true)
		await process_frame
	assert(room.leaving and not room.door_prompt.visible)
	await scene_changed
	assert(current_scene.name == "Workroom")
	print("simulated intro and exit seconds ", intro_time, " / ", duration)
	print("TIMELINE PASS intro, pause, return, warning, key and handle")
	quit()
