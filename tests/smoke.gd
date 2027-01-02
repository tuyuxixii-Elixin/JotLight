extends SceneTree

const Flow = preload("res://tests/level_flow.gd")

# 直接驱动关卡状态，验证计分与结算。移动和碰撞由手动试玩覆盖。
func _initialize() -> void:
	run_checks.call_deferred()


func escape() -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.pressed = pressed
		root.push_input(event, true)


func run_checks() -> void:
	var state = root.get_node("RunState")
	state.records.directory = "res://.godot/flow_test_saves/"
	DirAccess.make_dir_recursive_absolute(state.records.directory)
	change_scene_to_file("res://scenes/workroom.tscn")
	await scene_changed
	var room = current_scene
	var game = room.get_node("GameManager")
	await process_frame
	assert(paused and game.time_left == 360 and game.score == 35)
	assert(game.level_time_left() == 90 and game.time_label.text == "90")
	var manual = room.get_node("StartScreen")
	assert(manual.get_node("OrdersPage").visible and not manual.get_node("FlowPage").visible)
	assert(manual.get_node("OrdersPage").get_children().any(func(node):
		return node is Label and "第一关共 8 单" in node.text and "加 3 分" in node.text))
	assert(game.order_manager.orders.is_empty() and not game.order_manager.pending_arrival_cue)
	manual.start_game()
	await process_frame
	await process_frame
	var keys = root.get_node("RunState").menu
	escape()
	assert(paused and keys.sheet.visible)
	escape()
	assert(paused and not keys.sheet.visible and game.level_transition.level == 1)
	Flow.begin(game)
	var order = game.order_manager.orders[0]
	var face = order.panel.get_node("CardFace")
	assert(face.position.y == -100 and face.scale.x < 1 and face.has_node("NewOrderTag"))
	assert(face.has_node("ArrivalHighlight"))
	assert(game.order_manager.pending_arrival_cue)
	await process_frame
	assert(not paused and game.current_phase == 1)
	await create_timer(0.86).timeout
	assert(is_zero_approx(face.position.y) and face.scale == Vector2.ONE and face.has_node("NewOrderTag"))
	assert(not game.order_manager.pending_arrival_cue)
	var clock_time: float = game.time_left
	var order_time_at_pause: float = order.time_left
	var machine_timer: Timer = room.get_node("PlainMachine/ProcessTimer")
	machine_timer.start()
	var machine_time: float = machine_timer.time_left
	keys.gear.pressed.emit()
	assert(paused and keys.sheet.visible)
	await create_timer(0.15).timeout
	assert(game.time_left == clock_time and order.time_left == order_time_at_pause)
	assert(machine_timer.time_left == machine_time)
	machine_timer.stop()
	keys.book.resume.pressed.emit()
	assert(not paused and not keys.sheet.visible)
	escape()
	assert(paused and keys.sheet.visible)
	await create_timer(0.12).timeout
	assert(game.time_left == clock_time and order.time_left == order_time_at_pause)
	escape()
	assert(not paused and not keys.sheet.visible)
	var voice = room.get_node("HUD/PhaseBroadcast")
	assert("考核开始" in voice.text and "山羊评委" in voice.text)
	room.get_node("Player").held_item = "原味牛奶"
	room.get_node("DeliveryWindow").deliver_item()
	assert(game.score == 38 and game.cortisol == 18)
	game.change_cortisol(11)
	assert(game.cortisol == 29 and game.score == 38)
	game.change_cortisol(1)
	assert(game.cortisol == 30 and game.score == 33)
	game.change_cortisol(30)
	assert(game.cortisol == 60 and game.score == 23)
	game.change_cortisol(-15)
	game.change_cortisol(15)
	assert(game.score == 23)
	# 首次越线才扣分，失败页存档也应保留本轮入场快照。
	game.change_cortisol(20)
	assert(game.score == 8 and game.raw_score == 8)
	game.on_discard("")
	assert(game.score == 8)
	game.on_discard("原奶")
	assert(game.score == 5 and game.violations.discard == 1)
	game.time_left = 270.001
	await process_frame
	await process_frame
	Flow.check_result(game)
	assert(game.level_transition.confirmation_card.has_node("ReturnTitle"))
	var record: Dictionary = JSON.parse_string(JSON.stringify(state.records.snapshot()))
	state.records.travel(record)
	await scene_changed
	room = current_scene
	game = room.get_node("GameManager")
	Flow.confirm_result(game)
	assert(game.current_phase == 1 and game.cortisol == 15 and game.score == 35)
	assert(game.triggered_levels.is_empty() and game.violations.discard == 0)
	assert(room.get_node("DeliveryWindow").delivered_count == 0)
	Flow.begin(game)
	var hatch = room.get_node("DeliveryWindow")
	var player = room.get_node("Player")
	for phase in [1,2,3]:
		var queue = game.order_manager
		var starting_score: int = game.score
		var starting_pressure: int = game.cortisol
		var starting_n: int = hatch.delivered_count
		if phase == 2:
			# 只有完整休息才扣分，做成一单才重置收益。
			for drop in [15,10,5,0]:
				var prev: int = game.cortisol
				game.complete_rest()
				assert(game.cortisol == maxi(0, prev - drop))
			assert(game.score == starting_score - 12 and game.violations.rest == 4)
		if phase == 3:
			assert(not game.acceptance_paused())
			var active = queue.orders[0]
			game.change_cortisol(60 - game.cortisol)
			assert(game.acceptance_paused() and "暂停验收" in hatch.signal_lamp.text)
			player.held_item = active.product
			hatch.deliver_item()
			assert(player.held_item == active.product and game.level_delivered == 0)
			queue.tick(7.0)
			assert(queue.orders.size() == 1 and active.time_left == 9.0)
			player.held_item = ""
			game.complete_rest()
			assert(not game.acceptance_paused() and game.cortisol == 45)
			queue.tick(0.01)
			assert(queue.orders.size() == 2 and "正常验收" in hatch.signal_lamp.text)
		# 每轮差一单均不允许晋级。重试恢复分数、压力、过载、各项计数和订单队列。
		for i in game.goal() - 1:
			if game.acceptance_paused():
				game.complete_rest()
			serve(queue, player, hatch)
		game.time_left = game.LEVEL_ENDS[phase - 1]
		game.end_level()
		Flow.check_result(game)
		assert(not game.level_transition.passed)
		escape()
		assert(paused and keys.sheet.visible)
		escape()
		assert(paused and not keys.sheet.visible)
		Flow.confirm_result(game)
		assert(game.current_phase == phase and game.score == starting_score)
		assert(hatch.delivered_count == starting_n and game.level_delivered == 0)
		assert(game.cortisol == starting_pressure and queue.order_id == 0)
		Flow.begin(game)
		for i in game.goal():
			if game.acceptance_paused():
				game.complete_rest()
			serve(queue, player, hatch)
		assert(game.level_delivered == game.goal())
		assert(game.phase_running and "达标" in game.goal_label.text)
		if phase == 3:
			game.raw_score = -5
			game.update_score()
			assert(game.score == 0 and game.score_label.text == "0.00")
		game.time_left = game.LEVEL_ENDS[phase - 1] + 0.001
		await process_frame
		await process_frame
		Flow.check_result(game)
		assert(game.level_transition.passed)
		if phase == 3:
			game.level_transition.dialogue.box.skip_button.pressed.emit()
			assert(not game.game_finished and game.ending == null and not game.level_transition.accepted)
		Flow.confirm_result(game)
		if phase == 3:
			break
		if phase == 1:
			var tutorial = game.level_briefing.get_node("AdvancedTutorial")
			for index in [1, 2, 3]:
				tutorial.get_node("Lesson%d" % index).pressed.emit()
				await create_timer(0.12).timeout
				assert(tutorial.page == index and tutorial.animation.get_total_elapsed_time() > 0.0)
			assert(game.time_left == 270.0 and game.order_manager.orders.is_empty())
			game.level_briefing.get_node("BeginLevel").pressed.emit()
			assert(not paused and game.practicing)
			escape()
			assert(paused and keys.sheet.visible and keys.book.resume.text == "继续游戏")
			escape()
			assert(not paused and not keys.sheet.visible and game.practicing)
			game.complete_practice()
		Flow.begin(game)
	assert(game.game_finished and not state.specimen and not state.is_exam_failed())
	assert(game.ending.stage not in ["failure", "archive_notice"])
	state.records.travel({"kind": "exam", "data": {"phase": 3, "stage": "ready", "score": 59, "cortisol": 80}})
	await scene_changed
	game = current_scene.get_node("GameManager")
	Flow.begin(game)
	assert(game.order_manager.orders.is_empty() and game.acceptance_paused())
	game.change_cortisol(20)
	assert(game.level_transition == null and not paused)
	assert(game.game_finished and state.specimen and game.ending.stage == "archive_notice")
	state.reset_run()
	assert(not state.has_bell and not state.ate_fodder)
	print("SMOKE PASS: scoring, 3 quotas, retry snapshots, locked orders, grading and immediate specimen")
	quit()


func serve(queue, player, hatch) -> void:
	if queue.orders.is_empty():
		queue.delay = 0.0
		queue.fill_orders()
	player.held_item = queue.orders[0].product
	hatch.deliver_item()
