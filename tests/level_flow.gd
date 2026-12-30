extends RefCounted

const ORDER_GAPS := [
	[13.0, 13.0, 13.0, 13.0, 13.0, 13.0],
	[0.0, 16.0, 17.0, 17.0, 16.0, 17.0],
	[8.5, 7.5, 16.0, 8.5, 8.5, 16.0, 11.0],
]


static func opening_count(level: int) -> int:
	return 2 if level == 2 else 1


# 其他专项用例直接确认开场，真实按键、练习与倒计时由 smoke / workshop 覆盖。
static func begin(game) -> void:
	assert(game.get_tree().paused and not game.level_transition.is_result)
	assert(game.order_manager.orders.is_empty())
	assert(game.level_transition.duration == 100 and game.level_time_left() == 100)
	game.begin_level()
	assert(not game.get_tree().paused and not game.practicing)
	var queue = game.order_manager
	assert(queue.capacity == game.current_phase)
	assert(queue.orders.size() == opening_count(game.current_phase) and queue.order_id == queue.orders.size())
	assert(queue.order_limit() == ORDER_GAPS[game.current_phase - 1].size() + 1)
	assert(queue.orders[0].limit == [30, 25, 23][game.current_phase - 1])
	assert(is_equal_approx(queue.delay, ORDER_GAPS[game.current_phase - 1][queue.order_id - 1]))


static func check_result(game) -> void:
	assert(game.get_tree().paused and game.level_transition.is_result)
	assert(game.order_manager.orders.is_empty())
	assert(game.level_transition.failed_orders == game.order_manager.level_failed)
	assert(game.level_transition.completed_orders == game.level_delivered)
	assert(not game.game_finished and game.ending == null)
	var result = game.level_transition
	assert(not result.confirmation_card.has_node("ResultThought"))
	assert(result.confirmation_card.get_parent().get_node("LinmoDialogue").speaker_name == "林默")
	if game.current_phase < 3:
		assert(result.score == game.score and result.next_button.text == "进入第 %d 关" % (game.current_phase + 1))
		var lines: Array[String] = []
		for child in result.confirmation_card.get_children():
			if child is Label:
				lines.append(child.text)
		assert("累计评优分" in lines and str(game.score) in lines)
		assert("本关完成" not in "".join(lines) and "本关超时" not in "".join(lines))
	else:
		assert(result.next_button.text == "查看本日定级")


static func confirm_result(game) -> void:
	check_result(game)
	game.level_transition.next_button.pressed.emit()


static func advance(game) -> void:
	var phase: int = game.current_phase
	assert(phase == 1 or phase == 2)
	game.time_left = game.LEVEL_ENDS[phase - 1]
	game.end_level()
	assert(game.current_phase == phase)
	close_result_and_prepare(game)
	assert(game.current_phase == phase + 1)


static func close_result_and_prepare(game) -> void:
	confirm_result(game)
	if game.game_finished:
		return
	if is_instance_valid(game.level_briefing):
		game.continue_level()
	if game.practicing:
		game.complete_practice()
	begin(game)
