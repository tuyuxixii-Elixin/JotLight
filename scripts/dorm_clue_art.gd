extends Control

const Art = preload("res://scripts/shed_art.gd")
var subject := ""

func show_subject(value: String) -> void:
	subject = value
	visible = not subject.is_empty()
	queue_redraw()


func _draw() -> void:
	if subject == "lock_note":
		draw_set_transform(size/2,-0.065)
		var shape := PackedVector2Array([Vector2(-140,-169),Vector2(110,-169),Vector2(135,-140),Vector2(134,147),Vector2(116,162),Vector2(-140,158)])
		draw_colored_polygon(shape,Color("d4b786"))
		shape.append(shape[0])
		draw_polyline(shape,Color("634329"),4,true)
		draw_circle(Vector2(-110,-142),8,Color("453523"),true,-1,true)
		draw_line(Vector2(-110,-143),Vector2(-146,-200),Color("7c5b34"),6,true)
		draw_rect(Rect2(-139,-104,273,41),Color("7d3826"))
		draw_string(ThemeDB.fallback_font,Vector2(-130,-75),"质检灯 · 检修签",HORIZONTAL_ALIGNMENT_CENTER,262,23,Color("f7dfb3"))
		var rows := ["灯管有裂纹。", "漆面与纸面仍可照验。", "", "沿刮痕缓慢扫过。", "勿直视灯管。"]
		for i in rows.size():
			var y := -18.0+i*34.0
			draw_line(Vector2(-115,y+7),Vector2(110,y+7),Color("a68759"),1,true)
			draw_string(ThemeDB.fallback_font,Vector2(-110,y),rows[i],HORIZONTAL_ALIGNMENT_LEFT,224,19,Color("503c29"))
		draw_set_transform(Vector2.ZERO)
	elif subject == "leave":
		draw_set_transform(size / 2 + Vector2(-86,53),-0.53,Vector2(1.25,1.25))
		Art.paint_key(self)
		draw_set_transform(Vector2.ZERO)

