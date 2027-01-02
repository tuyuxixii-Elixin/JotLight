extends Control

# 车间印刷品共用的釉面、铜扣和刻度。所有轮廓按最终尺寸绘制。
const PAPER := Color("f7e8c7")
const BRASS := Color("d4a562")
const SHADOW := Color("20140f")
const GREEN := Color("143f36")
const CRIMSON := Color("842d25")
const BANNER := "res://assets/ui/relic/banner.png"
const GREEN_BANNER := "res://assets/ui/relic/green.png"
const METER := "res://assets/ui/relic/meter.png"
const Bulletin = preload("res://scripts/farm_bulletin.gd")

var heading: String
var footer: String
var warning := false
var banner: Texture2D
var lesson_banner: Texture2D
var tick := 0


# 背板跟随原有标签一起淡出、隐藏，四角铆钉始终按原图比例缩放。
static func backing(label: Label, art: String) -> void:
	var plate_art := TextureRect.new()
	plate_art.name = "Backing"
	plate_art.mouse_filter = MOUSE_FILTER_IGNORE
	plate_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plate_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	plate_art.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	plate_art.texture = load(art)
	plate_art.show_behind_parent = true
	label.add_child(plate_art)
	plate_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	size = Vector2(1280, 720)
	mouse_filter = MOUSE_FILTER_STOP if heading else MOUSE_FILTER_IGNORE
	if heading.is_empty():
		return
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var location := Bulletin.location_plate("流水线工作间")
	location.position = Vector2(912, 23)
	add_child(location)
	if ResourceLoader.exists(BANNER, "Texture2D"):
		banner = load(BANNER)
	if not warning and ResourceLoader.exists(GREEN_BANNER, "Texture2D"):
		lesson_banner = load(GREEN_BANNER)


func _draw() -> void:
	if heading.is_empty():
		draw_countdown()
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("091b18"))
	# 上下各一圈暗金压线，书页后面压两层错开的纸边。
	draw_rect(Rect2(75, 8, 1130, 704), Color("102a24"))
	draw_rect(Rect2(74, 7, 1132, 706), Color("8a6b42"), false, 1)
	draw_rect(Rect2(79, 12, 1122, 696), Color("755f4144"), false, 1)
	draw_rect(Rect2(99, 152, 1082, 461), Color("050f0d"))
	draw_rect(Rect2(99, 152, 1082, 457), Color("97744e"))
	draw_rect(Rect2(95, 152, 1090, 454), Color("d8bb88"))
	rail(363, 447, 54)
	rail(833, 898, 54)
	print_banner(banner, Rect2(456, 16, 368, 76), heading, 26)
	for corner in [Vector2(89, 22),Vector2(1191, 22),Vector2(89, 698),Vector2(1191, 698)]:
		rivet(corner)
	if warning:
		rail(325, 413, 655)
		rail(867, 955, 655)
		print_banner(banner, Rect2(423, 615, 434, 80), footer, 21)
	else:
		rail(325, 395, 655)
		rail(885, 955, 655)
		print_banner(lesson_banner, Rect2(405, 619, 470, 72), footer, 19, GREEN)


func print_banner(art: Texture2D, bounds: Rect2, content: String, px: int, fallback := CRIMSON) -> void:
	if art:
		var source := art.get_size()
		var fitted := source * minf(bounds.size.x / source.x, bounds.size.y / source.y)
		draw_texture_rect(art, Rect2(bounds.get_center() - fitted * 0.5, fitted), false)
	else:
		plate(bounds.grow_individual(0, -8, 0, -8), fallback)
	lettering(content, bounds.get_center(), px, PAPER)


func lettering(content: String, at: Vector2, px: int, tint: Color) -> void:
	var face := get_theme_default_font()
	var baseline := roundf(at.y + (face.get_ascent(px) - face.get_descent(px)) * 0.5)
	var pos := Vector2(at.x - 260, baseline)
	draw_string(face, pos + Vector2.DOWN, content, HORIZONTAL_ALIGNMENT_CENTER, 520, px, SHADOW)
	draw_string(face, pos, content, HORIZONTAL_ALIGNMENT_CENTER, 520, px, tint)


func rail(left: float, right: float, y: float) -> void:
	for x in [left, right]:
		draw_colored_polygon(PackedVector2Array([Vector2(x-5,y), Vector2(x,y-4), Vector2(x+5,y), Vector2(x,y+4)]), BRASS)
	draw_line(Vector2(left, y), Vector2(right, y), BRASS, 1)
	draw_line(Vector2(left+9, y+3), Vector2(right-9, y+3), Color("956e40"), 1)


func rivet(at: Vector2) -> void:
	draw_circle(at + Vector2.DOWN, 5, SHADOW, true, -1, true)
	draw_circle(at, 4, Color("905729"), true, -1, true)
	draw_circle(at - Vector2(1,1), 3, BRASS, true, -1, true)
	draw_circle(at - Vector2(1,2), 1.4, PAPER, true, -1, true)


func plate(rect: Rect2, enamel: Color) -> void:
	var rings := {0: SHADOW, 2: BRASS, 4: SHADOW, 6: Color("efc680"), 7: enamel}
	for inset: int in rings:
		var a := rect.position + Vector2.ONE * inset
		var b := rect.end - Vector2.ONE * inset
		var c: float = 15 - inset * 0.56
		var points := PackedVector2Array([
			Vector2(a.x+c, a.y), Vector2(b.x-c, a.y), Vector2(b.x, a.y+c), Vector2(b.x, b.y-c),
			Vector2(b.x-c, b.y), Vector2(a.x+c, b.y), Vector2(a.x, b.y-c), Vector2(a.x, a.y+c)])
		draw_colored_polygon(points, rings[inset])
		if inset == 2:
			draw_line(points[0], points[1], PAPER, 1)
		if inset == 7:
			draw_colored_polygon(PackedVector2Array([points[0], points[1], points[2], points[7]]), Color("fffbe80f"))
	for x in [rect.position.x+21, rect.end.x-21]:
		rivet(Vector2(x, rect.get_center().y))


func draw_countdown() -> void:
	var at := size * 0.5
	plate(Rect2(0, 72, size.x, 68), GREEN)
	for sign_x in [-1.0, 1.0]:
		var p := at + Vector2(sign_x * 145, 0)
		rail(p.x - 27, p.x + 27, p.y)
	draw_circle(at + Vector2(0, 4), 102, Color("11090695"), true, -1, true)
	for ring in [[101, SHADOW], [98, BRASS], [95, Color("744327")], [92, PAPER], [90, CRIMSON], [73, BRASS], [70, SHADOW], [68, PAPER]]:
		draw_circle(at, ring[0], ring[1], true, -1, true)
	for i in 60:
		var dir := Vector2.UP.rotated(i * TAU / 60.0)
		var major := i % 5 == 0
		var color := PAPER if i < tick * 20 else Color("bd785d")
		draw_line(at + dir * (76 if major else 81), at + dir * 87, color, 3 if major else 1.2, true)
