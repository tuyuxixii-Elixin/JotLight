extends SceneTree

const Flow = preload("res://tests/level_flow.gd")

var offset := Vector2.ZERO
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
	e.position = pos + offset
	e.global_position = pos + offset
	root.push_input(e,true)
	await process_frame

func click(pos: Vector2):
	await mouse(pos,"down")
	await mouse(pos,"up")

func press(b):
	assert(b.is_visible_in_tree())
	await click(b.get_global_rect().get_center()-offset)

func check_threshold(points: int):
	state.begin_exam(true,true,true)
	change_scene_to_file("res://scenes/workroom.tscn")
	await scene_changed
	current_scene.get_node("StartScreen").start_game()
	var gm = current_scene.get_node("GameManager")
	Flow.begin(gm)
	Flow.advance(gm)
	Flow.advance(gm)
	gm.score = points
	gm.time_left = 0.01
	await process_frame
	await process_frame
	assert(gm.level_transition.is_result and gm.current_phase == 3 and gm.ending == null)
	await press(gm.level_transition.next_button)
	assert(gm.game_finished and not state.specimen)
	if points == 58:
		assert(gm.ending.stage == "failure" and gm.ending.dial == null)
		assert("未达到考核标准" in gm.ending.caption.text and gm.ending.retry_button.visible)
	else:
		assert(gm.ending.stage == "final" and gm.ending.dial.text == "59.00")

func check_pressure(level: int, points: int):
	state.begin_exam(true,true,true)
	change_scene_to_file("res://scenes/workroom.tscn")
	await scene_changed
	current_scene.get_node("StartScreen").start_game()
	var gm = current_scene.get_node("GameManager")
	Flow.begin(gm)
	if level == 1 and points == 100:
		gm.score = -1
		assert(gm.score == 0)
		gm.update_score()
		assert(gm.score_label.text == "0")
		gm.score = 101
		assert(gm.score == 100)
	gm.change_cortisol(99)
	gm.score = points
	for i in range(level - 1):
		Flow.advance(gm)
	assert(gm.current_phase == level and gm.score == points and gm.cortisol == 99)
	gm.change_cortisol(1)
	assert(gm.game_finished and not paused and gm.level_transition == null and gm.order_manager.orders.is_empty())
	assert(gm.ending.stage == "failure" and gm.ending.dial == null and gm.ending.retry_button.visible)
	assert("皮质醇" in gm.ending.caption.text and "100" in gm.ending.caption.text)
	assert(state.cortisol == 100 and state.estimated_score == points and not state.specimen)

func check_score_limits():
	# 直接提交异常成绩也必须保护结算数据。
	state.record_result(-1, 0)
	assert(state.estimated_score == 0 and state.is_exam_failed() and not state.specimen)
	state.record_result(101, 0)
	assert(state.estimated_score == 100 and not state.is_exam_failed() and state.specimen)
	state.begin_exam(true,true,true)
	change_scene_to_file("res://scenes/workroom.tscn")
	await scene_changed
	current_scene.get_node("StartScreen").start_game()
	var gm = current_scene.get_node("GameManager")
	var delivery = current_scene.get_node("DeliveryWindow")
	var player = current_scene.get_node("Player")
	var orders = gm.order_manager
	Flow.begin(gm)
	assert(gm.score == 34 and gm.score_label.text == "34")
	# 从实际初始分开始，把各关订单全部交完。这里只隔离压力扣分，休息实操由 workshop 覆盖。
	for level in [1, 2, 3]:
		if level > 1:
			Flow.advance(gm)
		var budget: int = [7, 7, 8][level - 1]
		assert(orders.order_limit() == budget)
		for number in range(1, budget + 1):
			if orders.orders.is_empty():
				var gap: float = Flow.ORDER_GAPS[level - 1][number - 2]
				orders.tick(gap - 0.01)
				assert(orders.orders.is_empty() and orders.order_id == number - 1)
				orders.tick(0.02)
			assert(orders.orders[0].id == number)
			var before: int = gm.score
			player.held_item = orders.orders[0].product
			delivery.deliver_item()
			assert(gm.level_delivered == number and player.held_item.is_empty())
			assert(gm.score == before + 3 and gm.score_label.text == str(gm.score))
			if gm.cortisol >= 15:
				gm.change_cortisol(-15)
		assert(gm.score == [55, 76, 100][level - 1])
		orders.tick(30.0)
		assert(orders.order_id == budget and orders.orders.is_empty() and orders.next_order_notice.visible)
		assert("已派完" in orders.next_order_notice.text)
	assert(delivery.delivered_count == 22 and orders.failed_count == 0)
	assert(gm.score == 100 and gm.score_label.text == "100")
	gm.time_left = 0.01
	await process_frame
	await process_frame
	Flow.confirm_result(gm)
	assert(gm.ending.stage == "archive" and state.specimen and state.estimated_score == 100)
	assert(gm.ending.page.get_children().any(func(node): return node is Label and "100.00" in node.text))
	print("SCORE PASS: 34 + 22 x 3, budgets 7/7/8, 55/76/100, archive")

