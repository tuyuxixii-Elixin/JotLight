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
	await click(b.get_global_transform_with_canvas() * (b.size * 0.5) - offset)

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
	gm.level_delivered = gm.goal()
	gm.time_left = 0.01
	await process_frame
	await process_frame
	assert(gm.level_transition.is_result and gm.current_phase == 3 and gm.ending == null)
	await press(gm.level_transition.next_button)
	assert(gm.game_finished and not state.specimen)
	var end = gm.ending
	assert(end.stage == "final" and end.dial.text == "%.2f" % float(points))
	end._process(1.0)
	assert(end.dial.text == "59.00" and end.story_dialogue.speaker_name == "山羊广播")
	end._process(end.rating_hold())
	assert(end.stage == "papers" and end.story_dialogue.speaker_name == "林默")
	assert(end.caption.text == {58:"为什么连这次也一样？", 59:"又是59.00……", 60:"怎么会……刚才明明不是这个分数。"}[points])
	end._process(end.first_paper_hold())
	assert("小数点" in end.caption.text)
	# 图片和侧栏开关共用同一状态，点按不能误扫出文字。
	assert(end.lamp_rail.visible and end.lamp.position.x > end.UV_BOUNDS.end.x)
	await click(end.LAMP_BOUNDS.get_center())
	assert(end.lamp_on and end.strip.marks.is_empty())
	await click(end.LAMP_BOUNDS.get_center())
	assert(not end.lamp_on and not end.strip.held)
	# 灯具本身可直接拖到纸上，不必先点击开关。
	await mouse(end.LAMP_BOUNDS.get_center(), "down")
	await mouse(end.UV_BOUNDS.get_center(), "move")
	await mouse(end.UV_BOUNDS.get_center() - Vector2(120, 0), "move")
	await mouse(end.UV_BOUNDS.get_center() - Vector2(120, 0), "up")
	assert(end.stage == "revealed" and end.strip.complete)
	end.toggle_lamp()
	assert(not end.lamp_on and not end.lamp_rail.visible and not end.lamp_beam.visible)
	assert(end.strip.visible and end.next_button.visible)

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
		assert(gm.score_label.text == "0.00")
		gm.score = 101
		assert(gm.score == 100)
	gm.change_cortisol(99)
	gm.score = points
	for i in range(level - 1):
		Flow.advance(gm)
	assert(gm.current_phase == level and gm.score == points and gm.cortisol == 99)
	gm.change_cortisol(1)
	assert(gm.game_finished and not paused and gm.level_transition == null and gm.order_manager.orders.is_empty())
	assert(gm.ending.stage == "archive_notice" and gm.ending.dial == null)
	assert("校准度满值" in gm.ending.caption.text)
	assert(state.cortisol == 100 and state.estimated_score == points and state.specimen)
	gm.ending._process(9.0)
	assert(gm.ending.stage == "archive" and not gm.ending.archive_from_review)
	assert("No.032" in gm.ending.archive_status.text and gm.ending.retry_button.visible)

func check_score_limits():
	# 直接提交异常成绩也必须保护结算数据。
	state.record_result(-1, 0)
	assert(state.estimated_score == 0 and not state.is_exam_failed() and not state.specimen)
	state.record_result(101, 0)
	assert(state.estimated_score == 100 and not state.is_exam_failed() and not state.specimen)
	state.begin_exam(true,true,true)
	change_scene_to_file("res://scenes/workroom.tscn")
	await scene_changed
	current_scene.get_node("StartScreen").start_game()
	var gm = current_scene.get_node("GameManager")
	var delivery = current_scene.get_node("DeliveryWindow")
	var player = current_scene.get_node("Player")
	var orders = gm.order_manager
	Flow.begin(gm)
	assert(gm.score == 35 and gm.score_label.text == "35.00")
	# 从实际初始分开始，把各关订单全部交完。这里只隔离压力扣分，休息实操由 workshop 覆盖。
	for level in [1, 2, 3]:
		if level > 1:
			Flow.advance(gm)
		var budget: int = [8, 12, 18][level - 1]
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
			assert(gm.score == mini(before + 3, 100) and gm.score_label.text == "%.2f" % float(gm.score))
			if gm.cortisol >= 15:
				gm.change_cortisol(-15)
		assert(gm.score == [59, 95, 100][level - 1])
		orders.tick(30.0)
		assert(orders.order_id == budget and orders.orders.is_empty() and orders.next_order_notice.visible)
		assert("已派完" in orders.next_order_notice.text)
	assert(delivery.delivered_count == 38 and orders.failed_count == 0)
	assert(gm.score == 100 and gm.score_label.text == "100.00")
	gm.time_left = 0.01
	await process_frame
	await process_frame
	Flow.confirm_result(gm)
	assert(gm.ending.stage == "final" and not state.specimen and state.estimated_score == 100)
	assert(gm.ending.dial.text == "100.00")
	print("SCORE PASS: 35 + 38 x 3, budgets 8/12/18, 59/95/100, final rating")

