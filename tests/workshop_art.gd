extends SceneTree

const Flow = preload("res://tests/level_flow.gd")
const Art = preload("res://scripts/workshop_level_art.gd")

var room: Node2D
var output := ""


func _initialize() -> void:
	check.call_deferred()


func capture(name: String) -> void:
	if output.is_empty():
		return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	assert(frame.get_size() == Vector2i(1280, 720))
	assert(frame.save_png(output.path_join(name + ".png")) == OK)


func check_art(level: int) -> void:
	var folder := "res://assets/workshop/round_%d/" % level
	var floor_art = room.get_node("WorkshopFloor")
	var bench: TextureRect = room.get_node("Island/IslandVisual")
	var rest := room.get_node("RestPad")
	assert(floor_art.floor_texture.resource_path == folder + "floor.png")
	assert(bench.texture.atlas.resource_path == folder + "ports.png")
	assert(bench.material.shader == preload("res://scripts/workshop_ports.gdshader"))
	assert(bench.material.get_shader_parameter("advanced_atlas"))
	assert(rest.mat_texture.atlas.resource_path == folder + "rest_mat.png")
	var source := room.get_node("MilkSource")
	var delivery := room.get_node("DeliveryWindow")
	assert(source.position == Vector2(640, 221) and delivery.position == Vector2(880, 221))
	assert(floor_art.port_at(source.badge.get_global_rect().get_center()) == source)
	assert(floor_art.port_at(delivery.badge.get_global_rect().get_center()) == delivery)
	assert(floor_art.navigation_polygon.get_polygon_count() > 0)
	for station_name: String in Art.MIXERS:
		var station = room.get_node(station_name)
		var kind: String = Art.MIXERS[station_name]
		assert(station.get_node("MachineVisual").size.y >= 166)
		assert(station.available == (level == 3 or kind != "date"))
		assert(station.lock_label.visible == not station.available)
		for index in Art.STATES.size():
			var expected: String = folder + kind + "_" + Art.STATES[index] + ".png"
			var batch: Dictionary = station.batch_snapshot()
			station.restore_batch({"state": index, "remaining": 2.0})
			assert(station.active_texture().resource_path == expected)
			station.restore_batch(batch)


func check() -> void:
	var state = root.get_node("RunState")
	state.records.directory = "res://.godot/workshop_art_checks/"
	DirAccess.make_dir_recursive_absolute(state.records.directory)
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		output = args[0]
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280, 720)
		root.position = Vector2i(-6000, -6000)
	change_scene_to_file("res://scenes/workroom.tscn")
	await scene_changed
	room = current_scene
	var game = room.get_node("GameManager")
	assert(room.get_node("WorkshopFloor").floor_texture.resource_path.ends_with("sc_workshop_floor.png"))
	assert(room.get_node("PlainMachine").level_art.is_empty())
	room.get_node("StartScreen").start_game()
	Flow.begin(game)
	assert(state.soundtrack.track == "line_1")
	for level in [2, 3]:
		if level == 3 and not output.is_empty():
			game.score = 63
			game.level_delivered = game.goal()
			game.time_left = game.LEVEL_ENDS[1]
			game.end_level()
			assert(state.soundtrack.track.is_empty())
			assert(game.level_transition.result_voice.active_id == "linmo_13")
			await capture("workshop-result-linmo")
			Flow.close_result_and_prepare(game)
		else:
			Flow.advance(game)
		check_art(level)
		assert(state.soundtrack.track == "line_%d" % level)
		room.get_node("BananaMachine").restore_batch({"state": 1, "remaining": 2.0})
		room.get_node("EggMachine").restore_batch({"state": 2, "remaining": 4.0})
		room.get_node("ChocolateMachine").restore_batch({"state": 3})
		await capture("workshop-round-%d" % level)
	var save: Dictionary = state.records.snapshot()
	await state.records.travel(save)
	room = current_scene
	assert(room.get_node("GameManager").current_phase == 3)
	assert(state.soundtrack.track == "line_3")
	assert(room.get_node("BananaMachine").active_texture().resource_path.ends_with("round_3/banana_processing.png"))
	check_art(3)
	print("WORKSHOP ART PASS: each round, four machine states, workstation targets and saved round art")
	quit()
