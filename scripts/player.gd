extends CharacterBody2D

signal item_discarded(item: String)

@export var speed: float = 320.0

const Props = preload("res://scripts/props.gd")
const UI = preload("res://scripts/game_ui.gd")
const Carry = preload("res://scripts/carry_frames.gd")
const BOTTLES := {
	"香蕉牛奶":"spr_bottle_banana",
	"原奶":"spr_bottle_milk", "红枣牛奶":"spr_bottle_date",
	"鸡蛋牛奶":"spr_bottle_eggmilk", "巧克力牛奶":"spr_glass_bottle_choco"
}
const REST_SHEET = preload("res://assets/feishu/linmo_rest.png")
@onready var rest_timer: Timer = $"../RestPad/RestTimer"
@onready var avatar: Sprite2D = $Sprite2D
const standing = preload("res://assets/motion/idle.png")
const RUN = [
	preload("res://assets/motion/run_south.png"), preload("res://assets/motion/run_west.png"),
	preload("res://assets/motion/run_east.png"), preload("res://assets/motion/run_north.png")
]
enum Facing { SOUTH, WEST, EAST, NORTH }
var facing := Facing.SOUTH
var last_pose := ""
var elapsed_pose := 0.0
var hands := Sprite2D.new()
var carried: TextureRect
var held_item: String = "":
	set(item):
		held_item = item
		if is_node_ready(): show_item()


func show_item():
	if not held_item.is_empty():
		# 原味成品保留独立图标，与原奶区分。
		carried.texture = Props.get_art(BOTTLES[held_item]) if held_item in BOTTLES else UI.tex("milk_plain")
	animate(0,get_real_velocity())


@onready var agent: NavigationAgent2D = $NavigationAgent2D
@onready var game = $"../GameManager"
const RECHARGE := 3.0
var rhythm := false
var boost_left := 0.0
var cooldown := 0.0
var buffered := 0.0
var walking := false
var marker := Line2D.new()


func _ready() -> void:
	z_index = 4
	carried = Props.put(self,"spr_bottle_milk",Rect2(0,0,24,27))
	hands.texture_filter = avatar.texture_filter
	add_child(hands)
	show_item()
	add_sibling.call_deferred(marker)
	marker.width = 2.0
	marker.z_index = 3
	marker.default_color = Color("f6d992")
	for i in 5:
		marker.add_point(Vector2.from_angle(TAU*i/4)*12)
	marker.hide()


func _physics_process(delta: float) -> void:
	var x := Input.get_axis("move_left", "move_right")
	var y := Input.get_axis("move_up", "move_down")
	cooldown = maxf(0,cooldown-delta)
	var was_sprinting := boost_left > 0.0
	boost_left = maxf(0,boost_left-delta)
	buffered = maxf(0,buffered-delta)
	if can_sprint() and buffered > 0 and cooldown <= 0 and rest_timer.is_stopped() and (x != 0 or y != 0 or walking):
		boost_left = 0.65
		cooldown = RECHARGE
		buffered = 0
	var pace := speed * (1.65 if boost_left > 0 else 1.0)
	velocity = Vector2.ZERO
	if x != 0 or y != 0:
		stop_walk()
		velocity = Vector2(x,0) * pace if x != 0 else Vector2(0,y) * pace
	elif walking:
		var next := agent.get_next_path_position()
		if agent.is_navigation_finished():
			stop_walk()
		else:
			velocity = ((next - global_position) / delta).limit_length(pace)
	move_and_slide()
	var manager = get_node_or_null("../GameManager")
	if manager:
		var audio = manager.workshop_sounds
		audio.footsteps(delta, get_real_velocity().length() > 8.0, boost_left > 0.0)
		if was_sprinting and boost_left <= 0.0:
			audio.action("11_breath", -18.0)
	animate(delta * (1.4 if boost_left > 0 else 1.0),get_real_velocity())


func apply_frame(sprite: Sprite2D, tex: Texture2D, cols: int, rows: int, cell: int, width: float):
	if sprite.texture != tex or sprite.hframes != cols or sprite.vframes != rows:
		sprite.frame = 0
		sprite.texture = tex
		sprite.hframes = cols
		sprite.vframes = rows
		sprite.scale = Vector2.ONE * (width * cols / tex.get_width())
	sprite.frame = cell


