extends Control
# 依次为时长、画面、说话者、字幕。切镜只由一个时钟驱动。
const INTRO := [
	[5.8,"paper","林默","59.00。还是 59.00。"],
	[4.8,"friend","阿泽","林默，别对着灯看单子了，你眼底都青了。"],
	[3.6,"grass","阿泽","槽里还有半捆新割的草——"],
	[5.5,"anger","林默","你毛质常年八十往外，当然不用操心下个月留不留棚！"],
	[5.6,"silence","林默","少拿那种眼神看我……\n有空管我，不如先去查查自己身上有没有毛病。"],
	[6.6,"promise","阿泽","……我去参加那个终审了。\n不管什么结果，天亮前回来告诉你。"],
	[3.1,"gone","",""],
	[4.6,"dawn","牧场广播","丰饶牧场定级月，第七日。\n请各棚编号保持静默，按时提交本日产出。"],
	[3.9,"sun","牧场广播","评定达标并通过终审者，将录入《卓越培养计划》。"],
	[2.0,"empty","林默","……阿泽？"]
]
const WARNING := "编号 059，本日定级若仍未满 60.00 分，将列入复检队列。\n通往终审区的门禁已锁定，请先前往流水线工作间。"
const EXIT := [
	[3.0,"threshold","林默","再不过 60，就轮到我进复检了……"],
	[3.3,"passage","林默","头顶有光在扫……别停。"],
	[3.5,"gate","",""],
	[4.0,"hand","林默","要是能到 85，就能进终审——就能去找阿泽。"],
	[3.8,"entry","山羊评委广播","059，今日定级分三轮。每轮开工前，听清新增守则。"],
	[2.8,"watch","林默","……85 分，我真的能做到吗？"],
	[4.3,"answer","山羊评委广播","定级与培养计划，是两个流程。\n059，请专注于眼前的订单。"],
	[2.6,"note","林默","……我知道了。"]
]
const Props = preload("res://scripts/props.gd")
const POV = preload("res://scripts/pov.gd")
const Gate = preload("res://assets/feishu/gate_red.png")
const Shed = preload("res://assets/feishu/sc_shed.png")
var room_art: Control
const Hall = preload("res://assets/feishu/sc_corridor.png")
const Entry = preload("res://assets/feishu/sc_entry.png")
const HANDLE_BOUNDS := Rect2(655,372,161,90)
const HANDLE_PIVOT := Vector2(773,407)
const HANDLE_EDGE := [
	Vector2(676,416), Vector2(681,406), Vector2(697,399), Vector2(754,397),
	Vector2(766,388), Vector2(781,389), Vector2(791,399), Vector2(792,411),
	Vector2(783,423), Vector2(767,427), Vector2(751,417), Vector2(718,417),
	Vector2(702,423), Vector2(693,433), Vector2(682,433), Vector2(675,426)
]
const Watch = preload("res://assets/feishu/icon_watch.png")
const WATCH_REGION := Rect2(120,146,914,928)
var watch_vignette := GradientTexture2D.new()
var aze: Texture2D
var shot := ""
var t := 0.0
var progress := 0.0
var elapsed := 0.0
var handle_highlight := false

func _ready() -> void:
	var falloff := Gradient.new()
	falloff.offsets = PackedFloat32Array([0.0,0.44,1.0])
	falloff.colors = PackedColorArray([Color("090f1100"),Color("090f1126"),Color("090f11f0")])
	watch_vignette.gradient = falloff
	watch_vignette.fill = GradientTexture2D.FILL_RADIAL
	watch_vignette.fill_from = Vector2(0.5,0.43)
	watch_vignette.fill_to = Vector2(0.98,0.43)
	watch_vignette.width = 512
	watch_vignette.height = 288

func frame(id: String, seconds: float, length: float, total: float):
	shot = id
	t = seconds
	progress = clampf(t/length,0,1)
	elapsed = total
	align_room(id)
	queue_redraw()

