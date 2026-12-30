extends Control
# 依次为时长、画面、说话者、字幕。切镜只由一个时钟驱动。
const MORNING_SECOND_LINE := 8.25
const SHADOW := Rect2(357,52,324,488)
const INTRO := [
	[4.6,"dawn","牧场广播","丰饶牧场定级月，第七日。\n请各棚编号保持静默，按时提交本日产出。"],
	[3.9,"sun","牧场广播","评定达标并通过终审者，将录入《卓越培养名录》。"],
	[5.8,"paper","林默","59.00。还是 59.00。"],
	[4.8,"friend","阿泽","林默，别对着灯看单子了，你眼底都青了。"],
	[3.6,"grass","阿泽","槽里还有半捆新割的草——"],
	[5.5,"anger","林默","你毛质常年八十往外，当然不用操心下个月留不留棚！"],
	[5.6,"silence","林默","少拿那种眼神看我……\n有空管我，不如先去查查自己身上有没有毛病。"],
	[6.6,"promise","阿泽","……我去参加那个终审了。\n不管什么结果，天亮前回来告诉你。"],
	[3.1,"gone","",""],
	[2.0,"empty","",""]
]
const WARNING := "编号 059，本日定级若仍未满 60.00 分，将列入复检队列。\n通往终审区的门禁已锁定，请先前往流水线工作间。"
const EXIT := [
	[3.0,"threshold","林默","再不过 60，就轮到我进复检了……"],
	[5.0,"passage","林默","头顶有光在扫……别停。"],
	[3.5,"gate","",""],
	[4.0,"entry","山羊评委广播","059，今日定级已经开始。请依次完成三轮生产考核。"],
	[4.6,"hand","林默","……60 分，只差一分。要是能到 85 分，我就能找到阿泽了。"],
	[4.3,"answer","山羊评委广播","定级与培养计划，是两个流程。\n059，请专注于眼前的订单。"],
	[2.6,"note","林默","……我知道了。"],
	[5.8,"waste","山羊评委广播","已领取的生产物资不得擅自丢弃。任何浪费行为，均视为牲畜主动放弃获得优秀评价的机会。"]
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
var glow := GradientTexture2D.new()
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
	glow.gradient = Gradient.new()
	glow.gradient.offsets = PackedFloat32Array([0.0,0.42,0.8,1.0])
	glow.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0.55),Color(1,1,1,0.105),Color(1,1,1,0)])
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5,0.5)
	glow.fill_to = Vector2(1.0,0.5)
	glow.width = 512
	glow.height = 512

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
	var turn := smoothstep(0.0,0.20,t)*(1.0-smoothstep(0.21,0.36,t))
	backdrop(Entry,HANDLE_PIVOT,1.0)
	if t <= 0.0:
		if handle_highlight:
			var contour := PackedVector2Array(HANDLE_EDGE)
			contour.append(contour[0])
			draw_polyline(contour, Color("f2b65f44"), 10, true)
			draw_polyline(contour, Color("ffe0a5"), 2.0, true)
		return
	var lever := PackedVector2Array(HANDLE_EDGE)
	var original_uv := PackedVector2Array()
	var plate_uv := PackedVector2Array()
	for point in lever:
		original_uv.append(point/Entry.get_size())
		plate_uv.append((point+Vector2(-17,54))/Entry.get_size())
	draw_polygon(lever,PackedColorArray([Color.WHITE]),plate_uv,Entry)
	var angle := -0.32*turn
	draw_set_transform(HANDLE_PIVOT-HANDLE_PIVOT.rotated(angle),angle)
	draw_polygon(lever,PackedColorArray([Color.WHITE]),original_uv,Entry)
	draw_set_transform(Vector2.ZERO)

func light(pos: Vector2, radius: float, color: Color):
	draw_texture_rect(glow, Rect2(pos - Vector2.ONE*radius, Vector2.ONE*radius*2.0), false, color)

func receipt(center: Vector2, angle: float):
	draw_set_transform(center,angle)
	var hands := Rect2(-349,-44,698,698)
	POV.paint(self,POV.Pose.PAPER,hands)
	var slip := Props.get_art("score_slip")
	var height := 336.0 / slip.get_size().aspect()
	draw_texture_rect(slip,Rect2(-168,-222,336,height),false)
	var row := -222 + height * 0.078
	draw_rect(Rect2(-155,row,310,height*0.05),Color("f4e7c9"))
	draw_string(ThemeDB.fallback_font,Vector2(-150,row+34),"定级月                第六日",HORIZONTAL_ALIGNMENT_CENTER,300,23,Color("403324"))
	POV.paint(self,POV.Pose.PAPER,hands,true)
	draw_set_transform(Vector2.ZERO)

