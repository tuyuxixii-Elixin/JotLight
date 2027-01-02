extends Control

const Props = preload("res://scripts/props.gd")
const POV = preload("res://scripts/pov.gd")
const SHED := preload("res://assets/feishu/sc_shed.png")
const SHIFT := Vector2(0,-91)
const GOLD := Color("ffdb8a")
const KEY_HOOK := Vector2(978,154)
const KEY_HOLE := Vector2(1068,233)
const KEY_ART := preload("res://assets/ui/relic/key.png")
const KEY_LENGTH := 213.0
const KEY_ANGLE := -0.32
const KEY_SCALE := 0.30
const WOOL := Rect2(285,311,54,46)
const LETTER := Rect2(727,174,72,83)
const RULE_PAGE := Rect2(1016,88,103,134)
const FEED := Rect2(1165,484,109,80)
# 在 1280 × 720 原画上沿边缘落点。点击、键盘聚焦与勾边共用同一组轮廓。
const CONTOURS := {
	&"CabinetButton":[0,330,31,328,86,325,163,333,202,338,215,343,219,352,215,362,205,364,203,404,201,478,207,539,211,565,222,580,223,594,218,604,208,610,194,611,181,599,80,639,84,654,78,668,68,673,55,673,37,650,15,637,5,464,0,408],
	&"DoorButton":[948,231,973,213,1003,190,1047,157,1077,143,1110,137,1132,139,1147,145,1154,430,1111,434,1085,444,1063,438,1041,437,1020,442,1010,450,1003,476,981,485,966,484,940,477],
	&"BoxButton":[1037,601,1047,553,1052,521,1057,501,1054,497,1055,489,1062,486,1072,468,1088,449,1104,437,1124,431,1144,431,1205,438,1246,446,1270,457,1279,463,1279,587,1237,600,1170,625,1157,636,1156,643,1042,609],
	&"BedButton":[200,408,225,399,256,395,306,388,349,392,372,382,402,385,423,379,439,383,467,389,476,396,460,394,478,403,482,411,463,407,474,421,475,434,469,446,458,453,441,450,333,483,325,495,306,498,294,494,285,482,236,471,211,482],
	&"DeskButton":[712,343,716,339,740,333,761,332,833,334,897,334,920,337,924,341,924,349,917,353,910,354,905,375,889,377,879,387,879,403,868,410,850,420,844,424,840,413,840,396,799,394,798,411,802,431,800,448,796,456,788,459,782,458,779,452,779,444,784,433,781,413,777,396,758,391,752,395,746,405,746,419,751,437,751,451,748,464,741,472,732,475,726,473,722,467,723,458,729,450,731,443,727,430,720,414,718,400,720,388,724,373,723,354,716,353,712,350],
}
const PAIL := [533,399,538,395,548,393,563,392,578,393,589,395,595,399,595,405,591,411,589,430,584,446,576,450,563,451,550,450,541,446,536,410,533,405]
const PANEL_L := [53,404,62,393,108,382,121,384,128,396,130,561,126,582,114,590,78,601,64,600,58,590]
const PANEL_R := [128,399,134,384,145,380,173,377,186,382,192,397,192,542,187,558,174,565,149,576,136,577,131,567]
const LID := [1056,493,1072,464,1093,443,1115,433,1140,430,1202,438,1247,446,1278,462,1278,503,1203,522]
const HINGE := Vector2(1132,471)+SHIFT
const WIDTH := Vector2(147,29)
const DEPTH := Vector2(-76,22)
const UP := Vector2(0,-112)
var cleared := false
var light := false
var open := false
var bare := false
var feed_available := false
var ready_door := false
var wool := true
var rule_glint := true
var exploring := false
var grabbing := false
var key_taken := false
var key_drag := false
var key_at := Vector2.ZERO
var cabinet_open := false
var cabinet_angle := 0.0
var lid_angle := 0.0
var door := preload("res://scripts/shed_door.gd").new()
var departure := 0.0
var bucket_x := 35.0
var glint := 0.0
var focused_prop: StringName
var focus_strength := 0.0
var masks := {}
var outlines := {}


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for id in CONTOURS: outlines[id] = points(CONTOURS[id], SHIFT)


static func points(a: Array, origin := Vector2.ZERO) -> PackedVector2Array:
	var data := PackedVector2Array()
	for i in range(0, a.size(), 2):
		data.append(Vector2(a[i],a[i+1]) + origin)
	return data


static func area(shape: PackedVector2Array) -> Rect2:
	var bounds := Rect2(shape[0],Vector2.ZERO)
	for point in shape: bounds = bounds.expand(point)
	return bounds


