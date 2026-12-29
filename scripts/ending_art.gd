extends Control

const POV = preload("res://scripts/pov.gd")
const Props = preload("res://scripts/props.gd")
const ARCHIVE := preload("res://assets/props/sc_specimen.png")
const ENTRY := preload("res://assets/feishu/sc_entry.png")
const CORRIDOR := preload("res://assets/feishu/sc_corridor.png")
const GATE := preload("res://assets/feishu/gate_off.png")
const CHAMBER := preload("res://assets/feishu/sc_archive.png")
const GALLERY := preload("res://assets/ending/sc_gallery.png")
const GALLERY_OPEN := preload("res://assets/ending/sc_gallery_open.png")
const REVIEW := preload("res://assets/ending/sc_review.png")
const EXIT := preload("res://assets/ending/sc_exit.png")
const REVIEW_ARCHIVE := preload("res://assets/ending/sc_specimen.png")
const AZE := preload("res://assets/cast/aze_shadow.png")
const LINMO := preload("res://assets/cast/linmo.png")
const AZE_CROP := Rect2(274, 0, 556, 1514)
var armed := false
const SCREEN := Rect2(0,0,1280,720)
var mode := ""
var unlocked := false
var opening := 0.0
var bell := Vector2.ZERO
var sensor := Vector2.ZERO
var time := 0.0
var refusal_step := 0
var review_archive := false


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
				if review_archive:
					draw_texture_rect(REVIEW_ARCHIVE, Rect2(245, 0, 1280, 720), false)
					draw_texture_rect(LINMO, Rect2(784, 182, 212, 312), false)
					draw_rect(Rect2(698, 150, 365, 348), Color("9bcad41e"))
				else:
					# 原图底部旧字幕与 S6 归档号冲突，正文由 ending.gd 提供。
					draw_texture_rect(ARCHIVE,Rect2(196,-12,1435,820),false)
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
			rect(0,0,1280,720,"06171be0")
			draw_texture_rect(DISPLAY,Rect2(450,218,380,209),false)
		"papers":
			draw_texture_rect(ENTRY,SCREEN,false)
			rect(0,0,1280,720,"090d0cc2")
			for i in 30:
				draw_rect(Rect2(0,450+i*9,1280,9),Color(0.025,0.038,0.035,0.93*i/29.0))
		"bell":
			draw_texture_rect(CORRIDOR,SCREEN,false)
			rect(0,0,1280,720,"030f159e")
			# 让袖口延伸到字幕框后方，避免露出精灵图的裁切边。
			draw_set_transform(Vector2(587,244),-0.44)
			var hand := Rect2(-227,-43,329,329)
			POV.paint(self,POV.Pose.OFFER,hand)
			draw_set_transform(Vector2(587,244),sin(time*10)*0.16*exp(-time*2.3))
			Props.paint(self,"bell",Rect2(-120,-151,240,260))
			draw_set_transform(Vector2.ZERO)
			rect(0,518,1280,202,"081518")
		"gate":
			draw_gate()
		"black":
			draw_rect(SCREEN,Color.BLACK)
		"gallery", "gallery_clue":
			draw_gallery(false)
		"review_intro", "review", "review_answer", "review_prompt", "review_choice", "review_confirm", "archive_notice":
			draw_texture_rect(REVIEW, SCREEN, false)
		"refusal":
			match refusal_step:
				0: draw_texture_rect(REVIEW, SCREEN, false)
				1: draw_texture_rect(REVIEW, SCREEN, false)
				2: draw_gallery(true)
		"rescued":
			draw_texture_rect(EXIT, SCREEN, false)
		"failure","end":
			draw_texture_rect(CORRIDOR,SCREEN,false)
			rect(0,0,1280,720,"031014ed")


func draw_gallery(open: bool) -> void:
	draw_texture_rect(GALLERY_OPEN if open else GALLERY, SCREEN, false)
	if open:
		return
	draw_texture_rect_region(AZE, Rect2(1006, 157, 129, 351), AZE_CROP, Color("698981"))
	draw_rect(Rect2(961, 162, 247, 338), Color("aee2f21b"))
	for i in 3:
		var offset := float(i) * 8.0
		draw_line(Vector2(1175 + offset, 169), Vector2(1050 + offset, 474), Color("e6fbef19"), 2.0, true)


func draw_gate():
	# 三张图已含灯、铭牌和显示屏。锁舌退入左侧，门缝后露出标本间。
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
	if unlocked: return
	if armed:
		draw_circle(sensor,84+sin(time*3)*3,Color("ffe5b448"),false,2,true)
	if bell.distance_to(Vector2(245,541)) < 10:
		draw_circle(bell,83,Color("0c1a1ee6"))
		draw_circle(bell,82,Color("c59750"),false,2,true)
	var grip := Rect2(bell+Vector2(8,-52),Vector2(138,138))
	var lifted := bell.distance_to(Vector2(245,541)) > 10
	if lifted: POV.paint(self,POV.Pose.GRAB,grip)
	Props.paint(self,"bell",Rect2(bell-Vector2(74,74),Vector2(148,148)))
	if lifted: POV.paint(self,POV.Pose.GRAB,grip,true)
