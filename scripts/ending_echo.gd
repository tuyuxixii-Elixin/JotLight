extends Node2D

# 「旧声」不是活着的阿泽。整间复检室转为负片，原画按裂纹独立投影。
# 取样坐标仍落在图集原格内，不能采进旁边那一格的手或羊毛。
const PRINT := preload("res://scripts/ending_echo.gdshader")
const SHARD_COUNT := 20
var room_ink: ShaderMaterial
var cut: AtlasTexture
var still := false
var shards := []
var age := 0.0
var paper_size: Vector2


func attach(portrait: TextureRect, room: Control, reduce_motion: bool) -> void:
	name = "ResidualImage"
	cut = portrait.texture
	paper_size = portrait.size
	still = reduce_motion
	room_ink = ShaderMaterial.new()
	room_ink.shader = PRINT
	room_ink.set_shader_parameter("is_room", true)
	room.material = room_ink
	var ink := ShaderMaterial.new()
	ink.shader = PRINT
	ink.set_shader_parameter("frame", Vector4(cut.region.position.x, cut.region.position.y, cut.region.size.x, cut.region.size.y))
	ink.set_shader_parameter("hurt", cut.region.position.x > 700.0)
	material = ink
	# 保留原肖像节点作为锚点，投影和名字牌分层，不影响文字辨识。
	portrait.self_modulate.a = 0.0
	position = Vector2.ZERO
	build_shards()
	portrait.add_child(self)
	set_process(not still)


func build_shards() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 58031
	# 从眼与铃之间放射，手和衣角崩散得最厉害，面部保留轮廓。
	var impact := Vector2(0.48, 0.455)
	var rim := PackedVector2Array()
	var middle := PackedVector2Array()
	var corner := [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]
	var per_side := int(SHARD_COUNT / 4.0)
	for side in 4:
		for j in per_side:
			var mix_value := (j + (0.0 if j == 0 else rng.randf_range(-0.34, 0.34))) / per_side
			var wall: Vector2 = corner[side].lerp(corner[(side + 1) % 4], mix_value)
			rim.append(wall)
			middle.append(impact.lerp(wall, rng.randf_range(0.39, 0.74)))
	for i in SHARD_COUNT:
		var n := (i + 1) % SHARD_COUNT
		add_shard([impact, middle[i], middle[n]], rng, impact, false)
		if i % 3 == 0:
			add_shard([middle[i], rim[i], rim[n], middle[n]], rng, impact, true)
		else:
			add_shard([middle[i], rim[i], middle[n]], rng, impact, true)
			add_shard([middle[n], rim[i], rim[n]], rng, impact, true)


func add_shard(points: Array, rng: RandomNumberGenerator, impact: Vector2, outer: bool) -> void:
	var uv := PackedVector2Array()
	var polygon := PackedVector2Array()
	var center := Vector2.ZERO
	for v: Vector2 in points:
		center += v
		uv.append((cut.region.position + v * cut.region.size) / cut.atlas.get_size())
	center /= points.size()
	for v: Vector2 in points:
		polygon.append((v - center) * paper_size)
	var direction := (center - impact).normalized().rotated(rng.randf_range(-0.52, 0.52))
	var spread := rng.randf_range(8.0, 39.0) if outer else rng.randf_range(1.5, 6.5)
	var bend := 0.19 if outer else 0.032
	# 上下各留出空间给框和姓名牌。碎片位移以横向为主。
	var motion := Vector2(1.1, 0.58) * direction * spread
	shards.append({
		"polygon": polygon, "uv": uv, "center": center * paper_size,
		"phase": rng.randf_range(0.0, TAU), "motion": motion,
		"tilt": rng.randf_range(-bend, bend),
		"exposure": rng.randf_range(0.53 if outer else 0.84, 1.0),
	})


func _process(delta: float) -> void:
	age += delta
	room_ink.set_shader_parameter("age", age)
	material.set_shader_parameter("age", age)
	queue_redraw()


func _draw() -> void:
	# 两遍套印。底版为锈红残影，前景为带有网点的冷白纸片。
	for pass_id in 2:
		for s in shards:
			var shift := 1.0 if still else 1.0 + 0.32 * sin(1.8 * age + s.phase) + 0.45 * exp(-age * 3.0)
			var offset: Vector2 = s.motion * shift
			if pass_id == 0:
				offset = offset * 1.21 + Vector2(-4.0, 1.8)
			draw_set_transform(s.center + offset, s.tilt * shift, Vector2.ONE * 0.985)
			var code := Color(float(pass_id), s.exposure, 0.0, 1.0)
			draw_polygon(s.polygon, PackedColorArray([code]), s.uv, cut.atlas)
	draw_set_transform(Vector2.ZERO)
