extends Node3D

# 世界坐标 X、Z 与车间的 2D 坐标一致，Y 是离地高度。
# 终点的相机高度等于焦距，地面每个单位恰好对应一个像素。
const Door := preload("res://scripts/entry_print.gd")
const TILES := preload("res://assets/feishu/sc_workshop_floor.png")
const IDLE := preload("res://assets/motion/idle.png")
const WALK := preload("res://assets/motion/run_north.png")
const PORTS := preload("res://assets/feishu/spr_workshop_ports.jpg")
const WORKBENCH_SIDE := preload("res://assets/feishu/workbench_side.png")
const BENCH_HEIGHT := 55.0
# 对应 workshop_ports.gdshaderinc 两台机的底边，取自同一张原图。
const COUNTERS := [Rect2(105,36,626,387),Rect2(821,54,600,369)]
const MACHINE := preload("res://scripts/plain_machine.gd")
const MAT := preload("res://assets/cast/mattress.png")
const FOCAL := 720.0
const DOOR_Z := 730.0
const UNIT := 0.28
const ENTRY_X := 780.0
const LANDING := Vector2(780,499)
const END := 4.60

var camera := Camera3D.new()
var outside := Node3D.new()
var hinge := Node3D.new()
var far_wall: Sprite3D
var ceiling: Sprite3D
var side: Sprite3D
var lamp_halo: Sprite3D
var actor: Sprite3D
var actor_shadow: Sprite3D
var island: Sprite3D
var island_front := Node3D.new()
var counter_shadows: Array[Sprite3D] = []
var stands: Array[Sprite3D] = []
var anchors: Array[Vector3] = []
var signs: Array[Sprite3D] = []
var softness := GradientTexture2D.new()
var lever: Sprite3D

func _ready() -> void:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0,0.36,1])
	ramp.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0.56),Color(1,1,1,0)])
	softness.gradient = ramp
	softness.fill = GradientTexture2D.FILL_RADIAL
	softness.fill_from = Vector2(0.5,0.5)
	softness.fill_to = Vector2(1,0.5)
	softness.width = 256
	softness.height = 256
	add_child(camera)
	camera.fov = rad_to_deg(2.0*atan(360.0/FOCAL))
	camera.near = 0.3
	camera.far = 2300
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("211e18")
	camera.current = true
	build_room()
	build_door()
	sample_at(0.0)


func card(parent: Node3D, tex: Texture2D, center: Vector3, rect: Vector2, crop := Rect2()) -> Sprite3D:
	var panel := Sprite3D.new()
	panel.texture = tex
	panel.shaded = false
	panel.pixel_size = 1.0
	panel.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if crop.has_area():
		panel.region_enabled = true
		panel.region_rect = crop
	var dims := crop.size if crop.has_area() else tex.get_size()
	panel.scale = Vector3(rect.x/dims.x,rect.y/dims.y,1)
	panel.position = center
	parent.add_child(panel)
	return panel


func on_floor(tex: Texture2D, area: Rect2, crop := Rect2(), height := 0.0) -> Sprite3D:
	var center := area.get_center()
	var panel := card(self,tex,Vector3(center.x,height,center.y),area.size,crop)
	panel.rotation.x = -PI/2
	panel.render_priority = -14
	return panel


func build_door() -> void:
	Door.prepare()
	add_child(outside)
	outside.position = Vector3(ENTRY_X,0,DOOR_Z)
	outside.scale = Vector3.ONE*UNIT
	var wall := card(outside,Door.frame,Vector3(0,252,0),Vector2(1280,720))
	wall.render_priority = 9
	wall.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	outside.add_child(hinge)
	var bounds := Rect2(Door.LEAF)
	hinge.position.x = bounds.position.x-640
	var leaf := card(hinge,Door.leaf,Vector3(bounds.size.x/2,bounds.size.y/2,0),bounds.size)
	leaf.render_priority = 6
	leaf.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	# 侧边只延伸到门扇弧角下方，避免露出高过门框的一截直边。
	var edge := card(hinge,Door.leaf,Vector3(353,208,-5),Vector2(10,416),Rect2(343,52,10,416))
	edge.rotation.y = PI/2
	edge.modulate = Color("826950")
	edge.render_priority = 5
	edge.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	var at := Door.lever.get_center()
	var center := Vector3(at.x-bounds.position.x,bounds.end.y-at.y,0.05)
	var shadow := card(hinge,Door.HANDLE,center+Vector3(-2,-5,-0.02),Door.lever.size)
	shadow.modulate = Color("0f0b08a3")
	shadow.render_priority = 7
	lever = card(hinge,Door.HANDLE,center,Door.lever.size)
	lever.render_priority = 8


