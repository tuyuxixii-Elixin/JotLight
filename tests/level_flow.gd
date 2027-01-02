extends RefCounted

const ORDER_GAPS := preload("res://scripts/order_manager.gd").ORDER_GAPS
const DURATIONS := [90,120,150]
const GOALS := [5,8,10]
const LIMITS := [8,12,18]
const ORDERS := [30,22,16]

static func opening_count(level: int) -> int:
	return 2 if level == 2 else 1


static func begin(game) -> void:
	var phase: int = game.current_phase - 1
	assert(game.get_tree().paused and not game.level_transition.is_result)
	assert(game.order_manager.orders.is_empty())
	assert(game.level_transition.duration == DURATIONS[phase] and game.level_time_left() == DURATIONS[phase])
	game.begin_level()
	assert(not game.get_tree().paused and not game.practicing)
	assert(game.get_node("../HUD").visible)
	var queue = game.order_manager
	assert(queue.capacity == game.current_phase)
	assert(queue.order_limit() == LIMITS[phase] and game.goal() == GOALS[phase])
	if game.acceptance_paused():
		assert(queue.orders.is_empty())
	else:
		assert(queue.orders.size() == opening_count(game.current_phase) and queue.order_id == queue.orders.size())
		assert(queue.orders[0].limit == ORDERS[phase])


static func check_result(game) -> void:
	assert(game.get_tree().paused and game.level_transition.is_result)
	assert(not game.get_node("../HUD").visible)
	assert(game.order_manager.orders.is_empty())
	assert(game.level_transition.failed_orders == game.order_manager.level_failed)
	assert(game.level_transition.completed_orders == game.level_delivered)
	assert(not game.game_finished and game.ending == null)
	var result = game.level_transition
	assert(result.score == game.score)
	assert(result.passed == (game.level_delivered >= game.goal()))
	assert(result.confirmation_card.has_node("Verdict"))
	var card: Rect2 = result.confirmation_card.get_global_rect()
	var reading: Rect2 = result.confirmation_card.get_node("EstimatedScore").get_global_rect()
	assert(absf(card.get_center().x - 640) < 1)
	assert(absf(reading.get_center().x - 640) < 1 and card.encloses(reading))
	check_line(result)
	if not result.passed:
		assert(result.next_button.text == "重玩本关")
	elif game.current_phase < 3:
		assert(result.lines.size() == (2 if game.current_phase == 1 else 5))
	else:
		assert(result.next_button.text == "查看本日定级")


static func check_line(sheet) -> void:
	var portrait = sheet.dialogue.get_node_or_null("Portrait")
	assert(portrait == null or not portrait.is_visible_in_tree())
	var box = sheet.dialogue.box
	assert(sheet.next_button == box.next_button)
	assert(box.skip_button.disabled == (sheet.result_index == sheet.lines.size() - 1))
	assert(box.next_button.icon != null and box.skip_button.icon != box.next_button.icon)
	if not box.skip_button.disabled:
		assert(sheet.next_button.text == "下一句")
	for button in [box.next_button, box.pause_button, box.skip_button]:
		assert(button.is_visible_in_tree())
		var area: Rect2 = button.get_global_rect()
		assert(area.position.y >= 550 and area.end.y <= 720)
		assert(area.position.x >= 0 and area.end.x <= 1280)
		assert(not area.intersects(box.words.get_global_rect()))
	var reading_note: bool = sheet.level == 2 and sheet.result_index == 2
	assert(sheet.confirmation_card.visible != reading_note)
	assert(is_instance_valid(sheet.note) == reading_note)
	if reading_note:
		# 手记有轻微旋转。取变换后的中心，不用旋转前尺寸计算左上角偏移。
		var center: Vector2 = sheet.note.get_global_transform() * (sheet.note.size * 0.5)
		assert(absf(center.x - 640) < 1)


static func confirm_result(game) -> void:
	check_result(game)
	var sheet = game.level_transition
	for i in range(sheet.result_index, sheet.lines.size()):
		assert(sheet.result_index == i)
		check_line(sheet)
		sheet.next_button.pressed.emit()


static func advance(game) -> void:
	var phase: int = game.current_phase
	assert(phase == 1 or phase == 2)
	game.time_left = game.LEVEL_ENDS[phase - 1]
	game.level_delivered = maxi(game.goal(), game.level_delivered)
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
