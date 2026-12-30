extends SceneTree

# --headless --fixed-fps 60 --script res://tests/workshop_diagram_test.gd
const Diagram = preload("res://scripts/workshop_diagram.gd")


func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	var state = root.get_node("RunState")
	state.records.directory = "res://.godot/diagram_tests/"
	DirAccess.make_dir_recursive_absolute(state.records.directory)
	state.workshop_tutorial_seen = true
	change_scene_to_file("res://scenes/workroom.tscn")
	await scene_changed
	var manual = current_scene.get_node("StartScreen")
	var game = current_scene.get_node("GameManager")
	for i in 4:
		manual.page_tabs.get_buttons()[i].pressed.emit()
		var sheet = manual.pages[i]
		assert(manual.active_page == i and sheet.visible and sheet.lesson == i)
		assert(sheet.size.x > 1000 and sheet.size.y >= 440)
		assert(manual.pages.filter(func(p): return p.visible).size() == 1)
		assert(manual.page_tabs.get_pressed_button() == manual.page_tabs.get_buttons()[i])
	assert(manual.pages[0].order_goal == game.goal())
	assert(manual.pages[0].order_total == game.order_manager.order_limit())
	manual.show_page(manual.Page.MACHINES)
	var machines = manual.machine_page
	for i in 3:
		machines.phase_tabs[i].pressed.emit()
		assert(machines.round_index == i and machines.phase_tabs[i].button_pressed)
		for flavor in Diagram.FLAVORS[i]:
			assert(machines.stations.has(flavor))
		await process_frame
	assert(paused and game.current_phase == 1 and game.order_manager.orders.is_empty())
	manual.switch_mode()
	assert(not machines.rhythm)
	manual.show_tutorial()
	var tutorial = manual.get_node("WorkshopTutorial")
	for i in 4:
		tutorial.show_page(i)
		await create_timer(0.1).timeout
		assert(tutorial.demo.lesson == tutorial.FIRST[i])
		assert(not tutorial.demo.rhythm and tutorial.demo.elapsed > 0)
		assert(tutorial.get_node("LessonDemo") == tutorial.demo)
	tutorial.close()
	await process_frame
	assert(manual.machine_page.visible and manual.active_page == manual.Page.MACHINES)
	assert(paused and game.time_left == game.total_time and game.order_manager.orders.is_empty())
	print("DIAGRAM PASS: full-width sheets, machine previews, classic lessons and paused production")
	quit()
