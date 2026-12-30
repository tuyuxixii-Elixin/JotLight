extends SceneTree

var state
var ending
var output := ""


func _initialize() -> void:
	check_route.call_deferred()


func snap(name: String) -> void:
	if output.is_empty():
		return
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	assert(frame.get_size() == Vector2i(1280, 720))
	assert(frame.save_png(output.path_join(name + ".png")) == OK)


func restore(snapshot: Dictionary) -> void:
	var record: Dictionary = JSON.parse_string(JSON.stringify(snapshot))
	assert(record.kind == "ending")
	await state.records.travel(record)
	ending = current_scene


func click(button: Button) -> void:
	await process_frame
	var point := button.get_global_transform_with_canvas() * (button.size * 0.5)
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		root.push_input(event, true)
	await process_frame


func press_escape() -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.pressed = down
		root.push_input(event, true)


func check_portrait(speaker: String, on_right: bool) -> void:
	assert(ending.story_dialogue.speaker_name == speaker)
	var portrait: TextureRect = ending.story_dialogue.get_node("Portrait")
	var box: Control = ending.story_dialogue.get_node("Line")
	var crop: AtlasTexture = portrait.texture
	assert((portrait.position.x > 640.0) == on_right)
	var actors = preload("res://scripts/actor_states.gd")
	var key: String = actors.expression(speaker, ending.story_dialogue.words)
	if key.is_empty():
		assert(crop.region.end.y < crop.atlas.get_height() * 0.55)
	else:
		assert(crop == actors.portrait(key))
		assert(Rect2(Vector2.ZERO, crop.atlas.get_size()).encloses(crop.region))
	assert(portrait.get_rect().end.y > box.position.y)
	assert(root.size.y - box.get_rect().end.y <= 24.0)
	if is_instance_valid(ending.next_button):
		var next_bounds: Rect2 = ending.next_button.get_global_rect()
		var gear_bounds: Rect2 = state.menu.gear.get_global_rect()
		assert(next_bounds.position.x > 960.0 and next_bounds.position.y < 80.0)
		assert(not next_bounds.intersects(gear_bounds))


func read_question(index: int) -> void:
	ending.ask_question(index)
	assert(ending.stage == "review_answer")
	for i in 5:
		if ending.stage != "review_answer":
			break
		ending.advance_answer()
	assert(index in ending.review_read and ending.stage != "review_answer")


