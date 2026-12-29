extends CanvasLayer

# 跨场景临时保留同一台摄影机，直到真实车间已画好第一帧。
const Stage := preload("res://scripts/entrance_stage.gd")
const WORKROOM := preload("res://scenes/workroom.tscn")
var view := SubViewport.new()
var picture := TextureRect.new()
var world := Stage.new()
var elapsed := 0.0
var source
var arriving := false
var reveal_time := 0.0
var screen
var tutorial
var focus: Control
var state
var vignette := TextureRect.new()


func _ready() -> void:
	layer = 36
	state = get_parent()
	process_mode = Node.PROCESS_MODE_ALWAYS
	source.tree_exiting.connect(cancel_departure)
	view.own_world_3d = true
	view.size = Vector2i(1280,720)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.handle_input_locally = false
	view.gui_disable_input = true
	add_child(view)
	view.add_child(world)
	picture.size = Vector2(1280,720)
	picture.texture = view.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.mouse_filter = Control.MOUSE_FILTER_STOP
	picture.modulate.a = 0
	add_child(picture)
	vignette.texture = source.reel.watch_vignette
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.size = picture.size
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.add_child(vignette)


func cancel_departure() -> void:
	# 中途读档、选章或重新开始时，镜头随旧宿舍一起退出。
	if not arriving:
		hide()
		queue_free()


func _process(delta: float) -> void:
	if state.menu.sheet.visible: return
	if arriving:
		if is_instance_valid(screen):
			reveal_time += delta
			picture.modulate.a = 1.0-smoothstep(0.04,0.45,reveal_time)
			var alpha := smoothstep(0.80,1.24,reveal_time)
			for item in screen.get_children():
				if item is CanvasItem:
					# 教学页完全不透明后才恢复其背后的手册，避免两层字叠在一起。
					if is_instance_valid(tutorial) and item != tutorial and alpha < 1:
						continue
					item.modulate.a = alpha
			if alpha >= 1.0:
				if is_instance_valid(focus) and focus.is_visible_in_tree():
					focus.grab_focus()
				queue_free()
		else:
			queue_free()
		return
	if get_tree().paused: return
	elapsed += minf(delta,0.08)
	if elapsed < 0.5:
		source.reel.frame("workshop_door",elapsed,1.0,source.elapsed)
	source.status.modulate.a = 1.0-smoothstep(0.0,0.28,elapsed)
	picture.modulate.a = smoothstep(0.25,0.38,elapsed)
	vignette.modulate.a = lerpf(0.45,0.0,smoothstep(1.6,4.34,elapsed))
	world.sample_at(elapsed)
	if elapsed >= Stage.END:
		enter_workroom()


func enter_workroom() -> void:
	var tree := get_tree()
	arriving = true
	state.begin_exam(state.ate_fodder,state.has_bell,state.has_wool)
	if tree.change_scene_to_packed(WORKROOM) != OK:
		source.leaving = false
		source.status.modulate.a = 1.0
		source.wait_at_workroom_door()
		source.door_prompt.text = "工作间加载失败，请重试。"
		queue_free()
		return
	set_process(false)
	await tree.scene_changed
	# 其余 scene_changed 监听者可能已经发起重试或直接切到另一个场景。
	if not is_instance_valid(tree.current_scene):
		queue_free()
		return
	screen = tree.current_scene.get_node_or_null("StartScreen")
	if screen == null or screen.is_queued_for_deletion():
		queue_free()
		return
	focus = get_viewport().gui_get_focus_owner()
	if focus: focus.release_focus()
	tutorial = screen.get_node_or_null("WorkshopTutorial")
	for item in screen.get_children():
		if item is CanvasItem:
			item.modulate.a = 0
	screen.tree_exiting.connect(queue_free)
	set_process(true)
