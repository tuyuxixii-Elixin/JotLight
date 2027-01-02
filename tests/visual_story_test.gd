extends SceneTree

const Actors = preload("res://scripts/actor_states.gd")
const Props = preload("res://scripts/props.gd")
const Dialogue = preload("res://scripts/ending_dialogue.gd")
const UI = preload("res://scripts/game_ui.gd")


func _initialize() -> void:
	check.call_deferred()


func check() -> void:
	var records = root.get_node("RunState").records
	records.directory = "res://.godot/visual_story_checks_%s_%s/" % [Time.get_unix_time_from_system(), Time.get_ticks_usec()]
	assert(DirAccess.make_dir_recursive_absolute(records.directory) == OK)
	change_scene_to_file("res://scenes/title.tscn")
	await scene_changed
	await process_frame
	assert(UI.tex("title").resource_path.ends_with("title_ledger.png"))
	var backdrop: TextureRect = current_scene.page.get_node("MainMenu/Backdrop")
	assert(backdrop.is_visible_in_tree() and backdrop.texture != null)
	assert(backdrop.texture.get_width() > backdrop.texture.get_height())
	var sample := Label.new()
	root.add_child(sample)
	var font := sample.get_theme_font("font")
	assert(font.get_font_name().contains("Shiver"))
	for c in "优畜评优手册阿泽林默编号059，。！？开始游戏继续存档读取设置退出":
		assert(font.has_char(c.unicode_at(0)))
	assert(root.get_node("RunState/StableLight").layer == 1)
	sample.queue_free()

	for key in ["letter_front", "letter_back", "note_book_front", "note_book_back", "score_slip"]:
		var sheet := Props.get_art(key) as AtlasTexture
		assert(sheet.atlas is ImageTexture and sheet.filter_clip and sheet == Props.get_art(key))
		var image := sheet.atlas.get_image()
		assert(image.has_mipmaps())
		var margin := image.get_width() / 16 if key == "score_slip" else 1
		assert(image.get_pixel(margin,1).a < 0.05 and image.get_pixel(image.get_width()/2,image.get_height()/2).a > 0.95)
		if key == "score_slip":
			for y in range(roundi(image.get_height()*0.055),roundi(image.get_height()*0.945),5):
				assert(image.get_pixel(1,y).a > 0.99 and image.get_pixel(image.get_width()-2,y).a > 0.99)

	for cue in [
		["阿泽的旧声", "我好想再吃一次没盖章的草。", "aze_hurt"],
		["阿泽的旧声", "我只是想你能留在棚里。", "aze_hurt"],
		["林默", "已经过 60 了？那我是不是可以留棚了？", "lin_base"],
		["林默", "是阿泽的声音。", "lin_shock"],
		["林默", "我们回去吧。", "lin_relief"],
		["林默", "阿泽说，别信他们说的达标……", "lin_base"],
	]:
		var box := Dialogue.new(cue[0],cue[1],true)
		root.add_child(box)
		var face: TextureRect = box.get_node("Portrait")
		assert(face.visible and face.texture == Actors.portrait(cue[2]))
		assert(is_equal_approx(face.get_rect().get_center().x,Actors.CENTER_X))
		assert(face.size.y == Actors.HEIGHT and face.get_rect().end.y == Actors.WAIST)
		assert((face.material != null) == (cue[2] == "lin_base"))
		assert(box.get_node("Line").position.y < face.get_rect().end.y)
		box.queue_free()
	var solo := Dialogue.new("林默","……这就是暖棚？")
	root.add_child(solo)
	assert(not solo.portrait.visible)
	solo.queue_free()
	for role in ["阿泽", "林默"]:
		assert(Actors.specimen(role) != Actors.living(role))
		assert(Actors.specimen(role).get_size().aspect() < 0.5)
	change_scene_to_file("res://scenes/workroom.tscn")
	await scene_changed
	var room = current_scene
	room.get_node("StartScreen").start_game()
	room.get_node("GameManager").begin_level()
	await process_frame
	assert(not paused)
	var broadcast = room.get_node("HUD/PhaseBroadcast")
	broadcast.play_notice_sound("late")
	assert(broadcast.bell.playing)
	broadcast.end_broadcast()
	assert(not broadcast.bell.playing)
	for event in ["locked","resumed"]:
		broadcast.play_notice_sound(event)
		assert(broadcast.get_child(-1).playing)
		assert(broadcast.get_child(-1).stream.resource_path.ends_with("05_" + ("locked" if event == "locked" else "unlock") + ".wav"))
	get_root().get_node("RunState").soundtrack.stop()
	unload_current_scene()
	for frame in 16:
		OS.delay_msec(10)
		await process_frame
	print("PRESENTATION PASS: theme, title, light, clean cutouts, speaking states, specimens and workshop cues")
	quit()
