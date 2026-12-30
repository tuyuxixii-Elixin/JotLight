extends Area2D

@onready var prompt: Label = $Prompt
@onready var player = $"../Player"
@onready var hand_label: Label = $"../HandLabel"

var player_near: bool = false

const UI = preload("res://scripts/game_ui.gd")
var badge: TextureRect

func _ready() -> void:
	badge = UI.image(self,"station_source",Rect2(prompt.position+Vector2(3,0),Vector2(154,43)))
	prompt.hide()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node2D) -> void:
	if body == player:
		player_near = true
		badge.hide()
		prompt.show()

		if player.held_item == "":
			prompt.text = "[E] 获取原奶"
		else:
			prompt.text = "手中已有物品"

func _on_body_exited(body: Node2D) -> void:
	if body == player:
		player_near = false
		badge.show()
		prompt.hide()
		prompt.text = "进料口"

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact"):
		if player_near and player.held_item == "":
			player.held_item = "原奶"
			$"../GameManager".workshop_sounds.action("07_milk")
			hand_label.text = "手持：原奶"
			prompt.text = "已获取原奶"
