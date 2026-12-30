extends SceneTree

# Godot --write-movie records this walkthrough using the production scene and input actions.
const UI = preload("res://scripts/game_ui.gd")
const FPS := 30

var room: Node2D
var player
var heading: Label
var note: Label
var key_row: HBoxContainer
var spotlight: Node2D
var click_at := Vector2.ZERO
var click_alpha := 0.0


func _initialize() -> void:
	record.call_deferred()


func frames(count: int) -> void:
	for i in count:
		await process_frame


func seconds(duration: float) -> void:
	await frames(roundi(duration * FPS))


func label_on(panel: Control, position_rect: Rect2, font_size: int, tint: Color) -> Label:
	var label := Label.new()
	panel.add_child(label)
	UI.ink(label, position_rect, font_size)
	label.add_theme_color_override("font_color", tint)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return label


func add_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	room.add_child(layer)
	var panel := Panel.new()
	panel.position = Vector2(12, 452)
	panel.size = Vector2(310, 248)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("0e1f1bf7")
	style.border_color = Color("bf9e69")
	style.set_border_width_all(2)
	style.set_corner_radius_all(9)
	panel.add_theme_stylebox_override("panel", style)
	layer.add_child(panel)
	heading = label_on(panel, Rect2(16, 13, 278, 32), 23, Color("ffdd9b"))
	note = label_on(panel, Rect2(16, 97, 278, 127), 20, Color("f6e8cf"))
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	key_row = HBoxContainer.new()
	key_row.position = Vector2(16, 54)
	panel.add_child(key_row)
	spotlight = Node2D.new()
	layer.add_child(spotlight)
	spotlight.draw.connect(paint_click)


func explain(title: String, keys: Array[String], words: String) -> void:
	heading.text = title
	note.text = words
	for child in key_row.get_children():
		key_row.remove_child(child)
		child.queue_free()
	for key in keys:
		var cap := Label.new()
		cap.text = key
		cap.custom_minimum_size = Vector2(maxf(38.0, 21.0 + key.length() * 14.0), 31)
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var style := StyleBoxFlat.new()
		style.bg_color = Color("f5da9f")
		style.set_corner_radius_all(4)
		cap.add_theme_stylebox_override("normal", style)
		cap.add_theme_color_override("font_color", Color("38271a"))
		cap.add_theme_font_size_override("font_size", 18)
		key_row.add_child(cap)


func paint_click() -> void:
	spotlight.draw_arc(click_at, 18 + (1.0 - click_alpha) * 13, 0, TAU, 40, Color(1, 0.89, 0.57, click_alpha), 3, true)


func tap(action: StringName) -> void:
	for down in [true, false]:
		var input := InputEventAction.new()
		input.action = action
		input.pressed = down
		root.push_input(input, true)
		await frames(1)


func move(action: StringName, duration: float) -> void:
	Input.action_press(action)
	await seconds(duration)
	Input.action_release(action)
	await frames(2)


func walk(point: Vector2) -> void:
	click_at = point
	var pulse := spotlight.create_tween()
	pulse.tween_method(func(value: float): click_alpha = value; spotlight.queue_redraw(), 1.0, 0.0, 0.65)
	for down in [true, false]:
		var input := InputEventMouseButton.new()
		input.position = point
		input.global_position = point
		input.button_index = MOUSE_BUTTON_LEFT
		input.pressed = down
		root.push_input(input, true)
	await frames(3)
	for frame in 135:
		if not player.walking:
			await frames(2)
			return
		await frames(1)
	assert(false, "Tutorial click did not reach its destination")


func record() -> void:
	root.get_node("RunState").records.directory = "res://.godot/workshop_record/"
	DirAccess.make_dir_recursive_absolute(root.get_node("RunState").records.directory)
	change_scene_to_file("res://scenes/workroom.tscn")
	await scene_changed
	room = current_scene
	player = room.get_node("Player")
	var game = room.get_node("GameManager")
	var intake = room.get_node("MilkSource")
	var plain = room.get_node("PlainMachine")
	var dispatch = room.get_node("DeliveryWindow")
	var rest = room.get_node("RestPad")

	room.get_node("StartScreen").start_game(true)
	game.begin_level()
	assert(not player.can_sprint())
	add_overlay()
	explain("先看顶部的新订单", [], "新单会从上方落入。左边看口味和数量，右边看剩余秒数。做对口味，倒计时归零前交付。")
	await seconds(4.2)

	explain("移动到进料口", ["W", "A", "S", "D", "↑↓←→"], "W 上、A 左、S 下、D 右。也可使用方向键。练习时可跟随金色路线。")
	await seconds(1.1)
	await move("move_left", 0.95)
	await move("move_up", 0.84)
	explain("也可点工位寻路", ["鼠标左键"], "点击工位牌，角色会走到附近。")
	await walk(intake.badge.get_global_rect().get_center())
	assert(intake.player_near)
	await seconds(0.6)

	explain("1  取原奶", ["E"], "站在进料口旁，按 E 取原奶。左上角会显示手持物品。")
	await seconds(0.5)
	await tap("interact")
	assert(player.held_item == "原奶")
	await seconds(1.2)

	explain("2  投入机器", ["E"], "订单是原味牛奶。去原味机，靠近后按 E 投料。")
	await walk(plain.sign.get_global_rect().get_center())
	assert(plain.player_near)
	await tap("interact")
	assert(plain.has_milk)
	explain("等待加工", [], "原味机会自动装瓶。节奏模式下，其他口味可按机器提示提前完成。")
	await seconds(3.15)
	assert(plain.is_finished)

	explain("3  取出成品", ["E"], "等机器亮绿灯，空手靠近并按 E。第一关成品保留 7 秒，之后保留 3 秒。")
	await seconds(0.65)
	await tap("interact")
	assert(player.held_item == "原味牛奶")
	await seconds(1.1)

	explain("4  交付订单", ["E"], "带着成品去交付窗口，靠近后按 E。口味须与订单匹配。")
	await walk(dispatch.badge.get_global_rect().get_center())
	assert(dispatch.player_near)
	await tap("interact")
	assert(dispatch.delivered_count == 1)
	await seconds(1.1)

	explain("拿错时腾出手", ["Q"], "按 Q 丢弃手里的原奶或成品，每瓶扣 3 分。")
	await walk(intake.badge.get_global_rect().get_center())
	await tap("interact")
	assert(player.held_item == "原奶")
	await seconds(0.6)
	await tap("discard")
	assert(player.held_item.is_empty())
	await seconds(1.0)

	explain("去左侧休息垫", ["鼠标左键"], "点左侧休息垫，空手站好。中途离开会取消本次休息。")
	await walk(rest.get_node("Prompt").get_global_rect().get_center())
	assert(rest.player_near)
	await seconds(1.1)

	explain("降低皮质醇", ["空格"], "空手长按空格 5 秒。连续休息依次恢复 15、10、5、0 点。第二关起每次扣 3 分。")
	var before_rest: int = game.cortisol
	Input.action_press("rest")
	await seconds(5.25)
	assert(game.cortisol == maxi(0, before_rest - 15))
	Input.action_release("rest")
	await seconds(0.8)
	explain("开始你的第一单", ["E"], "练习时跟随金线，正式考核看订单找机器。点右上角齿轮可暂停。")
	await seconds(2.5)
	print("WORKSHOP TUTORIAL RECORDING PASS")
	quit()
