extends Control

const ActorStates = preload("res://scripts/actor_states.gd")
const Props = preload("res://scripts/props.gd")
const ENTRY := preload("res://assets/feishu/sc_entry.png")
const CORRIDOR := preload("res://assets/feishu/sc_corridor.png")
const GATE := preload("res://assets/feishu/gate_off.png")
const CHAMBER := preload("res://assets/feishu/sc_archive.png")
const GALLERY := preload("res://assets/ending/sc_gallery.png")
const GALLERY_OPEN := preload("res://assets/ending/sc_gallery_open.png")
const REVIEW := preload("res://assets/ending/sc_review.png")
const EXIT := preload("res://assets/ending/sc_exit.png")
const REVIEW_ARCHIVE := preload("res://assets/ending/sc_specimen.png")
var armed := false
const SCREEN := Rect2(0,0,1280,720)
var mode := ""
var unlocked := false
var opening := 0.0
var entry_progress := 0.0
var reduce_flashes := false
var bell := Vector2.ZERO
var bell_home := Vector2.ZERO
var sensor := Vector2.ZERO
var time := 0.0
var refusal_step := 0


func _process(delta):
	if mode in ["gate","bell"]:
		time += delta
		queue_redraw()


func rect(x,y,w,h,color):
	draw_rect(Rect2(x,y,w,h),Color(color))


func polygon(points,color):
	draw_colored_polygon(PackedVector2Array(points),Color(color))


func _ready():
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

const LOCKED := preload("res://assets/feishu/gate_red.png")
const GREEN := preload("res://assets/feishu/gate_green.png")
const DISPLAY := preload("res://assets/ui/ui_rating_display.png")


func _draw():
	match mode:
		"title","archive":
			if mode == "archive":
				rect(0,0,1280,720,"0a1214")
				draw_texture_rect(REVIEW_ARCHIVE, Rect2(245, 0, 1280, 720), false)
				var specimen := ActorStates.specimen("林默")
				var width := 310.0 * specimen.get_size().aspect()
				case_shadow(Vector2(885, 472))
				draw_texture_rect(specimen, Rect2(885.0 - width / 2.0, 164, width, 310), false, Color("cbdfe1"))
				glass(Rect2(698, 150, 365, 338))
			else:
				draw_texture_rect(ENTRY,SCREEN,false)
				rect(0,0,1280,720,"07181e75")
				draw_set_transform(Vector2(931,670),0,Vector2(1,0.14))
				for i in range(8):
					draw_circle(Vector2.ZERO,137-i*9,Color("090c1120"))
				draw_set_transform(Vector2.ZERO)
			for i in range(256):
				draw_rect(Rect2(i*5,0,5,720),Color(0.025,0.061,0.072,0.97-0.94*smoothstep(87,159,i)))
		"final":
			draw_texture_rect(ENTRY,SCREEN,false)
			rect(0,0,1280,720,"06171bc9")
			draw_texture_rect(DISPLAY,Rect2(197,173,470,258),false)
		"papers":
			draw_texture_rect(ENTRY,SCREEN,false)
			rect(0,0,1280,720,"090d0cc2")
		"bell":
			draw_texture_rect(CORRIDOR,SCREEN,false)
			# 镜头留在林默和走廊，铃声由音效衔接下一镜的门禁。
			rect(0,0,1280,720,"030f1578")
		"gate":
			draw_gate()
		"black":
			draw_rect(SCREEN,Color.BLACK)
		"gallery", "gallery_clue":
			draw_gallery(false)
		"review_bucket", "review_intro", "review", "review_answer", "review_prompt", "review_choice", "review_confirm", "archive_notice":
			draw_texture_rect(REVIEW, SCREEN, false)
		"refusal":
			match refusal_step:
				0: draw_texture_rect(REVIEW, SCREEN, false)
				1: draw_texture_rect(REVIEW, SCREEN, false)
				2: draw_gallery(true)
		"rescued":
			draw_texture_rect(EXIT, SCREEN, false)
			# 让两人同框，半身从画面底部出画，中央保留日出和归途。
			var lin := ActorStates.portrait("lin_hope")
			var aze := ActorStates.portrait("aze_smile")
			var left_width := 416.0 * lin.get_size().aspect()
			var right_width := 461.0 * aze.get_size().aspect()
			# 林默望向阿泽，反向构图时将编号留在画面外。
			draw_texture_rect(lin, Rect2(2, 359, -left_width, 416), false, Color("fff2dc"))
			draw_texture_rect(aze, Rect2(1280 - right_width, 263, right_width, 461), false, Color("fff2dc"))
		"failure","end":
			draw_texture_rect(CORRIDOR,SCREEN,false)
			rect(0,0,1280,720,"031014ed")


