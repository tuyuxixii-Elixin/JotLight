extends NavigationRegion2D
const FLOOR := preload("res://assets/feishu/sc_workshop_floor.png")
const LevelArt = preload("res://scripts/workshop_level_art.gd")
const MAT_PENALTY_LIMIT := 3
const ADVANCED_MACHINE_HEIGHT := 150.0

# 与左侧休息垫独立。扣分数值由美术和关卡试玩后可在检查器调节。
@export_range(0, 10) var mat_penalty := 5
@export var warning_mat := Rect2(710, 492, 100, 66)
@export var loose_tile := Rect2(735, 630, 60, 60)
@onready var player = $"../Player"
@onready var game = $"../GameManager"
@onready var note: Label = $"../HUD/FloorNote"
@onready var state = get_node("/root/RunState")
var tile_steps := 0
var mat_penalties := 0
var on_mat := false
var on_tile := false
var note_time := 0.0
var floor_texture: Texture2D = FLOOR
var art_level := 1
@onready var bench: TextureRect = $"../Island/IslandVisual"
@onready var milk_source: Area2D = $"../MilkSource"
@onready var delivery: Area2D = $"../DeliveryWindow"


func _ready() -> void:
	$"../RestPad/Mat".color = Color.TRANSPARENT
	$"../Divider/DividerVisual".color = Color.TRANSPARENT
	rebuild_navigation()
	for item in [$"../MilkSource/Prompt", $"../DeliveryWindow/Prompt", $"../RestPad/Prompt", $"../HandLabel"]:
		item.add_theme_constant_override("outline_size",4)
		item.add_theme_color_override("font_outline_color", Color("17252b"))


func open_advanced_layout() -> void:
	$"../Island".position = Vector2(760, 319)
	milk_source.position = Vector2(640, 201)
	delivery.position = Vector2(880, 201)
	$"../PlainMachine".place_station(Vector2(480, 580), "上方", ADVANCED_MACHINE_HEIGHT)
	$"../EggMachine".place_station(Vector2(1040, 580), "上方", ADVANCED_MACHINE_HEIGHT)
	$"../BananaMachine".place_station(Vector2(1100, 360), "左侧", ADVANCED_MACHINE_HEIGHT)
	# 上排让出顶部订单栏，仍从下方投料和取货。
	$"../ChocolateMachine".place_station(Vector2(448, 232), "下方", ADVANCED_MACHINE_HEIGHT, Vector2(0, 8))
	# 红枣机与岛台相隔 40 像素，恰好等于导航直径。让出底座前沿，
	# 并把站位移到通道中心，保持图像位置及另外两个交互区不变。
	var date_machine = $"../RedDateMachine"
	date_machine.place_station(Vector2(760, 221), "下方", ADVANCED_MACHINE_HEIGHT, Vector2(0, 19))
	var base: CollisionShape2D = date_machine.get_node("MachineBody/BodyShape")
	base.shape.size.y -= 8.0
	base.get_parent().position.y -= 4.0
	player.stop_walk()
	$"../FirstOrderRoute".destination = null
	rebuild_navigation(true)
	# 换关时垫子可能出现在脚下，离开后重新踩入才算一次。
	on_mat = warning_mat.has_point(player.global_position)


func apply_level_art(level: int) -> void:
	if art_level == level:
		return
	floor_texture = LevelArt.texture_for(level, "floor")
	bench.texture = LevelArt.prop_texture(level, "ports", LevelArt.PORTS_FRAME)
	bench.material = null
	$"../RestPad".set_mat_texture(LevelArt.prop_texture(level, "rest_mat", LevelArt.REST_FRAME))
	for station: String in LevelArt.MIXERS:
		LevelArt.apply_machine(get_node("../" + station), level, LevelArt.MIXERS[station])
	art_level = level
	queue_redraw()


func rebuild_navigation(keep_player_clear := false) -> void:
	# 五台机器先按朝向摆好，再从实际碰撞体构建导航区域。
	var source := NavigationMeshSourceGeometryData2D.new()
	var player_blocked := false
	source.add_traversable_outline(corners(Rect2(0,0,1280,720)))
	for body in get_parent().find_children("*", "StaticBody2D", true, false):
		if not body.visible:
			continue
		for c in body.get_children():
			if c is CollisionShape2D and c.shape is RectangleShape2D and not c.disabled:
				var extent: Vector2 = c.shape.size
				var bounds := Rect2(c.global_position - extent / 2, extent)
				source.add_obstruction_outline(corners(bounds))
				player_blocked = player_blocked or (keep_player_clear and bounds.grow(18).has_point(player.global_position))
	var polygon := NavigationPolygon.new()
	polygon.agent_radius = 20.0
	NavigationServer2D.bake_from_source_geometry_data(polygon,source)
	navigation_polygon = polygon
	if player_blocked:
		player.global_position = Vector2(680, 575)


