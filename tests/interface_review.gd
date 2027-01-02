extends SceneTree

# Inspect the actual scene tree, including the paused overlays. No user saves.
const Jump = preload("res://scripts/review_jump.gd")
const Dialogue = preload("res://scripts/dialogue_view.gd")
var state
var records
var preview := ""
var issues := {}
var frames := 0
var dialogue_total := 0

func _initialize() -> void:
	check.call_deferred()

func report(key: String, detail: String) -> void:
	if not issues.has(detail):
		print("CHECK ",key," ",detail)
		issues[detail] = true

func scan(n: Node, key: String) -> void:
	if n is CanvasLayer and not n.visible: return
	if n is Control:
		if not n.is_visible_in_tree() or n.modulate.a < 0.05: return
		var r: Rect2 = n.get_global_rect()
		if n is Dialogue:
			dialogue_total += 1
			assert(n.speaker.get_global_rect().get_center().distance_to(n.nameplate.get_global_rect().get_center()) <= 1.0)
			assert(absf(n.words.get_rect().get_center().x - n.size.x*0.5) < 1.0)
			assert(absf(r.get_center().x - 640.0) < 1.0)
			if n.words.visible and n.words.get_line_count() > n.words.get_visible_line_count():
				report(key,"clipped dialogue " + n.words.text)
			if n.silent:
				if n.sheet.visible or n.pause_button.visible or n.next_button.visible or n.skip_button.visible:
					report(key,"controls without dialogue")
			elif n.sheet.visible:
				if not n.with_controls or not n.next_button.icon or n.skip_button.text != "跳过":
					report(key,"unbound dialogue or missing icon")
				if not (n.pause_button.visible and n.skip_button.visible and n.next_button.visible):
					report(key,"missing playback controls")
				if n.skip_button.get_rect().end.x > n.size.x - 110:
					report(key,"mouse pictogram touches corner")
			for button in [n.pause_button,n.skip_button,n.next_button]:
				if button.visible and n.words.visible and button.get_global_rect().intersects(n.words.get_global_rect()):
					report(key,"dialogue control overlaps text " + str(button.name))
		if n is Label and not n.text.is_empty() and n.clip_text:
			var font: Font = n.get_theme_font("font")
			var px: int = n.get_theme_font_size("font_size")
			var width := font.get_string_size(n.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
			# Compare the unscaled font advance with the label's local width.
			if n.get_line_count() > n.get_visible_line_count() or (n.get_line_count()==1 and width > n.size.x+3):
				report(key,"text " + n.text + " " + str(r))
		if n is BaseButton and not n.disabled and n.mouse_filter == Control.MOUSE_FILTER_STOP:
			if not Rect2(-2,-2,1284,724).encloses(r):
				report(key,"bounds " + str(n.name) + " " + str(r))
	for c in n.get_children():
		scan(c,key)

func take(key: String, delay := 0.0) -> void:
	if delay > 0: await create_timer(delay).timeout
	await process_frame
	await process_frame
	scan(current_scene,key)
	scan(state.menu,key)
	if preview != "":
		await RenderingServer.frame_post_draw
		var snap := root.get_texture().get_image()
		snap.resize(1280,720,Image.INTERPOLATE_LANCZOS)
		if key == "09_00":
			# Only count green strokes inside the dark window, not its brass frame.
			var marks := Rect2i()
			for y in range(246,354):
				for x in range(496,784):
					var c := snap.get_pixel(x,y)
					if c.g > 0.65 and c.g > c.r + 0.10:
						if not marks.has_area(): marks = Rect2i(x,y,1,1)
						else: marks = marks.expand(Vector2i(x,y))
			if Vector2(marks.get_center()).distance_to(Vector2(640,300)) > 2.5:
				report(key, "score ink " + str(marks))
		assert(snap.save_jpg(preview.path_join(key+".jpg"),0.94)==OK)
	frames += 1

func skip_story(room: Control) -> void:
	assert(room.phase == "intro" and room.skip.visible)
	# 按钮完整落在右下的空白区域，右端不侵入铆钉和卷角。
	assert(Rect2(992,640,110,40).encloses(room.skip.get_global_rect()))
	assert(not room.skip.get_rect().intersects(room.next.get_rect()))
	assert(not room.dialogue.words.get_global_rect().intersects(room.skip.get_global_rect()))
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_RIGHT
	e.position = Vector2(642,344)
	e.global_position = e.position
	e.pressed = true
	root.push_input(e,true)
	e.pressed = false
	root.push_input(e,true)
	assert(room.phase == "room" and room.skip.visible and room.skip.disabled and not room.overlay.visible)

func check() -> void:
	var args := OS.get_cmdline_user_args()
	if "--capture" in args: preview = args[1]
	state = root.get_node("RunState")
	records = state.records
	records.directory = "res://.godot/ui_review_%s/" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(records.directory)
	var settings := ConfigFile.new()
	var panel = state.menu
	assert(panel.initial_volume(settings) == 80)
	for previous in [0,100,47]:
		settings.set_value("game","volume",previous)
		assert(panel.initial_volume(settings) == (47 if previous == 47 else 80))
	for chosen in [0,100,67,80]:
		panel.apply_volume(chosen)
		panel.save_preferences()
		assert(settings.load(records.directory + "preferences.cfg") == OK)
		assert(panel.initial_volume(settings) == chosen)
		assert(AudioServer.is_bus_mute(0) == (chosen == 0))
		if chosen:
			assert(absf(db_to_linear(AudioServer.get_bus_volume_db(0)) - chosen * 0.01) < 0.001)
	await records.travel({"kind":"title"})
	await take("title",0.25)
	state.menu.open()
	await create_timer(0.25).timeout
	for slot in [0,1,2,3,4]:
		state.menu.book.select(slot)
		await take("menu_%d" % slot)
		if slot == 0:
			for tab in [1,2,3]:
				state.menu.book.show_controls(tab)
				await take("keys_%d" % tab)
			state.menu.enlarge(0)
			await take("rule")
			state.menu.close_zoom()
			state.menu.book.show_controls(0)
	state.menu.book.cancel_confirmation()
	state.menu.dismiss()
	var subset := "--quick" in args
	for s in range(1,15):
		for step in Jump.POINTS[s].size():
			var id := "%02d_%02d" % [s,step]
			if subset and id not in ["01_00","01_03","01_08","01_12","01_14","01_16","02_00","03_01","03_04","04_03","04_01","09_00","11_00","12_00","12_01","12_05"]: continue
			var record := Jump.record(s,step,Jump.defaults(s,step),true)
			record.review_jump = true
			await records.travel(record)
			assert(records.reviewing and not records.loading)
			if s <= 3 and current_scene.phase in ["intro","exit"]:
				var room := current_scene
				room._process(1.5)
				room.toggle_pause()
			await take(id,0.30)
			if id=="01_08":
				skip_story(current_scene)
			if id=="03_01":
				var room := current_scene
				var point: Vector2 = room.skip.get_global_transform_with_canvas() * (room.skip.size * 0.5)
				for down in [true,false]:
					var event := InputEventMouseButton.new()
					event.position = point
					event.global_position = point
					event.button_index = MOUSE_BUTTON_LEFT
					event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
					event.pressed = down
					root.push_input(event,true)
				assert(room.phase == "door_wait" and not room.leaving and room.workroom_handle.visible)
				assert(not room.dialogue.visible and not room.paused_story)
			if id=="01_00":
				current_scene.art.cleared = true
				current_scene.locker()
				await take("lamp",0.38)
				current_scene.close()
				var bag = state.menu.bag
				bag.press_edge()
				await take("pullout",0.23)
				assert(bag.unfolded and not paused)
				bag.press_edge()
				await take("contents",0.22)
				assert(bag.visible and paused)
				state.menu.dismiss()
	print("INTERFACE ", "PASS " if issues.is_empty() else "FAIL ",frames," views, ",dialogue_total," dialogues. Flagged controls: ",issues.size())
	state.soundtrack.stop()
	unload_current_scene()
	await process_frame
	quit(0 if issues.is_empty() else 1)
