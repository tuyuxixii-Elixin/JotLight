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
	change_scene_to_file("res://scenes/workroom.tscn")
	await scene_changed
	var room = current_scene
	var game = room.get_node("GameManager")
	await process_frame
	assert(paused and game.time_left == 300 and game.score == 34)
	assert(game.level_time_left() == 100 and game.time_label.text == "100")
	var manual = room.get_node("StartScreen")
	assert(manual.get_node("OrdersPage").visible and not manual.get_node("FlowPage").visible)
	assert(manual.get_node("OrdersPage").get_children().any(func(node):
		return node is Label and "第一关共 7 单" in node.text and "加 3 分" in node.text))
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
	assert(game.score == 37 and game.cortisol == 18)
	game.change_cortisol(11)
	assert(game.cortisol == 29 and game.score == 37)
	game.change_cortisol(1)
	assert(game.cortisol == 30 and game.score == 32)
	game.change_cortisol(30)
	assert(game.cortisol == 60 and game.score == 22)
	game.change_cortisol(-15)
	game.change_cortisol(15)
	assert(game.score == 22)
	for seconds in [200, 100]:
		var previous_level: int = game.current_phase
		game.time_left = seconds + 0.001
		await process_frame
		await process_frame
		assert(game.current_phase == previous_level and game.level_transition.is_result)
		assert(game.level_transition.completed_orders == (1 if previous_level == 1 else 0))
		escape()
		assert(paused and keys.sheet.visible)
		escape()
		assert(paused and not keys.sheet.visible and game.time_left == seconds)
		Flow.confirm_result(game)
		assert(game.current_phase == previous_level + 1 and game.order_manager.orders.is_empty())
		assert(game.level_delivered == 0 and game.level_time_left() == 100)
		if previous_level == 1:
			var tutorial = game.level_briefing.get_node("AdvancedTutorial")
			for index in [1, 2, 3]:
				tutorial.get_node("Lesson%d" % index).pressed.emit()
				await create_timer(0.12).timeout
				assert(tutorial.page == index and tutorial.animation.get_total_elapsed_time() > 0.0)
			assert(game.time_left == seconds and game.order_manager.orders.is_empty())
			game.level_briefing.get_node("BeginLevel").pressed.emit()
			assert(not paused and game.practicing)
			escape()
			assert(paused and keys.sheet.visible and keys.book.resume.text == "继续游戏")
			escape()
			assert(not paused and not keys.sheet.visible and game.practicing)
			game.complete_practice()
		escape()
		assert(paused and keys.sheet.visible)
		escape()
		assert(paused and not keys.sheet.visible and game.time_left == seconds and not game.phase_running)
		assert(game.time_label.text == "100")
		Flow.begin(game)
		assert(game.order_manager.orders[0].id == 1 and game.level_delivered == 0)
		assert(game.score == 22 and game.cortisol == 60)
		await process_frame
		await process_frame
		if previous_level == 1: assert("第二关考核开始" in voice.text)
	assert("第三关考核开始" in voice.text)
	var third_queue = game.order_manager
	var before_pause: float = third_queue.delay
	var first_remaining: float = third_queue.orders[0].time_left
	var level_remaining: float = game.time_left
	assert(third_queue.orders.size() == 1 and before_pause > 0)
	escape()
	await create_timer(0.16).timeout
	assert(paused and keys.sheet.visible and third_queue.order_id == 1)
	assert(game.time_left == level_remaining and third_queue.delay == before_pause)
	assert(third_queue.orders[0].time_left == first_remaining)
	escape()
	await process_frame
	await process_frame
	assert(not paused and third_queue.delay < before_pause)
	assert(is_equal_approx(before_pause - third_queue.delay, level_remaining - game.time_left))
	voice.countdown = 0
	await process_frame
	assert("请立刻校准" in voice.text)
	var first_gap = voice.countdown
	game.time_left = 10
	voice.countdown = 0
	await process_frame
	assert("还有订单未完成" in voice.text and voice.countdown < first_gap)
	var pad = room.get_node("RestPad")
	pad.player_near = true
	Input.action_press("rest")
	pad._on_rest_finished()
	Input.action_release("rest")
	assert(voice.rested and "手没那么抖了" in voice.text and game.cortisol == 45)
	assert(voice.bell.playing)
	await voice.bell.finished
	await process_frame
	voice.rest_time = 0
	voice.countdown = 0
	await process_frame
	voice.first_rest()
	assert("还有订单未完成" in voice.text)
	var state = root.get_node("RunState")
	game.time_left = 0
	await process_frame
	await process_frame
	assert(game.ending == null and game.level_transition.level == 3)
	Flow.confirm_result(game)
	assert(game.game_finished and game.ending.stage == "failure")
	escape()
	assert(paused and keys.sheet.visible)
	escape()
	assert(not paused and not keys.sheet.visible)
	assert(game.ending.dial == null and "未达到考核标准" in game.ending.caption.text)
	assert(game.ending.retry_button.text == "重新闯关")
	game.ending.retry_button.pressed.emit()
	await scene_changed
	game = current_scene.get_node("GameManager")
	assert(paused and game.score == 34 and game.cortisol == 15 and not state.specimen)
	current_scene.get_node("StartScreen").start_game()
	Flow.begin(game)
	game.change_cortisol(65)
	assert(game.cortisol == 80 and game.score == 4)
	game.change_cortisol(20)
	assert(game.score == 4 and not state.specimen)
	assert(game.level_transition == null and not paused)
	assert(game.game_finished and game.ending.stage == "failure" and "100" in game.ending.caption.text)
	game.ending.retry_button.pressed.emit()
	await scene_changed
	# 用临时按钮模拟序章，不要求美术场景已完成。
	var entry = load("res://scripts/enter_workroom.gd").new()
	var dialogue = Label.new()
	current_scene.add_child(dialogue)
	entry.dialogue_label = dialogue
	entry.dialogue_text = "第一句\n第二句"
	entry.ate_fodder = true
	entry.has_bell = true
	current_scene.add_child(entry)
	assert(dialogue.text == "第一句" and entry.text == "继续")
	entry.pressed.emit()
	assert(dialogue.text == "第二句" and entry.text == "进入工作间")
	entry.pressed.emit()
	await scene_changed
	game = current_scene.get_node("GameManager")
	assert(game.cortisol == 0 and state.has_bell and game.score == 34)
	current_scene.get_node("StartScreen").start_game()
	Flow.begin(game)
	current_scene.get_node("Player").held_item = "原味牛奶"
	current_scene.get_node("DeliveryWindow").deliver_item()
	assert(game.score == 37 and game.cortisol == 3)
	game.change_cortisol(97)
	assert(game.level_transition == null and game.ending.stage == "failure")
	game.ending.retry_button.pressed.emit()
	await scene_changed
	game = current_scene.get_node("GameManager")
	assert(game.cortisol == 0 and game.triggered_levels.is_empty())
	assert(state.has_bell and not state.specimen)
	state.reset_run()
	assert(not state.has_bell and not state.ate_fodder)
	print("PASS: JotLight059-B")
	quit()
