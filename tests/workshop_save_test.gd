extends SceneTree

# --headless --fixed-fps 60 --script res://tests/workshop_save_test.gd
var state
var records
var game
var room


func _initialize() -> void:
	run_checks.call_deferred()


func right_click() -> void:
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_RIGHT
	mouse.position = Vector2(640, 361)
	mouse.pressed = true
	root.push_input(mouse, true)
	mouse.pressed = false
	root.push_input(mouse, true)


func reload_checkpoint(stage: String) -> void:
	state.menu.open()
	assert(paused and state.menu.sheet.visible)
	var before: Dictionary = game.menu_snapshot()
	assert(before.stage == stage)
	assert(records.save_slot(1))
	var saved: Dictionary = records.slot(1)
	assert(saved.kind == "exam")
	records.travel(saved)
	await scene_changed
	room = current_scene
	game = room.get_node("GameManager")
	assert(not records.loading and not state.menu.sheet.visible)
	var after: Dictionary = game.menu_snapshot()
	assert(after.stage == stage)
	assert(after.phase == before.phase and after.rhythm == before.rhythm)
	assert(after.score == before.score and after.cortisol == before.cortisol)
	assert(is_equal_approx(after.time_left, before.time_left))
	assert(after.orders.pending.size() == before.orders.pending.size())
	if stage == "result":
		assert(after.result_index == before.result_index and after.result_paused == before.result_paused)
	assert(paused == (stage not in ["running", "practice"]))


