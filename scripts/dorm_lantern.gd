extends Control

const POV = preload("res://scripts/pov.gd")
const Props = preload("res://scripts/props.gd")
var point := Vector2(1010, 118)
var holding := false
var halo := GradientTexture2D.new()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0,0.47,0.67,0.73,0.93,1.0])
	grad.colors = PackedColorArray([Color("e1caff19"),Color("9254ff56"),Color("855aff63"),Color("bea4fc45"),Color("573d8f27"),Color("4c298d00")])
	halo.gradient = grad
	halo.fill = GradientTexture2D.FILL_RADIAL
	halo.fill_from = Vector2(0.5,0.5)
	halo.fill_to = Vector2(1.0,0.5)
	halo.width = 192
	halo.height = 192


func track(pos: Vector2, pressed: bool) -> void:
	point = pos
	holding = pressed
	queue_redraw()


func _draw() -> void:
	# 光心始终是鼠标点。靠近右边时换握姿，手掌不会遮住尚未扫到的字。
	var left := point.x > 1030
	var mirror := Vector2(-1 if left else 1, 1)
	var fade := 1.0 if holding else 0.72
	var tilt := -0.38 if point.y > 445 else 0.53
	var origin := point + Vector2(127,0).rotated(tilt) * mirror
	draw_texture_rect(halo, Rect2(point-Vector2(87,87),Vector2(174,174)), false, Color(1,1,1,fade))
	draw_set_transform(point, -tilt if left else tilt, mirror)
	draw_polygon(PackedVector2Array([Vector2(3,-48),Vector2(131,-22),Vector2(131,22),Vector2(3,48)]),
		PackedColorArray([Color(0.7,0.43,1,0.01),Color(0.75,0.6,1,0.23*fade),Color(0.75,0.6,1,0.28*fade),Color(0.7,0.43,1,0.01)]))
	draw_set_transform(origin,0,mirror)
	var hand := Rect2(3,-24,152,152)
	POV.paint(self,POV.Pose.LIGHT,hand)
	draw_set_transform(origin, -tilt if left else tilt, mirror)
	Props.paint(self,"uvlamp",Rect2(-22,-39,134,81))
	draw_set_transform(origin, -tilt if left else tilt, mirror * Vector2(0.56,1))
	draw_circle(Vector2(1,0),26,Color("875de48f"),true,-1,true)
	draw_circle(Vector2(1,0),19,Color("debaffaf"),true,-1,true)
	draw_set_transform(origin,0,mirror)
	POV.paint(self,POV.Pose.LIGHT,hand,true)
	draw_set_transform(Vector2.ZERO)

