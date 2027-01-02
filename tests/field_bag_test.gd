extends SceneTree

const Jump = preload("res://scripts/review_jump.gd")
var state
var records
var menu
var bag


func _initialize() -> void:
	check.call_deferred()


func key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event,true)


func click(control: Control) -> void:
	assert(control.is_visible_in_tree())
	var pt := control.get_global_transform_with_canvas() * (control.size * 0.5)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = pt
		event.global_position = pt
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		root.push_input(event,true)


func photo(label: String) -> void:
	if not "--capture" in OS.get_cmdline_user_args(): return
	await process_frame
	await RenderingServer.frame_post_draw
	var output := OS.get_cmdline_user_args()[1].path_join(label + ".png")
	assert(root.get_texture().get_image().save_png(output) == OK)


func check_rail(b: Button) -> void:
	var bounds := b.get_global_rect()
	var frame := b.get_node("Frame") as NinePatchRect
	var icon := b.get_node("Icon") as TextureRect
	assert(root.get_visible_rect().encloses(bounds))
	assert(is_equal_approx(bounds.end.x,root.get_visible_rect().end.x-bag.RAIL_INSET))
	assert(not b.clip_contents and bounds.is_equal_approx(frame.get_global_rect()))
	assert(bounds.grow(-8).encloses(icon.get_global_rect()))
	assert(is_equal_approx(icon.get_global_rect().get_center().x,bounds.position.x+bag.FOLDED/2.0))
	if b == bag.opener:
		assert(is_equal_approx(icon.get_global_rect().get_center().y,bounds.get_center().y))
		assert(not bag.edge_label.visible or bounds.encloses(bag.edge_label.get_global_rect()))
		assert(b.size.x != bag.FOLDED or not bag.edge_label.visible)
		assert(b.size.x != bag.UNFOLDED or bag.edge_label.visible)
	else:
		assert(bounds.encloses(b.get_node("Switch").get_global_rect()))
		assert(not bounds.intersects(bag.opener.get_global_rect()))


func travel(chapter: int, step: int, rhythm := true) -> void:
	var record := Jump.record(chapter,step,Jump.defaults(chapter,step),rhythm)
	record.review_jump = true
	await records.travel(record)
	await process_frame
	await process_frame
	assert(bag.opener.visible and not bag.visible)
	check_rail(bag.opener)