func run_checks() -> void:
	state = root.get_node("RunState")
	records = state.records
	records.directory = "res://.godot/test_workshop_saves/"
	DirAccess.make_dir_recursive_absolute(records.directory)
	state.workshop_tutorial_seen = false
	change_scene_to_file("res://scenes/workroom.tscn")
	await scene_changed
	room = current_scene
	game = room.get_node("GameManager")
	assert(records.chapter(2).data.get("stage") == "tutorial")
	var first_lesson = room.get_node("StartScreen/WorkshopTutorial")
	first_lesson.show_page(2)
	await process_frame
	for opening in [true, false]:
		var esc := InputEventKey.new()
		esc.keycode = KEY_ESCAPE
		esc.pressed = true
		root.push_input(esc, true)
		assert(paused and state.menu.sheet.visible == opening)
		assert(first_lesson.visible and first_lesson.page == 2)
	await reload_checkpoint("tutorial")
	var tutorial = room.get_node("StartScreen/WorkshopTutorial")
	assert(tutorial.page == 2)
	tutorial.close()
	var screen = room.get_node("StartScreen")
	screen.switch_mode()
	screen.show_page(screen.Page.MACHINES)
	await reload_checkpoint("manual")
	screen = room.get_node("StartScreen")
	assert(not screen.rhythm and screen.machine_page.visible)
	screen.start_game(false, true)
	game.practice_overlay.delivered_order()
	room.get_node("Player").held_item = "原奶"
	await reload_checkpoint("practice")
	assert(game.practice_overlay.delivered == 1 and game.order_manager.has_order_for("鸡蛋牛奶"))
	assert(room.get_node("Player").held_item == "原奶")
	game.practice_overlay.delivered_order()
	await reload_checkpoint("practice")
	assert(game.practice_overlay.step == game.practice_overlay.Step.DISCARD)
	room.get_node("Player").item_discarded.emit("原奶")
	await reload_checkpoint("ready")
	assert(game.practice_completed and game.level_transition.duration == 90)
	game.level_transition.start_countdown()
	state.menu.open()
	await create_timer(1.2).timeout
	assert(game.level_transition.countdown_number.text == "3")
	state.menu.dismiss()
	await reload_checkpoint("ready")
	assert(not game.level_transition.accepted and paused)
	game.begin_level()
	game.score = 53
	game.change_cortisol(20)
	game.change_cortisol(-15)
	assert(game.score == 48)
	game.level_delivered = game.goal()
	game.time_left = 270.0
	game.end_level()
	var pause := InputEventKey.new()
	pause.keycode = KEY_P
	pause.pressed = true
	root.push_input(pause, true)
	assert(game.level_transition.result_paused and game.level_transition.result_voice.stream_paused)
	state.menu.open()
	right_click()
	assert(game.level_transition.result_index == 0)
	state.menu.dismiss()
	assert(game.level_transition.result_voice.stream_paused)
	await reload_checkpoint("result")
	assert(game.level_transition.is_result and game.level_transition.score == 48)
	assert(game.level_transition.result_paused and game.level_transition.result_voice.stream_paused)
	game.level_transition.dialogue.box.pause_button.pressed.emit()
	assert(not game.level_transition.result_paused and not game.level_transition.result_voice.stream_paused)
	game.level_transition.next_button.pressed.emit()
	await reload_checkpoint("result")
	assert(game.level_transition.result_index == 1)
	while is_instance_valid(game.level_transition) and game.level_transition.is_result:
		game.level_transition.next_button.pressed.emit()
	assert(records.chapter(3).data.score == 48)
	game.level_briefing.get_node("AdvancedTutorial").show_page(3)
	await reload_checkpoint("briefing")
	assert(game.level_briefing.get_node("AdvancedTutorial").page == 3)
	game.continue_level()
	game.practice_overlay.delivered_order()
	game.practice_overlay.delivered_order()
	await reload_checkpoint("practice")
	assert(game.practice_overlay.step == game.practice_overlay.Step.SPRINT)
	game.complete_practice()
	game.begin_level()
	var queue = game.order_manager
	game._process(7.375)
	var player = room.get_node("Player")
	player.position = Vector2(598, 573)
	player.held_item = "巧克力牛奶"
	player.cooldown = 1.125
	var station = room.get_node("BananaMachine")
	station.has_milk = true
	station.get_node("ProcessTimer").start(1.125)
	var ready = room.get_node("EggMachine")
	ready.has_milk = true
	ready._on_processing_finished()
	ready.get_node("PickupTimer").start(2.125)
	var overloaded = room.get_node("PlainMachine")
	overloaded._on_overload()
	overloaded.state_elapsed = 0.75
	var floor_art = room.get_node("WorkshopFloor")
	floor_art.tile_steps = 3
	game.violations.rest = 2
	await reload_checkpoint("running")
	queue = game.order_manager
	assert(not queue.rhythm and queue.orders.size() == 2)
	assert(queue.order_id == 2 and is_equal_approx(queue.delay, 3.125))
	assert(queue.orders[1].product == "巧克力牛奶" and queue.orders[1].time_left == 14.625)
	assert(game.score == 48 and game.cortisol == 30 and 30 in game.triggered_levels)
	assert(game.violations.rest == 2 and state.tile_clue)
	player = room.get_node("Player")
	assert(player.position == Vector2(598, 573) and player.held_item == "巧克力牛奶")
	assert(player.cooldown == 1.125)
	station = room.get_node("BananaMachine")
	assert(station.has_milk and station.get_node("ProcessTimer").time_left == 1.125)
	assert(station.get_node("ProcessTimer").wait_time == station.process_time)
	ready = room.get_node("EggMachine")
	assert(ready.is_finished and ready.get_node("PickupTimer").time_left == 2.125)
	assert(ready.get_node("PickupTimer").wait_time == ready.pickup_time)
	overloaded = room.get_node("PlainMachine")
	assert(overloaded.overloaded)
	for i in 20:
		await process_frame
	assert(not overloaded.overloaded and game.score == 48)
	game.level_delivered = game.goal()
	game.time_left = 150.0
	game.end_level()
	game.level_transition.next_button.pressed.emit()
	await reload_checkpoint("result")
	assert(game.level_transition.result_index == 1)
	game.level_transition.next_button.pressed.emit()
	assert(is_instance_valid(game.level_transition.note) and not game.level_transition.confirmation_card.visible)
	right_click()
	assert(game.level_transition.result_index == game.level_transition.lines.size() - 1)
	assert(not is_instance_valid(game.level_transition.note) and game.level_transition.confirmation_card.visible)
	right_click()
	assert(game.current_phase == 2 and not game.level_transition.accepted)
	while is_instance_valid(game.level_transition) and game.level_transition.is_result:
		game.level_transition.next_button.pressed.emit()
	assert(records.chapter(4).data.phase == 3)
	await reload_checkpoint("ready")
	assert(room.get_node("ChocolateMachine").visible)
	assert(room.get_node("MilkSource").position == Vector2(640, 221))
	game.begin_level()
	game._process(8.75)
	assert(game.order_manager.orders.size() == 2)
	await reload_checkpoint("running")
	assert(game.order_manager.orders[1].id == 2)
	for phase in [1, 2, 3]:
		records.travel({"kind": "exam", "data": {"phase": phase, "rhythm": true,
			"chapter_start": true, "score": [35,45,59][phase - 1], "cortisol": 15}})
		await scene_changed
		room = current_scene
		game = room.get_node("GameManager")
		assert(paused and game.current_phase == phase and game.level_time_left() == game.round_duration())
		if phase == 1:
			assert(game.menu_snapshot().stage == "manual")
			continue
		assert(game.level_transition.level == phase and game.score == [35,45,59][phase - 1])
		game.begin_level()
		station = room.get_node("RedDateMachine" if phase == 3 else "ChocolateMachine")
		station.has_milk = true
		station.steps = 1 if phase == 3 else 0
		station.get_node("ProcessTimer").start(3.0)
		await reload_checkpoint("running")
		station = room.get_node("RedDateMachine" if phase == 3 else "ChocolateMachine")
		assert(station.method == (station.DOUBLE if phase == 3 else station.HOLD))
		assert(station.steps == (1 if phase == 3 else 0))
		assert(station.get_node("ProcessTimer").time_left == 3.0)
	print("WORKSHOP SAVE PASS")
	quit()
