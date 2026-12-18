extends CharacterBody2D

@export var speed: float = 320.0

var held_item: String = ""

# 拾取范围
const PICKUP_RANGE := 36.0

# 地面物品清单
var drops: Array[Dictionary] = []


# 玩家移动
func _physics_process(_delta: float) -> void:
	var x = Input.get_axis("move_left", "move_right")
	var y = Input.get_axis("move_up", "move_down")

	if x != 0:
		y = 0

	velocity = Vector2(x, y) * speed
	move_and_slide()


# 寻找距离最近的物品
func nearest_drop() -> int:
	var best := -1
	var distance := PICKUP_RANGE

	for i in range(drops.size()):
		var d := global_position.distance_to(drops[i]["pos"])

		if d <= distance:
			best = i
			distance = d

	return best


# 更新地面物品提示
func _process(_delta: float) -> void:
	var near := nearest_drop() if held_item == "" else -1

	for i in range(drops.size()):
		var label: Label = drops[i]["label"]

		label.visible = true

		if i == near:
			label.text = "[E] 捡回 " + drops[i]["item"]
		else:
			label.text = "◇ " + drops[i]["item"]

		label.reset_size()

		var pos: Vector2 = drops[i]["pos"]
		var corner := pos - label.size / 2

		label.global_position = corner.clamp(
			Vector2.ZERO,
			Vector2(1280, 720) - label.size
		)


# 处理放下与拾取
func _input(event: InputEvent) -> void:

	# Q 放下物品
	if event.is_action_pressed("discard") and held_item != "":
		if nearest_drop() != -1:
			return

		var label := Label.new()

		label.text = "◇ " + held_item
		label.visible = false
		label.z_index = 5
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE

		label.add_theme_color_override(
			"font_outline_color", Color.BLACK
		)

		label.add_theme_constant_override(
			"outline_size", 5
		)

		get_parent().add_child(label)

		drops.append({
			"pos": global_position,
			"label": label,
			"item": held_item
		})

		held_item = ""

	# E 捡起物品
	elif event.is_action_pressed("interact") and held_item == "":
		var i := nearest_drop()

		if i == -1:
			return

		held_item = drops[i]["item"]

		drops[i]["label"].queue_free()
		drops.remove_at(i)

	else:
		return

	# 防止一次按键触发多个交互
	get_viewport().set_input_as_handled()

	# 更新手持物品显示
	$"../HandLabel".text = "手持：" + (
		"空" if held_item == "" else held_item
	)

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
