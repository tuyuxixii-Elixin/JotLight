extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	await process_frame
	var title = current_scene
	assert(title.stage == "title" and title.page.get_node("Linmo").texture != null)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = title.page.global_position + Vector2(213,462)
		event.global_position = event.position
		event.pressed = down
		root.push_input(event,true)
		await process_frame
	for frame in 5: await process_frame
	var d = current_scene
	assert(d.name == "Prologue" and d.reel.shot == "paper")
	assert(not d.portrait.visible and d.goat_portrait != null)
	d.advance()
	assert(d.reel.shot == "friend" and d.reel.aze == d.aze_portrait and d.reel.aze != null)
	d.explore()
	assert(not d.portrait.visible)
	change_scene_to_file("res://scenes/workroom.tscn")
	await scene_changed
	var room = current_scene
	room.get_node("StartScreen").start_game()
	var gm = room.get_node("GameManager")
	gm.begin_level()
	var hud = room.get_node("HUD")
	assert(room.get_node("RestPad").MATTRESS != null)
	gm.change_cortisol(15)
	assert(not gm.warning.visible and hud.get_node("Penalty30").texture.resource_path.ends_with("penalty_05.png"))
	gm.change_cortisol(30)
	assert(gm.warning.visible and hud.get_node("Penalty60").texture.resource_path.ends_with("penalty.png"))
	gm.change_cortisol(20)
	assert(gm.warning.modulate.a == 1.0 and hud.get_node("Penalty80").texture.resource_path.ends_with("penalty_15.png"))
	gm.change_cortisol(-70)
	assert(not gm.warning.visible and gm.score == 4)
	await create_timer(1.4).timeout
	gm.change_cortisol(70)
	assert(not hud.has_node("Penalty30") and not hud.has_node("Penalty60") and not hud.has_node("Penalty80"))
	assert(gm.score == 4)
	print("CAST PASS title to story, character art, rest pad, warning and deduction art")
	quit()
