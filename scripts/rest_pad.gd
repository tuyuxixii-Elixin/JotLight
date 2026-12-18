extends Area2D

@onready var player = $"../Player"
@onready var game_manager = $"../GameManager"
@onready var bar: ProgressBar = $RestBar
@onready var timer: Timer = $RestTimer
@onready var prompt: Label = $Prompt

var player_near := false
var completed := false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	timer.timeout.connect(_on_rest_finished)

	bar.max_value = timer.wait_time
	bar.value = 0


func _process(_delta: float) -> void:
	if game_manager.game_finished:
		cancel_rest()
		return

	if not player_near:
		return

	if player.held_item != "":
		cancel_rest()
		prompt.text = "请先按 Q 放下物品"
		return

	if not Input.is_action_pressed("rest"):
		cancel_rest()
		completed = false
		prompt.text = "长按空格休息 5 秒"
		return

	if completed:
		return

	if timer.is_stopped():
		timer.start()

	bar.value = timer.wait_time - timer.time_left
	prompt.text = "休息中…… %.1f 秒" % timer.time_left


func cancel_rest() -> void:
	timer.stop()
	bar.value = 0


func _on_body_entered(body: Node2D) -> void:
	if body == player:
		player_near = true


func _on_body_exited(body: Node2D) -> void:
	if body == player:
		player_near = false
		completed = false
		cancel_rest()
		prompt.text = "空手站上垫子 · 长按空格5秒"


func _on_rest_finished() -> void:
	if not player_near or game_manager.game_finished:
		return

	if player.held_item != "" or not Input.is_action_pressed("rest"):
		cancel_rest()
		return

	game_manager.change_cortisol(-15)

	completed = true
	bar.value = bar.max_value
	prompt.text = "休息完成！松开空格"