func hit_bounds(id: StringName) -> Rect2:
	match id:
		&"KeyButton": return Rect2(KEY_HOOK-Vector2(22,8),Vector2(46,95))
		&"RulesButton": return RULE_PAGE
		&"GrassButton": return FEED
		&"Bucket": return Rect2(35,416,189,154)
		&"BoxButton": return Rect2(1031,258,249,302)
		&"DeskButton": return area(outlines[id]).merge(LETTER)
	return area(outlines[id]).grow(2)


func matches(pt: Vector2,id: StringName) -> bool:
	match id:
		&"RulesButton": return RULE_PAGE.has_point(pt)
		&"KeyButton": return not key_taken and hit_bounds(id).has_point(pt)
		&"GrassButton": return feed_available and not bare and FEED.has_point(pt)
		&"DeskButton":
			if LETTER.has_point(pt): return true
		&"Bucket":
			return not cleared and (Geometry2D.is_point_in_polygon(pt,pail_shape(0)) or Geometry2D.is_point_in_polygon(pt,pail_shape(1)))
		&"BoxButton":
			if lid_angle > 0.1 and Geometry2D.is_point_in_polygon(pt,lifted_lid()): return true
	return Geometry2D.is_point_in_polygon(pt,outlines[id])


func set_prop_focus(target: StringName, delta: float, selected: bool) -> void:
	if not target.is_empty() and focused_prop != target:
		focused_prop = target
		focus_strength = 0.0
	var strength := 0.0 if target.is_empty() else (1.0 if selected else 0.82)
	var next := move_toward(focus_strength,strength,delta*8)
	if not is_equal_approx(next,focus_strength):
		focus_strength = next
		queue_redraw()


func strength_for(id: StringName) -> float:
	return focus_strength if exploring and focused_prop == id else 0.0


func outline(shape: PackedVector2Array, strength: float) -> void:
	if strength <= 0.0: return
	var loop := shape.duplicate()
	loop.append(loop[0])
	draw_polyline(loop, Color("f5a344",0.13*strength),13,true)
	draw_polyline(loop, Color("ffca68",0.32*strength),6,true)
	draw_polyline(loop, Color("ffecb7",strength),2.0,true)


func inspectable(key: String, id: StringName, bounds: Rect2, angle := 0.0) -> void:
	var strength := strength_for(id)
	draw_set_transform(bounds.get_center(),angle)
	var tex := Props.get_art(key) as AtlasTexture
	var fit := bounds.size/tex.get_size()
	var extent := tex.get_size()*minf(fit.x,fit.y)
	if strength > 0:
		if not masks.has(key):
			var mask := tex.atlas.get_image().get_region(Rect2i(tex.region))
			var ratio := 152.0 / maxf(mask.get_width(),mask.get_height())
			mask.resize(maxi(1,roundi(mask.get_width()*ratio)),maxi(1,roundi(mask.get_height()*ratio)))
			mask.convert(Image.FORMAT_RGBA8)
			for y in mask.get_height():
				for x in mask.get_width():
					mask.set_pixel(x,y,Color(1,1,1,mask.get_pixel(x,y).a))
			masks[key] = ImageTexture.create_from_image(mask)
		for radius in [6.0,2.5]:
			for i in 12:
				var offset: Vector2 = Vector2.from_angle(i*TAU/12.0)*radius
				draw_texture_rect(masks[key],Rect2(-extent*0.5+offset,extent),false,Color(GOLD,strength*(0.11 if radius > 4 else 0.9)))
	draw_texture_rect(tex,Rect2(-extent*0.5,extent),false)
	draw_set_transform(Vector2.ZERO)


