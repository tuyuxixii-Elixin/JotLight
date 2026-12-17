extends CharacterBody2D

@export var speed: float = 240.0

var held_item: String = ""

func _physics_process(_delta: float) -> void:
	var x = Input.get_axis("move_left", "move_right")
	var y = Input.get_axis("move_up", "move_down")

	if x != 0:
		y = 0

	velocity = Vector2(x, y) * speed
	move_and_slide()
