extends Control

# 封皮、纸页和装订环均按设计分辨率绘制。
const COVER := Color("183f37")
const GOLD := Color("e3b96d")
const PAPER := Color("f2dfb7")
const INK := Color("352a1b")
const BRICK := Color("923e26")


static func box(fill: Color, edge := Color.TRANSPARENT, width := 0, radius := 5) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 0
	style.content_margin_right = 0
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	return style


static func gear(button: Button, opened: bool) -> void:
	var mid := button.size / 2
	var hot := button.is_hovered() or button.has_focus()
	var gold := Color("ffdd8d") if hot else GOLD
	var face := Color("356553") if hot else Color("15372ff8")
	button.draw_circle(mid + Vector2(0, 3), 25, Color("100f0cd0"), true, -1, true)
	button.draw_circle(mid, 24, Color("412c1d"), true, -1, true)
	button.draw_circle(mid, 23, gold, false, 2.0, true)
	button.draw_circle(mid, 21, face, true, -1, true)
	button.draw_arc(mid, 19.0, -PI * 0.85, PI * 0.06, 30, Color("ffdfa453"), 1, true)
	if opened:
		for s in [-1, 1]:
			button.draw_line(mid + Vector2(-8, -8 * s), mid + Vector2(8, 8 * s), gold, 3.4, true)
	else:
		var teeth := PackedVector2Array()
		for i in 8:
			for part in [-0.50, -0.26, -0.20, 0.20, 0.26]:
				teeth.append(mid + Vector2.from_angle((i + part) * TAU / 8.0) * (13.6 if absf(part) <= 0.2 else 10.1))
		button.draw_colored_polygon(teeth, gold)
		button.draw_circle(mid, 5.1, face, true, -1, true)


func _draw() -> void:
	var outer := box(Color("392719"), Color("4c341d"), 3, 18)
	outer.shadow_color = Color("020504b0")
	outer.shadow_size = 28
	outer.shadow_offset = Vector2(0, 13)
	draw_style_box(outer, Rect2(-5, -5, 960, 576))
	draw_style_box(box(COVER, Color("c79651"), 2, 15), Rect2(0, 0, 950, 562))
	for rect in [Rect2(11, 11, 262, 540), Rect2(13, 13, 258, 536)]:
		draw_style_box(box(Color.TRANSPARENT, Color("c4a16499"), 1, 8), rect)
	for offset in [10, 7, 4, 0]:
		var fill := PAPER if offset == 0 else Color("cfb483")
		draw_style_box(box(fill, Color("9c763e"), 1, 7), Rect2(287 + offset, 11 + offset, 639, 530))
	# 让纸页边缘逐渐加深，保留中间文字的反差。
	for i in 30:
		var shade := Color(0.25, 0.12, 0.03, 0.21 * pow(1.0 - i / 30.0, 2.0))
		draw_rect(Rect2(288 + i, 14, 1, 524), shade)
		draw_rect(Rect2(924 - i, 14, 1, 524), shade * Color(1,1,1,0.35))
	var random := RandomNumberGenerator.new()
	random.seed = 59
	for i in 2600:
		var pos := Vector2(random.randf_range(16,914), random.randf_range(17,533))
		draw_rect(Rect2(pos, Vector2(random.randf_range(0.8, 2.8), 1)), Color("4c290e0d") if pos.x > 286 else Color("ffdf9c0e"))
	for y in [55, 144, 233, 322, 411, 500]:
		for x in [267, 305]:
			draw_circle(Vector2(x,y), 8, Color("93652f"),true,-1,true)
			draw_circle(Vector2(x,y), 6.5, Color("2a2017"),true,-1,true)
		draw_style_box(box(Color("231a11a8"),Color.TRANSPARENT,0,6),Rect2(264,y-3,47,11))
		draw_style_box(box(Color("c49047"),Color("6e4626"),1,5),Rect2(262,y-6,48,10))
		draw_style_box(box(Color("fbe09a"),Color.TRANSPARENT,0,2),Rect2(266,y-4,39,3))
		draw_line(Vector2(284,y-5),Vector2(284,y+3),Color("90633e"),1)
	for y in [24, 538]:
		for x in [24, 259]:
			draw_circle(Vector2(x,y), 3.5, GOLD, true,-1,true)
			draw_line(Vector2(x-2,y+2),Vector2(x+2,y-2),Color("6c451f"),1.3,true)
	draw_rect(Rect2(849, 0, 42, 64), Color("8e3222"))
	draw_colored_polygon(PackedVector2Array([Vector2(849,63),Vector2(891,63),Vector2(891,80),Vector2(870,70),Vector2(849,80)]),Color("8e3222"))
	for x in [853,887]:
		draw_line(Vector2(x,0), Vector2(x,68), Color("e8ba744f"), 1.2)
