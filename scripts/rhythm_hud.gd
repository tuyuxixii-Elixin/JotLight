extends Control
# 冲刺表从第二关显示，加工提示只在节奏模式显示。
var player
var game
var machines: Array
var message := ""
var remaining := 0.0
var good := false
const IVORY := Color("ffecc4")
const MINT := Color("90efb2")
const BRASS := Color("d5a05a")
const PANEL := Color("122724f7")
const TRACK := Color("080f13")

func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(1280,720)
	machines = get_tree().get_nodes_in_group("machines")


func flash(text: String, success: bool):
	message = text
	remaining = 0.85
	good = success


func _process(delta):
	if game.game_finished:
		hide()
		return
	remaining = maxf(0,remaining-delta)
	queue_redraw()


func plate(x: float, y: float, w: float, h: float):
	var box := Rect2(x,y,w,h)
	draw_rect(box,PANEL)
	draw_rect(box.grow(-1),BRASS,false,2)
	for end in [x+8,x+w-8]:
		draw_circle(Vector2(end,y+8),2,BRASS)


func text_at(x: float,y: float,w: float,content: String,px: int,tint: Color):
	draw_string(ThemeDB.fallback_font,Vector2(x,y),content,HORIZONTAL_ALIGNMENT_CENTER,w,px,tint)


func _draw():
	if game.game_finished: return
	if player.can_sprint():
		draw_sprint()
	if player.rhythm:
		draw_set_transform(Vector2(0,24))
		draw_machine_prompt()
		draw_set_transform(Vector2.ZERO)


func draw_sprint() -> void:
	var active: bool = player.boost_left > 0
	var ready: bool = player.cooldown <= 0
	var state := "加速中" if active else ("冲刺" if ready else "%.1f 秒" % player.cooldown)
	plate(1030,104,168,38)
	text_at(1030,127,168,"Shift   "+state,16,MINT if ready or active else IVORY)
	var fill: float = 1.0 - player.cooldown / player.RECHARGE
	draw_rect(Rect2(1041,133,146,4),TRACK)
	draw_rect(Rect2(1041,133,146*fill,4),MINT)


func draw_machine_prompt():
	for m in machines:
		if not m.player_near or not m.has_milk or m.is_finished or not player.held_item.is_empty():
			continue
		if m.method == m.AUTO or m.attempted:
			if remaining <= 0:
				var note := "自动装瓶" if m.method == m.AUTO else "继续自动加工"
				banner("%s  ·  %s    绿灯亮后按 E 取走" % [m.flavor,note],IVORY)
			else: banner(message,MINT if good else BRASS)
			return
		plate(545,385,430,65)
		if m.method == m.WHISK: draw_whisk(m)
		else: draw_timing(m)
		return
	if remaining > 0: banner(message,MINT if good else BRASS)


func banner(content: String, tint: Color):
	plate(545,404,430,46)
	text_at(545,434,430,content,18,tint)

func draw_whisk(m):
	text_at(545,411,430,"打蛋  ·  连按 E 搅打    %d / %d" % [m.steps,m.WHISK_COUNT],18,IVORY)
	var stride: float = 396.0 / m.WHISK_COUNT
	for i in m.WHISK_COUNT:
		var cell := Rect2(565 + i*stride,421,stride-6,15)
		draw_rect(cell,MINT if i < m.steps else TRACK)
		if i == m.steps: draw_rect(cell,BRASS,false,2)


func draw_timing(m):
	var value: float = m.meter()
	var inside: bool = m.in_zone()
	var hint: String
	match m.method:
		m.TAP:
			hint = "现在按 E 切片！" if inside else "指针进绿区时，点按 E"
		m.HOLD:
			hint = "进入绿区时，松开 E" if m.charging else "按住 E 蓄力，绿区松开"
			if inside: hint = "现在松开 E！"
		m.DOUBLE:
			hint = "两个绿区各按一次 E" if m.steps == 0 else "已压一次，等第二个绿区"
			if inside: hint = "现在按 E 压榨！  %d / 2" % (m.steps+1)
	text_at(545,411,430,m.flavor+"  ·  "+hint,18,MINT if inside else IVORY)
	draw_rect(Rect2(565,421,390,15),TRACK)
	draw_rect(Rect2(565,421,390*value,15),Color("b77939"))
	if m.method == m.DOUBLE:
		for i in m.PRESS_ZONES.size():
			draw_zone(m.PRESS_ZONES[i],i < m.steps)
	else:
		draw_zone(m.zone(),false)
	draw_rect(Rect2(563+390*value,416,4,25),Color.WHITE)


func draw_zone(green: Vector2, completed: bool):
	var left := 565+390*green.x
	var width := 390*(green.y-green.x)
	draw_rect(Rect2(left,421,width,15),BRASS if completed else Color("4dbf7c"))
	for edge in [left,left+width]:
		draw_rect(Rect2(edge-1,419,2,19),IVORY if completed else MINT)
	if completed:
		var center := Vector2(left+width*0.5,428)
		draw_line(center+Vector2(-6,0),center+Vector2(-2,4),PANEL,3,true)
		draw_line(center+Vector2(-2,4),center+Vector2(6,-4),PANEL,3,true)
