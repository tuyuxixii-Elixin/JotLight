extends Node
const UI = preload("res://scripts/game_ui.gd")
const ORDER_ARRIVAL_SOUND := preload("res://assets/workshop/sfx/jotlight/13_order_in.wav")

@onready var order_container: HBoxContainer = $"../HUD/OrderContainer"
@onready var order_template: ColorRect = $"../HUD/OrderContainer/OrderPanel"

const DURATIONS := [30.0, 22.0, 16.0]
# 保留尾单生产时间。队列满或暂停验收时，待发订单等到下一次开放。
const ORDER_GAPS := [
	[11.0, 11.0, 11.0, 11.0, 11.0, 11.0, 11.0],
	[0.0, 10.5, 10.5, 10.5, 10.5, 10.5, 10.5, 10.5, 10.5, 10.5, 10.5],
	[6.0, 6.0, 8.0, 8.0, 8.0, 8.0, 8.0, 8.0, 8.0, 8.0, 8.0, 8.0, 8.0, 8.0, 8.0, 8.0, 8.0],
]
const ARRIVAL_SPACING := 0.12
const PRACTICE_PRODUCTS: Array[String] = ["原味牛奶", "鸡蛋牛奶"]
const ADVANCED_PRODUCTS: Array[String] = ["香蕉牛奶", "巧克力牛奶"]
var capacity := 0
var order_duration := 30.0

var orders: Array = []
var order_id: int = 0
var rhythm := false
var delay := 0.0
var arrival_cue := AudioStreamPlayer.new()
var pending_arrival_cue := false
var arrival_cooldown := 0.0
var practice_order := false
var next_order_notice: Label


func enable_rhythm():
	rhythm = true

var failed_count: int = 0
var level_failed: int = 0
var products: Array[String] = []

func _ready() -> void:
	order_template.hide()
	arrival_cue.stream = ORDER_ARRIVAL_SOUND
	arrival_cue.volume_db = -8.0
	add_child(arrival_cue)
	next_order_notice = Label.new()
	next_order_notice.name = "NextOrderNotice"
	next_order_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	order_container.get_parent().add_child(next_order_notice)
	UI.ink(next_order_notice, Rect2(550, 18, 180, 34), 17)
	next_order_notice.add_theme_color_override("font_color", Color("ffe7aa"))
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("122723ed")
	frame.border_color = Color("bd9a60")
	frame.set_border_width_all(1)
	frame.set_corner_radius_all(5)
	next_order_notice.add_theme_stylebox_override("normal", frame)
	next_order_notice.hide()


func _process(delta: float) -> void:
	arrival_cooldown = maxf(0.0, arrival_cooldown - delta)
	if pending_arrival_cue and arrival_cooldown <= 0.0:
		pending_arrival_cue = false
		arrival_cooldown = ORDER_ARRIVAL_SOUND.get_length()
		# 静音测试和离屏录制仍处理提示时序，不启动音频流。
		if AudioServer.get_driver_name().to_lower() != "dummy":
			arrival_cue.play()


# 换关时重置本关队列及派单顺序，最终结局仍可读取累计统计。
func configure_phase(phase: int) -> void:
	clear_orders()
	capacity = phase
	order_id = 0
	level_failed = 0
	products.clear()
	# 后两关订单同排显示，给上方机器的铜盖留出空间。
	order_container.scale = Vector2.ONE if phase == 1 else Vector2(0.75, 0.75)
	# 第一轮的大票放在原味机右侧，后两轮的票据按实际槽位宽度居中。
	order_container.size = Vector2(260 * capacity + 44 * (capacity - 1), 72)
	order_container.position = Vector2(711, 5) if phase == 1 else Vector2(640 - order_container.size.x * 0.375, 0)
	# 后两关相邻卡面落地放大时仍留出间距。
	order_container.add_theme_constant_override("separation", 44)
	if phase == 2:
		products.assign(ADVANCED_PRODUCTS)
	elif phase == 3:
		products.append("红枣牛奶")
	order_duration = DURATIONS[phase - 1]


func order_limit() -> int:
	return ORDER_GAPS[capacity - 1].size() + 1


func fill_orders() -> void:
	if $"../GameManager".acceptance_paused() or $"../GameManager".level_time_left() <= 0.0:
		return
	var gaps: Array = ORDER_GAPS[capacity - 1]
	var entry_delay := 0.0
	while delay <= 0.0 and orders.size() < capacity and order_id < order_limit():
		create_order("", entry_delay)
		if order_id <= gaps.size():
			delay = gaps[order_id - 1]
		entry_delay += ARRIVAL_SPACING


