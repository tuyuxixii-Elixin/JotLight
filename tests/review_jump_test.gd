extends SceneTree

const Jump = preload("res://scripts/review_jump.gd")
var capture := false

func _initialize() -> void:
	check.call_deferred()


func f8() -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = KEY_F8
		event.pressed = down
		root.push_input(event,true)


func click(control: Control) -> void:
	var pt := control.get_global_transform_with_canvas() * (control.size * 0.5)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = pt
		event.global_position = pt
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		root.push_input(event,true)


func photo(label: String) -> void:
	if not capture: return
	await process_frame
	await RenderingServer.frame_post_draw
	var output := OS.get_cmdline_user_args()[1].path_join(label + ".png")
	assert(root.get_texture().get_image().save_png(output) == OK)


func check() -> void:
	var state = root.get_node("RunState")
	var menu = state.menu
	var book = menu.book
	var records = state.records
	capture = "--capture" in OS.get_cmdline_user_args()
	records.directory = "res://.godot/jump_checks_%s/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(records.directory)
	change_scene_to_file("res://scenes/title.tscn")
	await scene_changed
	await process_frame
	await process_frame
	f8()
	if "--no-review" in OS.get_cmdline_user_args():
		assert(menu.jump == null and not paused and not menu.sheet.visible)
		state.soundtrack.stop()
		unload_current_scene()
		for frame in 10:
			OS.delay_msec(10)
			await process_frame
		print("PASS: no debug button or F8 shortcut")
		quit()
		return
	assert(menu.jump != null and paused and book.debug_open)
	f8()
	assert(not paused and not menu.sheet.visible)
	await process_frame
	click(menu.jump)
	await create_timer(0.20).timeout
	assert(paused and menu.sheet.visible and book.debug_open)
	assert(book.get_global_rect().get_center().distance_to(root.get_visible_rect().get_center()) <= 1.0)
	click(book.page.get_node("S08"))
	assert(book.section == 8)
	f8()
	var count := 0
	for s in range(1,15):
		for step in Jump.POINTS[s].size():
			if capture and not "%d-%d" % [s,step] in ["1-3","3-5","4-1","5-0","6-0","7-2","8-2","8-4","9-0","12-7"]: continue
			print("Jump %d-%d  %s" % [s,step,Jump.POINTS[s][step]])
			f8()
			assert(menu.sheet.visible and paused and book.debug_open)
			book.page.get_node("S%02d" % s).pressed.emit()
			book.page.get_node("Point").item_selected.emit(step)
			assert(book.checkpoint == step and book.section == s)
			if s==4 and step==1:
				for i in 4:
					book.edit_values[i].value = [23,3,39,49][i]
				await create_timer(0.25).timeout
				await photo("jump")
			click(book.page.get_node("Jump"))
			await scene_changed
			await process_frame
			await process_frame
			assert(records.reviewing and not records.loading and not menu.sheet.visible)
			var target = records.target()
			if s <= 3:
				assert(records.location() == "dorm")
				if s == 1:
					assert(target.phase == ("intro" if step >= 8 else "room"))
					if step in [3,4,5,6]: assert(target.overlay.visible)
					if step >= 8: assert(target.index == step - 8)
				elif s == 3 and step == 5:
					assert(target.phase == "door_wait")
				else:
					assert(target.phase == "exit" and target.index == step+(3 if s==3 else 0))
			elif s < 9:
				assert(records.location() == "exam" and target.current_phase == Jump.phase_for(s))
				if s==4 and step==1:
					assert(target.phase_running and ceili(target.level_time_left())==23)
					assert(target.level_delivered==3 and target.score==39 and target.cortisol==49)
				if s in [5,7]:
					assert(target.level_transition.result_index == step)
					if s==7 and step==2:
						assert(not target.level_transition.note.has_node("ReadingHand"))
						assert(target.level_transition.note.texture is AtlasTexture)
						if capture: await create_timer(0.85).timeout
				if s==8 and step==4:
					assert(target.cortisol == 60 and target.phase_running)
					records.remember_chapter(3)
					assert(not FileAccess.file_exists(records.directory + "chapter_3.json"))
					menu.open()
					book.select(3)
					var strength: float = target.warning.modulate.a
					book.page.get_node("ReduceFlashes").pressed.emit()
					assert(target.warning.modulate.a < strength)
					book.page.get_node("ReduceFlashes").pressed.emit()
					menu.dismiss()
				if s==6 and step==0:
					menu.open()
					await create_timer(0.25).timeout
					book.show_controls(3)
					assert(book.page.get_node("Rule3").disabled)
					book.page.get_node("Rule2").pressed.emit()
					await photo("rules")
					book.page.get_node("PaperZoom").pressed.emit()
					assert(menu.zoom.visible)
					await photo("read")
					menu.close_zoom()
					menu.dismiss()
			else:
				assert(records.location()=="ending" and target.stage==Jump.END_KEYS[s-9][step])
				if s==12 and step in [3,4,5]: assert(target.active_question==step-3)
				if s==14 and step==0: assert(state.cortisol==100)
			count += 1
			await photo("scene_%02d_%02d" % [s,step])
	print("PASS: %d scene jumps, adjustable workshop progress and handbook gates" % count)
	quit()