func backdrop(tex: Texture2D, focus: Vector2, zoom: float, tint := Color.WHITE):
	draw_texture_rect(tex,Rect2(focus*(1.0-zoom),Vector2(1280,720)*zoom),false,tint)

func set_handle_highlight(value: bool):
	handle_highlight = value
	queue_redraw()

func workshop_door():
	var turn := smoothstep(0.0,0.32,t)
	var push := smoothstep(0.25,1.0,t)
	var zoom := 1.0 + 0.16*push
	var offset := HANDLE_PIVOT*(1.0-zoom)
	backdrop(Entry,HANDLE_PIVOT,zoom)
	if t <= 0.0:
		if handle_highlight: light(HANDLE_PIVOT-Vector2(30,0),84,Color("ffe0a54d"))
		return
	var lever := PackedVector2Array(HANDLE_EDGE)
	var original_uv := PackedVector2Array()
	var plate_uv := PackedVector2Array()
	for point in lever:
		original_uv.append(point/Entry.get_size())
		plate_uv.append((point+Vector2(-17,54))/Entry.get_size())
	draw_set_transform(offset,0.0,Vector2.ONE*zoom)
	draw_polygon(lever,PackedColorArray([Color.WHITE]),plate_uv,Entry)
	var angle := -0.32*turn
	draw_set_transform(offset+(HANDLE_PIVOT-HANDLE_PIVOT.rotated(angle))*zoom,angle,Vector2.ONE*zoom)
	draw_polygon(lever,PackedColorArray([Color.WHITE]),original_uv,Entry)
	draw_set_transform(offset,0.0,Vector2.ONE*zoom)
	if push > 0.0:
		var gap := 47.0*push
		draw_colored_polygon(PackedVector2Array([Vector2(812,200),Vector2(812+gap,208),
			Vector2(812+gap,617),Vector2(812,637)]),Color("0c1212"))
	draw_set_transform(Vector2.ZERO)

func light(pos: Vector2, radius: float, color: Color):
	for i in range(16,0,-1):
		draw_circle(pos,radius*i/16.0,Color(color,color.a/16.0))

func receipt(center: Vector2, angle: float):
	draw_set_transform(center,angle)
	var hands := Rect2(-349,-139,698,698)
	POV.paint(self,POV.Pose.PAPER,hands)
	Props.paint(self,"score_slip",Rect2(-186,-232,372,1090))
	draw_rect(Rect2(-166,-134,332,51),Color("f4e7c9"))
	draw_string(ThemeDB.fallback_font,Vector2(-162,-100),"定级月                    第六日",HORIZONTAL_ALIGNMENT_CENTER,324,23,Color("403324"))
	POV.paint(self,POV.Pose.PAPER,hands,true)
	draw_set_transform(Vector2.ZERO)

func watch_closeup(breath: float) -> void:
	var lift := smoothstep(0.0,0.64,t)
	var lower := 1.0 - lift
	backdrop(Entry,Vector2(640,310),1.09+0.065*lift,Color("8b8477"))
	draw_texture_rect(watch_vignette,Rect2(0,0,1280,720),false)
	var center := Vector2(643+95*lower,296+182*lower+breath*2.5)
	draw_set_transform(center,-0.12+0.16*lower+breath*0.009)
	var grip := Rect2(-21,-139,485,485)
	POV.paint(self,POV.Pose.GRAB,grip)
	draw_texture_rect_region(Watch,Rect2(-166,-146,268,272),WATCH_REGION)
	POV.paint(self,POV.Pose.GRAB,grip,true)
	draw_set_transform(Vector2.ZERO)
	# 袖口沉进前景阴影，视线停在表盘和指尖。
	for y in range(500,720,4):
		var shade := smoothstep(505.0,615.0,float(y))
		draw_rect(Rect2(0,y,1280,4),Color(0.032,0.045,0.05,shade))

