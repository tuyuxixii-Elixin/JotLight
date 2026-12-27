extends RefCounted
# C04 图集从左到右、从上到下。先画掌心，再画物件，最后盖上指尖。
enum Pose { IDLE, REACH, GRAB, LIGHT, PAPER, PALM, CLENCH, OFFER }
const UNDER := preload("res://assets/motion/pov_under.png")
const OVER := preload("res://assets/motion/pov_over.png")


static func paint(canvas: CanvasItem, pose: int, box: Rect2, front := false):
	var tex: Texture2D = OVER if front else UNDER
	var cell := tex.get_size() / Vector2(4,2)
	var uv := Rect2(Vector2(pose%4, floori(pose/4.0))*cell,cell)
	canvas.draw_texture_rect_region(tex,box,uv,Color("f6e4c9"),false,true)


static func light(canvas: CanvasItem):
	var hand := Rect2(840,409,178,178)
	paint(canvas,Pose.LIGHT,hand)
	canvas.draw_set_transform(Vector2(903,469),-0.95)
	canvas.draw_circle(Vector2(0,-77),35,Color("c598f943"))
	canvas.draw_circle(Vector2(0,-77),18,Color("ceb3fc6a"))
	canvas.draw_set_transform(Vector2(903,469),0.62)
	var props = preload("res://scripts/props.gd")
	props.paint(canvas,"uvlamp",Rect2(-104,-46,160,92))
	canvas.draw_set_transform(Vector2.ZERO)
	paint(canvas,Pose.LIGHT,hand,true)