func _process(delta: float) -> void:
	if departure > 0.0: return
	var moving := cabinet_angle != float(cabinet_open) or lid_angle != float(open)
	if not moving and not (exploring and (rule_glint or ready_door)): return
	cabinet_angle = move_toward(cabinet_angle,float(cabinet_open),delta*3.2)
	lid_angle = move_toward(lid_angle,float(open),delta*3.5)
	glint = fmod(glint+delta*0.42,1.0)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-1500,-1000,4600,3000),Color("101413"))
	draw_texture(SHED,SHIFT)
	for i in 36:
		draw_rect(Rect2(0,485+i*4,1280,4),Color("101413",smoothstep(0,33,i)))
	closet()
	door.paint(self,departure)
	chest()
	if outlines.has(focused_prop) and not (focused_prop == &"BedButton" and wool):
		outline(outlines[focused_prop],focus_strength)
	if wool: inspectable("wool",&"BedButton",WOOL)
	inspectable("letter_front",&"DeskButton",LETTER,-0.14)
	if feed_available and not bare: inspectable("feed",&"GrassButton",FEED)
	inspectable("rules",&"RulesButton",RULE_PAGE)
	if not key_taken or key_drag:
		var at := key_at if key_drag else KEY_HOOK
		if not key_drag:
			draw_line(at-Vector2(0,12),at+Vector2(0,10),Color("754221"),4,true)
			draw_circle(at-Vector2(0,9),5,Color("251a0e"))
			draw_circle(at-Vector2(1,10),3,Color("cea678"))
		var angle := KEY_ANGLE if key_drag else 1.46
		var bow := at - Vector2.from_angle(angle)*KEY_LENGTH*KEY_SCALE if key_drag else at+Vector2(0,10)
		draw_set_transform(bow,angle,Vector2.ONE*KEY_SCALE)
		paint_key(self,strength_for(&"KeyButton"))
		draw_set_transform(Vector2.ZERO)
	if exploring and (rule_glint or ready_door):
		var twinkle := maxf(0,1-absf(glint-0.5)*5)
		var pt := Vector2(1100,200) if rule_glint else KEY_HOLE
		draw_circle(pt,6+twinkle*18,Color(1,0.9,0.66,twinkle*0.22))
		for axis in [Vector2.RIGHT,Vector2.DOWN]:
			draw_line(pt-14*twinkle*axis,pt+14*twinkle*axis,Color("fff7de"),2,true)
	pails()
	if exploring and grabbing:
		var hand := Rect2(bucket_x+50,430,152,152)
		POV.paint(self,POV.Pose.GRAB,hand)
		POV.paint(self,POV.Pose.GRAB,hand,true)


# 局部原点是匙环中心，+X 指向齿尖。挂钩、背包、拖动与锁内遮挡共用这张画。
static func paint_key(canvas: CanvasItem, glow := 0.0, length := KEY_LENGTH) -> void:
	var ratio := KEY_ART.get_size().aspect()
	var width := ratio * KEY_LENGTH / (1.0-0.5*ratio)
	var start := -width*0.5
	var end_uv := (length-start)/(KEY_LENGTH-start)
	var quad := PackedVector2Array([Vector2(start,start), Vector2(length,start), Vector2(length,-start), Vector2(start,-start)])
	var uv := PackedVector2Array([Vector2(1,0),Vector2(1,end_uv),Vector2(0,end_uv),Vector2.ZERO])
	if glow > 0:
		for i in 12:
			var offset := Transform2D(0,Vector2.from_angle(i*TAU/12.0)*7)
			canvas.draw_polygon(offset*quad,PackedColorArray([Color(2,1.7,1.2,glow)]),uv,KEY_ART)
	canvas.draw_polygon(quad,PackedColorArray([Color.WHITE]),uv,KEY_ART)


func paint_piece(vertices: PackedVector2Array, source: PackedVector2Array, tint: Color) -> void:
	var uv := PackedVector2Array()
	for pt in source: uv.append(pt/SHED.get_size())
	draw_polygon(vertices,PackedColorArray([tint]),uv,SHED)


func closet() -> void:
	if cabinet_angle < 0.01: return
	var t := smoothstep(0.0,1.0,cabinet_angle)
	var dark := points([54,399,124,379,186,376,192,394,190,554,142,578,64,603,54,586],SHIFT)
	draw_colored_polygon(dark,Color("19150f"))
	draw_line(Vector2(50,406),Vector2(190,377),Color("5a4226"),7,true)
	if not light:
		Props.paint(self,"uvlamp",Rect2(74,339,91,60))
	else:
		draw_set_transform(Vector2(122,361),-0.15)
		draw_rect(Rect2(-20,-26,40,55),Color("be9f69"))
		for i in 5: draw_line(Vector2(-14,-16+i*8),Vector2(13,-16+i*8),Color("765838"),2)
		draw_set_transform(Vector2.ZERO)
	for i in 2:
		var src := points(PANEL_L if i == 0 else PANEL_R)
		var panel := PackedVector2Array()
		for pt in src:
			var hinge := 53.0 if i == 0 else 191.0
			panel.append(Vector2(hinge+(pt.x-hinge)*(1.0-0.82*t),pt.y+absf(pt.x-hinge)*0.20*t)+SHIFT)
		paint_piece(panel,src,Color.WHITE)
		outline(panel,strength_for(&"CabinetButton")*0.5)


func rim(angle: float, section: float) -> Vector2:
	# 半圆柱箱盖绕背面的长铰链转动。截面从前沿到后沿，后沿位置始终不变。
	var d := 0.5+0.5*cos(PI*section)
	var h := 0.40*sin(PI*section)
	var rotated := Vector2(d,h).rotated(angle)
	return HINGE+DEPTH*rotated.x+UP*rotated.y


func lifted_lid() -> PackedVector2Array:
	var angle := 1.42*smoothstep(0.0,1.0,lid_angle)
	var contour := PackedVector2Array()
	for i in 13:
		var left := rim(angle,i/12.0)
		contour.append(left)
		contour.append(left+WIDTH)
	return Geometry2D.convex_hull(contour)


