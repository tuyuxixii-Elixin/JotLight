extends SceneTree

const Flow = preload("res://tests/level_flow.gd")

func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	root.get_node("RunState").records.directory = "res://.godot/motion_tests/"
	DirAccess.make_dir_recursive_absolute(root.get_node("RunState").records.directory)
	change_scene_to_file("res://scenes/workroom.tscn")
	await scene_changed
	current_scene.get_node("StartScreen").start_game()
	var game = current_scene.get_node("GameManager")
	Flow.begin(game)
	for frame in 4: await physics_frame
	var player = current_scene.get_node("Player")
	player.set_physics_process(false)
	var directions := [Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,Vector2.UP]
	for i in directions.size():
		var velocity: Vector2 = directions[i] * 320
		player.animate(0.1,velocity)
		assert(player.avatar.texture == player.RUN[i])
		player.animate(0.1,Vector2.ZERO)
		assert(player.avatar.texture == player.standing and player.avatar.frame / 8 == i)
		player.held_item = "香蕉牛奶"
		assert(player.carried.visible and player.hands.visible)
		for moving in [false,true]:
			var sheet: Dictionary = (player.Carry.RUN if moving else player.Carry.IDLE)[i]
			var frames := {}
			for step in sheet.grips.size():
				player.animate(0.1,velocity if moving else Vector2.ZERO)
				assert(player.avatar.texture == sheet.body and player.hands.texture == sheet.hands)
				assert(player.avatar.frame == player.hands.frame)
				var grip: Vector2 = sheet.grips[player.avatar.frame]
				var center: Vector2 = player.carried.position + player.carried.size / 2
				assert(center.is_equal_approx(player.avatar.position + grip * ((80.0 if moving else 82.0) / 1024.0)))
				frames[player.avatar.frame] = true
			assert(frames.size() == sheet.grips.size())
		player.held_item = ""
		assert(not player.carried.visible and not player.hands.visible)
	var art := {}
	var signs := {}
	for count in [2, 4]:
		assert(get_nodes_in_group("machines").filter(func(m): return m.available).size() == count)
		Flow.advance(game)
	await physics_frame
	for m in get_nodes_in_group("machines"):
		assert(m.sign.texture != null and m.sign.visible)
		assert(m.hit_test(m.sign.get_global_rect().get_center()))
		player.walk_to(m.sign.get_global_rect().get_center())
		assert(player.agent.target_position == m.global_position)
		signs[m.sign.texture.resource_path] = true
		for state in 4:
			m.has_milk = state == 1 or state == 2
			m.is_finished = state == 2
			m.overloaded = state == 3
			m.update_prompt()
			assert(m.state_index() == state and m.sign.visible)
			var texture: Texture2D = m.MACHINE_ART[m.flavor][m.state_index()]
			assert(texture != null and texture.get_width() > 0)
			art[texture.resource_path] = true
		m.reset_machine()
	assert(art.size() == 20 and signs.size() == 5)
	print("MOTION PASS 4 directions, 48 carry frames, 20 machine states, 5 ingredient signs")
	quit()