func check():
	state = root.get_node("RunState")
	await check_score_limits()
	for level in [1, 2, 3]:
		for points in [90, 100]:
			await check_pressure(level, points)
	await check_threshold(58)
	await check_threshold(59)
	await check_threshold(60)
	state.begin_exam(true,true,true)
	change_scene_to_file("res://scenes/workroom.tscn")
	await scene_changed
	current_scene.get_node("StartScreen").start_game()
	var gm = current_scene.get_node("GameManager")
	Flow.begin(gm)
	gm.change_cortisol(99)
	gm.score = 85
	Flow.advance(gm)
	Flow.advance(gm)
	gm.time_left = 0.01
	await process_frame
	await process_frame
	assert(gm.level_transition.is_result and gm.current_phase == 3 and gm.ending == null)
	await press(gm.level_transition.next_button)
	var end = gm.ending
	offset = end.page.global_position
	assert(end.stage == "final" and not current_scene.get_node("HUD/OrderContainer").visible)
	assert(not current_scene.get_node("Player").can_process())
	assert(end.dial.text == "59.00")
	await create_timer(2.2).timeout
	assert(end.stage == "papers" and not end.strip.visible)
	await press(end.lamp)
	var origin: Vector2 = end.strip.position + Vector2(12,45)
	await mouse(origin,"down")
	await mouse(origin + Vector2(75,0),"move")
	await mouse(origin + Vector2(75,0),"up")
	assert(end.stage == "papers" and not end.strip.marks.is_empty())
	var saved = end.strip.marks.size()
	await press(end.lamp)
	await press(end.lamp)
	assert(saved == end.strip.marks.size())
	await mouse(origin + Vector2(60,0),"down")
	await mouse(origin + Vector2(399,0),"move")
	await mouse(origin + Vector2(399,0),"up")
	assert(end.stage == "revealed" and end.strip.complete)
	var calibration_text := ""
	for child in end.strip.get_children():
		if child is Label:
			calibration_text += child.text
	assert("自动校准已启用" in calibration_text and "复检" in calibration_text and "±" not in calibration_text)
	await press(end.next_button)
	assert(state.has_bell and end.stage == "bell" and "铃铛" in end.caption.text)
	await create_timer(5.3).timeout
	assert(end.stage == "gate")
	await mouse(end.BELL,"down")
	await mouse(Vector2(455,370),"move")
	await mouse(Vector2(455,370),"up")
	assert(end.art.bell == end.BELL)
	await create_timer(8.12).timeout
	assert(end.stage == "gate" and not end.art.unlocked)
	await mouse(end.BELL,"down")
	await mouse(end.SENSOR,"move")
	await mouse(end.SENSOR,"up")
	assert(end.stage == "pass" and end.art.unlocked)
	await create_timer(4.2).timeout
	assert(end.stage == "echo")
	await create_timer(5.65).timeout
	assert(end.stage == "end")
	assert(end.page.get_children().any(func(node): return node is Label and node.text == "已进入终审区"))
	assert(not end.page.get_children().any(func(node): return node is Label and "85.00" in node.text))
	await press(end.retry_button)
	if not current_scene or is_instance_valid(gm): await scene_changed
	assert(state.has_bell and state.has_wool and state.ate_fodder and state.cortisol == 0)
	current_scene.get_node("StartScreen").start_game()
	gm = current_scene.get_node("GameManager")
	Flow.begin(gm)
	Flow.advance(gm)
	Flow.advance(gm)
	gm.score = 86
	gm.time_left = 0.01
	await process_frame
	await process_frame
	Flow.confirm_result(gm)
	assert(gm.ending.stage == "archive")
	assert(state.specimen and state.estimated_score == 86 and gm.cortisol == 0)
	await press(gm.ending.title_button)
	assert(gm.ending.stage == "title")
	await click(Vector2(220,456))
	if not current_scene or current_scene.name != "Prologue": await scene_changed
	assert(current_scene.name == "Prologue" and not state.has_bell)
	change_scene_to_file("res://scenes/ending.tscn")
	await scene_changed
	assert(current_scene.stage == "title")
	offset = current_scene.page.global_position
	await click(Vector2(170,633))
	assert(current_scene.stage == "final" and current_scene.dial.text == "59.00")
	current_scene.show_gate()
	await click(current_scene.SENSOR)
	assert(current_scene.stage == "pass")
	current_scene.cue.stop()
	current_scene.cue.stream = null
	# 固定帧率测试跑得比音频线程快，给已停止的播放器留出释放时间。
	var until := Time.get_ticks_msec() + 220
	while Time.get_ticks_msec() < until:
		OS.delay_msec(10)
		await process_frame
	print("ENDING PASS: 58/59/60/85/86, pressure priority at 90 and 100 in all levels, UV, drag, tap, timeout, echo, retry, archive, title, F6")
	quit()
