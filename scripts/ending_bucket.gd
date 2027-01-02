extends Button

# sc_review 左下角木桶的外沿，按 1280 x 720 舞台坐标描边。
# 命中与发光共用轮廓，桶边的地砖、门板都不会误触。
const BOUNDS := Rect2(0, 383, 239, 320)
const TRACE := [
	Vector2(3, 495), Vector2(7, 468), Vector2(13, 449), Vector2(12, 445),
	Vector2(18, 426), Vector2(22, 422), Vector2(27, 407), Vector2(30, 402),
	Vector2(35, 399), Vector2(47, 395), Vector2(66, 392), Vector2(90, 390),
	Vector2(118, 389), Vector2(146, 390), Vector2(166, 392), Vector2(184, 394),
	Vector2(198, 398), Vector2(204, 402), Vector2(207, 407), Vector2(212, 422),
	Vector2(216, 425), Vector2(221, 446), Vector2(219, 452), Vector2(229, 490),
	Vector2(234, 495), Vector2(236, 518), Vector2(233, 525), Vector2(235, 557),
	Vector2(234, 584), Vector2(231, 605), Vector2(234, 609), Vector2(230, 633),
	Vector2(225, 640), Vector2(216, 670), Vector2(208, 677), Vector2(196, 684),
	Vector2(177, 690), Vector2(150, 696), Vector2(120, 699), Vector2(96, 698),
	Vector2(72, 695), Vector2(48, 690), Vector2(30, 683), Vector2(22, 675),
	Vector2(14, 646), Vector2(7, 636), Vector2(4, 610), Vector2(6, 603),
	Vector2(3, 561), Vector2(3, 529), Vector2(1, 525), Vector2(2, 503),
	Vector2(3, 495)
]
const PIVOT := Vector2(118, 544)
var path := PackedVector2Array()
var time := 0.0
var still := false


func _init(reduce_motion: bool) -> void:
	name = "Bucket"
	size = BOUNDS.size
	position = BOUNDS.position
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = "查看桶底的刻字"
	focus_mode = Control.FOCUS_NONE
	for key in ["normal", "hover", "pressed", "focus"]:
		add_theme_stylebox_override(key, StyleBoxEmpty.new())
	for point: Vector2 in TRACE:
		path.append(point - position)
	still = reduce_motion
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	set_process(not still)


func _has_point(point: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(point, path)


func _process(delta: float) -> void:
	time += delta
	queue_redraw()


func _draw() -> void:
	var hot := is_hovered()
	var phase := 0.74 if still else 0.5 + 0.5 * cos(TAU * time / 1.8)
	var light := 1.0 if hot else 0.38 + phase * 0.62
	var cream := Color("fff5ba") if hot else Color("ffd57a")
	var center := PIVOT - position
	# 常亮细边与向外消散的光晕分开，弱闪烁模式仅保留静态描边。
	if not still and not hot:
		var cycle := fmod(time / 1.8, 1.0)
		var distance_out := 1.0 + 0.115 * cycle
		draw_set_transform(center * (1.0 - distance_out), 0, Vector2.ONE * distance_out)
		draw_polyline(path, Color(cream, (1.0 - cycle) * 0.47), 2.0, true)
		draw_set_transform(Vector2.ZERO)
	for thickness in [20, 12, 7]:
		draw_polyline(path, Color(Color("ffb73a"), light * 0.075), thickness * (0.7 + phase * 0.3), true)
	draw_polyline(path, Color(cream, light), 2.3 + phase, true)
	# 指向桶盖的小菱钉。留空桶本身的纹理。
	var pin := Vector2(117, -19 - phase * 6.0)
	draw_set_transform(pin)
	var diamond := PackedVector2Array([Vector2(0,-8),Vector2(7,0),Vector2(0,8),Vector2(-7,0)])
	draw_colored_polygon(diamond, Color("5e231d"))
	diamond.append(diamond[0])
	draw_polyline(diamond, cream, 1.8, true)
	draw_circle(Vector2.ZERO, 2.2, cream, true, -1, true)
	draw_set_transform(Vector2.ZERO)