func build_room() -> void:
	# 与 WorkshopFloor 共用原图及地砖分段。远墙起初竖直，抬升时收至 HUD 下沿。
	on_floor(TILES,Rect2(0,78,1280,447),Rect2(0,170,1280,355))
	on_floor(TILES,Rect2(0,525,1280,195),Rect2(0,525,1280,195))
	on_floor(TILES,Rect2(0,720,1280,220),Rect2(0,525,1280,186))
	for pos in [Vector2(445,241),Vector2(1015,307),Vector2(769,450)]:
		var h := 67 if pos.y < 450 else 75
		tile_patch(Rect2(pos.x-1,78+(pos.y-170)*447/355,84,h*447.0/355),Rect2(pos.x-82,pos.y,84,h))
	tile_patch(Rect2(125,250,80,88),Rect2(125,377,80,70))
	tile_patch(Rect2(364,524,81,76),Rect2(446,524,81,76))
	far_wall = card(self,TILES,Vector3(640,85,78),Vector2(1280,170),Rect2(0,0,1280,170))
	far_wall.render_priority = -12
	ceiling = on_floor(TILES,Rect2(0,-50,1280,860),Rect2(547,184,435,240),197)
	ceiling.modulate = Color("493a33")
	ceiling.render_priority = -13
	side = card(self,TILES,Vector3(1260,107,395),Vector2(790,214),Rect2(0,0,840,170))
	side.rotation.y = -PI/2
	side.modulate = Color("937f70")
	side.render_priority = -13
	lamp_halo = card(self,softness,Vector3(640,162,88),Vector2(232,213))
	lamp_halo.render_priority = -10
	var pad := on_floor(MAT,Rect2(102,216,116,208),Rect2(),0.5)
	pad.rotation.y = PI/2
	pad.render_priority = -9
	stand("原味",Rect2(590.615,40.352,93.443,142.052),Vector2(640,174),29.668,-7)
	stand("香蕉",Rect2(1166.145,293.1,98.849,131.799),Vector2(1213,418),42.406,1)
	stand("鸡蛋",Rect2(590.837,567.97,93.024,141.414),Vector2(640,701),29.535,2)
	# 两台机器各自有前壁、侧壁和落地阴影，过门时就能看见中间的地砖。
	island_front.name = "WorkbenchSide"
	add_child(island_front)
	for counter in COUNTERS:
		var scale_xz := Vector2(500.0/1484.0,148.0/441.0)
		var rect := Rect2(Vector2(390,317)+(counter.position-Vector2(20,18))*scale_xz,counter.size*scale_xz)
		var center := rect.get_center()
		counter_shadows.append(shadow_at(Vector2(center.x,rect.end.y),Vector2(rect.size.x+40,96)))
		var face := card(island_front,WORKBENCH_SIDE,Vector3(center.x,BENCH_HEIGHT/2,rect.end.y),Vector2(rect.size.x,BENCH_HEIGHT))
		face.render_priority = -3
		for x in [rect.position.x,rect.end.x]:
			var flank := card(island_front,WORKBENCH_SIDE,Vector3(x,BENCH_HEIGHT/2,center.y),Vector2(rect.size.y,BENCH_HEIGHT))
			flank.rotation.y = PI/2
			flank.modulate = Color("ae8d78")
			flank.render_priority = -4
	island = card(self,PORTS,Vector3(640,65,391),Vector2(500,148),Rect2(20,18,1484,441))
	island.rotation.x = -PI/2
	island.render_priority = -2
	# 与 2D 岛台同样去掉白底，3D 用原图 UV。
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://scripts/entrance_ports.gdshader")
	surface.set_shader_parameter("ports",PORTS)
	surface.render_priority = -2
	island.material_override = surface
	actor = card(self,WALK,Vector3.ZERO,Vector2(80,80))
	actor.hframes = 4
	actor.render_priority = 4
	actor_shadow = shadow_at(LANDING,Vector2(70,22))


func tile_patch(dest: Rect2, crop: Rect2) -> void:
	var patch := on_floor(TILES,dest,crop,0.04)
	patch.render_priority = -13


func shadow_at(at: Vector2, dims: Vector2) -> Sprite3D:
	var s := on_floor(softness,Rect2(at-dims*0.5,dims),Rect2(),0.32)
	s.modulate = Color("25190f9c")
	s.render_priority = -8
	return s