func draw_gallery(open: bool) -> void:
	draw_texture_rect(GALLERY_OPEN if open else GALLERY, SCREEN, false)
	if has_node("AzeCabinet"):
		case_shadow(Vector2(1064, 473))
	if not open:
		glass(Rect2(959, 171, 224, 299))


func case_shadow(feet: Vector2) -> void:
	draw_set_transform(feet, 0, Vector2(1, 0.15))
	for i in 8:
		draw_circle(Vector2.ZERO, 60 - 4 * i, Color("0c171824"))
	draw_set_transform(Vector2.ZERO)


func glass(bounds: Rect2) -> void:
	draw_rect(bounds, Color("9bcad414"))
	var from := bounds.position + Vector2(bounds.size.x * 0.41, 6)
	var to := bounds.position + Vector2(7, bounds.size.y * 0.77)
	draw_line(from, to, Color("d6edf920"), 13, true)
	draw_line(from + Vector2(14, 0), to + Vector2(14, 0), Color("d6edf92c"), 3, true)


func draw_gate():
	# 三张图已含灯、铭牌和显示屏。锁舌退入左侧，门缝后露出标本间。
	# 进入时对准门缝推进，在明亮通道内转入展厅。
	if entry_progress > 0.0:
		var scale_in := 1.0 + 1.8 * entry_progress
		var focus := Vector2(537, 370).lerp(SCREEN.get_center(), entry_progress)
		draw_set_transform(focus - Vector2(537, 370) * scale_in, 0, Vector2.ONE * scale_in)
	draw_texture_rect(GREEN if unlocked else (LOCKED if armed else GATE),SCREEN,false)
	if opening > 0:
		var gap := 214.0 * opening
		var slit := Rect2(646-gap,114,gap,513)
		draw_texture_rect_region(CHAMBER,slit,Rect2(244-gap,120,gap,513))
		draw_texture_rect_region(GREEN,Rect2(265,114,381-gap,513),Rect2(265+gap,114,381-gap,513))
		rect(642-gap,114,5,513,"251f17")
		for x_edge in [265.0,646.0]:
			rect(x_edge-3,112,6,516,"251c12")
		for y_edge in [113.0,627.0]:
			rect(263,y_edge-3,386,6,"251c12")
		draw_rect(slit,Color(0.01,0.04,0.05,0.3))
		var x := 646-gap*0.5+sin(time*2.6)*gap*0.22
		polygon([Vector2(646-gap*0.55,121),Vector2(646-gap*0.45,121),Vector2(x+gap*0.23,624),Vector2(x-gap*0.23,624)],Color(0.95,0.98,1,0.24*opening))
	rect(0,0,1280,92,"081011ad")
	rect(0,596,1280,124,"081213bc")
	if unlocked:
		draw_set_transform(Vector2.ZERO)
		if entry_progress > 0.0:
			if not reduce_flashes:
				draw_rect(SCREEN, Color(0.74, 0.88, 0.96, 0.42 * sin(entry_progress * PI)))
			draw_texture_rect(GALLERY, SCREEN, false, Color(1, 1, 1, smoothstep(0.32, 1.0, entry_progress)))
		return
	if armed:
		draw_circle(sensor,84+sin(time*3)*3,Color("ffe5b448"),false,2,true)
	# 铃铛悬在门边的挂钩，取下时底座留在原位。
	draw_circle(bell_home,83,Color("0c1a1ee6"))
	draw_circle(bell_home,82,Color("c59750"),false,2,true)
	var hook := bell_home + Vector2(6,-60)
	draw_circle(hook,10,Color("271c13"),true,-1,true)
	draw_circle(hook,8,Color("af7f4d"),true,-1,true)
	draw_circle(hook + Vector2(-2,-2),4,Color("f5d89f"),true,-1,true)
	Props.paint(self,"bell",Rect2(bell-Vector2(74,74),Vector2(148,148)))