func chest() -> void:
	if lid_angle <= 0.01: return
	var t := smoothstep(0.0,1.0,lid_angle)
	var angle := 1.42*t
	var far := HINGE+WIDTH
	var lip := HINGE+DEPTH
	var raised := rim(angle,0)
	# 背墙、内胆和前沿分别遮挡；铰链和箱体保持不动。
	var cover := points(LID)
	paint_piece(Transform2D(0,SHIFT)*cover,Transform2D(0,Vector2(0,-53))*cover,Color("bba996"))
	var opening := PackedVector2Array([HINGE,far,lip+WIDTH,lip,HINGE])
	draw_colored_polygon(opening,Color("160f0b"))
	draw_polyline(opening,Color("6d5132"),6,true)
	draw_polyline(opening,Color("af8650"),1.3,true)
	# 箱盖右侧的弧面与拱顶共用同一截面。只画面向观察者的外壳。
	var end := PackedVector2Array()
	for i in 13: end.append(rim(angle,i/12.0)+WIDTH)
	draw_colored_polygon(end,Color("33261a"))
	draw_polyline(end,Color("19140f"),3,true)
	for i in 12:
		var a := rim(angle,i/12.0)
		var b := rim(angle,(i+1)/12.0)
		if WIDTH.cross(b-a) > -0.001: break
		var face := PackedVector2Array([a,a+WIDTH,b+WIDTH,b])
		var u := rim(0,i/12.0)-SHIFT
		var v := rim(0,(i+1)/12.0)-SHIFT
		paint_piece(face,PackedVector2Array([u,u+WIDTH,v+WIDTH,v]),Color.WHITE)
		draw_line(a,b,Color("211b11"),2.2,true)
	if WIDTH.cross(raised-HINGE) < -0.001:
		# 内侧铺旧皮革，上沿铆钉和木纹跟随箱盖，避免一整块纯色遮片。
		var inner := PackedVector2Array([raised,raised+WIDTH,far,HINGE])
		paint_piece(inner,points([1066,553,1167,578,1161,616,1054,592]),Color("8d7153"))
		inner.append(raised)
		draw_polyline(inner,Color("1e170e"),7,true)
		draw_polyline(inner,Color("87613e"),3,true)
		var pivot := raised.lerp(far,0.5)
		for i in 4:
			draw_circle(inner[i].lerp(pivot,0.13),2.3,Color("ad844f"),true,-1,true)
		for k in [0.14,0.85]:
			var p: Vector2 = HINGE+WIDTH*k
			draw_line(p-WIDTH*0.055,p+WIDTH*0.055,Color("2b1b13"),8,true)
			draw_line(p-WIDTH*0.055,p+WIDTH*0.055,Color("966b40"),4,true)
		# 书本在箱内，只露出前沿上方的部分。
		var lift := smoothstep(0.36,0.93,t)
		if lift > 0:
			draw_set_transform(Vector2(1130,384),0.09)
			Props.paint(self,"note_book_front",Rect2(-32,-31,64,62),Color(1,1,1,lift))
			draw_set_transform(Vector2.ZERO)
	draw_line(lip,lip+WIDTH,Color("33251a"),6,true)
	draw_line(lip,lip+WIDTH,Color("977643"),2,true)
	outline(lifted_lid(),strength_for(&"BoxButton"))


func pail_shape(i: int) -> PackedVector2Array:
	# 两桶底部落在柜脚前方同一地面上，向画面深处移动时同步缩小。
	var depth := (bucket_x-35.0)*0.11 + 27.0*i
	var foot := Vector2(bucket_x+57+i*79,573-depth)
	var factor := 1.87-depth*0.005
	var shape := PackedVector2Array()
	for pt in points(PAIL):
		shape.append(foot+(pt-Vector2(564,451))*factor)
	return shape


func pails() -> void:
	for i in range(1,-1,-1):
		var shape := pail_shape(i)
		var bounds := area(shape)
		draw_set_transform(Vector2(bounds.get_center().x,bounds.end.y-6),0,Vector2(1,0.23))
		for j in 4: draw_circle(Vector2.ZERO,bounds.size.x*0.56-j*6,Color("120e0866"),true,-1,true)
		draw_set_transform(Vector2.ZERO)
		paint_piece(shape,points(PAIL),Color("d8cdb6") if i else Color.WHITE)
		outline(shape,strength_for(&"Bucket"))
		var center := bounds.position + bounds.size * Vector2(0.5,0.22)
		draw_arc(center,bounds.size.x*0.42,0,PI,32,Color("25170e"),5,true)
		draw_arc(center-Vector2(0,1),bounds.size.x*0.42,0,PI,32,Color("af8655"),1.6,true)

