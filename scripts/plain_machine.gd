extends Area2D

# 机器配置
@export_enum("原味", "红枣", "巧克力", "鸡蛋", "香蕉")
var flavor: String = "原味"
@export_enum("下方", "上方", "左侧", "右侧")
var machine_side: String = "下方"

@export var machine_color: Color = Color("#D8C7A3")
@export var process_time: float = 4.0
@export var pickup_time: float = 3.0

# 获取节点
@onready var player = $"../Player"
@onready var hand_label: Label = $"../HandLabel"
@onready var prompt: Label = $Prompt

# 机器状态
var player_near: bool = false
var has_milk: bool = false
var is_finished: bool = false
var overloaded: bool = false


func _ready() -> void:
	add_to_group("machines")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

	$ProcessTimer.timeout.connect(_on_processing_finished)
	$PickupTimer.timeout.connect(_on_overload)

	$ProcessTimer.wait_time = process_time
	$PickupTimer.wait_time = pickup_time

	update_machine_position()

	reset_machine()


func _on_body_entered(body: Node2D) -> void:
	if body == player:
		player_near = true
		update_prompt()


func _on_body_exited(body: Node2D) -> void:
	if body == player:
		player_near = false
		update_prompt()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact"):
		return

	if not player_near or overloaded:
		return

	# 放入原奶
	if not has_milk and player.held_item == "原奶":
		has_milk = true
		player.held_item = ""
		hand_label.text = "手持：空"

		$MachineVisual.color = Color("#D5A34C")
		$ProcessTimer.start()

		update_prompt()
		get_viewport().set_input_as_handled()

	# 取出成品
	elif is_finished and player.held_item == "":
		$PickupTimer.stop()

		player.held_item = flavor + "牛奶"
		hand_label.text = "手持：" + player.held_item

		reset_machine()
		get_viewport().set_input_as_handled()


# 加工完成
func _on_processing_finished() -> void:
	is_finished = true

	$MachineVisual.color = Color("#73B982")
	$PickupTimer.start()

	update_prompt()


# 超时过载
func _on_overload() -> void:
	has_milk = false
	is_finished = false
	overloaded = true

	$MachineVisual.color = Color("#C65353")

	update_prompt()

	# 机器过载增加皮质醇
	$"../GameManager".change_cortisol(10)

	await get_tree().create_timer(1.0).timeout

	if not can_process():
		return

	reset_machine()


# 恢复空闲
func reset_machine() -> void:
	has_milk = false
	is_finished = false
	overloaded = false

	$MachineVisual.color = machine_color

	update_prompt()


# 更新机器提示
func update_prompt() -> void:
	if overloaded:
		prompt.text = "！过载\n已清台"

	elif is_finished:
		if player_near and player.held_item == "":
			prompt.text = "✓ 已完成\n[E] 取出"
		else:
			prompt.text = "✓ 已完成\n请及时取走"

	elif has_milk:
		prompt.text = flavor + "机\n加工中"

	elif player_near:
		if player.held_item == "原奶":
			prompt.text = "[E] 放入原奶"
		else:
			prompt.text = flavor + "机\n需要原奶"

	else:
		prompt.text = flavor + "机"

# 根据机器方位调整外观
func update_machine_position() -> void:
	var offset: Vector2

	match machine_side:
		"下方":
			offset = Vector2(0, -82)

		"上方":
			offset = Vector2(0, 82)

		"左侧":
			offset = Vector2(100, -20)

		"右侧":
			offset = Vector2(-100, -20)

		_:
			offset = Vector2(0, -82)

	# 机器外观
	$MachineVisual.position = offset - $MachineVisual.size / 2

	# 文字提示
	prompt.position = offset - prompt.size / 2

	# 实体碰撞中心
	$MachineBody.position = offset
