extends Node

@onready var spawn_timer: Timer = $SpawnTimer
@onready var order_container: HBoxContainer = $"../HUD/OrderContainer"
@onready var order_template: ColorRect = $"../HUD/OrderContainer/OrderPanel"

@export var order_duration: float = 30.0
@export var spawn_interval: float = 15.0

var orders: Array = []
var order_id: int = 0
var failed_count: int = 0
var products: Array[String] = []

func _ready() -> void:
	order_template.hide()

	spawn_timer.timeout.connect(_on_spawn_timer_timeout)

	create_order()
	spawn_timer.start(spawn_interval)


func _process(delta: float) -> void:
	for i in range(orders.size() - 1, -1, -1):
		var order = orders[i]

		order["time_left"] -= delta

		if order["time_left"] <= 0:
			fail_order(i)
			if not can_process():
				return
		else:
			update_order_display(order)


func create_order() -> void:
	order_id += 1

	var panel = order_template.duplicate()
	order_container.add_child(panel)
	panel.show()

	var label = panel.get_node("OrderLabel")

	var order = {
		"id": order_id,
		"product": next_product(),
		"time_left": order_duration,
		"panel": panel,
		"label": label
	}

	orders.append(order)

	update_order_display(order)


func update_order_display(order: Dictionary) -> void:
	var seconds = int(ceil(order["time_left"]))

	order["label"].text = "订单%d  %s ×1\n剩余 %d 秒" % [
		order["id"],
		order["product"],
		seconds
	]

	if seconds <= 5:
		order["panel"].color = Color("#A33A3A")
	elif seconds <= 10:
		order["panel"].color = Color("#A87532")
	else:
		order["panel"].color = Color("#263545")


func fail_order(index: int) -> void:
	var order = orders[index]

	failed_count += 1

	print("订单%d 超时，累计失败%d单" % [
		order["id"],
		failed_count
	])

	order["panel"].queue_free()
	orders.remove_at(index)
	$"../GameManager".change_cortisol(10)


func complete_order(product: String) -> bool:
	var target_index: int = -1
	var shortest_time: float = INF

	for i in range(orders.size()):
		var order = orders[i]

		if order["product"] == product:
			if order["time_left"] < shortest_time:
				shortest_time = order["time_left"]
				target_index = i

	if target_index == -1:
		return false

	var finished_order = orders[target_index]

	print("订单%d 交付成功" % finished_order["id"])

	finished_order["panel"].queue_free()
	orders.remove_at(target_index)

	return true


func _on_spawn_timer_timeout() -> void:
	create_order()
	spawn_timer.start(spawn_interval)

# 随机生成订单产品
func next_product() -> String:
	if products.is_empty():
		products.assign([
			"原味牛奶",
			"红枣牛奶",
			"巧克力牛奶",
			"香蕉牛奶",
            "鸡蛋牛奶"
		])

		# 随机打乱顺序
		products.shuffle()

		# 第一张订单固定为原味牛奶
		if order_id == 1:
			products.erase("原味牛奶")
			return "原味牛奶"

	# 抽取一个产品
	return products.pop_back()
