extends Area2D

@onready var player = $"../Player"
@onready var hand_label: Label = $"../HandLabel"
@onready var prompt: Label = $Prompt

var player_near: bool = false
var delivered_count: int = 0

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	update_prompt()

func _on_body_entered(body: Node2D) -> void:
	if body == player:
		player_near = true
		update_prompt()

func _on_body_exited(body: Node2D) -> void:
	if body == player:
		player_near = false
		update_prompt()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		if player_near and player.held_item == "原味牛奶":
			player.held_item = ""
			hand_label.text = "手持：空"
			delivered_count += 1
			prompt.text = "交付成功！\n已交付 %d 瓶" % delivered_count

func update_prompt() -> void:
	if player_near:
		if player.held_item == "原味牛奶":
			prompt.text = "[E] 交付牛奶"
		elif player.held_item == "原奶":
			prompt.text = "请先加工原奶"
		else:
			prompt.text = "需要成品牛奶"
	else:
		prompt.text = "交付窗口\n已交付 %d 瓶" % delivered_count
