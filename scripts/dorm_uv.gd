extends "res://scripts/uv_strip.gd"

# 与评分单共用轨迹采样和 70% 覆盖率。曝光痕迹直接留在纸面或铁锈上。
func _ready() -> void:
	on_paper = true
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	if message.is_empty(): return
	var metal := message == "059"
	var font := get_theme_default_font()
	var px := 36 if metal else 21
	var stride := size.x / message.length()
	for i in message.length():
		var at := (i + 0.5) / message.length()
		var ix := floori(at * 20.0)
		if not complete and not marks.has(20 + ix) and not marks.has(40 + ix): continue
		var x := at * size.x
		var center := Vector2(x, size.y / 2.0)
		var col := Color("e4dbff") if metal else Color("341f4f")
		var glow := Color("7448dc") if metal else Color("d9c0ff")
		for j in range(5,0,-1):
			draw_circle(center, stride * 0.49 + 2.5 * j, Color(glow, 0.13), true, -1, true)
		var pos := Vector2(x - 22.0, center.y + (font.get_ascent(px) - font.get_descent(px)) * 0.5)
		draw_string_outline(font, pos, message[i], HORIZONTAL_ALIGNMENT_CENTER, 44, px, 3, Color("20122b" if metal else "e3d4ff"))
		draw_string(font, pos, message[i], HORIZONTAL_ALIGNMENT_CENTER, 44, px, col)

