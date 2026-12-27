extends SceneTree

const Flow = preload("res://tests/level_flow.gd")

var room
var player
var game
var queue
var floor_art
var pad
var shift_time_left := INF
var shift_delivered := 0

func _initialize() -> void:
	check.call_deferred()

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func go(point: Vector2) -> void:
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = point
		click.global_position = point
		root.push_input(click,true)
	for i in 360:
		await physics_frame
		if not is_instance_valid(player) or not player.walking: break
	await frames(3)
	if is_instance_valid(player) and player.walking and not game.game_finished:
		print("PATH FAILED ",point," at ",player.position)
		quit(1)

func key(action: String) -> void:
	for down in [true,false]:
		var press := InputEventAction.new()
		press.action = action
		press.pressed = down
		root.push_input(press,true)
		await physics_frame

func hold_space(down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_SPACE
	event.physical_keycode = KEY_SPACE
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	assert(Input.is_action_pressed("rest") == down)

func start(with_practice := false) -> void:
	change_scene_to_file("res://scenes/workroom.tscn")
	await scene_changed
	room = current_scene
	# 固定帧率加速测试不等待真实音频。铃声的首次触发及播放由 smoke.gd 实时验证。
	room.get_node("HUD/PhaseBroadcast").rested = true
	game = room.get_node("GameManager")
	player = room.get_node("Player")
	queue = room.get_node("OrderManager")
	floor_art = room.get_node("WorkshopFloor")
	pad = room.get_node("RestPad")
	var screen = room.get_node("StartScreen")
	if with_practice:
		await frames(3)
		if screen.has_node("WorkshopTutorial"):
			await go(screen.get_node("WorkshopTutorial/ReturnManual").get_global_rect().get_center())
		assert(screen.rhythm and paused)
		await go(screen.mode.get_global_rect().get_center())
		assert(not screen.rhythm)
		await go(screen.get_node("WatchTutorial").get_global_rect().get_center())
		var tutorial = screen.get_node("WorkshopTutorial")
		for i in 4:
			assert(tutorial.page == i and paused and queue.orders.is_empty())
			await go(tutorial.next_button.get_global_rect().get_center())
	else:
		screen.start_game()
		Flow.begin(game)
	await frames(6)

# 真实游戏时钟与碰撞。用固定顺序的口味袋测试完整 300 秒。
func observe_shift() -> void:
	if not is_instance_valid(game) or not is_instance_valid(room):
		return
	if is_instance_valid(game.level_transition) and game.level_transition.is_result:
		Flow.close_result_and_prepare(game)
	shift_time_left = game.time_left
	shift_delivered = room.get_node("DeliveryWindow").delivered_count

func shift_finished() -> bool:
	return not is_instance_valid(game) or game.game_finished

func follow_practice_route(station: Node2D) -> void:
	var route = room.get_node("FirstOrderRoute")
	await frames(4)
	assert(route.visible and route.destination == station)
	var detector = station.get_node("CollisionShape2D")
	var hitbox := Rect2(detector.global_position - detector.shape.size / 2, detector.shape.size)
	if not hitbox.has_point(route.path[-1]):
		print("ROUTE DIAGNOSTIC ",station.name, " ", route.path, " detector=",hitbox)
	assert(hitbox.has_point(route.path[-1]))
	var marker: Control = station.sign if station.is_in_group("machines") else station.badge
	await go(marker.get_global_rect().get_center())
	assert(station.player_near)

func practice_order(machine) -> void:
	assert(game.practicing and not paused and queue.practice_order)
	assert(queue.orders.size() == 1 and queue.orders[0].product == machine.flavor + "牛奶")
	assert(not queue.orders[0].track.visible)
	await follow_practice_route(room.get_node("MilkSource"))
	await key("interact")
	assert(player.held_item == "原奶")
	await follow_practice_route(machine)
	await key("interact")
	assert(machine.has_milk and player.held_item.is_empty())
	await frames(ceili(machine.process_time * 60) + 5)
	assert(machine.is_finished)
	await key("interact")
	assert(player.held_item == machine.flavor + "牛奶")
	await follow_practice_route(room.get_node("DeliveryWindow"))
	await key("interact")
	assert(player.held_item.is_empty())

func press_q() -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_Q
		event.keycode = KEY_Q
		event.pressed = down
		root.push_input(event, true)
		await physics_frame

func practice_discard() -> void:
	var lesson = game.practice_overlay
	assert(game.practicing and lesson.step == lesson.Step.DISCARD and queue.orders.is_empty())
	await press_q()
	assert(game.practicing and not paused)
	await follow_practice_route(room.get_node("MilkSource"))
	await key("interact")
	var controls = room.get_node("HUD/PracticeControls")
	assert(game.practicing and player.held_item == "原奶" and "按 Q" in lesson.detail.text)
	assert(controls.visible and controls.current_tip == "discard" and not room.get_node("FirstOrderRoute").visible)
	await press_q()
	assert(player.held_item.is_empty() and paused and not game.practicing)
	assert(game.time_left == 300 and game.score == 34 and game.level_delivered == 0)

func countdown(level: int) -> void:
	var transition = game.level_transition
	var seconds: float = game.time_left
	assert(paused and transition.level == level and not transition.is_result)
	assert(transition.duration == 100 and game.level_time_left() == 100)
	var total: int = [7, 7, 8][level - 1]
	var seconds_per_order: int = [30, 25, 23][level - 1]
	assert(transition.order_total == total and transition.order_seconds == seconds_per_order)
	assert(transition.confirmation_card.get_children().any(func(node):
		return node is Label and "共 %d 单" % total in node.text and "每单限时 %d 秒" % seconds_per_order in node.text))
	assert(queue.orders.is_empty() and game.level_delivered == 0)
	await frames(6)
	await go(transition.begin_button.get_global_rect().get_center())
	for digit in ["3", "2", "1"]:
		assert(paused and transition.countdown_number.text == digit)
		assert(game.time_left == seconds and queue.orders.is_empty())
		assert(not game.phase_running and game.current_phase == level)
		await frames(60)
	await frames(5)
	assert(not paused and not game.practicing and not queue.practice_order)
	assert(not room.get_node("FirstOrderRoute").visible and not room.get_node("HUD/FirstOrderGuide").visible)
	assert(queue.capacity == level and queue.orders.size() == Flow.opening_count(level) and queue.orders[0].id == 1)
	var first_gap: float = Flow.ORDER_GAPS[level - 1][queue.order_id - 1]
	assert(is_equal_approx(first_gap - queue.delay, seconds - game.time_left))
	assert(game.time_left < seconds and game.time_left > seconds - 0.5)
	for order in queue.orders:
		assert(order.time_left < order.limit and order.time_left > order.limit - 0.5)

func play_guided_warmup() -> void:
	await start(true)
	var delivery = room.get_node("DeliveryWindow")
	var cortisol: int = game.cortisol
	for unit in ["PlainMachine", "BananaMachine", "EggMachine"]:
		await practice_order(room.get_node(unit))
		assert(game.time_left == 300 and game.score == 34 and game.cortisol == cortisol)
		assert(delivery.delivered_count == 0 and queue.failed_count == 0)
	await practice_discard()
	assert(game.cortisol == cortisol)
	await countdown(1)
	assert(queue.orders[0].product == "原味牛奶")
	assert(queue.orders[0].panel.get_node("CardFace/NewOrderTag").text == "正式第 1 单")
	# 完成一单正式订单，第二关实操期间成绩和皮质醇都要保持原值。
	player.held_item = "原味牛奶"
	delivery.deliver_item()
	assert(game.score == 37 and game.level_delivered == 1)
	player.held_item = "原奶"
	var machine = room.get_node("BananaMachine")
	machine.has_milk = true
	machine.get_node("ProcessTimer").start()
	game.time_left = 200.01
	await frames(5)
	assert(paused and game.level_transition.completed_orders == 1)
	assert(game.level_transition.failed_orders == 0 and queue.orders.is_empty())
	assert(player.held_item.is_empty() and not machine.has_milk and machine.get_node("ProcessTimer").is_stopped())
	await go(game.level_transition.next_button.get_global_rect().get_center())
	var lesson = game.level_briefing.get_node("AdvancedTutorial")
	for i in 4:
		assert(lesson.page == i and paused)
		await go(lesson.next_button.get_global_rect().get_center())
	assert(game.practicing and game.current_phase == 2)
	for unit in ["ChocolateMachine", "RedDateMachine"]:
		await practice_order(room.get_node(unit))
		assert(game.time_left == 200 and game.score == 37 and game.cortisol == cortisol + 3)
		assert(delivery.delivered_count == 1 and queue.failed_count == 0)
	assert(not paused and game.practicing and queue.orders.is_empty())
	Input.action_press("move_left")
	for down in [true, false]:
		var boost := InputEventKey.new()
		boost.keycode = KEY_SHIFT
		boost.pressed = down
		root.push_input(boost, true)
	await frames(6)
	assert(player.boost_left > 0)
	Input.action_release("move_left")
	await go(pad.global_position)
	assert(pad.player_near and player.held_item.is_empty())
	Input.action_press("rest")
	await frames(287)
	assert(game.practicing and not paused)
	await frames(22)
	Input.action_release("rest")
	assert(game.time_left == 200 and game.score == 37 and game.cortisol == cortisol + 3)
	await countdown(2)
	assert(queue.has_order_for("巧克力牛奶") and queue.has_order_for("红枣牛奶"))
	assert(delivery.delivered_count == 1 and pad.timer.is_stopped() and pad.bar.value == 0)
	queue.orders[0].time_left = 0.005
	game.time_left = 100.01
	await frames(5)
	assert(paused and game.level_transition.completed_orders == 0)
	assert(game.level_transition.failed_orders == 1 and queue.failed_count == 1 and queue.orders.is_empty())
	await go(game.level_transition.next_button.get_global_rect().get_center())
	await countdown(3)
	assert(queue.level_failed == 0 and queue.failed_count == 1)
	game.time_left = 0.01
	await frames(5)
	assert(paused and game.level_transition.completed_orders == 0 and game.ending == null)
	await go(game.level_transition.next_button.get_global_rect().get_center())
	assert(game.game_finished and game.ending.stage == "failure" and not paused)
	assert(game.ending.failed == 1 and game.ending.delivered == 1)
	print("GUIDED WARMUP PASS: 5 deliveries, Q, sprint, rest, 3 countdowns and result confirmations")

func play_unguided() -> void:
	await start()
	var stations := [room.get_node("PlainMachine"), room.get_node("BananaMachine"),
		room.get_node("EggMachine")]
	assert(not room.get_node("ChocolateMachine").visible and not room.get_node("RedDateMachine").visible)
	for station in stations:
		assert(game.current_phase == 1 and queue.orders[0].product == station.flavor + "牛奶")
		assert(not room.get_node("FirstOrderRoute").visible)
		await go(room.get_node("MilkSource").badge.get_global_rect().get_center())
		await key("interact")
		await go(station.sign.get_global_rect().get_center())
		await key("interact")
		await frames(ceili(station.process_time * 60) + 5)
		await key("interact")
		assert(not room.get_node("FirstOrderRoute").visible)
		await go(room.get_node("DeliveryWindow").badge.get_global_rect().get_center())
		await key("interact")
		await frames(floori(queue.delay * 60.0) - 4)
		assert(queue.orders.is_empty())
		await frames(10)
	assert(game.current_phase == 1 and room.get_node("DeliveryWindow").delivered_count == 3)
	assert(not room.get_node("HUD/FirstOrderGuide").visible and not room.get_node("FirstOrderRoute").visible)
	for i in range(4, 8):
		assert(queue.orders[0].id == i)
		assert(queue.orders[0].product in queue.PRACTICE_PRODUCTS)
		queue.complete_order(queue.orders[0].product)
		queue.tick(13.0)
	assert(queue.order_id == 7 and queue.orders.is_empty() and queue.next_order_notice.visible)
	assert("已派完" in queue.next_order_notice.text)
	print("UNGUIDED PASS: three machines, 13s cadence, seven beginner orders")

func check_rest() -> void:
	await start()
	await go(room.get_node("MilkSource").badge.get_global_rect().get_center())
	await key("interact")
	assert(player.held_item == "原奶")
	await go(pad.global_position)
	assert(pad.player_near and pad.timer.wait_time == 5.0 and not pad.timer.one_shot)
	assert(room.get_node("HUD/PracticeControls").current_tip == "rest")
	game.change_cortisol(47 - game.cortisol)
	var score_before: int = game.score
	var seconds_before: float = game.time_left
	var order = queue.orders[0]
	var order_before: float = order.time_left
	# 同一次按住空格，5 秒和 10 秒各结算一次，手持原奶不丢失。
	hold_space(true)
	await frames(294)
	assert(game.cortisol == 47 and not pad.completed and not pad.timer.is_stopped() and pad.bar.value > 4)
	assert(player.held_item == "原奶" and player.avatar.texture == player.REST_SHEET)
	await frames(12)
	assert(game.cortisol == 32 and pad.completed and not pad.timer.is_stopped())
	await frames(286)
	assert(game.cortisol == 32)
	await frames(16)
	assert(game.cortisol == 17 and game.score == score_before)
	hold_space(false)
	await frames(4)
	assert(pad.bar.value == 0 and pad.timer.is_stopped() and not pad.completed)
	assert(player.held_item == "原奶" and player.carried.visible)
	assert(order.id == queue.orders[0].id and order_before - order.time_left > 10.0)
	assert(is_equal_approx(seconds_before - game.time_left, order_before - order.time_left))
	# 第二关持成品离垫，原进度作废。再次站上后须重新计满 5 秒。
	Flow.advance(game)
	assert(game.score == score_before and game.cortisol == 17)
	var product: String = queue.orders[0].product
	player.held_item = product
	await go(pad.global_position)
	assert(pad.player_near)
	assert(room.get_node("HUD/PracticeControls").current_tip == "rest")
	hold_space(true)
	await frames(155)
	assert(pad.bar.value > 2.0)
	Input.action_press("move_down")
	await frames(38)
	Input.action_release("move_down")
	await frames(122)
	assert(not pad.player_near and pad.timer.is_stopped() and pad.bar.value == 0)
	assert(game.cortisol == 17 and player.held_item == product)
	hold_space(false)
	await go(pad.global_position)
	assert(pad.player_near)
	hold_space(true)
	await frames(294)
	assert(game.cortisol == 17)
	await frames(14)
	hold_space(false)
	await frames(4)
	assert(game.cortisol == 2 and player.held_item == product and player.carried.visible)
	Flow.advance(game)
	assert(game.score == score_before and game.cortisol == 2)
	await go(pad.global_position)
	assert(room.get_node("HUD/PracticeControls").current_tip == "rest")
	hold_space(true)
	await frames(612)
	hold_space(false)
	await frames(4)
	assert(game.cortisol == 0 and game.score == score_before and queue.failed_count == 0)
	assert(pad.bar.value == 0 and pad.timer.is_stopped())
	print("REST PASS: held Space, raw milk and product, 5s cycles, 15 each, floor 0, clocks, leave mat, three levels")

func check_final_cadence() -> void:
	# 不交单，持续休息避免压力过高。完整运行第三关，核查派单间距与关末清理。
	await start()
	Flow.advance(game)
	Flow.advance(game)
	assert(queue.order_id == 1 and game.level_time_left() == 100)
	var issued := 1
	var last_issue := 0.0
	var peak := 1
	await go(pad.global_position)
	assert(pad.player_near)
	hold_space(true)
	for i in 6100:
		if not game.phase_running: break
		peak = maxi(peak, queue.orders.size())
		if queue.order_id != issued:
			var elapsed: float = 100.0 - game.level_time_left()
			assert(queue.order_id == issued + 1)
			var expected_gap: float = Flow.ORDER_GAPS[2][issued - 1]
			assert(elapsed - last_issue >= expected_gap - 0.001)
			assert(elapsed - last_issue <= expected_gap + 0.03)
			assert(queue.orders[-1].time_left == 23 and queue.orders[-1].id == queue.order_id)
			last_issue = elapsed
			issued = queue.order_id
		await physics_frame
	hold_space(false)
	assert(paused and game.level_transition.is_result and game.level_time_left() == 0)
	assert(issued == 8 and peak == 3 and last_issue < 77.0)
	assert(queue.level_failed == 8 and game.level_transition.failed_orders == 8)
	assert(queue.orders.is_empty() and not queue.pending_arrival_cue and not queue.next_order_notice.visible)
	print("FINAL CADENCE PASS  issued=", issued, " last=", last_issue, " expired=", queue.level_failed)

func play_shift() -> void:
	await start()
	process_frame.connect(observe_shift)
	var stations := {}
	for unit in get_nodes_in_group("machines"):
		stations[unit.flavor+"牛奶"] = unit
	var rests := 0
	var tries := 0
	while not shift_finished() and tries < 65:
		tries += 1
		if game.cortisol >= 44 and game.level_time_left() > 13:
			await go(pad.global_position)
			if shift_finished(): break
			assert(pad.player_near)
			Input.action_press("rest")
			await frames(309)
			Input.action_release("rest")
			rests += 1
		if shift_finished(): break
		await go(room.get_node("MilkSource").badge.get_global_rect().get_center())
		if shift_finished(): break
		await key("interact")
		if shift_finished(): break
		while not shift_finished() and queue.orders.is_empty():
			await physics_frame
		if shift_finished(): break
		var chosen = queue.orders[0]
		for order in queue.orders:
			if chosen.time_left < 9.5 or (order.time_left>=9.5 and order.time_left<chosen.time_left):
				chosen = order
		var machine = stations[chosen.product]
		await go(machine.get_node("MachineVisual").get_global_rect().get_center())
		if shift_finished(): break
		await key("interact")
		await frames(ceili(machine.process_time*60) + 9)
		if shift_finished(): break
		await key("interact")
		if shift_finished(): break
		await go(room.get_node("DeliveryWindow").badge.get_global_rect().get_center())
		if shift_finished(): break
		await key("interact")
	process_frame.disconnect(observe_shift)
	print("FULL SHIFT  elapsed=",300-shift_time_left," delivered=",shift_delivered," rests=",rests)
	assert(shift_finished() and shift_time_left <= 0.05)
	assert(shift_delivered>0 and rests>0)


func check() -> void:
	await start()
	assert(queue.orders.size()==1 and queue.order_duration==30)
	var guide = room.get_node("HUD/FirstOrderGuide")
	var route = room.get_node("FirstOrderRoute")
	var controls = room.get_node("HUD/PracticeControls")
	var source = room.get_node("MilkSource")
	assert(not guide.visible and not route.visible)
	assert(not floor_art.mat_active())
	assert(not controls.visible)
	for item in ["原奶","红枣牛奶","巧克力牛奶","香蕉牛奶","原味牛奶","鸡蛋牛奶"]:
		player.held_item = item
		assert(player.carried.visible and player.carried.texture != null)
		if item in player.BOTTLES:
			assert(player.carried.texture == player.Props.get_art(player.BOTTLES[item]))
	player.held_item = "鸡蛋牛奶"
	await frames(3)
	assert(controls.visible and controls.current_tip == "discard" and not route.visible)
	await key("discard")
	assert(not controls.visible and not route.visible)
	assert(not player.carried.visible)
	await go(source.badge.get_global_rect().get_center())
	assert(floor_art.mat_penalties == 0)
	assert(source.player_near)
	await key("interact")
	assert(player.held_item=="原奶")
	assert(not guide.visible and not route.visible)
	var machine = room.get_node("PlainMachine")
	await go(machine.get_node("MachineVisual").get_global_rect().get_center())
	assert(machine.player_near)
	await key("interact")
	assert(machine.has_milk and player.held_item=="")
	assert(not guide.visible and not route.visible)
	await frames(ceili(machine.process_time*60) - 14)
	assert(not machine.is_finished)
	await frames(19)
	assert(machine.is_finished)
	assert(not guide.visible and not route.visible)
	await key("interact")
	assert(player.held_item=="原味牛奶")
	assert(not guide.visible and not route.visible)
	var delivery = room.get_node("DeliveryWindow")
	await go(delivery.badge.get_global_rect().get_center())
	assert(delivery.player_near)
	await key("interact")
	assert(game.score==37 and game.cortisol==18 and player.held_item=="")
	assert(queue.orders.is_empty())
	print("FIRST ORDER PASS  ",300-game.time_left)
	await frames(ceili(queue.delay * 60) + 5)
	assert(queue.orders.size()==1 and queue.orders[0].id==2)
	assert(not guide.visible and not route.visible)
	# 把全局时钟停住，独立检查寻路、取货和休息计时。
	game.set_process(false)
	var expected_times := {"原味":3.0, "香蕉":3.8, "鸡蛋":4.4, "巧克力":5.0, "红枣":5.6}
	for unit in get_nodes_in_group("machines"):
		assert(unit.pickup_time == 6 and unit.process_time == expected_times[unit.flavor])
		assert(unit.get_node("ProcessTimer").wait_time == unit.process_time)
		assert(unit.get_node("PickupTimer").wait_time == 6)
		if not unit.visible: continue
		await go(unit.get_node("MachineVisual").get_global_rect().get_center())
		assert(unit.player_near)
	await go(room.get_node("MilkSource").badge.get_global_rect().get_center())
	await key("interact")
	var station = room.get_node("PlainMachine")
	await go(station.get_node("MachineVisual").get_global_rect().get_center())
	await key("interact")
	assert(station.has_milk)
	await frames(ceili((station.process_time + station.pickup_time)*60) - 12)
	assert(station.is_finished and game.cortisol==18)
	await frames(17)
	assert(game.cortisol==28 and station.overloaded)
	await frames(61)
	assert(not station.has_milk and not station.overloaded)
	await go(room.get_node("MilkSource").badge.get_global_rect().get_center())
	await key("interact")
	await go(Vector2(470,530))
	assert(player.held_item=="原奶")
	await key("discard")
	await key("interact")
	assert(player.held_item=="" and game.cortisol==28 and game.score==37)
	await go(Vector2(160,320))
	assert(pad.player_near)
	assert(controls.visible and controls.current_tip == "rest")
	assert(not route.visible)
	game.change_cortisol(32)
	Input.action_press("rest")
	await frames(170)
	assert(not controls.visible)
	assert(player.avatar.texture == player.REST_SHEET and player.avatar.frame > 0)
	Input.action_release("rest")
	await frames(3)
	assert(player.avatar.texture == player.standing)
	assert(pad.bar.value == 0 and pad.timer.is_stopped() and game.cortisol == 60)
	hold_space(true)
	await frames(294)
	assert(game.cortisol == 60)
	await frames(13)
	hold_space(false)
	await frames(3)
	assert(game.cortisol == 45 and pad.timer.is_stopped() and pad.bar.value == 0)
	print("ROUTES, OVERLOAD, DISCARD, REST PASS")
	await go(floor_art.loose_tile.get_center())
	assert(floor_art.tile_steps == 0 and not game.run_state.tile_clue)
	await go(Vector2(625,570))
	Flow.advance(game)
	for i in 3:
		await go(floor_art.loose_tile.get_center())
		await frames(8)
		assert(floor_art.tile_steps==i+1)
		await go(Vector2(625,570))
	assert(game.run_state.tile_clue)
	print("TILE PASS")
	await start()
	game.set_process(false)
	await go(floor_art.warning_mat.get_center())
	assert(floor_art.mat_penalties == 0)
	await go(Vector2(520,518))
	Flow.advance(game)
	assert(floor_art.mat_penalty == 5 and floor_art.mat_penalties == 0)
	var old_score = game.score
	var mat_center: Vector2 = floor_art.warning_mat.get_center()
	for entry in range(1,5):
		await go(mat_center)
		await frames(22)
		var expected_penalties := mini(3,entry)
		assert(floor_art.mat_penalties == expected_penalties)
		assert(game.score == old_score - 5*expected_penalties)
		await go(mat_center + Vector2(0,66))
		assert(not floor_art.on_mat)
	print("WARNING MAT PASS: three entries deduct 5 each, standing and fourth entry do not")
	await start()
	assert(not game.run_state.tile_clue and floor_art.mat_penalties == 0)
	game.set_process(false)
	queue.tick(16.0)
	assert(queue.orders.size()==1)
	var old_card = queue.orders[0].panel
	Flow.advance(game)
	assert(queue.orders.size() == 2 and queue.order_id == 2 and queue.failed_count == 0)
	assert(queue.orders[0].panel != old_card and queue.orders[0].time_left == 25 and queue.orders[1].time_left == 25)
	assert(queue.orders[0].product == "巧克力牛奶" and queue.orders[1].product == "红枣牛奶")
	assert(room.get_node("ChocolateMachine").visible and room.get_node("RedDateMachine").visible)
	await frames(4)
	assert(not room.get_node("HUD/FirstOrderGuide").visible and not room.get_node("FirstOrderRoute").visible)
	var first = queue.orders[0].panel.get_node("CardFace")
	var second = queue.orders[1].panel.get_node("CardFace")
	assert(first.position.y > -100 and second.position.y == -100)
	await frames(17)
	assert(first.position.y > 6 and first.scale.x > 1.13 and first.scale.x <= 1.17)
	assert(second.position.y < first.position.y and second.scale.x < first.scale.x)
	await frames(38)
	for face in [first, second]:
		assert(is_zero_approx(face.position.y) and face.scale == Vector2.ONE and face.z_index == 0)
		assert(is_zero_approx(face.get_node("ArrivalHighlight").modulate.a))
	assert(queue.complete_order(queue.orders[0].product))
	queue.tick(15.99)
	assert(queue.orders.size() == 1)
	queue.tick(0.02)
	assert(queue.orders.size() == 2 and queue.orders[1].time_left == 25)
	assert(second.scale == Vector2.ONE and is_zero_approx(second.position.y))
	queue.orders[1].time_left = 0.02
	queue.tick(0.1)
	assert(queue.failed_count == 1 and queue.level_failed == 1 and queue.orders.size() == 1)
	assert(queue.order_id == 3 and is_equal_approx(queue.delay, 16.9))
	Flow.advance(game)
	assert(queue.orders.size() == 1 and queue.order_id == 1 and queue.failed_count == 1 and queue.level_failed == 0)
	# 前三张依次派发，各有独立的 23 秒时限。每次都确认边界前没有偷跑。
	for next_id in [2, 3]:
		queue.tick(Flow.ORDER_GAPS[2][next_id - 2] - 0.01)
		assert(queue.orders.size() == next_id - 1 and queue.order_id == next_id - 1)
		queue.tick(0.02)
		assert(queue.orders.size() == next_id and queue.order_id == next_id)
		assert(queue.orders[-1].id == next_id and queue.orders[-1].time_left == 23)
		assert(queue.orders[-2].time_left < queue.orders[-1].time_left)
	# 最早一单在下一次派单之前自然超时，空位不能立即补满。
	queue.tick(queue.orders[0].time_left + 0.01)
	assert(queue.orders.size() == 2 and queue.order_id == 3 and queue.level_failed == 1)
	assert(queue.orders[0].id == 2 and queue.orders[1].id == 3 and queue.delay > 0)
	var remaining_gap: float = queue.delay
	for order in queue.orders:
		order.product = "红枣牛奶"
	assert(queue.complete_order("红枣牛奶"))
	assert(queue.orders.size() == 1 and queue.orders[0].id == 3 and queue.delay == remaining_gap)
	queue.tick(remaining_gap - 0.01)
	assert(queue.orders.size() == 1 and queue.order_id == 3)
	queue.tick(0.02)
	assert(queue.orders.size() == 2 and queue.orders[1].id == 4 and queue.orders[1].time_left == 23)
	# 一次长帧中即使两单同时超时，也只能派出一张新单。
	queue.tick(23.2)
	assert(queue.orders.size() == 1 and queue.failed_count == 4 and queue.level_failed == 3 and game.cortisol == 55)
	assert(queue.orders[0].id == 5 and queue.orders[0].time_left == 23)
	print("ORDER CAP PASS: staggered third level, expiry, delivery and long frame")
	await start()
	game.set_process(false)
	for i in range(301*10):
		if game.game_finished: break
		game._process(0.1)
		if is_instance_valid(game.level_transition) and game.level_transition.is_result:
			Flow.close_result_and_prepare(game)
	print("IDLE RESULT  ",game.game_finished,"  ",game.cortisol,"  remaining ",game.time_left)
	assert(game.game_finished and game.ending.stage == "failure")
	await play_guided_warmup()
	await check_rest()
	await play_unguided()
	await check_final_cadence()
	seed(59)
	await play_shift()
	print("WORKSHOP PASS")
	quit()