func stand(flavor: String, rect: Rect2, base: Vector2, radius: float, priority: int) -> void:
	shadow_at(base,Vector2(2.3,0.52)*radius)
	var unit := card(self,MACHINE.MACHINE_ART[flavor][0],Vector3.ZERO,rect.size)
	unit.render_priority = priority
	stands.append(unit)
	anchors.append(Vector3(rect.get_center().x,base.y-rect.get_center().y,base.y))
	var sign := card(self,MACHINE.SIGNS[flavor],Vector3(base.x-radius-40,0.6,base.y-59),Vector2(56,56))
	sign.rotation.x = -PI/2
	sign.render_priority = priority
	signs.append(sign)


# 三次插值让推进、升高和俯拍接在同一条相机轨迹上。
# 每个关键点依次为横向位置、离地高度、纵深、俯角。
const TRACK := [
	Vector4(780,70.56,931.6,0), Vector4(780,70.56,931.6,0),
	Vector4(782,70.56,905,0), Vector4(788,70,833,0.5),
	Vector4(791,69,746,3), Vector4(786,82,682,12),
	Vector4(781,123,661,24), Vector4(779,182,677,40),
	Vector4(768,265,690,53), Vector4(742,385,657,66),
	Vector4(696,544,567,78), Vector4(655,679,424,87),
	Vector4(640,720,360,90), Vector4(640,720,360,90)
]


func camera_pose(seconds: float) -> Vector4:
	var f := clampf((seconds-0.35)/0.38,0,11)
	var i := mini(10,int(f))
	var p: Vector4 = TRACK[i+1]
	var q: Vector4 = TRACK[i+2]
	var before: Vector4 = TRACK[i] if i > 0 else q
	var after: Vector4 = TRACK[i+3] if i < 10 else p
	return p.cubic_interpolate(q,before,after,f-i)


func sample_at(seconds: float) -> void:
	var at := camera_pose(seconds)
	camera.position = Vector3(at.x,at.y,at.z)
	var tilt := deg_to_rad(at.w)
	camera.rotation.x = -tilt
	var push := smoothstep(0.29,1.57,seconds)
	hinge.rotation.y = 1.74*push
	outside.visible = at.z > DOOR_Z + 0.4
	if lever:
		lever.modulate = Color.WHITE.lerp(Color("ffdbab"),0.4*smoothstep(0.0,0.25,seconds))
	var lift := smoothstep(1.91,4.46,seconds)
	var up := Vector3(0,cos(tilt),-sin(tilt))
	# 近处的机台先露出侧面，远处的机台随后完整进入画面。
	for i in stands.size():
		var base := anchors[i]
		stands[i].rotation.x = -tilt
		stands[i].position = Vector3(base.x,0,base.z) + up*base.y
		signs[i].modulate.a = smoothstep(3.38,4.37,seconds)
	var wall_h := lerpf(214,78,lift)
	far_wall.rotation.x = -tilt
	far_wall.scale.y = wall_h/170.0
	far_wall.position = Vector3(640,0,78) + up*wall_h*0.5
	ceiling.visible = seconds < 2.34
	side.visible = seconds < 2.95
	lamp_halo.modulate = Color(1.0,0.72,0.32,0.22*(1.0-smoothstep(1.75,2.54,seconds)))
	var front := 1.0-lift
	island.position.y = BENCH_HEIGHT*front+0.5
	island_front.scale.y = maxf(0.001,front)
	island_front.visible = front > 0.02
	for shadow in counter_shadows: shadow.modulate.a = front*0.74
	place_actor(seconds,up,tilt,lift)


func place_actor(t: float, up: Vector3, tilt: float, lift: float) -> void:
	# 镜头越过门槛之后，林默从画面下缘走入。步频随减速放缓。
	var walk := clampf((t-2.01)/1.54,0.0,1.0)
	var distance := 1.0-pow(1.0-walk,1.35)
	var z := lerpf(750,LANDING.y,distance)
	actor.visible = t > 2.02
	actor_shadow.visible = actor.visible
	var foot := Vector3(LANDING.x,0,z+20)
	actor.position = foot + up*33
	actor.rotation.x = -tilt
	actor_shadow.position = foot+Vector3.UP*0.4
	actor_shadow.modulate.a = 0.62*(1.0-lift)
	if walk < 1.0:
		actor.texture = WALK
		actor.frame = int(distance*14)%4
		actor.scale = Vector3(320.0/WALK.get_width(),80.0/WALK.get_height(),1)
	else:
		var row := 3 if t < 3.72 else (1 if t < 3.90 else 0)
		actor.texture = IDLE
		actor.hframes = 8
		actor.vframes = 4
		actor.frame = row*8
		actor.scale = Vector3(656.0/IDLE.get_width(),328.0/IDLE.get_height(),1)