func watch_closeup(breath: float) -> void:
	var lift := smoothstep(0.0,0.64,t)
	backdrop(Entry,Vector2(640,310),1.09+0.065*lift,Color("8b8477"))
	draw_texture_rect(watch_vignette,Rect2(0,0,1280,720),false)
	# 链条和表盘绕同一吊点摆动。左侧角色立绘保留完整双手。
	var anchor := Vector2(734,-40)
	var swing := sin(t*3.4+0.85)*(0.15*exp(-t*0.9)+0.018)
	draw_set_transform(anchor,swing)
	var latch := 182.0 + lift*30.0 + breath*1.5
	light(Vector2(-16,latch+151),247,Color("daa35649"))
	for i in 17:
		var ring := Vector2(0,latch - i*14)
		draw_set_transform(anchor + ring.rotated(swing),swing,Vector2(0.31 if i%2 else 0.68,1))
		draw_arc(Vector2.ZERO,10,0,TAU,24,Color("2b1a0f"),7,true)
		draw_arc(Vector2.ZERO,10,0,TAU,24,Color("ad6b2d"),3.6,true)
		draw_arc(Vector2.ZERO,10,PI*0.72,PI*1.54,10,Color("e8b665"),1.5,true)
	draw_set_transform(anchor,swing)
	draw_texture_rect_region(Watch,Rect2(-192,latch-29,326,331),WATCH_REGION)
	draw_set_transform(Vector2.ZERO)

func align_room(id: String):
	# 放到下层的宿舍沿用探索状态，清晨镜头落定时道具和热区重合。
	room_art.visible = id in ["empty","threshold"]
	if id == "threshold":
		room_art.pivot_offset = Vector2(1090,185)
		room_art.scale = Vector2.ONE*(1.0+smoothstep(0.0,1.0,progress)*0.38)
	elif room_art.visible:
		var pull := smoothstep(0.0,1.0,progress)
		room_art.pivot_offset = Vector2(334,365)
		room_art.scale = Vector2.ONE*(1.25-0.25*pull)
		room_art.position = Vector2(0,91*room_art.scale.y*(1.0-pull))
		room_art.modulate = Color("a2bbbf").lerp(Color("c8d6ce"),pull)

func _draw():
	var ease := smoothstep(0.0,1.0,progress)
	var breath := sin(elapsed*1.26)
	if shot in ["dawn","sun"]:
		draw_rect(Rect2(0,0,1280,720),Color("060709"))
		return
	if shot == "workshop_door":
		workshop_door()
	elif shot in ["passage","gate","hand","entry","answer","note","waste"]:
		if shot == "passage":
			backdrop(Hall,Vector2(640,310),1.0+ease*0.135)
			var x := lerpf(-150,1450,ease)
			draw_colored_polygon(PackedVector2Array([Vector2(302,12),Vector2(337,12),Vector2(x+160,720),Vector2(x-160,720)]), Color("e5faff38"))
		elif shot == "gate":
			backdrop(Gate,Vector2(740,370),1.0+0.07*smoothstep(0.0,0.70,progress))
		elif shot == "hand":
			watch_closeup(breath)
		else:
			backdrop(Entry,Vector2(640,300),1.0+0.085*smoothstep(13.8,27.3,elapsed))
			if shot == "note":
				Props.paint(self,"note_book_front",Rect2(385,129+120*(1-ease),510,485))
	elif shot == "threshold":
		light(Vector2(1145,225)+Vector2(55,40)*ease*0.38,100,Color("ffd49344"))
	elif shot not in ["dawn","sun","empty"]:
		memory(ease,breath)
	# 柔暗的上下边缘为字幕留出空间。
	for i in 32:
		draw_rect(Rect2(0,i*3,1280,3),Color(0.026,0.027,0.025,0.61*(1.0-i/32.0)))
		draw_rect(Rect2(0,716-i*5,1280,5),Color(0.015,0.022,0.018,0.94*(1.0-i/32.0)))
	var black := 0.0
	if shot in ["paper","passage","empty"]: black = 1.0-smoothstep(0.0,0.72,t)
	if shot in ["gone","threshold"]: black = smoothstep(0.5,1.0,progress)
	if black > 0: draw_rect(Rect2(0,0,1280,720),Color(0.01,0.01,0.01,black))

func memory(ease: float, breath: float):
	backdrop(Shed,Vector2(334,365),1.25,Color("625e61"))
	light(Vector2(421,310),492,Color("ffc36888"))
	var depart := smoothstep(0.05,0.68,progress) if shot == "gone" else 0.0
	if aze and shot != "paper" and depart < 1.0:
		var opacity := 1.0-depart
		draw_set_transform(Vector2(519,531),0.0,Vector2(1.0,0.16))
		draw_circle(Vector2.ZERO,111,Color(0.03,0.02,0.01,0.62*opacity))
		draw_set_transform(Vector2.ZERO)
		if shot in ["anger", "silence", "gone"]:
			var body := SHADOW
			body.position += Vector2(42 * depart,breath*2)
			draw_texture_rect(aze,body,false,Color(1,0.93,0.78,opacity))
	if shot == "paper":
		var down := smoothstep(4.25,5.8,t)
		receipt(Vector2(634+down*199,297+ease*40+down*430+breath*4),-0.046+0.12*down)
	elif shot in ["anger","silence"]:
		var lower := 1.0-smoothstep(0.0,1.1,t) if shot == "anger" else smoothstep(0.43,1.0,progress)
		receipt(Vector2(841,520+lower*438+breath*4),0.095+breath*0.012)
