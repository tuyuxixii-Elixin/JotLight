extends Control

var subject := ""

func show_subject(value: String) -> void:
	subject = value
	visible = not subject.is_empty()
	queue_redraw()

func _draw() -> void:
	if subject == "lock_note":
		draw_set_transform(Vector2(172, 245), -0.10)
		var edge := PackedVector2Array([Vector2(-113,-149),Vector2(98,-152),Vector2(113,-133),Vector2(108,144),Vector2(89,150),Vector2(-107,141)])
		draw_colored_polygon(edge, Color("cdb481"))
		edge.append(edge[0])
		draw_polyline(edge, Color("745235"), 3, true)
		draw_circle(Vector2(-83,-123),7,Color("4a3523"),true,-1,true)
		draw_line(Vector2(-83,-123),Vector2(-100,-172),Color("725135"),5,true)
		draw_rect(Rect2(-88,-89,174,29),Color("725143"))
		for index in 3:
			var y := -29.0 + 49.0 * index
			for stroke in index + 1:
				draw_line(Vector2(-77+stroke*7,y-8), Vector2(-77+stroke*7,y+11), Color("79533b"), 2.5, true)
			draw_line(Vector2(-40,y+11),Vector2(77,y+9),Color("927451"),2,true)
			draw_line(Vector2(-40,y+18),Vector2(52,y+17),Color("ab875b"),1,true)
		draw_set_transform(Vector2.ZERO)
	elif subject == "crate":
		# 把黄铜轮锁覆在原箱盖的锁鼻上，右侧面板负责实际转动。
		var housing := Rect2(73, 227, 106, 44)
		draw_rect(housing.grow(2), Color("241e16"))
		draw_rect(housing, Color("8f713e"))
		draw_rect(housing.grow(-3), Color("ad8950"), false, 2)
		for index in 3:
			var slot := Rect2(86 + index * 26, 236, 21, 25)
			draw_rect(slot, Color("2b241b"))
			draw_line(slot.position + Vector2(6, 13), slot.position + Vector2(15, 13), Color("d2b077"), 2, true)
	elif subject == "leave":
		draw_set_transform(Vector2(171,244), -0.53)
		var teeth := PackedVector2Array([Vector2(-56,-10),Vector2(130,-10),Vector2(133,19),Vector2(115,19),Vector2(115,9),Vector2(104,9),Vector2(104,26),Vector2(86,26),Vector2(86,9),Vector2(70,9),Vector2(70,4),Vector2(-56,4)])
		draw_colored_polygon(teeth,Color("a97742"))
		teeth.append(teeth[0])
		draw_polyline(teeth,Color("32261b"),4,true)
		draw_line(Vector2(-52,-6),Vector2(125,-6),Color("d8b177"),3,true)
		draw_arc(Vector2(-86,-3),33,0,TAU,40,Color("32261b"),20,true)
		draw_arc(Vector2(-86,-3),33,0,TAU,40,Color("ac804d"),15,true)
		draw_arc(Vector2(-86,-3),36,3.48,5.9,20,Color("e4be83"),3,true)
		draw_set_transform(Vector2.ZERO)
