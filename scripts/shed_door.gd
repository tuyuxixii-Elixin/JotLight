extends RefCounted

# 门、桶和箱子全程保留原画。锁头固定在第一枚螺钉上，钥匙尖跟随落点滑入。
const INK := Color("20150e")

func paint(canvas, t: float) -> void:
	var turn := smoothstep(0.33,0.52,t)
	var center: Vector2 = canvas.KEY_HOLE
	canvas.draw_circle(center+Vector2(0,2),14.0,Color("120d08ac"),true,-1,true)
	canvas.draw_circle(center,13.6,INK,true,-1,true)
	canvas.draw_circle(center,12.3,Color("906632"),true,-1,true)
	canvas.draw_arc(center,10.5,3.6,5.85,22,Color("f0c97c"),1.7,true)
	canvas.draw_circle(center,8.3,Color("48311c"),true,-1,true)
	canvas.draw_circle(center,3.5,Color("100c09"),true,-1,true)
	var slot := Vector2.DOWN.rotated(turn*PI/2.0)
	canvas.draw_line(center,center+slot*6,Color("100c09"),3.5,true)
	if t <= 0.0: return
	var tip: Vector2 = canvas.key_at.lerp(center,smoothstep(0.0,0.18,t))
	var depth := smoothstep(0.18,0.33,t)
	var length := lerpf(canvas.KEY_LENGTH,82,depth)
	var direction: float = canvas.KEY_ANGLE - depth*0.16
	var bow: Vector2 = tip - Vector2.from_angle(direction)*length*canvas.KEY_SCALE
	var scale: Vector2 = Vector2(1.0,cos(turn*1.34))*canvas.KEY_SCALE
	canvas.draw_set_transform(bow,direction,scale)
	canvas.paint_key(canvas,0.0,length)
	canvas.draw_set_transform(Vector2.ZERO)