func has_order_for(product: String) -> bool:
	for order in orders:
		if order.product == product:
			return true
	return false


func clear_orders() -> void:
	for order in orders:
		var panel: Control = order.panel
		panel.hide()
		panel.queue_free()
	orders.clear()
	arrival_cue.stop()
	delay = 0.0
	pending_arrival_cue = false
	arrival_cooldown = 0.0
	practice_order = false
	next_order_notice.hide()


func set_practice_product(product: String) -> void:
	clear_orders()
	if not product.is_empty():
		practice_order = true
		create_order(product)


func tick(delta: float) -> void:
	delay = maxf(0,delay-delta)
	for i in range(orders.size() - 1, -1, -1):
		var order = orders[i]

		order["time_left"] -= delta

		if order["time_left"] <= 0:
			fail_order(i)
			if not $"../GameManager".phase_running:
				return
		else:
			update_order_display(order)
	fill_orders()
	update_next_order_notice()


func update_next_order_notice() -> void:
	var time_left: float = $"../GameManager".level_time_left()
	var all_issued := order_id == order_limit()
	next_order_notice.visible = not $"../GameManager".acceptance_paused() and orders.is_empty() and (all_issued or (delay > 0.0 and delay < time_left))
	if next_order_notice.visible:
		next_order_notice.text = "本关订单已派完" if all_issued else "下一单  ·  %d 秒" % ceili(delay)


func queue_snapshot() -> Dictionary:
	var pending := []
	for order in orders:
		pending.append({"id": order.id, "product": order.product, "time_left": order.time_left})
	return {
		"pending": pending, "order_id": order_id, "delay": delay, "products": products.duplicate(),
		"failed": failed_count, "level_failed": level_failed,
	}


func restore_queue(data: Dictionary, running: bool) -> void:
	failed_count = int(data.get("failed", 0))
	level_failed = int(data.get("level_failed", 0))
	if not running:
		return
	clear_orders()
	order_id = clampi(int(data.get("order_id", 0)), 0, order_limit())
	delay = maxf(float(data.get("delay", 0)), 0)
	if data.has("products"):
		products.clear()
		for product in data.products:
			if available_product(product):
				products.append(product)
	for saved in data.get("pending", []):
		if orders.size() >= capacity:
			break
		if not available_product(saved.product):
			continue
		# 复用订单绘制，但不消耗下一张口味牌，也不重复播放新订单动效。
		create_order(saved.product, 0.0, true)
		var order: Dictionary = orders.back()
		order.id = int(saved.id)
		order.time_left = clampf(float(saved.time_left), 0.0, order_duration)
		update_order_display(order)
	update_next_order_notice()


func create_order(practice_product := "", entry_delay := 0.0, restoring := false) -> void:
	if orders.size() >= capacity: return
	if practice_product.is_empty():
		if order_id >= order_limit():
			return
		order_id += 1

	var panel = order_template.duplicate()
	order_container.add_child(panel)
	panel.show()

	var face := Control.new()
	face.name = "CardFace"
	face.size = Vector2(260, 72)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(face)
	var label: Label = panel.get_node("OrderLabel")
	label.reparent(face, false)

	var order = {
		"id": order_id,
		"product": next_product() if practice_product.is_empty() else practice_product,
		"time_left": order_duration,
		"panel": panel,
		"label": label
	}

	panel.color = Color.TRANSPARENT
	var flavor: String = UI.FLAVORS[order.product.trim_suffix("牛奶")]
	UI.image(face,"order_"+flavor,Rect2(0,0,260,72),true)
	UI.number(label, Rect2(190, 22, 40, 40), 24)
	order["limit"] = order_duration
	order["track"] = UI.image(face,"fill_inner_green",Rect2(46,60,206,6))
	order["track"].texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	orders.append(order)

	update_order_display(order)
	if practice_order:
		label.text = "—"
		order.track.hide()
		add_order_tag(face, "练习单", false)
	elif not restoring:
		animate_arrival(face, order_id == 1, entry_delay)


