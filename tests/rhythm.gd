extends SceneTree
const Flow = preload("res://tests/level_flow.gd")
var room
var player
var game
var queue

func _initialize():
	check.call_deferred()

func frames(count: int):
	for i in count: await physics_frame

func wait_for_issue(next_id: int):
	var expected_delay: float = queue.delay
	assert(queue.orders.is_empty() and expected_delay > 0.1)
	await frames(floori(expected_delay * 60.0) - 4)
	assert(queue.orders.is_empty() and queue.order_id == next_id - 1)
	await frames(9)
	assert(queue.orders.size() == 1 and queue.orders[0].id == next_id)

func press(down: bool):
	var e := InputEventAction.new()
	e.action = "interact"
	e.pressed = down
	root.push_input(e,true)
	await physics_frame

func tap():
	await press(true)
	await press(false)

func boost():
	for down in [true,false]:
		var e := InputEventKey.new()
		e.keycode = KEY_SHIFT
		e.pressed = down
		root.push_input(e,true)

func load_unit(unit):
	player.position = unit.position
	player.held_item = "原奶"
	await frames(5)
	assert(unit.player_near)
	await press(true)
	assert(unit.has_milk)

func check():
	root.get_node("RunState").records.directory = "res://.godot/rhythm_saves/"
	DirAccess.make_dir_recursive_absolute(root.get_node("RunState").records.directory)
	change_scene_to_file("res://scenes/workroom.tscn")
	await scene_changed
	room = current_scene
	var screen = room.get_node("StartScreen")
	screen.switch_mode()
	assert(not screen.rhythm)
	screen.switch_mode()
	screen.start_game(screen.rhythm)
	player = room.get_node("Player")
	game = room.get_node("GameManager")
	queue = room.get_node("OrderManager")
	Flow.begin(game)
	await frames(6)
	assert(player.rhythm and queue.rhythm and not paused)
	var controls = room.get_node("HUD/PracticeControls")
	assert(not player.can_sprint())
	Input.action_press("move_left")
	boost()
	await frames(4)
	assert(player.boost_left == 0 and player.cooldown == 0 and controls.current_tip != "sprint")
	Input.action_release("move_left")
	var plain = room.get_node("PlainMachine")
	await load_unit(plain)
	await press(false)
	await frames(182)
	assert(plain.is_finished)
	await tap()
	assert(player.held_item == "原味牛奶")
	room.get_node("DeliveryWindow").deliver_item()
	assert(queue.orders.is_empty())
	await wait_for_issue(2)
	var guide = room.get_node("HUD/FirstOrderGuide")
	assert(not guide.visible and not room.get_node("FirstOrderRoute").visible)
	var egg = room.get_node("EggMachine")
	assert(queue.orders[0].product == "鸡蛋牛奶")
	await load_unit(egg)
	await press(false)
	assert(not guide.visible and not room.get_node("FirstOrderRoute").visible)
	await press(true)
	await frames(35)
	assert(egg.steps == 1)
	await press(false)
	for i in 3: await tap()
	assert(player.held_item == "鸡蛋牛奶" and egg.steps == 0)
	room.get_node("DeliveryWindow").deliver_item()
	assert(game.cortisol == 21 and game.score == 41)
	await wait_for_issue(3)
	assert(queue.orders[0].product in queue.PRACTICE_PRODUCTS)
	var choco = room.get_node("ChocolateMachine")
	assert(not choco.available and plain.pickup_time == 7)
	Flow.advance(game)
	assert(choco.available and queue.has_order_for("巧克力牛奶"))
	var banana = room.get_node("BananaMachine")
	await load_unit(banana)
	await press(false)
	assert(not guide.visible and not room.get_node("FirstOrderRoute").visible)
	await frames(100)
	assert(banana.in_zone())
	await tap()
	assert(player.held_item == "香蕉牛奶" and not banana.has_milk)
	room.get_node("DeliveryWindow").deliver_item()
	await load_unit(choco)
	await frames(120)
	assert(choco.in_zone())
	await press(false)
	assert(player.held_item == "巧克力牛奶" and not choco.has_milk)
	room.get_node("DeliveryWindow").deliver_item()
	await frames(10)
	# 保证冲刺冷却测试不被下一关的规则页暂停。
	game.time_left = game.LEVEL_ENDS[1] + 88
	assert(player.can_sprint())
	Input.action_press("move_right")
	await frames(3)
	assert(controls.visible and controls.current_tip == "sprint")
	boost()
	await frames(6)
	assert(player.velocity.x > 500 and player.cooldown > 2)
	assert(controls.used_sprint and not controls.visible)
	Input.action_release("move_right")
	await frames(43)
	assert(player.boost_left == 0)
	boost()
	await frames(1)
	assert(player.buffered == 0)
	await frames(140)
	assert(player.cooldown == 0)
	game.set_process(true)
	await frames(2)
	assert(not controls.visible and controls.is_processing())
	Flow.advance(game)
	assert(queue.orders.size() == 1 and queue.capacity == 3)
	assert(queue.order_duration == 16 and player.can_sprint())
	await frames(2)
	# 第三关保留休息提示，走到垫子才出现。
	assert(not controls.visible and controls.is_processing())
	player.position = room.get_node("RestPad").position
	await frames(5)
	assert(controls.visible and controls.current_tip == "rest")
	# 发出首单两秒后交付，第二单仍按第一单的派发时间计算。
	await frames(120)
	var until_next: float = queue.delay
	assert(absf(until_next - (Flow.ORDER_GAPS[2][0] - 2.0)) < 0.2)
	var first_product: String = queue.orders[0].product
	assert(queue.complete_order(first_product))
	assert(queue.orders.is_empty() and queue.delay == until_next)
	await frames(floori(until_next * 60.0) - 4)
	assert(queue.orders.is_empty() and queue.order_id == 1 and queue.next_order_notice.visible)
	await frames(9)
	assert(queue.orders.size() == 1 and queue.orders[0].id == 2 and not queue.next_order_notice.visible)
	assert(queue.orders[0].time_left > 15.8 and queue.orders[0].time_left <= 16.0)
	game.set_process(false)
	queue.orders[0].product = first_product
	var date = room.get_node("RedDateMachine")
	assert(queue.has_order_for("红枣牛奶"))
	await load_unit(date)
	await press(false)
	await frames(78)
	assert(date.in_zone())
	await tap()
	await tap()
	assert(date.steps == 1 and not date.attempted and player.held_item.is_empty())
	await frames(96)
	assert(date.in_zone())
	await tap()
	assert(player.held_item == "红枣牛奶" and date.steps == 0)
	room.get_node("DeliveryWindow").deliver_item()
	await frames(155)
	assert(game.cortisol == 30 and game.score == 45)
	assert(not guide.visible and not room.get_node("FirstOrderRoute").visible)
	var methods := {}
	var times := {}
	for m in get_nodes_in_group("machines"):
		methods[m.method] = true
		times[m.get_node("ProcessTimer").wait_time] = true
		assert(m.pickup_time == 3 and m.get_node("PickupTimer").wait_time == 3)
	assert(methods.size() == 5 and times.size() == 5)
	print("FIVE METHODS PASS")
	await load_unit(banana)
	await press(false)
	await frames(20)
	await tap()
	assert(banana.attempted and banana.has_milk)
	await frames(90)
	await tap()
	assert(player.held_item.is_empty())
	await frames(122)
	assert(banana.is_finished and game.cortisol == 30)
	await tap()
	assert(player.held_item == "香蕉牛奶")
	await load_unit(choco)
	await press(false)
	await frames(15)
	assert(not choco.attempted and not choco.charging)
	await press(true)
	await frames(119)
	await press(false)
	assert(player.held_item == "巧克力牛奶")
	await load_unit(date)
	await press(false)
	await frames(82)
	await tap()
	await frames(140)
	assert(date.attempted and date.steps == 1)
	await frames(120)
	assert(date.is_finished)
	await tap()
	assert(player.held_item == "红枣牛奶" and date.steps == 0)
	await load_unit(egg)
	await press(false)
	await tap()
	await frames(268)
	assert(egg.is_finished)
	await tap()
	assert(player.held_item == "鸡蛋牛奶" and egg.steps == 0)
	print("BOTH NEW FALLBACKS PASS")
	await load_unit(choco)
	player.position = Vector2(801,515)
	await frames(125)
	await press(false)
	assert(player.held_item.is_empty() and not choco.charging)
	await frames(184)
	assert(choco.is_finished)
	await frames(floori(choco.get_node("PickupTimer").time_left*60) - 12)
	assert(choco.is_finished and game.cortisol == 30)
	await frames(17)
	assert(choco.overloaded and game.cortisol == 40)
	print("MISS, REGRIP, LEAVE AND OVERLOAD PASS")
	print("RHYTHM PASS sprint, cooldown, 3 levels")
	quit()
