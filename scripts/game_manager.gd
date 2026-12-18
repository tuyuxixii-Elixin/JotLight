extends Node

@onready var time_label: Label = $"../HUD/TimePanel/TimeLabel"
@onready var phase_label: Label = $"../HUD/TimePanel/PhaseLabel"
@onready var order_manager = $"../OrderManager"

@export var total_time: float = 160.0

var time_left: float
var current_phase: int = 0
var game_finished: bool = false

# 皮质醇系统
@export var ate_fodder: bool = false
var cortisol: int = 15

@onready var panel: ColorRect = $"../HUD/CortisolPanel"
@onready var bar: ProgressBar = panel.get_node("CortisolBar")
@onready var label: Label = panel.get_node("CortisolLabel")
@onready var fill: StyleBoxFlat = bar.get_theme_stylebox("fill").duplicate()
# 结算界面
@onready var result_panel = $"../HUD/ResultPanel"
@onready var result_card = result_panel.get_node("ResultCard")
@onready var result_title = result_card.get_node("ResultTitle")
@onready var success_label = result_card.get_node("SuccessLabel")
@onready var fail_label = result_card.get_node("FailLabel")
@onready var final_cortisol_label = result_card.get_node("FinalCortisolLabel")
@onready var restart_button = result_card.get_node("RestartButton")

# 评优系统
var score: int = 35
var triggered_levels: Array[int] = []

@onready var score_label = $"../HUD/ScoreLabel"
func _ready() -> void:
	time_left = total_time

	# 隐藏结算界面
	result_panel.hide()

	# 连接重新开始按钮
	restart_button.pressed.connect(_on_restart_pressed)

	bar.add_theme_stylebox_override("fill", fill)

	# 初始化皮质醇
	cortisol = 0 if ate_fodder else 15
	change_cortisol(0)

	update_phase()
	update_display()
	update_score()

func _process(delta: float) -> void:
	if game_finished:
		return
	var near_panel := panel.get_global_rect().grow(24).has_point($"../Player".global_position)
	panel.modulate.a = 0.25 if near_panel else 1.0
	time_left = maxf(time_left - delta, 0.0)

	if time_left <= 0:
		finish_game()
		return

	update_phase()
	update_display()


func update_phase() -> void:
	var new_phase: int

	if time_left > 110:
		new_phase = 1
	elif time_left > 45:
		new_phase = 2
	else:
		new_phase = 3

	if new_phase == current_phase:
		return

	current_phase = new_phase

	match current_phase:
		1:
			phase_label.text = "第一阶段"
			order_manager.order_duration = 30.0
			order_manager.spawn_interval = 15.0

		2:
			phase_label.text = "第二阶段"
			order_manager.order_duration = 22.0
			order_manager.spawn_interval = 12.0

		3:
			phase_label.text = "第三阶段"
			order_manager.order_duration = 16.0
			order_manager.spawn_interval = 8.0

	print("进入第%d阶段" % current_phase)


func update_display() -> void:
	time_label.text = "剩余时间：%d秒" % int(ceil(time_left))

	if time_left <= 10:
		time_label.modulate = Color("#FF5555")
	elif time_left <= 45:
		time_label.modulate = Color("#FFB347")
	else:
		time_label.modulate = Color.WHITE


func finish_game() -> void:
	if game_finished:
		return

	game_finished = true

	update_display()

	# 停止订单生成
	order_manager.spawn_timer.stop()

	# 停止玩家移动
	$"../Player".velocity = Vector2.ZERO

	# 停止所有生产活动
	var production_nodes = [
		$"../Player",
		$"../MilkSource",
		$"../DeliveryWindow",
		$"../RestPad",
		order_manager
	]

	production_nodes.append_array(
		get_tree().get_nodes_in_group("machines")
	)

	for node in production_nodes:
		node.process_mode = Node.PROCESS_MODE_DISABLED

	# 隐藏订单
	$"../HUD/OrderContainer".hide()

	# 判断结局
	if cortisol >= 100:
		result_title.text = "标本结局"
		result_title.modulate = Color("#FF6666")
		phase_label.text = "标本结局"
	else:
		result_title.text = "本日考核结束"
		phase_label.text = "考核结束"

	# 更新结算数据
	success_label.text = "成功交付：%d 单" % $"../DeliveryWindow".delivered_count

	fail_label.text = "失败订单：%d 单" % order_manager.failed_count

	final_cortisol_label.text = "最终皮质醇：%d / 100" % cortisol

	# 显示结算界面
	result_card.get_node("FinalScoreLabel").text = "最终评优分：%d" % score
	result_panel.show()
	var broadcast = result_card.get_node("BroadcastLabel")

	if cortisol >= 100:
		broadcast.text = "059，已转入标本处理程序。"
	else:
		broadcast.text = "059，本日牛奶评分：59.00。"
	# 重新开始游戏
func _on_restart_pressed() -> void:
	get_tree().reload_current_scene()


# 统一管理皮质醇变化
func change_cortisol(amount: int) -> void:
	if game_finished:
		return

	cortisol = clampi(cortisol + amount, 0, 100)
	check_score_penalty()
	label.text = "皮质醇：%d / 100" % cortisol
	bar.value = cortisol

	if cortisol <= 30:
		fill.bg_color = Color("#55B98A")

	elif cortisol <= 60:
		fill.bg_color = Color("#EAC54E")

	elif cortisol <= 80:
		fill.bg_color = Color("#EF8C35")

	elif cortisol < 100:
		fill.bg_color = Color("#E44D4D")

	else:
		fill.bg_color = Color("#A52735")
		finish_game()
# 更新评优分数
func update_score() -> void:
	score_label.text = "评优分：%d" % score


# 成功交付奖励
func reward_delivery() -> void:
	if game_finished:
		return

	score += 5
	update_score()


# 皮质醇超标扣分
func check_score_penalty() -> void:
	for level in [60, 80, 100]:
		if cortisol >= level and level not in triggered_levels:
			triggered_levels.append(level)
			score = maxi(score - 10, 0)
			update_score()
