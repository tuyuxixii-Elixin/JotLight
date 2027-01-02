extends SceneTree

# --max-fps 60 --script res://tests/workroom_entrance.gd
# 图形驱动下加 -- --frames 目录，可检查镜头及交接帧。
var output := ""
var state
var movie := false


func _initialize() -> void:
	check.call_deferred()


func setup() -> void:
	change_scene_to_file("res://scenes/prologue.tscn")
	await scene_changed
	state.begin_exam(true,true,true)
	current_scene.elapsed = 72.9
	current_scene.index = current_scene.EXIT.size()
	current_scene.wait_at_workroom_door()
	await process_frame
	await process_frame


func snap(index: int) -> void:
	if output == "": return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	assert(image.save_png(output.path_join("shot%03d.png" % index)) == OK)


func check() -> void:
	state = root.get_node("RunState")
	state.records.directory = "res://.godot/entrance_checks/"
	DirAccess.make_dir_recursive_absolute(state.records.directory)
	var args := OS.get_cmdline_user_args()
	if "--frames" in args: output = args[args.find("--frames")+1]
	movie = "--preview" in args
	await setup()
	if movie:
		await create_timer(0.72).timeout
	await snap(0)
	current_scene.leave_room()
	var shot = state.get_node("WorkroomEntrance")
	assert(current_scene.leaving and not current_scene.workroom_handle.visible)
	var world = shot.world
	assert(world.lever.get_parent() == world.hinge)
	assert(world.counter_shadows.size() == 2)
	# 低机位机台必须各自有侧板，640 处一直能看见地砖。
	var fronts := 0
	for side in world.island_front.get_children():
		if is_zero_approx(side.rotation.y):
			fronts += 1
			assert(absf(side.position.x-640.0) > side.texture.get_width()*side.scale.x*0.5+9.0)
	assert(fronts == 2)
	if not movie and output == "":
		await create_timer(0.87).timeout
		state.menu.open()
		var paused_time: float = shot.elapsed
		var angle: float = shot.world.hinge.rotation.y
		assert(paused and angle > 0.1)
		assert(state.records.snapshot().data.phase == "door_wait")
		await create_timer(0.32).timeout
		assert(shot.elapsed == paused_time and shot.world.hinge.rotation.y == angle)
		state.menu.dismiss()
	var n := 1
	for moment in [0.18,0.4,0.68,0.88,1.16,1.42,1.59,1.8,2.10,2.36,2.57,2.84,3.2,3.54,3.8,4.1,4.42]:
		while shot.elapsed < moment: await process_frame
		await snap(n)
		n += 1
	while shot.elapsed < 4.54: await process_frame
	assert(shot.world.camera.rotation.x < -1.54)
	assert(shot.world.actor.position.distance_to(Vector3(780,0,486)) < 1.0)
	assert(shot.world.camera.position.distance_to(Vector3(640,720,360)) < 2.0)
	await scene_changed
	assert(current_scene.name == "Workroom" and paused)
	var game := current_scene.get_node("GameManager")
	assert(game.cortisol == 0 and game.time_left == 360 and not game.phase_running)
	assert(state.has_wool and state.has_bell)
	while shot.reveal_time < 0.24: await process_frame
	await snap(18)
	while shot.reveal_time < 0.63: await process_frame
	await snap(19)
	while shot.reveal_time < 1.05: await process_frame
	await snap(20)
	await create_timer(0.38).timeout
	await snap(21)
	if movie:
		await create_timer(0.52).timeout
	assert(not state.has_node("WorkroomEntrance"))
	assert(current_scene.get_node("StartScreen/WorkshopTutorial").modulate.a == 1)
	if not movie and output == "":
		await setup()
		current_scene.leave_room()
		await create_timer(0.62).timeout
		state.menu.open()
		await state.records.travel({"kind":"title"})
		await process_frame
		assert(not state.has_node("WorkroomEntrance") and not paused)
		unload_current_scene()
		await create_timer(0.35).timeout
	print("ENTRANCE PASS: hinge, POV, overhead camera, starting position, handoff, tutorial and score")
	quit()