func port_at(point: Vector2) -> Area2D:
	for station in [milk_source, delivery]:
		if station.badge.get_global_rect().has_point(point) or station.prompt.get_global_rect().has_point(point):
			return station
	var region := bench.get_global_rect()
	var uv := (point - region.position) / region.size
	if Rect2(0.043, 0.01, 0.453, 0.91).has_point(uv):
		return milk_source
	if Rect2(0.52, 0.08, 0.434, 0.84).has_point(uv):
		return delivery
	return null


func corners(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)])


func mat_active() -> bool:
	return game.current_phase >= 2


func _physics_process(delta: float) -> void:
	if game.game_finished:
		note.hide()
		return
	if note_time > 0.0:
		note_time -= delta
		if note_time <= 0.0: note.text = ""
	if not game.phase_running:
		return
	var feet: Vector2 = player.global_position
	var touched := mat_active() and warning_mat.has_point(feet)
	if touched and not on_mat and mat_penalties < MAT_PENALTY_LIMIT:
		mat_penalties += 1
		var before: int = game.score
		game.score = maxi(0,before-mat_penalty)
		game.update_score()
		notify_player("触碰绿色地垫    评优分 −%d    （%d/%d）" % [before-game.score,mat_penalties,MAT_PENALTY_LIMIT])
	on_mat = touched
	var inside := mat_active() and loose_tile.has_point(feet)
	if inside and not on_tile and tile_steps < 3:
		tile_steps += 1
		queue_redraw()
		if tile_steps == 3:
			state.tile_clue = true
			notify_player("砖下的纸条上只有一行字。「别信他们说的达标」", 4.0)
		else:
			notify_player("咔哒。" if tile_steps == 1 else "砖缝里露出一角纸。")
	on_tile = inside


func notify_player(message: String, seconds := 2.0) -> void:
	note_time = seconds
	note.text = message


func spill(at: Vector2) -> void:
	var puddle := Polygon2D.new()
	puddle.color = Color("faf0d9")
	puddle.position = at
	puddle.z_index = 3
	var points := PackedVector2Array()
	for i in 32:
		var angle := i*TAU/32
		points.append(Vector2.from_angle(angle)*Vector2(30,14)*(1+0.22*sin(5*angle)))
	puddle.polygon = points
	add_child(puddle)
	var fade := puddle.create_tween()
	fade.tween_interval(0.55)
	fade.tween_property(puddle,"modulate:a",0.0,0.75)
	fade.tween_callback(puddle.queue_free)


func draw_floor_region(target: Rect2, source: Rect2, tint := Color.WHITE) -> void:
	var scale := floor_texture.get_size() / FLOOR.get_size()
	draw_texture_rect_region(floor_texture, target, Rect2(source.position * scale, source.size * scale), tint)


func _draw() -> void:
	draw_rect(Rect2(-1280,-720,3840,2160),Color("112328"))
	# 将墙脚收至 HUD 下沿，保留分隔墙底部缺口和原有行走路线。
	draw_floor_region(Rect2(0,0,1280,78),Rect2(0,0,1280,170))
	draw_floor_region(Rect2(0,78,1280,447),Rect2(0,170,1280,355))
	draw_floor_region(Rect2(0,525,1280,195),Rect2(0,525,1280,195))
	# 覆住无交互的绿色砖，保证松动砖只有一处。
	for x in [445,1015,769]:
		var y := 241 if x == 445 else (307 if x == 1015 else 450)
		var h := 67 if y < 450 else 75
		draw_floor_region(Rect2(x-1,78+(y-170)*447.0/355,84,h*447.0/355),Rect2(x-82,y,84,h))
	draw_floor_region(Rect2(125, 250, 80, 88), Rect2(125, 377, 80, 70))
	draw_floor_region(Rect2(364,524,81,76),Rect2(446,524,81,76))
	if mat_active():
		draw_rect(warning_mat,Color("276143"))
		draw_rect(warning_mat.grow(-4),Color("a2c987"),false,2)
		for i in 6:
			var pt := warning_mat.position + Vector2(warning_mat.size.x * (i + 1) / 7.0, 9)
			draw_line(pt,pt+Vector2(0,48),Color("57895e"),5)
	else:
		return
	draw_floor_region(loose_tile,Rect2(365,525,80,75),Color("bcffc3"))
	draw_rect(loose_tile,Color("203e33"),false,2)
	draw_line(loose_tile.position+Vector2(5,3),loose_tile.position+Vector2(54,3),Color("8fa483"),2)
	if tile_steps >= 2:
		draw_rect(Rect2(loose_tile.position+Vector2(30,-6),Vector2(19,9)),Color("e5d3a6"))
	if tile_steps >= 3:
		draw_line(loose_tile.position+Vector2(49,8),loose_tile.position+Vector2(39,26),Color("193335"),3)
