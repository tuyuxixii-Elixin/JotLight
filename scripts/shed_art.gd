extends Control

const POV = preload("res://scripts/pov.gd")
var lamp_in_hand := false
var grabbing := false
const Props = preload("res://scripts/props.gd")

func _ready():
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

var cleared := false
var light := false
var open := false
var bare := false
var ready_door := false
var passage := false
var at_entry := false
const SHED := preload("res://assets/feishu/sc_shed.png")
const CORRIDOR := preload("res://assets/feishu/sc_corridor.png")
const ENTRY := preload("res://assets/feishu/sc_entry.png")
var beam := 0.0
var approach := 0.0
var night := false
var receipt := false
var figure := ""
var wool := true
var rule_glint := true
var exploring := false
var bucket_x := 35.0
var glint := 0.0
var focused_prop: StringName
var focus_strength := 0.0
var focus_masks := {}
const FOCUS_COLOR := Color("ffd793")
# 轮廓沿宿舍底图取样。坐标按 800×450 的预览标定。
const ROOM_CONTOURS := {
	&"CabinetButton": [Vector2(0,208),Vector2(97,204),Vector2(133,210),Vector2(137,221),Vector2(126,232),Vector2(132,351),Vector2(140,366),Vector2(133,379),Vector2(44,416),Vector2(26,423),Vector2(13,408),Vector2(5,251),Vector2(0,239)],
	&"DoorButton": [Vector2(585,142),Vector2(605,119),Vector2(641,94),Vector2(677,86),Vector2(717,87),Vector2(730,104),Vector2(738,271),Vector2(694,270),Vector2(661,279),Vector2(625,301),Vector2(595,305)],
	&"BoxButton": [Vector2(647,343),Vector2(664,293),Vector2(682,279),Vector2(708,269),Vector2(737,270),Vector2(777,278),Vector2(799,292),Vector2(799,371),Vector2(754,392),Vector2(723,404),Vector2(650,376)],
	&"BedButton": [Vector2(133,254),Vector2(169,243),Vector2(227,237),Vector2(264,241),Vector2(292,252),Vector2(301,271),Vector2(291,285),Vector2(224,295),Vector2(196,311),Vector2(182,299),Vector2(141,289)],
}

func set_prop_focus(target: StringName, delta: float, selected: bool) -> void:
	if not target.is_empty() and target != focused_prop:
		focused_prop = target
		focus_strength = 0.0
	var strength := 0.0 if target.is_empty() else (1.0 if selected else 0.7)
	var next := move_toward(focus_strength, strength, delta * 7.0)
	if not is_equal_approx(next, focus_strength):
		focus_strength = next
		queue_redraw()


func _focus_for(id: StringName) -> float:
	return focus_strength if exploring and focused_prop == id else 0.0


func _paint_room_focus() -> void:
	if focus_strength <= 0.0 or not exploring or not ROOM_CONTOURS.has(focused_prop):
		return
	if focused_prop == &"BedButton" and wool:
		return
	var points: Array = ROOM_CONTOURS[focused_prop]
	var center := Vector2.ZERO
	for point: Vector2 in points:
		center += point
	center /= points.size()
	var shape := PackedVector2Array()
	var uvs := PackedVector2Array()
	for point: Vector2 in points:
		var raised := center + (point - center) * (1.0 + 0.09 * focus_strength)
		shape.append(raised * 1.6 - Vector2(0, 91))
		uvs.append(point / Vector2(800, 450))
	draw_polygon(shape, PackedColorArray([Color(1.09, 1.06, 1.01)]), uvs, SHED)
	shape.append(shape[0])
	draw_polyline(shape, Color(FOCUS_COLOR, focus_strength * 0.28), 7.0, true)
	draw_polyline(shape, Color(FOCUS_COLOR, focus_strength), 2.5, true)