func check() -> void:
	state = root.get_node("RunState")
	records = state.records
	menu = state.menu
	bag = menu.bag
	records.directory = "res://.godot/bag_checks_%s/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(records.directory)
	change_scene_to_file("res://scenes/title.tscn")
	await scene_changed
	await process_frame
	key(KEY_B)
	assert(not bag.visible and not bag.opener.visible)
	await travel(1,0)
	await photo("00_dorm")
	click(bag.opener)
	assert(bag.unfolded and not paused)
	bag.sync(.06)
	check_rail(bag.opener)
	key(KEY_ESCAPE)
	assert(not bag.unfolded and not paused and not menu.sheet.visible)
	click(bag.opener)
	var away := InputEventMouseMotion.new()
	away.position = Vector2(730,380)
	away.global_position = away.position
	root.push_input(away,true)
	await create_timer(2.1).timeout
	assert(not bag.unfolded and bag.opener.size.x == bag.FOLDED and not paused)
	check_rail(bag.opener)
	key(KEY_B)
	await create_timer(.22).timeout
	assert(bag.visible and paused and bag.selection.is_empty() and bag.slots.uvlamp.disabled)
	await photo("01_empty")
	key(KEY_ESCAPE)
	assert(not paused and not bag.visible and not menu.sheet.visible)
	await travel(1,3)
	var room = records.target()
	assert(room.lamp.visible and not room.lamp_on and room.overlay.visible)
	assert(room.lamp.position.x >= 1190 and room.lamp.position.y > bag.opener.get_rect().end.y)
	check_rail(room.lamp)
	await photo("02_folded")
	click(bag.opener)
	assert(bag.unfolded and not bag.visible and not paused)
	await create_timer(.21).timeout
	assert(bag.opener.size.x == bag.UNFOLDED)
	check_rail(bag.opener)
	check_rail(room.lamp)
	await photo("02_edge")
	click(bag.opener)
	await create_timer(.22).timeout
	assert(bag.selection=="uvlamp" and not bag.skills and bag.action != null)
	await photo("02_lamp")
	click(bag.action)
	assert(not bag.visible and room.overlay.visible and room.lamp_on and room.strip.visible)
	check_rail(room.lamp)
	await photo("03_ink")
	key(KEY_L)
	assert(not room.lamp_on and not room.strip.visible)
	click(room.lamp)
	assert(room.lamp_on)
	await travel(1,7)
	key(KEY_B)
	await create_timer(.22).timeout
	click(bag.slots.key)
	assert(bag.selection=="key")
	await photo("04_key")
	click(bag.slots.note_book_front)
	click(bag.preview.get_node("TurnNote"))
	assert(bag.preview.get_node("TurnNote").text=="翻回正面")
	await photo("05_record")
	if menu.jump:
		key(KEY_F8)
		assert(menu.book.debug_open and menu.sheet.visible and not bag.visible and paused)
		key(KEY_F8)
	else:
		key(KEY_B)
	assert(not paused)
	for chapter in [4,6,8]:
		await travel(chapter,1)
		var game = records.target()
		assert(not paused and game.phase_running)
		click(bag.opener)
		assert(bag.unfolded and not paused)
		await create_timer(.20).timeout
		check_rail(bag.opener)
		if chapter == 6: await photo("06_edge")
		var before: float = game.level_time_left()
		click(bag.opener)
		await create_timer(.22).timeout
		assert(paused and before==game.level_time_left())
		assert(bag.skills and bag.round_no==game.current_phase and bag.rhythm)
		assert(not bag.slots.egg.disabled and bag.slots.sprint.disabled==(chapter<6))
		assert(bag.slots.date.disabled==(chapter<8) and bag.slots.recover.disabled==(chapter<8))
		await photo("06_phase%d" % bag.round_no)
		click(bag.slots.egg)
		assert(bag.selection=="egg")
		click(bag.items_tab)
		assert(not bag.slots.bell.disabled and not bag.slots.uvlamp.disabled and not bag.can_light())
		click(bag.get_node("PackClose"))
		await process_frame
		await process_frame
		assert(not paused and game.level_time_left()<before)
		await photo("07_game%d" % bag.round_no)
	await travel(6,0,false)
	var previous := paused
	key(KEY_B)
	assert(not bag.rhythm and paused)
	key(KEY_B)
	assert(paused==previous)
	await travel(5,0)
	click(bag.opener)
	await create_timer(.22).timeout
	check_rail(bag.opener)
	assert(bag.opener.get_rect().end.y < 550)
	await photo("07_result")
	await travel(9,1)
	assert(bag.can_light())
	var lamp_rail: Control = records.target().lamp_rail
	assert(root.get_visible_rect().encloses(lamp_rail.get_global_rect()))
	assert(not bag.opener.get_global_rect().intersects(lamp_rail.get_global_rect()))
	key(KEY_B)
	await create_timer(.22).timeout
	click(bag.action)
	assert(records.target().lamp_on and not bag.visible)
	key(KEY_L)
	assert(not records.target().lamp_on)
	await travel(10,0)
	key(KEY_B)
	await create_timer(.22).timeout
	click(bag.slots.bell)
	assert(bag.action == null and records.target().stage == "gate")
	key(KEY_B)
	await process_frame
	click(records.target().bell_button)
	assert(not bag.visible and records.target().stage=="pass")
	await travel(11,0)
	await photo("08_gallery")
	await travel(11,1)
	await travel(12,0)
	await travel(12,2)
	await photo("09_review")
	await travel(12,3)
	state.soundtrack.stop()
	unload_current_scene()
	for i in 20:
		OS.delay_msec(10)
		await process_frame
	print("BAG PASS: folded/expanded rails, UV, previews, timers, three rounds, classic mode, bell, gallery, review and shortcuts")
	quit()
