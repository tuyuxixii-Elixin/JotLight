extends SceneTree

# Exercise the actual title buttons against a disposable set of records.
var state
var records
var menu
var cover: Control


func _initialize() -> void:
	check.call_deferred()


func tap(key: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.pressed = down
		event.keycode = key
		root.push_input(event, true)


func click(button: Control) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		event.position = button.get_global_transform_with_canvas() * (button.size / 2)
		event.global_position = event.position
		root.push_input(event, true)


func photo(key: String) -> void:
	if "--capture" not in OS.get_cmdline_user_args(): return
	await create_timer(0.24).timeout
	await RenderingServer.frame_post_draw
	var path := OS.get_cmdline_user_args()[1].path_join(key + ".png")
	assert(root.get_texture().get_image().save_png(path) == OK)


func load_cover() -> void:
	change_scene_to_file("res://scenes/title.tscn")
	await scene_changed
	await process_frame
	await process_frame
	cover = current_scene.page.get_node("MainMenu")


func check() -> void:
	state = root.get_node("RunState")
	menu = state.menu
	records = state.records
	records.directory = "res://.godot/title_checks_%s_%s/" % [Time.get_unix_time_from_system(),Time.get_ticks_usec()]
	assert(DirAccess.make_dir_recursive_absolute(records.directory) == OK)
	await load_cover()
	assert(records.latest_save().is_empty())
	assert(cover.get_node("Continue").disabled and cover.get_node("Start").has_focus())
	assert(cover.get_node("Backdrop").texture.resource_path.ends_with("title_059.png"))
	await photo("cover-new")
	tap(KEY_DOWN)
	assert(cover.get_node("Load").has_focus())
	tap(KEY_ENTER)
	assert(menu.sheet.visible and menu.book.selected == 2 and menu.book.page.get_node("Load1").disabled)
	tap(KEY_ESCAPE)
	assert(not paused and cover.get_node("Load").has_focus())
	click(cover.get_node("Settings"))
	assert(menu.sheet.visible and menu.book.selected == 3 and menu.book.page.has_node("Volume"))
	tap(KEY_ESCAPE)
	click(cover.get_node("Quit"))
	assert(menu.book.confirming and menu.book.page.get_node("Confirm").text == "确认退出")
	tap(KEY_ESCAPE)
	assert(not paused and not menu.sheet.visible)
	click(cover.get_node("Start"))
	await scene_changed
	await process_frame
	assert(records.location() == "dorm" and not paused)
	assert(records.save_slot(2))
	var manual: Dictionary = records.slot(2)
	assert(records.latest_save() == manual)
	# Same-second ties keep the manual save. A newer checkpoint should supersede it.
	var auto := manual.duplicate(true)
	auto.data.phase = "room"
	auto.data.label = "宿舍调查"
	assert(records._write("chapter_1", auto))
	assert(records.latest_save() == manual)
	auto.time = "2080-03-10 09:30:00"
	assert(records._write("chapter_1", auto))
	assert(records.latest_save().data.phase == "room")
	var bad := FileAccess.open(records.directory + "slot_3.json", FileAccess.WRITE)
	bad.store_string('{"format":1,"body":"damaged","check":"wrong"}')
	bad.close()
	await load_cover()
	assert(cover.get_node("Continue").has_focus() and cover.detail.text.contains("宿舍调查"))
	await photo("cover-save")
	click(cover.get_node("Start"))
	assert(menu.book.confirming)
	click(menu.book.page.get_node("Cancel"))
	assert(not menu.sheet.visible and not paused and records.slot(2) == manual)
	click(cover.get_node("Continue"))
	await scene_changed
	await process_frame
	assert(records.location() == "dorm" and current_scene.phase == "room" and not paused)
	manual.time = "2080-03-10 09:35:00"
	assert(records._write("slot_2", manual))
	await load_cover()
	tap(KEY_ENTER)
	await scene_changed
	await process_frame
	assert(records.location() == "dorm" and current_scene.phase == "intro" and not paused)
	unload_current_scene()
	state.soundtrack.stop()
	# 固定帧率模式下，给音频线程时间释放最后一段对白。
	for frame in 12:
		OS.delay_msec(15)
		await process_frame
	print("MAIN MENU PASS: focus, empty, new, options, cancel, latest checkpoint and manual, corrupted slot")
	quit()