func _prop_mask(key: String, texture: AtlasTexture) -> Texture2D:
	if not focus_masks.has(key):
		var mask := texture.atlas.get_image().get_region(Rect2i(texture.region))
		var ratio := 128.0 / maxf(mask.get_width(), mask.get_height())
		mask.resize(maxi(1, roundi(mask.get_width() * ratio)), maxi(1, roundi(mask.get_height() * ratio)))
		mask.convert(Image.FORMAT_RGBA8)
		for y in mask.get_height():
			for x in mask.get_width():
				mask.set_pixel(x, y, Color(1, 1, 1, mask.get_pixel(x, y).a))
		focus_masks[key] = ImageTexture.create_from_image(mask)
	return focus_masks[key]


func _inspectable(key: String, id: StringName, bounds: Rect2, angle := 0.0) -> void:
	var strength := _focus_for(id)
	draw_set_transform(bounds.get_center(), angle, Vector2.ONE * (1.0 + strength * 0.13))
	var local_bounds := Rect2(-bounds.size * 0.5, bounds.size)
	if strength > 0.0:
		var texture := Props.get_art(key) as AtlasTexture
		var fit := bounds.size / texture.get_size()
		var extent := texture.get_size() * minf(fit.x, fit.y)
		var mask := _prop_mask(key, texture)
		for step in 8:
			var offset := Vector2.from_angle(step * TAU / 8) * 4.5
			draw_texture_rect(mask, Rect2(-extent * 0.5 + offset, extent), false, Color("302317", strength * 0.68))
		for step in 8:
			var offset := Vector2.from_angle(step * TAU / 8) * 3.0
			draw_texture_rect(mask, Rect2(-extent * 0.5 + offset, extent), false, Color(FOCUS_COLOR, strength))
	Props.paint(self, key, local_bounds)
	draw_set_transform(Vector2.ZERO)

func box(x, y, w, h, color):
	draw_rect(Rect2(x,y,w,h), Color(color))

func line(x,y,u,v,c,width=2.0):
	draw_line(Vector2(x,y),Vector2(u,v),Color(c),width,true)

func plate(x,y,w,h,c):
	box(x-4,y-4,w+8,h+8,"101e23")
	box(x,y,w,h,c)
	box(x,y,w,4,"d7e2ce44")
	box(x,y+h-7,w,7,"0a19264d")

func _process(delta):
	if exploring and rule_glint:
		glint = fmod(glint + delta * 0.32, 1.0)
		queue_redraw()
	if passage:
		approach = minf(approach + delta * 0.18,1.0)
		beam = fmod(beam + delta * 0.26, 1.0)
		queue_redraw()

func _draw():
	box(-1600,-1000,4800,3000,"0c181d")
	if passage:
		_corridor()
		if figure != "": _portrait(318,figure)
		return
	# 背景整体向上移，让右下角的草槽露出对话框。热点在 prologue.tscn。
	draw_texture(SHED,Vector2(0,-91))
	_paint_room_focus()
	if wool:
		_inspectable("wool", &"BedButton", Rect2(286,317,49,39))
	_inspectable("letter_front", &"DeskButton", Rect2(729,181,64,76), -0.14)
	if cleared and not light:
		line(106,320,106,444,"b7a3e07a",2)
	if open and not bare:
		_inspectable("feed", &"GrassButton", Rect2(1170,475,107,79))
	# 料箱已画在底图上。取走铃铛后只标示锁扣，开箱原图留在调查页。
	if open:
		draw_circle(Vector2(1120,448),7,Color("302412"))
		draw_circle(Vector2(1120,448),4,Color("dfc16d"))
	_inspectable("rules", &"RulesButton", Rect2(1017,95,100,124))
	if rule_glint and exploring:
		var twinkle := maxf(0,1-absf(glint-0.5)*5)
		var pt := Vector2(1101,200)
		draw_circle(pt,6+twinkle*23,Color(1,0.9,0.66,twinkle*0.22))
		for axis in [Vector2.RIGHT,Vector2.DOWN]:
			line(pt.x-14*twinkle*axis.x,pt.y-14*twinkle*axis.y,pt.x+14*twinkle*axis.x,pt.y+14*twinkle*axis.y,"fff7de",2)
	if ready_door:
		draw_circle(Vector2(1145,100),23,Color("f4795f25"))
		draw_circle(Vector2(1145,100),10,Color("331d13"))
		draw_circle(Vector2(1145,100),7,Color("ff6c55"))
	_pails()
	if exploring and grabbing:
		var hand := Rect2(bucket_x+56,400,179,179)
		POV.paint(self,POV.Pose.GRAB,hand)
		POV.paint(self,POV.Pose.GRAB,hand,true)
	elif exploring and lamp_in_hand:
		POV.light(self)
	if night: _memory()
	if figure != "": _portrait(881,figure)