func check_route() -> void:
	state = root.get_node("RunState")
	state.records.directory = "res://.godot/test_records/review_checks_%s_%s/" % [Time.get_unix_time_from_system(), Time.get_ticks_usec()]
	assert(DirAccess.make_dir_recursive_absolute(state.records.directory) == OK)
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		output = args[0]
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280, 720)
		root.position = Vector2i(-6000, -6000)
	change_scene_to_file("res://scenes/ending.tscn")
	await scene_changed
	ending = current_scene
	assert(ending.stage == "title")
	var preview: Button
	for control in ending.page.get_children():
		if control is Button and control.text == "后半场试玩":
			preview = control
			break
	assert(preview != null)
	await click(preview)
	assert(ending.stage == "gallery")
	await snap("00-preview")
	state.begin_exam(false, true, true)
	state.record_result(73, 40)
	if not output.is_empty():
		ending.show_final_rating()
		await snap("00a-estimate")
		ending._process(1.1)
		await snap("00b-final")
		ending.show_papers()
		await snap("00c-papers")
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		ending.move_lamp(press, ending.LAMP_BOUNDS.get_center())
		var move := InputEventMouseMotion.new()
		move.button_mask = MOUSE_BUTTON_MASK_LEFT
		ending.move_lamp(move, ending.UV_BOUNDS.position + Vector2(144, 52))
		await snap("00d-uv")
		ending.move_lamp(move, ending.UV_BOUNDS.position + Vector2(12, 50))
		await snap("00e-revealed")
		ending.show_bell()
		await snap("00f-bell")
		ending.show_recall()
		await snap("00g-recall")
		ending.show_failure()
		await snap("00h-failure")
	ending.show_gate()
	await snap("00i-gate")
	ending.unlock()
	assert(ending.stage == "pass" and ending.art.unlocked)
	if not output.is_empty():
		ending._process(3.0)
		await process_frame
		await snap("00j-unlock")
		ending._process(1.1)
		ending._process(3.6)
		await process_frame
		await snap("00k-echo")
	for i in 6:
		if ending.stage == "gallery":
			break
		ending._process(3.0)
	assert(ending.stage == "gallery")
	assert(ending.next_button.disabled and ending.gallery_read.is_empty())
	ending.enter_review()
	assert(ending.stage == "gallery")
	await snap("01-gallery")

	await click(ending.guarantee_button)
	assert(ending.stage == "gallery_clue")
	check_portrait("林默", false)
	await snap("02-guarantee")
	await restore(state.records.snapshot())
	assert(ending.stage == "gallery_clue")
	ending.close_gallery_clue()
	assert(ending.gallery_read.has("guarantee") and ending.next_button.disabled)
	await snap("02b-gallery-read")
	await click(ending.no031_button)
	assert(ending.art.get_node("AzeCabinet").visible)
	await snap("02a-cabinet")
	ending.close_gallery_clue()
	assert(ending.gallery_read.size() == 2 and not ending.next_button.disabled)
	check_portrait("山羊广播", true)
	assert(ending.voice.active_id == "recall_warning")
	assert(state.cortisol == 40)
	ending.enter_review()
	assert(ending.stage == "review_bucket")
	await snap("02b-bucket")
	await restore(state.records.snapshot())
	await click(ending.page.get_node("Bucket"))
	assert(ending.stage == "review_intro")
	check_portrait("阿泽的旧声", true)
	assert(ending.voice.active_id == "aze_30")
	await snap("03a-review-aze")
	await click(ending.next_button)
	await restore(state.records.snapshot())
	assert(ending.stage == "review_intro" and ending.review_intro_step == 1)
	check_portrait("林默", false)
	await click(ending.next_button)
	check_portrait("山羊广播", true)
	await click(ending.next_button)
	assert(ending.stage == "review" and ending.review_read.is_empty())
	await snap("03-review")

	read_question(2)
	assert(ending.stage == "review")
	await snap("03b-review-read")
	ending.ask_question(2)
	assert(ending.stage == "review" and ending.review_read.size() == 1)
	ending.ask_question(0)
	assert(ending.stage == "review_answer")
	check_portrait("山羊广播", true)
	assert(ending.voice.active_id == "review_score_answer")
	await snap("04-review-answer")
	await click(ending.next_button)
	check_portrait("林默", false)
	await snap("04a-review-reply")
	await restore(state.records.snapshot())
	assert(ending.stage == "review_answer" and ending.review_read.has(2))
	check_portrait("林默", false)
	await click(ending.next_button)
	assert(ending.review_read.has(0) and ending.stage == "review")
	read_question(1)
	assert(ending.stage == "review_prompt")
	check_portrait("山羊广播", true)
	assert(ending.voice.active_id == "review_choice")
	await click(ending.next_button)
	assert(ending.stage == "review_choice" and ending.review_read.size() == 3)
	check_portrait("林默", false)
	await snap("05-choice")
	press_escape()
	assert(paused and state.menu.sheet.visible and ending.stage == "review_choice")
	assert(state.records.save_slot(1))
	press_escape()
	assert(not paused and not state.menu.sheet.visible)
	var choice: Dictionary = state.records.slot(1)

	await click(ending.confirm_button)
	assert(ending.stage == "review_confirm")
	await snap("06-confirm")
	await click(ending.cancel_button)
	assert(ending.stage == "review_choice")
	await click(ending.confirm_button)
	await click(ending.confirm_button)
	assert(ending.stage == "archive_notice")
	assert(ending.archive_from_review)
	await restore(state.records.snapshot())
	check_portrait("山羊广播", true)
	await snap("06a-archive-notice")
	await click(ending.next_button)
	assert(ending.stage == "archive" and ending.archive_from_review)
	assert("No.032" in ending.archive_status.text and state.specimen)
	assert(ending.retry_button.visible and ending.title_button.visible)
	if not output.is_empty():
		await create_timer(0.7).timeout
	await snap("07-specimen")
	await restore(state.records.snapshot())
	assert(ending.stage == "archive" and ending.archive_from_review)

	await restore(choice)
	assert(ending.stage == "review_choice" and ending.review_read.size() == 3)
	await click(ending.reject_button)
	assert(ending.stage == "refusal")
	check_portrait("山羊广播", true)
	assert(ending.voice.active_id == "review_refusal")
	await snap("07a-alarm")
	ending.advance_refusal()
	check_portrait("林默", false)
	if not output.is_empty():
		await create_timer(0.8).timeout
	await snap("07b-torn")
	ending.advance_refusal()
	if not output.is_empty():
		await create_timer(1.4).timeout
	await snap("08-watch")
	await restore(state.records.snapshot())
	assert(ending.stage == "refusal")
	ending.advance_refusal()
	check_portrait("阿泽", true)
	await snap("09-aze")
	ending.advance_refusal()
	check_portrait("林默", false)
	await restore(state.records.snapshot())
	assert(ending.refusal_step == 2 and ending.refusal_reply)
	check_portrait("林默", false)
	await snap("09a-linmo-rescue")
	ending.advance_refusal()
	assert(ending.stage == "rescued" and ending.retry_button.visible and ending.title_button.visible)
	assert(not state.specimen)
	assert(state.soundtrack.track == "dawn")
	assert(state.cortisol == 40)
	await snap("10-rescue")
	await restore(state.records.snapshot())
	assert(ending.stage == "rescued")
	var rescued: Dictionary = state.records.snapshot()
	var legacy: Dictionary = choice.duplicate(true)
	legacy.data.stage = "end"
	legacy.data.erase("gallery_read")
	legacy.data.erase("review_read")
	await restore(legacy)
	assert(ending.next_button.visible and not ending.next_button.disabled)
	ending.next_button.pressed.emit()
	assert(ending.stage == "gallery" and ending.gallery_read.is_empty())
	await restore(rescued)
	ending.retry_button.pressed.emit()
	await scene_changed
	var game = current_scene.get_node("GameManager")
	assert(game.score == state.START_SCORE and game.current_phase == 1 and state.has_bell)
	print("REVIEW ROUTE PASS: waist-up speaker turns, clues, questions, cancellation, both endings, saves, retry")
	quit()