func align_room(id: String):
	# 放到下层的宿舍沿用探索状态，清晨镜头落定时道具和热区重合。
	room_art.visible = id in ["dawn","sun","empty","threshold"]
	if id == "threshold":
		room_art.pivot_offset = Vector2(1090,185)
		room_art.scale = Vector2.ONE*(1.0+smoothstep(0.0,1.0,progress)*0.38)
	elif room_art.visible:
		var pull := smoothstep(35.0,45.4,elapsed)
		room_art.pivot_offset = Vector2(334,365)
		room_art.scale = Vector2.ONE*(1.25-0.25*pull)
		room_art.position = Vector2(0,91*room_art.scale.y*(1.0-pull))
		room_art.modulate = Color("a2bbbf").lerp(Color("c8d6ce"),pull)

func _draw():
	var ease := smoothstep(0.0,1.0,progress)
	var breath := sin(elapsed*1.26)
	if shot == "workshop_door":
		workshop_door()
	elif shot in ["passage","gate","hand","entry","watch","answer","note"]:
		if shot == "passage":
			backdrop(Hall,Vector2(640,310),1.0+ease*0.135)
			var x := lerpf(-150,1450,ease)
			draw_colored_polygon(PackedVector2Array([Vector2(302,12),Vector2(337,12),Vector2(x+160,720),Vector2(x-160,720)]), Color("ffe6b41f"))
		elif shot in ["gate","hand"]:
			backdrop(Gate,Vector2(740,370),1.0+0.07*(ease if shot == "gate" else 1.0))
			if shot == "hand":
				var rise := 165.0*(1-smoothstep(0.0,0.8,t))
				var palm := Rect2(740,285+rise,440,440)
				POV.paint(self,POV.Pose.PALM,palm)
				Props.paint(self,"bell",Rect2(840,312+rise,215,218))
				POV.paint(self,POV.Pose.PALM,palm,true)
		elif shot == "watch":
			watch_closeup(breath)
		else:
			backdrop(Entry,Vector2(640,300),1.0+0.085*smoothstep(13.8,27.3,elapsed))
			if shot == "note":
				Props.paint(self,"note_book_front",Rect2(385,129+120*(1-ease),510,485))
	elif shot == "threshold":
		light(Vector2(1145,100)+Vector2(55,-85)*ease*0.38,142,Color("ff4b3266"))
	elif shot not in ["dawn","sun","empty"]:
		memory(ease,breath)
	# 柔暗的上下边缘为字幕留出空间。
	for i in 32:
		draw_rect(Rect2(0,i*3,1280,3),Color(0.026,0.027,0.025,0.61*(1.0-i/32.0)))
		draw_rect(Rect2(0,716-i*5,1280,5),Color(0.015,0.022,0.018,0.94*(1.0-i/32.0)))
	var black := 0.0
	if shot in ["paper","passage","dawn"]: black = 1.0-smoothstep(0.0,0.72,t)
	if shot in ["gone","threshold"]: black = smoothstep(0.5,1.0,progress)
	if black > 0: draw_rect(Rect2(0,0,1280,720),Color(0.01,0.01,0.01,black))

func memory(ease: float, breath: float):
	backdrop(Shed,Vector2(334,365),1.25,Color("625e61"))
	light(Vector2(421,310),492,Color("ffc36888"))
	var depart := smoothstep(31.9,33.1,elapsed)
	if aze and elapsed >= 4.6 and depart < 1.0:
		var opacity := smoothstep(4.6,6.1,elapsed)*(1-depart)
		draw_set_transform(Vector2(457,531),0.0,Vector2(1.0,0.16))
		draw_circle(Vector2.ZERO,111,Color(0.03,0.02,0.01,0.62*opacity))
		draw_set_transform(Vector2.ZERO)
		draw_texture_rect(aze,Rect2(291,52+breath*2,324,488),false,Color(1,0.93,0.78,opacity))
	if shot == "paper":
		var down := smoothstep(4.25,5.8,t)
		receipt(Vector2(634+down*199,285+ease*40+down*430+breath*4),-0.046+0.12*down)
	elif shot in ["anger","silence"]:
		var lower := 1.0-smoothstep(14.2,15.3,elapsed)+smoothstep(22.1,25.3,elapsed)
		receipt(Vector2(841,520+lower*438+breath*4),0.095+breath*0.012)
