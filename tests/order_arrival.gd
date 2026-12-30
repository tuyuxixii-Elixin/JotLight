extends SceneTree

# 使用图形驱动和 --fixed-fps 60，设置 JOTLIGHT_QA_DIR 时保存实机截图。
const Flow = preload("res://tests/level_flow.gd")

func _initialize() -> void:
	check.call_deferred()

func capture(stage: int, moment: String) -> void:
	var path := OS.get_environment("JOTLIGHT_QA_DIR")
	if path.is_empty():
		return
	var image := root.get_texture().get_image()
	assert(image.save_png(path.path_join("order-%d-%s.png" % [stage, moment])) == OK)

func rendered_frame() -> void:
	if DisplayServer.get_name() == "headless":
		await process_frame
	else:
		await RenderingServer.frame_post_draw


func check() -> void:
	if DisplayServer.get_name() != "headless":
		root.mode = Window.MODE_WINDOWED
		root.position = Vector2i(-6000, -6000)
	seed(59)
	change_scene_to_file("res://scenes/workroom.tscn")
	await scene_changed
	current_scene.get_node("StartScreen").start_game()
	var game = current_scene.get_node("GameManager")
	var queue = current_scene.get_node("OrderManager")
	assert(queue.arrival_cue.stream.resource_path.ends_with("13_order_in.wav"))
	for stage in [1, 2, 3]:
		if stage == 1:
			Flow.begin(game)
		var peak := 0.0
		for frame in range(1, 74):
			await rendered_frame()
			var previous_edge := 0.0
			for order in queue.orders:
				var face := order.panel.get_node("CardFace") as Control
				var bounds := face.get_global_rect()
				assert(bounds.position.x > previous_edge)
				previous_edge = bounds.end.x
			var first := queue.orders[0].panel.get_node("CardFace") as Control
			if first.scale.x > peak:
				peak = first.scale.x
				if peak >= 1.159:
					capture(stage, "peak")
			if stage == 3 and frame == 28:
				capture(stage, "middle")
			if frame == 73:
				assert(peak > 1.15 and first.scale == Vector2.ONE)
				capture(stage, "stable")
		if stage == 1:
			current_scene.get_node("Player").held_item = queue.orders[0].product
			current_scene.get_node("DeliveryWindow").deliver_item()
			for i in 5:
				await rendered_frame()
			assert(queue.orders.is_empty() and queue.next_order_notice.visible)
			capture(stage, "gap")
		game.time_left = game.LEVEL_ENDS[stage - 1]
		game.level_delivered = game.goal()
		game.end_level()
		Flow.check_result(game)
		for i in 5:
			await rendered_frame()
		capture(stage, "result")
		if stage < 3:
			Flow.close_result_and_prepare(game)
	print("ORDER ARRIVAL PASS")
	quit()
