extends SceneTree

# 直接驱动关卡状态，验证计分与结算。移动和碰撞由手动试玩覆盖。
func _initialize() -> void:
	run_checks.call_deferred()


func run_checks() -> void:
	change_scene_to_file("res://scenes/workroom.tscn")
	await scene_changed
	var room = current_scene
	var game = room.get_node("GameManager")
	await process_frame
	assert(paused and game.time_left == 160 and game.score == 35)
	room.get_node("StartScreen").start_game()
	await process_frame
	assert(not paused and game.current_phase == 1)
	room.get_node("Player").held_item = "原味牛奶"
	room.get_node("DeliveryWindow").deliver_item()
	assert(game.score == 40 and game.cortisol == 18)
	game.change_cortisol(42)
	game.change_cortisol(-15)
	game.change_cortisol(15)
	assert(game.score == 30)
	for seconds in [110, 45]:
		game.time_left = seconds
		game.update_phase()
		await process_frame
		assert(game.current_phase == (2 if seconds == 110 else 3))
	game.time_left = 0
	await process_frame
	await process_frame
	assert(game.game_finished and game.result_panel.visible)
	assert("59.00" in game.result_card.get_node("BroadcastLabel").text)
	assert("30" in game.result_card.get_node("FinalScoreLabel").text)
	game.restart_button.pressed.emit()
	await scene_changed
	game = current_scene.get_node("GameManager")
	assert(paused and game.score == 35 and game.cortisol == 15)
	current_scene.get_node("StartScreen").start_game()
	game.change_cortisol(85)
	assert(game.game_finished and game.result_title.text == "标本结局")
	assert("59.00" not in game.result_card.get_node("BroadcastLabel").text)
	print("PASS: JotLight059")
	quit()
