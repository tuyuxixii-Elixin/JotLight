extends Area2D
const UI = preload("res://scripts/game_ui.gd")

@onready var player = $"../Player"
@onready var game_manager = $"../GameManager"
@onready var bar: ProgressBar = $RestBar
@onready var timer: Timer = $RestTimer
@onready var prompt: Label = $Prompt

const MATTRESS := preload("res://assets/cast/mattress.png")
var mat_texture: Texture2D = MATTRESS
var sign: TextureRect
var player_near := false
var completed := false
const RECOVERY := 15


func _ready() -> void:
	$Mat.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	$Mat.draw.connect(draw_rest_mat)
	sign = UI.image($Mat,"station_rest",Rect2(11,36,178,50))
	UI.image($Mat,"rest_track",Rect2(-8,118,216,35))
	bar.position = Vector2(-82,71)
	bar.size = Vector2(164,10)
	bar.add_theme_stylebox_override("background",StyleBoxEmpty.new())
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	timer.timeout.connect(_on_rest_finished)

	bar.max_value = timer.wait_time
	bar.value = 0


func set_mat_texture(texture: Texture2D) -> void:
	mat_texture = texture
	$Mat.queue_redraw()


func draw_rest_mat():
	var mat: ColorRect = $Mat
	# 床垫原图为竖向，旋转铺入原有休息区，碰撞范围保持不变。
	mat.draw_set_transform(Vector2(100,60),-PI/2.0)
	mat.draw_texture_rect(mat_texture,Rect2(-58,-104,116,208),false)
	mat.draw_set_transform(Vector2.ZERO)


func _process(_delta: float) -> void:
	if game_manager.game_finished:
		cancel_rest()
		return

	if not player_near:
		return

	if game_manager.practicing:
		var lesson = game_manager.practice_overlay
		if lesson.step != lesson.Step.REST:
			cancel_rest()
			match lesson.step:
				lesson.Step.SPRINT: prompt.text = "先完成冲刺练习"
				lesson.Step.DISCARD: prompt.text = "先到进料口取原奶"
				_: prompt.text = "先交付练习单"
			return

	if not Input.is_action_pressed("rest"):
		cancel_rest()
		prompt.text = "长按空格 5 秒 · 皮质醇 −%d" % RECOVERY
		return

	if timer.is_stopped():
		timer.start()

	bar.value = timer.wait_time - timer.time_left
	if completed:
		prompt.text = "已休息 · 下次恢复 %.1f 秒" % timer.time_left
	else:
		prompt.text = "休息中…… %.1f 秒" % timer.time_left


func cancel_rest() -> void:
	timer.stop()
	bar.value = 0
	completed = false


func _on_body_entered(body: Node2D) -> void:
	if body == player:
		player_near = true
		sign.hide()


func _on_body_exited(body: Node2D) -> void:
	if body == player:
		player_near = false
		sign.show()
		cancel_rest()
		prompt.text = "站上休息垫 · 长按空格 5 秒"


func _on_rest_finished() -> void:
	if not player_near or game_manager.game_finished:
		return

	if not Input.is_action_pressed("rest"):
		cancel_rest()
		return

	if game_manager.practicing:
		var lesson = game_manager.practice_overlay
		if lesson.step == lesson.Step.REST:
			completed = true
			bar.value = bar.max_value
			prompt.text = "休息练习完成"
			lesson.finish()
		return

	var before: int = game_manager.cortisol
	game_manager.change_cortisol(-RECOVERY)
	$"../HUD/PhaseBroadcast".first_rest()

	completed = true
	bar.value = bar.max_value
	prompt.text = "皮质醇 −%d" % (before - game_manager.cortisol)