func animate_arrival(face: Control, first_official: bool, entry_delay: float) -> void:
	# 固定卡槽，只动画卡面。成批出单时错开落下。
	face.position.y = -100.0
	face.pivot_offset = face.size * 0.5
	face.scale = Vector2(0.88, 0.88)
	face.modulate.a = 0.0
	face.z_index = 1

	var highlight := Panel.new()
	highlight.name = "ArrivalHighlight"
	highlight.position = Vector2(-3, -3)
	highlight.size = face.size + Vector2(6, 6)
	highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rim := StyleBoxFlat.new()
	rim.bg_color = Color.TRANSPARENT
	rim.border_color = Color("ffd87b")
	rim.set_border_width_all(3)
	rim.set_corner_radius_all(7)
	rim.shadow_color = Color("ffc972b0")
	rim.shadow_size = 7
	highlight.add_theme_stylebox_override("panel", rim)
	face.add_child(highlight)
	face.move_child(highlight, 0)
	var tag := add_order_tag(face, "正式第 1 单" if first_official else "新订单", first_official)

	var arrival := face.create_tween()
	if entry_delay > 0.0:
		arrival.tween_interval(entry_delay)
	arrival.tween_property(face, "position:y", 8.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	arrival.parallel().tween_property(face, "scale", Vector2(1.16, 1.16), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	arrival.parallel().tween_property(face, "modulate:a", 1.0, 0.17)
	arrival.tween_property(face, "position:y", 0.0, 0.31).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	arrival.parallel().tween_property(face, "scale", Vector2.ONE, 0.31).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	arrival.tween_callback(face.set_z_index.bind(0))

	var flash := face.create_tween().set_parallel()
	flash.tween_property(highlight, "modulate:a", 0.0, 0.45).set_delay(entry_delay + 0.37)
	flash.tween_property(tag, "modulate:a", 0.0, 0.25).set_delay(entry_delay + (2.8 if first_official else 1.45))
	flash.chain().tween_callback(highlight.queue_free)
	flash.tween_callback(tag.queue_free)
	pending_arrival_cue = true


func add_order_tag(face: Control, caption: String, first_official: bool) -> Label:
	var tag := Label.new()
	tag.name = "NewOrderTag"
	tag.text = caption
	face.add_child(tag)
	var bounds := Rect2(73, 0, 114, 23) if first_official else Rect2(96, 0, 68, 21)
	UI.ink(tag, bounds, 15 if first_official else 13)
	tag.add_theme_color_override("font_color", Color("322416"))
	var brass := StyleBoxFlat.new()
	brass.bg_color = Color("ffd476")
	brass.border_color = Color("694a28")
	brass.set_border_width_all(1)
	brass.set_corner_radius_all(4)
	tag.add_theme_stylebox_override("normal", brass)

	return tag


func update_order_display(order: Dictionary) -> void:
	var seconds = int(ceil(order["time_left"]))

	if order.get("seconds",-1) != seconds:
		order.seconds = seconds
		order.label.text = str(seconds)
		order.label.add_theme_color_override("font_color",Color("b02019" if seconds<=5 else ("ab5019" if seconds<=10 else "352419")))
		order.track.texture = UI.tex("fill_inner_"+("red" if seconds<=5 else ("orange" if seconds<=10 else "green")))
	order.track.size.x = 206 * clampf(order.time_left / order.limit,0.0,1.0)


func fail_order(index: int) -> void:
	var order = orders[index]

	failed_count += 1
	level_failed += 1

	print("订单%d 超时，累计失败%d单" % [
		order["id"],
		failed_count
	])

	order["panel"].hide()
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
	if practice_order:
		return true

	var finished_order = orders[target_index]

	print("订单%d 交付成功" % finished_order["id"])

	finished_order["panel"].hide()
	finished_order["panel"].queue_free()
	orders.remove_at(target_index)
	update_next_order_notice()

	return true


func available_product(product: String) -> bool:
	return product in PRACTICE_PRODUCTS or (capacity >= 2 and product in ADVANCED_PRODUCTS) or (capacity >= 3 and product == "红枣牛奶")


# 优先派发本轮新增口味，后续从已开放的设备中抽取。
func next_product() -> String:
	if capacity == 1 and order_id <= PRACTICE_PRODUCTS.size():
		return PRACTICE_PRODUCTS[order_id - 1]
	if products.is_empty():
		products.assign(PRACTICE_PRODUCTS)
		if capacity >= 2:
			products.append_array(ADVANCED_PRODUCTS)
		if capacity >= 3:
			products.append("红枣牛奶")
		products.shuffle()
	return products.pop_front()
