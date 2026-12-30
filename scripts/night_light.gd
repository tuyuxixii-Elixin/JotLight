extends CanvasLayer

# 唯一的冷光层。保持手册、倒计时、暂停框在灯光之上。
var light := ShaderMaterial.new()
var elapsed := 0.0

func _ready() -> void:
	name = "StableLight"
	layer = 1
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var vignette := ColorRect.new()
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	light.shader = preload("res://scripts/night_light.gdshader")
	vignette.material = light
	add_child(vignette)


func _process(delta: float) -> void:
	var scene := get_tree().current_scene
	if not scene: return
	var stage: String = str(scene.get("stage")) if "stage" in scene else ""
	var depth := 1.0
	if stage == "rescued": depth = 0.08
	elif stage == "title": depth = 0.7
	elif scene is Node2D: depth = 0.73
	if not get_parent().reduce_flashes: elapsed += delta * 0.45
	light.set_shader_parameter("depth", depth)
	light.set_shader_parameter("time_slow", elapsed)