func check():
	state = root.get_node("RunState")
	state.records.directory = "res://.godot/ending_checks_%s_%s/" % [Time.get_unix_time_from_system(), Time.get_ticks_usec()]
	assert(DirAccess.make_dir_recursive_absolute(state.records.directory) == OK)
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
	gm.level_delivered = gm.goal()
	gm.time_left = 0.01
	await process_frame
	await process_frame
	assert(gm.level_transition.is_result and gm.current_phase == 3 and gm.ending == null)
	await press(gm.level_transition.next_button)
	var end = gm.ending
	offset = end.page.global_position
	assert(end.stage == "final" and not current_scene.get_node("HUD/OrderContainer").visible)
	assert(not current_scene.get_node("Player").can_process())
	assert(end.dial.text == "85.00")
	await create_timer(end.rating_hold() + 0.1).timeout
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
	var calibration_text: String = end.strip.message.replace("\n", "")
	assert("已锁定复检队列" in calibration_text and "公示定级固定为59.00" in calibration_text and "阶段生产记录不参与最终定级" in calibration_text)
	await press(end.next_button)
	assert(state.has_bell and end.stage == "bell" and "铃铛" in end.caption.text)
	await create_timer(2.1 + end.recall_hold()).timeout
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
	assert(end.stage == "gate" and not end.art.unlocked)
	await click(end.BELL)
	assert(end.stage == "pass" and end.art.unlocked)
	await create_timer(1.35).timeout
	assert(end.stage == "echo")
	await create_timer(1.25).timeout
	assert(end.stage == "gallery" and end.door_button.disabled)
	assert(end.no031_button.visible and end.guarantee_button.visible)
	end.retry_exam()
	if not current_scene or is_instance_valid(gm): await scene_changed
	assert(state.has_bell and state.has_wool and state.ate_fodder and state.cortisol == 0)
	current_scene.get_node("StartScreen").start_game()
	gm = current_scene.get_node("GameManager")
	Flow.begin(gm)
	Flow.advance(gm)
	Flow.advance(gm)
	gm.score = 86
	gm.level_delivered = gm.goal()
	gm.time_left = 0.01
	await process_frame
	await process_frame
	Flow.confirm_result(gm)
	assert(gm.ending.stage == "final")
	assert(not state.specimen and state.estimated_score == 86 and gm.cortisol == 0)
	gm.ending.show_archive_notice()
	gm.ending.finish_review_archive()
	await press(gm.ending.title_button)
	assert(gm.ending.stage == "title")
	await press(gm.ending.page.get_node("MainMenu/Start"))
	if state.menu.sheet.visible:
		assert(state.menu.book.confirming)
		await press(state.menu.book.page.get_node("Confirm"))
	if not current_scene or current_scene.name != "Prologue": await scene_changed
	assert(current_scene.name == "Prologue" and not state.has_bell)
	change_scene_to_file("res://scenes/ending.tscn")
	await scene_changed
	assert(current_scene.stage == "title")
	offset = current_scene.page.global_position
	await click(Vector2(170,633))
	assert(current_scene.stage == "final" and current_scene.dial.text == "%.2f" % float(state.estimated_score))
	current_scene.show_gate()
	await click(current_scene.BELL)
	assert(current_scene.stage == "pass")
	current_scene.show_gate()
	await click(current_scene.SENSOR)
	assert(current_scene.stage == "gate")
	current_scene.cue.stop()
	current_scene.cue.stream = null
	state.soundtrack.stop()
	unload_current_scene()
	# 固定帧率测试跑得比音频线程快，给已停止的播放器留出释放时间。
	var until := Time.get_ticks_msec() + 220
	while Time.get_ticks_msec() < until:
		OS.delay_msec(10)
		await process_frame
	print("ENDING PASS: 58/59/60/85/86, pressure priority at 90 and 100 in all levels, UV, bell-only access, timeout, entrance, retry, archive, title, F6")
	quit()
