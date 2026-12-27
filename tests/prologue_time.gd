extends SceneTree

func _initialize():
	check.call_deferred()

func check():
	change_scene_to_file("res://scenes/prologue.tscn")
	await scene_changed
	var room = current_scene
	await process_frame
	assert(room.reel.shot == "paper")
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
	while room.phase == "intro" and duration < 50:
		if room.reel.shot == "gone" and not seen.has("gone"):
			assert(room.sound.tracks.door_departure.playing)
		seen[room.reel.shot] = true
		duration += root.get_process_delta_time()
		await process_frame
	assert(seen.size() == room.INTRO.size())
	assert(duration > 44 and duration < 47)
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
	room.refresh()
	room.bed()
	room.close()
	assert(room.warned and room.warning_left > 0)
	room.door()
	room.use_action()
	assert(room.art.visible and not room.art.exploring)
	seen.clear()
	duration = 0
	while room.phase == "exit" and duration < 35:
		seen[room.reel.shot] = true
		if room.reel.shot == "gate": assert(room.gate_caption.visible)
		duration += root.get_process_delta_time()
		await process_frame
	assert(duration > 26 and duration < 30)
	assert(seen.size() == 8)
	await create_timer(1.2).timeout
	assert(current_scene == room and room.phase == "door_wait" and room.door_prompt.visible)
	var space := InputEventKey.new()
	space.keycode = KEY_SPACE
	space.pressed = true
	root.push_input(space)
	assert(room.leaving and not room.door_prompt.visible)
	await scene_changed
	assert(current_scene.name == "Workroom")
	print("simulated intro and exit seconds ", intro_time, " / ", duration)
	print("TIMELINE PASS intro, pause, return, warning, gate and workroom")
	quit()