func poly(points, color):
	draw_colored_polygon(PackedVector2Array(points),Color(color))

# 沿 S01 现有小桶的边缘取样，保留原图，两个前景桶共用同一拖动区域。
const PAIL := [
	Vector2(534,401),Vector2(537,397),Vector2(548,394),Vector2(561,393),
	Vector2(577,394),Vector2(591,397),Vector2(594,401),Vector2(591,406),
	Vector2(585,446),Vector2(577,449),Vector2(565,451),Vector2(550,449),
	Vector2(542,446),Vector2(537,408)
]

func _pails():
	var strength := _focus_for(&"Bucket")
	var factor := 1.0 + strength * 0.08
	for i in range(1,-1,-1):
		var pos := Vector2(bucket_x+i*68,412-i*37)
		draw_set_transform(pos+Vector2(60,105),0,Vector2(1,0.18))
		draw_circle(Vector2.ZERO,65,Color("140e09b3"))
		draw_set_transform(pos + Vector2(57, 88) * (1.0 - factor), 0, Vector2.ONE * factor)
		var vertices := PackedVector2Array()
		var uvs := PackedVector2Array()
		for pt in PAIL:
			vertices.append((pt-Vector2(534,393))*1.9)
			uvs.append(pt/SHED.get_size())
		draw_polygon(vertices,PackedColorArray([Color(1.12,1.07,0.98) if i else Color(1.32,1.21,1.08)]),uvs,SHED)
		vertices.append(vertices[0])
		draw_polyline(vertices,Color("23180ddf"),2,true)
		if strength > 0.0:
			draw_polyline(vertices, Color(FOCUS_COLOR, strength), 3, true)
		draw_arc(Vector2(56,24),45,0,PI,32,Color("25170e"),6,true)
		draw_arc(Vector2(56,23),45,0,PI,32,Color("af8655"),2,true)
	draw_set_transform(Vector2.ZERO)

func _memory():
	box(0,68,1280,510,"08152ad4")
	for i in range(11,0,-1):
		draw_circle(Vector2(816,291),i*36,Color("ffaf5508"))
	line(816,68,816,134,"15101c",5)
	draw_circle(Vector2(816,147),18,Color("ffe3a5"))
	poly([Vector2(794,122),Vector2(838,122),Vector2(864,150),Vector2(767,150)],"242530")
	box(767,149,97,3,"dcb174")
	poly([Vector2(779,152),Vector2(852,152),Vector2(1060,578),Vector2(425,578)],"f9ba6722")
	for i in 40:
		draw_circle(Vector2(721+i*97%176,208+i*173%320),1.4,Color("ffedb350"))
	if not receipt: return
	var hands := Rect2(454,220,358,358)
	POV.paint(self,POV.Pose.PAPER,hands)
	draw_set_transform(Vector2(635,321),-0.07)
	Props.paint(self,"score_slip",Rect2(-79,-230,158,460))
	# 前夜使用相同票面，不沿用第七日的日期。
	box(-67,-185,132,24,"f3e6c9")
	draw_string(ThemeDB.fallback_font,Vector2(-66,-168),"第六日    /    059",HORIZONTAL_ALIGNMENT_CENTER,132,13,Color("513b2c"))
	draw_set_transform(Vector2.ZERO)
	POV.paint(self,POV.Pose.PAPER,hands,true)

