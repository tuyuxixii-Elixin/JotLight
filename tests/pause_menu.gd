extends SceneTree

# --headless --script res://tests/pause_menu.gd
# 可选择在图形环境中加 -- --capture，保存实际游戏画面用于版面检查。
var menu
var book
var records
var capture := false


func _initialize() -> void:
	check.call_deferred()


func click(button: Control) -> void:
	var point := button.get_global_transform_with_canvas() * (button.size * 0.5)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.position = point
		event.global_position = point
		event.pressed = down
		root.push_input(event, true)


func escape() -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.pressed = down
		root.push_input(event, true)


func photo(key: String) -> void:
	if not capture: return
	await process_frame
	await RenderingServer.frame_post_draw
	var output := OS.get_cmdline_user_args()[1].path_join(key + ".png")
	assert(root.get_texture().get_image().save_png(output) == OK)


func check() -> void:
	var state = root.get_node("RunState")
	menu = state.menu
	book = menu.book
	records = state.records
	capture = "--capture" in OS.get_cmdline_user_args()
	records.directory = "res://.godot/menu_checks_%s_%s/" % [Time.get_unix_time_from_system(),Time.get_ticks_usec()]
	assert(DirAccess.make_dir_recursive_absolute(records.directory) == OK)
	change_scene_to_file("res://scenes/title.tscn")
	await scene_changed
	await process_frame
	await process_frame
	await photo("title")
	assert(not menu.gear.visible)
	escape()
	assert(paused and menu.sheet.visible)
	await create_timer(0.25).timeout
	assert(menu.gear.visible)
	await photo("controls")
	click(book.nav[1])
	assert(book.selected == 1 and book.page.get_node("Chapter5").disabled)
	await photo("chapters")
	click(book.nav[2])
	assert(book.page.get_node("Save1").disabled and book.page.get_node("Load1").disabled)
	click(book.nav[3])
	var slider = book.page.get_node("Volume")
	slider.value = 0
	assert(AudioServer.is_bus_mute(0))
	slider.value = 74
	assert(not AudioServer.is_bus_mute(0) and menu.volume == 74)
	await photo("settings")
	click(book.nav[4])
	assert(book.confirming)
	await photo("confirm")
	escape()
	assert(menu.sheet.visible and not book.confirming)
	click(book.nav[4])
	click(book.page.get_node("Confirm"))
	await scene_changed
	await process_frame
	await process_frame
	assert(records.location() == "dorm" and not paused)
	await photo("dorm")
	click(menu.gear)
	var clock: float = current_scene.clock
	var index: int = current_scene.index
	await create_timer(0.24).timeout
	assert(paused and current_scene.clock == clock and current_scene.index == index)
	click(book.nav[2])
	click(book.page.get_node("Save1"))
	assert(not book.page.get_node("Load1").disabled and records.slot(1).data.index == index)
	click(book.page.get_node("Save1"))
	assert(book.confirming)
	click(book.page.get_node("Cancel"))
	assert(not book.confirming and paused)
	click(book.page.get_node("Save1"))
	click(book.page.get_node("Confirm"))
	assert(not book.confirming and paused)
	click(book.nav[1])
	click(book.page.get_node("Chapter1"))
	click(book.page.get_node("Confirm"))
	await scene_changed
	await process_frame
	assert(current_scene.phase == "room")
	await photo("investigate")
	escape()
	click(book.nav[2])
	click(book.page.get_node("Save2"))
	assert(records.slot(2).data.phase == "room")
	click(book.nav[1])
	click(book.page.get_node("Chapter4"))
	click(book.page.get_node("Confirm"))
	await scene_changed
	await process_frame
	var game = current_scene.get_node("GameManager")
	assert(game.current_phase == 3 and paused and game.score == 59)
	game.begin_level()
	await create_timer(0.45).timeout
	await photo("exam")
	click(menu.gear)
	var frozen: float = game.time_left
	var frozen_order: float = game.order_manager.orders[0].time_left
	await create_timer(0.3).timeout
	assert(game.time_left == frozen and game.order_manager.orders[0].time_left == frozen_order)
	await photo("workshop_keys")
	click(book.nav[2])
	click(book.page.get_node("Save3"))
	await photo("saves")
	assert(records.slot(3).data.phase == 3)
	click(book.nav[5])
	click(book.page.get_node("Confirm"))
	await scene_changed
	await process_frame
	assert(records.location() == "title" and not paused)
	escape()
	click(book.nav[2])
	click(book.page.get_node("Load3"))
	click(book.page.get_node("Confirm"))
	await scene_changed
	game = current_scene.get_node("GameManager")
	assert(game.current_phase == 3 and not paused and game.phase_running)
	assert(absf(game.time_left - frozen) < 0.12)
	await process_frame
	escape()
	click(book.nav[2])
	click(book.page.get_node("Load1"))
	click(book.page.get_node("Confirm"))
	await scene_changed
	assert(not paused and current_scene.phase == "intro" and current_scene.index == index)
	assert(absf(current_scene.clock - clock) < 0.12)
	escape()
	escape()
	assert(not paused and not menu.sheet.visible)
	unload_current_scene()
	await process_frame
	await create_timer(0.15).timeout
	print("PASS: settings, input, chapters, all three saves, new game, title, load and pause")
	quit()