func animate(delta: float, movement: Vector2):
	var moving := movement.length_squared() > 25.0
	var resting := not rest_timer.is_stopped()
	if moving and not resting:
		if absf(movement.x) > absf(movement.y):
			facing = Facing.EAST if movement.x > 0 else Facing.WEST
		else:
			facing = Facing.SOUTH if movement.y > 0 else Facing.NORTH
	var pose := "rest" if resting else ("run" if moving else "idle")
	var holding := not resting and not held_item.is_empty()
	hands.visible = holding
	carried.visible = holding
	if holding: pose = "carry_" + pose
	if last_pose != pose:
		elapsed_pose = 0
		last_pose = pose
	elapsed_pose = fmod(elapsed_pose + delta,8.0)
	avatar.position.y = -9 if resting else -13
	if resting:
		var cell := clampi(int(16*(1-rest_timer.time_left/rest_timer.wait_time)),0,15)
		apply_frame(avatar,REST_SHEET,8,2,cell,77)
		return
	if holding:
		var sheet: Dictionary = (Carry.RUN if moving else Carry.IDLE)[facing]
		var grips: Array = sheet.grips
		var frame_index := floori(elapsed_pose * float(sheet.fps) + 0.00001) % grips.size()
		var width := 80.0 if moving else 82.0
		apply_frame(avatar,sheet.body,grips.size(),1,frame_index,width)
		apply_frame(hands,sheet.hands,grips.size(),1,frame_index,width)
		hands.position = avatar.position
		var pivot: Vector2 = grips[frame_index]
		carried.position = avatar.position + pivot * (width / 1024.0) - carried.size / 2
		return
	if moving:
		apply_frame(avatar,RUN[facing],4,1,int(elapsed_pose*12)%4,80)
	else:
		apply_frame(avatar,standing,8,4,facing*8+int(elapsed_pose*4)%8,82)


func stop_walk() -> void:
	walking = false
	marker.hide()


# 点击台面时走到对应的可交互一侧，实际操作仍需按 E。
func walk_to(point: Vector2) -> void:
	var map := get_world_2d().navigation_map
	if NavigationServer2D.map_get_iteration_id(map) == 0: return
	var port: Area2D = $"../WorkshopFloor".port_at(point)
	if port != null:
		point = port.global_position
	else:
		for machine in get_tree().get_nodes_in_group("machines"):
			if machine.hit_test(point):
				point = machine.global_position
				break
		if $"../RestPad/Prompt".get_global_rect().has_point(point):
			point = $"../RestPad".global_position
	agent.target_position = point
	marker.position = point
	marker.show()
	walking = true


func can_sprint() -> bool:
	return game.current_phase >= 2 and not game.game_finished


func _input(event: InputEvent) -> void:
	if game.run_state.menu_blocks_input(event):
		return
	if can_sprint() and event is InputEventKey and event.keycode == KEY_SHIFT and event.pressed and not event.echo and cooldown <= 0:
		buffered = 0.3
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var point: Vector2 = get_canvas_transform().affine_inverse() * event.position
		if point.y >= 72 and Rect2(0,0,1280,720).has_point(point):
			walk_to(point)
		return
	if not event.is_action_pressed("discard") or held_item.is_empty(): return
	var discarded := held_item
	held_item = ""
	get_viewport().set_input_as_handled()
	$"../HandLabel".text = "手持：空"
	$"../WorkshopFloor".spill(global_position)

	# 更新进料口提示
	if $"../MilkSource".player_near:
		$"../MilkSource/Prompt".text = (
			"[E] 获取原奶" if held_item == ""
			else "手中已有物品"
		)

	# 更新交付窗口提示
	if $"../DeliveryWindow".player_near:
		$"../DeliveryWindow".update_prompt()

	# 更新机器提示
	for machine in get_tree().get_nodes_in_group("machines"):
		if machine.player_near:
			machine.update_prompt()
	item_discarded.emit(discarded)