func _portrait(x: int, who: String):
	# A two-tone silhouette layered over the dialogue, never an actor in the room.
	var goat := who == "goat"
	var ink := "10131e" if goat else "252430"
	var edge := "c1afd1" if goat else "d9b882"
	draw_set_transform(Vector2(x,578))
	draw_circle(Vector2(0,-234),212,Color("0c12245e"))
	draw_arc(Vector2(0,-234),202,0,TAU,96,Color(Color(edge),0.38),2,true)
	for side in [-1,1]:
		draw_set_transform(Vector2(x,578),0,Vector2(side,1))
		if goat:
			poly([Vector2(25,-324),Vector2(49,-413),Vector2(104,-476),Vector2(81,-407),Vector2(75,-303)],edge)
			poly([Vector2(22,-324),Vector2(50,-412),Vector2(101,-469),Vector2(77,-404),Vector2(71,-303)],ink)
			for i in 4:
				line(47+i*4,-369-i*12,72+i*2,-359-i*12,"53455c",2)
		poly([Vector2(41,-300),Vector2(156,-323),Vector2(130,-279),Vector2(71,-255)],edge)
		poly([Vector2(41,-300),Vector2(153,-321),Vector2(125,-277),Vector2(66,-251)],ink)
		poly([Vector2(0,0),Vector2(182,0),Vector2(146,-119),Vector2(66,-166),Vector2(35,-256),Vector2(-1,-250)],ink)
		line(179,-2,146,-119,edge,2)
		line(146,-119,66,-166,edge,2)
		if goat:
			poly([Vector2(0,-24),Vector2(87,-122),Vector2(67,-128),Vector2(91,-170),Vector2(44,-185)],"2d293b")
			line(1,-24,87,-122,"5b5068",2)
		else:
			poly([Vector2(0,-122),Vector2(86,-158),Vector2(62,-189),Vector2(0,-159)],"654e3f")
	draw_set_transform(Vector2(x,578))
	if goat:
		poly([Vector2(-88,-295),Vector2(-50,-355),Vector2(42,-357),Vector2(88,-302),Vector2(58,-226),Vector2(0,-170),Vector2(-63,-224)],ink)
		line(-86,-299,-50,-355,edge)
		line(-50,-355,42,-357,edge)
		line(42,-357,87,-301,edge)
		for i in 3:
			draw_circle(Vector2(0,-66+i*21),4,Color("897861"))
		line(-58,-262,-25,-265,"992e36",3)
		line(25,-265,58,-262,"992e36",3)
	else:
		for i in 13:
			var point := Vector2(0,-280)+Vector2.from_angle(TAU*i/13)*77
			draw_circle(point,34,Color(edge))
		for i in 13:
			draw_circle(Vector2(0,-280)+Vector2.from_angle(TAU*i/13)*77,31,Color(ink))
		draw_circle(Vector2(0,-280),78,Color(ink))
		line(-28,-140,-46,-13,"997247",7)
	draw_set_transform(Vector2.ZERO)

func _corridor():
	var zoom := 1.0 + 0.085 * smoothstep(0,1,approach)
	draw_set_transform(Vector2(640,314)*(1-zoom),0,Vector2(zoom,zoom))
	draw_texture_rect(ENTRY if at_entry else CORRIDOR,Rect2(0,0,1280,720),false)
	if not at_entry:
		var x := 1280 * beam
		draw_colored_polygon(PackedVector2Array([Vector2(313,157),Vector2(346,157),Vector2(x+120,720),Vector2(x-120,720)]),Color("fff5d925"))
	draw_set_transform(Vector2.ZERO)
