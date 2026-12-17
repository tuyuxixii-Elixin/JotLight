extends Area2D

@onready var prompt: Label = $Prompt
@onready var player = $"../Player"
@onready var hand_label: Label = $"../HandLabel"

var player_near: bool = false

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node2D) -> void:
	if body == player:
		player_near = true

		if player.held_item == "":
			prompt.text = "[E] 获取原奶"
		else:
			prompt.text = "手中已有物品"

func _on_body_exited(body: Node2D) -> void:
	if body == player:
		player_near = false
		prompt.text = "进料口"

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		if player_near and player.held_item == "":
			player.held_item = "原奶"
			hand_label.text = "手持：原奶"
			prompt.text = "已获取原奶"
