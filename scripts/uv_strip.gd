extends Control

signal revealed
signal progress(percent: int)
const CELLS := 80
const REVEAL_CELLS := 56 # 80 格中照过七成即可显影。
const RADIUS := 55.0
var message := ""
var marks := {}
var held := false
var cursor := Vector2.ZERO
var complete := false
var on_paper := false

func prepare(content: String, saved: Dictionary, done: bool) -> void:
	message = content
	marks = saved
	complete = done
	held = false
	mouse_default_cursor_shape = CURSOR_CROSS
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if complete:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		held = event.pressed
		cursor = event.position
		if held:
			sweep(cursor, cursor)
		queue_redraw()
	elif event is InputEventMouseMotion and held:
		held = (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0
		if held:
			sweep(cursor, event.position)
		cursor = event.position
		queue_redraw()

func sweep(start: Vector2, finish: Vector2) -> void:
	if complete or not visible:
		return
	# Target is a narrow band of scratched ink. Sample 20 columns by 4 rows.
	for i in CELLS:
		var pos := Vector2((i % 20 + 0.5) * size.x / 20, (floori(i / 20.0) + 0.5) * size.y / 4)
		var nearest := start if start == finish else Geometry2D.get_closest_point_to_segment(pos, start, finish)
		if nearest.distance_to(pos) <= RADIUS:
			marks[i] = true
	if marks.size() >= REVEAL_CELLS:
		complete = true
		held = false
		revealed.emit()
	else:
		progress.emit(floori(marks.size() * 100.0 / CELLS))
	queue_redraw()

func _draw() -> void:
	if not on_paper and "\n" in message:
		draw_receipt()
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("3a235780" if on_paper else "282337"))
	for i in 42:
		var x := float((i * 137) % int(size.x - 70))
		draw_line(Vector2(x, 14 + i * 7 % 50), Vector2(x + 70, 7 + i * 7 % 50), Color("8870a04b" if on_paper else "574f61"), 1.5)
	for i in CELLS:
		if marks.has(i) or complete:
			draw_rect(Rect2((i % 20) * size.x / 20, floori(i / 20.0) * size.y / 4, size.x / 20, size.y / 4), Color("d3b8f293" if on_paper else "bca5f0"))
	if held:
		draw_circle(cursor, RADIUS, Color("b399ff75"))
		draw_circle(cursor, RADIUS, Color("e8dfff"), false, 2.0)
	for i in message.length():
		var at := (i + 0.5) / message.length()
		if complete or marks.has(40 + floori(at * 20)):
			var baseline := 43.0 if on_paper else 54.0
			draw_string(ThemeDB.fallback_font, Vector2(at * size.x - 16, baseline), message[i], HORIZONTAL_ALIGNMENT_CENTER, 32, 23 if on_paper else 28, Color("21182f"))
	var bar_height := 2.0 if on_paper else 4.0
	draw_rect(Rect2(0, size.y - bar_height, size.x * (1.0 if complete else float(marks.size()) / CELLS), bar_height), Color("e1caff99" if on_paper else "e1caff"))


# 评分单的四行隐墨分别对应四排采样格。光照过的字留下，扫完后整段显影。
func draw_receipt() -> void:
	var rows := message.split("\n")
	var line_height := size.y / rows.size()
	var ink := get_theme_default_font()
	# 在同一张纸上显字，留出渐淡的墨边；灯光由拖动的灯筒绘制一次。
	var wash := Color("b89ae322" if complete else "8363c313")
	for inset in 8:
		draw_rect(Rect2(Vector2.ZERO, size).grow(-inset), wash)
	for row in rows.size():
		var text := rows[row]
		var width := ink.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 17).x
		var x := (size.x - width) * 0.5
		var baseline := (row + 0.5) * line_height + 6.0
		if complete:
			draw_string(ink, Vector2(x, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 17, Color("39214c"))
			continue
		for letter in text:
			var advance := ink.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 17).x
			var index := 20 * row + floori(20.0 * (x + advance * 0.5) / size.x)
			if marks.has(index):
				draw_string(ink, Vector2(x, baseline), letter, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 17, Color("39214c"))
			else:
				draw_line(Vector2(x, baseline - 4), Vector2(x + advance - 3, baseline - 4), Color("6f558751"), 1.5)
			x += advance
