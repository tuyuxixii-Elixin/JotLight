extends Area2D

@onready var player = $"../Player"
@onready var hand_label: Label = $"../HandLabel"
@onready var prompt: Label = $Prompt
@onready var order_manager = $"../OrderManager"
@onready var game = $"../GameManager"

var player_near: bool = false
var delivered_count: int = 0


const UI = preload("res://scripts/game_ui.gd")
var badge: TextureRect
var prompt_top: float
var signal_lamp := Label.new()

func _ready() -> void:
	prompt_top = prompt.position.y
	badge = UI.image(self,"station_delivery",Rect2(prompt.position+Vector2(19,-4),Vector2(142,40)))
	signal_lamp.name = "GateStatus"
	add_child(signal_lamp)
	UI.ink(signal_lamp, Rect2(-72, 92, 144, 32), 18)
	var lamp := StyleBoxFlat.new()
	lamp.bg_color = Color("111f1efa")
	lamp.set_border_width_all(2)
	lamp.set_corner_radius_all(6)
	signal_lamp.add_theme_stylebox_override("normal", lamp)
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
		if player_near:
			deliver_item()


func deliver_item() -> void:
	if not game.phase_running and not game.practicing:
		return
	if game.acceptance_paused():
		prompt.text = "暂停验收"
		game.show_feedback("拒收 · 先将皮质醇降到 60 以下")
		return
	if player.held_item == "":
		prompt.text = "你手中没有物品"
		return

	if player.held_item == "原奶":
		prompt.text = "请先加工原奶"
		return

	if game.practicing and order_manager.orders.is_empty():
		prompt.text = "暂无订单"
		return

	var success = order_manager.complete_order(player.held_item)

	# 无论交付正确与否，都收走牛奶
	player.held_item = ""
	hand_label.text = "手持：空"
	if success:
		game.workshop_sounds.play_effect("delivery")

	if game.practicing:
		if success:
			prompt.text = "练习交付成功"
			game.practice_overlay.delivered_order()
		else:
			prompt.text = "练习单需要\n" + order_manager.orders[0].product
		return

	if success:
		delivered_count += 1
		game.reward_delivery()
		prompt.text = "交付成功！\n已交付 %d 瓶" % game.level_delivered
		game.change_cortisol(3)
	else:
		game.violations.wrong += 1
		game.show_feedback("无匹配订单  ·  皮质醇 +10")
		prompt.text = "无匹配订单\n牛奶已没收"
		game.change_cortisol(10)


func update_prompt() -> void:
	signal_lamp.visible = game.current_phase == 3 and game.phase_running
	var locked: bool = game.acceptance_paused()
	signal_lamp.text = "● 暂停验收" if locked else "● 正常验收"
	var tint := Color("ff8071" if locked else "8dea9c")
	signal_lamp.add_theme_color_override("font_color", tint)
	signal_lamp.get_theme_stylebox("normal").border_color = tint
	badge.visible = not player_near
	prompt.position.y = prompt_top if player_near else prompt_top + 26.0
	if player_near:
		if locked:
			prompt.text = "请先空手休息"
		elif player.held_item == "":
			prompt.text = "需要成品牛奶"
		elif player.held_item == "原奶":
			prompt.text = "请先加工原奶"
		else:
			prompt.text = "[E] 交付牛奶"
	else:
		prompt.text = "已交付 %d 瓶" % game.level_delivered
