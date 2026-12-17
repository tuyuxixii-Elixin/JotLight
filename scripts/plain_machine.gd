extends Area2D

@onready var player = $"../Player"
@onready var hand_label: Label = $"../HandLabel"
@onready var prompt: Label = $Prompt

var player_near: bool = false
var has_milk: bool = false
var is_finished: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	$ProcessTimer.timeout.connect(_on_processing_finished)
	$PickupTimer.timeout.connect(_on_overload)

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

	if not player_near:
		return

	# 放入原奶
	if not has_milk and player.held_item == "原奶":
		has_milk = true
		player.held_item = ""
		hand_label.text = "手持：空"
		$MachineVisual.color = Color("#D5A34C")
		$ProcessTimer.start()
		update_prompt()

	# 取出成品
	elif is_finished and player.held_item == "":
		$PickupTimer.stop()
		player.held_item = "原味牛奶"
		hand_label.text = "手持：原味牛奶"
		reset_machine()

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
	$MachineVisual.color = Color("#C65353")
	prompt.text = "！过载\n已清台"

	await get_tree().create_timer(1.0).timeout

	if not has_milk:
		reset_machine()

# 恢复空闲
func reset_machine() -> void:
	has_milk = false
	is_finished = false
	$MachineVisual.color = Color("#D8C7A3")
	update_prompt()

# 更新机器提示
func update_prompt() -> void:
	if is_finished:
		if player_near and player.held_item == "":
			prompt.text = "✓ 已完成\n[E] 取出"
		else:
			prompt.text = "✓ 已完成\n请及时取走"
	elif has_milk:
		prompt.text = "原味机\n加工中"
	elif player_near:
		if player.held_item == "原奶":
			prompt.text = "[E] 放入原奶"
		else:
			prompt.text = "需要原奶"
	else:
		prompt.text = "原味机"
