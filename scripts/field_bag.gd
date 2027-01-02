extends Control

# 背包始终从当前场景与读档标记取值。跨关、重玩、调试跳转均不另外维护解锁表。
const UI = preload("res://scripts/game_ui.gd")
const Props = preload("res://scripts/props.gd")
const Trim = preload("res://scripts/menu_book.gd")
const Audio = preload("res://scripts/game_audio.gd")
const RUN := preload("res://assets/motion/run_east.png")
const MAT := preload("res://assets/cast/mattress.png")
const TEAL := Color("163833")
const GOLD := Color("ecc682")
const INK := Color("372719")
const WINE := Color("8b3f29")
const PAPER := Color("f1deb8")
const ITEMS := ["uvlamp","wool","bell","note_book_front","key","feed"]
const UNLOCK_ROUND := {"light":0,"rest":1,"plain":1,"egg":1,"sprint":2,"banana":2,"choco":2,"date":3,"recover":3}
const ART := {"light":"uvlamp","plain":"spr_bottle_milk","egg":"spr_bottle_eggmilk",
	"banana":"spr_bottle_banana","choco":"spr_glass_bottle_choco","date":"spr_bottle_date"}
const TITLES := {
	"uvlamp":"紫光灯", "wool":"打绺的羊毛", "bell":"旧铃铛", "note_book_front":"手抄记录",
	"key":"宿舍钥匙", "feed":"未评级草料", "light":"显影", "rest":"休息", "plain":"原味装瓶",
	"egg":"鸡蛋调制", "sprint":"冲刺", "banana":"香蕉调制", "choco":"巧克力调制", "date":"红枣调制",
	"recover":"恢复验收"
}
const CUES := {
	"light":["L","开灯后，按住左键扫过墨痕"],
	"rest":["空格","空手站上休息垫，长按 5 秒"],
	"plain":["E","投料后自动装瓶，绿灯时取走"],
	"egg":["E × 4","投料后快速连按四次"],
	"sprint":["Shift","移动中按下，冷却 3 秒"],
	"banana":["E","指针进入绿区时按下"],
	"choco":["长按 E","指针进入绿区时松开"],
	"date":["E + E","经过两段绿区时，各按一次"],
	"recover":["空格","空手休息，皮质醇低于 60 恢复验收"]
}
var host
var opener := Button.new()
const RAIL_INSET := 16.0
const FOLDED := 48.0
const UNFOLDED := 120.0
var unfolded := false
var edge_width := FOLDED
var idle_time := 0.0
var edge_label: Label
var location_before := ""
var items_tab: Button
var skills_tab: Button
var grid := Control.new()
var preview := Control.new()
var slots := {}
var skills := false
var selection := ""
var owned := {}
var round_no := 0
var rhythm := true
var location := ""
var action: Button
var current_item := ""
var tabs := []


func attach(menu) -> void:
	host = menu
	name = "FieldBag"
	size = Vector2(838,512)
	pivot_offset = size / 2.0
	mouse_filter = MOUSE_FILTER_STOP
	hide()
	menu.sheet.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER,Control.PRESET_MODE_KEEP_SIZE)
	menu.add_child(opener)
	opener.name = "Backpack"
	_setup_rail(opener,88,FOLDED)
	opener.tooltip_text = "展开背包栏  ·  B 直接打开"
	opener.hide()
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.texture = preload("res://assets/ui/relic/bag.png")
	icon.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size = Vector2(30,28)
	icon.position = (opener.size-icon.size)/2.0
	opener.add_child(icon)
	opener.pressed.connect(press_edge)
	init_panel()


# 两个入口沿设置齿轮的中轴排布。九宫格保留四角和铆钉，只改变中间面板的宽度。
static func _setup_rail(b: Button, y: float, height: float) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for mode in ["normal","hover","pressed","focus"]:
		b.add_theme_stylebox_override(mode,StyleBoxEmpty.new())
	b.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	b.offset_left = -RAIL_INSET-FOLDED
	b.offset_right = -RAIL_INSET
	b.offset_top = y
	b.offset_bottom = y+height
	var plate := NinePatchRect.new()
	plate.name = "Frame"
	plate.texture = preload("res://assets/ui/relic/location.png")
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	plate.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		plate.set_patch_margin(side,110)
	plate.scale = Vector2(0.1,0.1)
	plate.size = b.size/plate.scale
	b.add_child(plate)
	b.resized.connect(func(): plate.size = b.size/plate.scale)
	b.mouse_entered.connect(func(): b.modulate = Color(1.22,1.18,1.07))
	b.mouse_exited.connect(func(): b.modulate = Color.WHITE)


static func _rail_label(parent: Control, title: String, rect: Rect2) -> Label:
	var l := Label.new()
	l.text = title
	parent.add_child(l)
	UI.ink(l,rect,15)
	l.add_theme_color_override("font_color", GOLD)
	return l


static func make_lamp(parent: Control, toggle_light: Callable) -> Button:
	var b := Button.new()
	b.name = "LampSlot"
	b.tooltip_text = "紫光灯  ·  L 开关  ·  照出隐藏墨迹"
	b.pressed.connect(toggle_light)
	parent.add_child(b)
	_setup_rail(b,154,64)
	Props.put(b,"uvlamp",Rect2(8,9,32,24)).name = "Icon"
	var caption := _rail_label(b,"L 关",Rect2(3,33,42,21))
	caption.name = "Switch"
	update_lamp(b,false)
	return b


static func update_lamp(b: Button, active: bool) -> void:
	if b.has_meta("lit") and b.get_meta("lit") == active: return
	b.set_meta("lit",active)
	b.get_node("Icon").self_modulate = Color(1.2,1.0,2.2) if active else Color.WHITE
	var l := b.get_node("Switch") as Label
	l.text = "L 开" if active else "L 关"
	l.add_theme_color_override("font_color",Color("f6d6ff") if active else GOLD)


func press_edge() -> void:
	if not permitted() or host.sheet.visible: return
	if unfolded:
		toggle()
		return
	unfolded = true
	idle_time = 0
	opener.tooltip_text = "打开背包  ·  B"
	Audio.effect(host,"01_paper_flip",-23)


func fold_edge(instant := false) -> void:
	unfolded = false
	idle_time = 0
	opener.tooltip_text = "展开背包栏  ·  B 直接打开"
	if instant:
		edge_width = FOLDED
		opener.offset_left = -RAIL_INSET-FOLDED
		edge_label.hide()


static func draw_satchel(c: Control, center: Vector2, factor: float) -> void:
	var extent := Vector2(56,50)*factor
	c.draw_texture_rect(preload("res://assets/ui/relic/bag.png"),Rect2(center-extent/2,extent),false)


func label(parent: Control, txt: String, rect: Rect2, px: int, tint: Color = INK) -> Label:
	var l := Label.new()
	parent.add_child(l)
	UI.ink(l,rect,px)
	l.text = txt
	l.add_theme_color_override("font_color",tint)
	return l


func control_button(parent: Control, title: String, rect: Rect2, fn: Callable) -> Button:
	var b := Button.new()
	b.text = title
	b.position = rect.position
	b.size = rect.size
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",20)
	b.pressed.connect(fn)
	parent.add_child(b)
	b.add_theme_stylebox_override("focus",Trim.box(Color.TRANSPARENT,Color("efca82"),2,6))
	return b


func init_panel() -> void:
	edge_label = _rail_label(opener,"背包  B",Rect2(42,7,67,34))
	edge_label.add_theme_font_size_override("font_size",17)
	edge_label.hide()
	items_tab = control_button(self,"物品",Rect2(36,36,179,45),set_tab.bind(false))
	skills_tab = control_button(self,"技能",Rect2(224,36,179,45),set_tab.bind(true))
	tabs = [items_tab, skills_tab]
	for tab in tabs:
		tab.add_theme_stylebox_override("hover",Trim.box(Color("3a6250"),GOLD,1,6))
		tab.add_theme_color_override("font_hover_color",PAPER)
		tab.add_theme_stylebox_override("pressed",Trim.box(Color("102d2a"),GOLD,1,6))
		tab.add_theme_color_override("font_pressed_color",GOLD)
	grid.position = Vector2(36,102)
	grid.size = Vector2(367,319)
	add_child(grid)
	preview.position = Vector2(447,38)
	preview.size = Vector2(352,434)
	add_child(preview)
	var close := control_button(self,"收起背包    B",Rect2(107,436,224,52),host.dismiss)
	UI.skin(close)
	close.name = "PackClose"


func _draw() -> void:
	var edge := Trim.box(Color("553621"), Color("332216"),3,20)
	edge.shadow_color = Color("080705a6")
	edge.shadow_size = 24
	edge.shadow_offset = Vector2(0,15)
	draw_style_box(edge,Rect2(-4,-4,846,520))
	draw_style_box(Trim.box(TEAL,Color("a57239"),2,18),Rect2(0,0,838,512))
	draw_style_box(Trim.box(Color.TRANSPARENT,Color("c49956"),1,12),Rect2(11,11,816,490))
	for x in [22,816]:
		for y in [22,490]:
			draw_circle(Vector2(x,y),4, Color("a56e36"),true,-1,true)
			draw_circle(Vector2(x,y),2.2, GOLD,true,-1,true)
	for y in [23,489]:
		draw_dashed_line(Vector2(34,y),Vector2(403,y),Color("dfb67462"),1.2,5)
	for i in [8,4,0]:
		draw_style_box(Trim.box(PAPER if i==0 else Color("c7a36b"),Color("845d32"),1,8),
			Rect2(430+i,23+i,384,457))
	draw_style_box(Trim.box(Color.TRANSPARENT,Color("b5965c"),1,4),Rect2(440,33,364,437))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5903
	for i in 1280:
		var p := Vector2(rng.randf_range(446,801),rng.randf_range(34,468))
		draw_rect(Rect2(p,Vector2(1.7,1)),Color("713d1710"))
	for y in [62,92,420,450]:
		draw_circle(Vector2(431,y),6,Color("4b301d"),true,-1,true)
		draw_style_box(Trim.box(GOLD,Color("79481f"),1,4),Rect2(413,y-4,21,8))


func permitted() -> bool:
	if host.records.loading: return false
	var target = host.records.target()
	match host.records.location():
		"dorm": return target.phase == "room" and not target.leaving
		"exam": return not host.owner_state.has_node("WorkroomEntrance")
		"ending": return target.stage in ["papers","revealed","gate","gallery","gallery_clue","review","review_bucket","review_answer"]
	return false


func sync(delta := 0.0) -> void:
	opener.visible = not host.sheet.visible and permitted()
	var here: String = host.records.location()
	if here != location_before or not opener.visible:
		if unfolded or edge_width != FOLDED: fold_edge(true)
		location_before = here
	if not opener.visible: return
	if unfolded:
		if opener.is_hovered():
			idle_time = 0.0
		else:
			idle_time += delta
			if idle_time > 1.7: fold_edge()
	var target := UNFOLDED if unfolded else FOLDED
	edge_width = target if host.owner_state.reduce_flashes else move_toward(edge_width,target,delta*590.0)
	opener.offset_left = -RAIL_INSET-roundf(edge_width)
	# 标签整行能放下时才显现，折叠过程中不裁断字或边框。
	var label_end := edge_label.get_rect().end.x + 4.0
	edge_label.visible = edge_width > label_end
	edge_label.modulate.a = smoothstep(label_end,UNFOLDED,edge_width)
	# 生产时避开右上角的计时和广播，结算时回到上方给对白留空。
	var workshop: bool = here == "exam" and not host.records.target().has_node("LevelResult")
	opener.position.y = 560 if workshop else 88


func can_light() -> bool:
	var target = host.records.target()
	match host.records.location():
		"dorm": return target.phase == "room" and target.has_lamp
		"ending": return target.stage == "papers"
	return false


func toggle() -> void:
	fold_edge(true)
	if visible:
		host.dismiss()
	elif permitted() and not host.sheet.visible:
		host.open(true)


func collect() -> void:
	var target = host.records.target()
	var state = host.owner_state
	location = host.records.location()
	var in_room := location == "dorm"
	round_no = 0
	rhythm = true
	if location == "exam":
		round_no = target.current_phase
		var screen = target.get_parent().get_node_or_null("StartScreen")
		rhythm = screen.rhythm if is_instance_valid(screen) else target.order_manager.rhythm
	elif location == "ending":
		round_no = 3
		rhythm = target.rhythm_mode
	owned = {"wool":state.has_wool, "uvlamp":target.has_lamp if in_room else true,
		"bell":state.has_bell, "note_book_front":state.has_bell,
		"key":target.has_room_key if in_room else false, "feed":state.ate_fodder}


func open() -> void:
	collect()
	show()
	set_tab(location == "exam")
	Audio.effect(self,"01_paper_take",-16.0)
	scale = Vector2(0.97,0.97)
	modulate.a = 0.7
	var enter := create_tween().set_parallel().set_ease(Tween.EASE_OUT)
	enter.tween_property(self,"scale",Vector2.ONE,0.17)
	enter.tween_property(self,"modulate:a",1.0,0.17)


func clear(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func set_tab(use_skills: bool) -> void:
	var changed := skills != use_skills and not slots.is_empty()
	if changed: Audio.effect(self,"01_paper_flip",-18.0)
	skills = use_skills
	for tab in tabs:
		var active: bool = tab == (skills_tab if skills else items_tab)
		tab.add_theme_stylebox_override("normal",Trim.box(GOLD if active else Color("102925"),GOLD,1,6))
		tab.add_theme_color_override("font_color",INK if active else GOLD)
		tab.add_theme_color_override("font_focus_color",INK if active else GOLD)
	clear(grid)
	slots.clear()
	var keys := UNLOCK_ROUND.keys() if skills else ITEMS
	var start := ""
	var row_h := 109 if skills else 162
	for i in keys.size():
		var key: String = keys[i]
		var unlock: int = UNLOCK_ROUND.get(key,0)
		var introduced := skills and unlock == round_no and location == "exam"
		var rect := Rect2(125*(i%3),floori(i/3.0)*row_h,117,row_h-8)
		var slot := control_button(grid,"",rect,select.bind(key))
		slot.name = "Slot_"+key
		slots[key] = slot
		if skills:
			slot.disabled = not owned.uvlamp if key=="light" else unlock > round_no
		else:
			slot.disabled = not owned[key]
		if slot.disabled:
			slot.add_theme_stylebox_override("disabled",Trim.box(Color("102823"),Color("997b4e77"),1,9))
			slot.draw.connect(draw_lock.bind(slot))
			label(slot,"第 %d 轮" % unlock if unlock > 0 else "未获得",Rect2(2,rect.size.y-34,113,27),16,Color("baa982"))
			continue
		if start.is_empty() or (introduced and UNLOCK_ROUND[start] < round_no):
			start = key
		slot.add_theme_stylebox_override("hover",Trim.box(Color("3d6250"),GOLD,2,9))
		slot.add_theme_stylebox_override("pressed",Trim.box(Color("122d24"),GOLD,1,9))
		slot.add_theme_stylebox_override("focus",Trim.box(Color.TRANSPARENT,Color("f6dda5"),2,9))
		paint_icon(slot,key,Rect2(10,7,97,rect.size.y-44))
		label(slot,TITLES[key],Rect2(1,rect.size.y-35,115,29),17,PAPER)
		if introduced:
			var badge := label(slot,"新",Rect2(87,5,24,24),14,Color("fff0bd"))
			badge.add_theme_stylebox_override("normal",Trim.box(WINE,Color("dca669"),1,12))
	if not skills and owned.get(current_item,false) and not can_light(): start = current_item
	select(start,false)
	(skills_tab if skills else items_tab).grab_focus()


func draw_lock(slot: Button) -> void:
	var p := slot.size/2-Vector2(0,11)
	slot.draw_arc(p-Vector2(0,5),8,PI,TAU,24,Color("ae9360"),3,true)
	slot.draw_style_box(Trim.box(Color("9f8656"),Color("beaa79"),1,4),Rect2(p-Vector2(12,4),Vector2(24,18)))
	slot.draw_circle(p+Vector2(0,4),2.8,Color("18372e"),true,-1,true)


func paint_icon(parent: Control, key: String, rect: Rect2) -> void:
	if key == "key":
		var sprite := TextureRect.new()
		sprite.texture = preload("res://assets/ui/relic/key.png")
		sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sprite.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sprite.position = rect.position
		sprite.size = rect.size
		sprite.mouse_filter = MOUSE_FILTER_IGNORE
		parent.add_child(sprite)
	elif key in ["rest","recover","sprint"]:
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		if key == "sprint":
			var frame := AtlasTexture.new()
			frame.atlas = RUN
			frame.region = Rect2(Vector2.ZERO,RUN.get_size()/Vector2(4,1))
			icon.texture = frame
		elif key == "recover":
			icon.texture = UI.tex("icon_rest")
		else:
			icon.texture = MAT
			rect = Rect2(rect.get_center()-Vector2(rect.size.y,rect.size.x)/2.0,Vector2(rect.size.y,rect.size.x))
			icon.pivot_offset = rect.size/2
			icon.rotation = -PI/2
		icon.position = rect.position
		icon.size = rect.size
		parent.add_child(icon)
	else:
		Props.put(parent,ART.get(key,key),rect)


func keycap(code: String) -> void:
	# 与关卡教学共用绘制好的按键，把两段命中与长按区分开。
	match code:
		"空格":
			UI.image(preview,"key_space",Rect2(107,295,138,66))
		"E":
			UI.image(preview,"key_e",Rect2(145,295,62,66))
		"E × 4":
			UI.image(preview,"key_e",Rect2(120,295,62,66))
			label(preview,"× 4",Rect2(181,298,56,46),23)
		"E + E":
			UI.image(preview,"key_e",Rect2(95,295,62,66))
			label(preview,"+",Rect2(157,298,38,46),23)
			UI.image(preview,"key_e",Rect2(195,295,62,66))
		"长按 E":
			label(preview,"长按",Rect2(113,298,60,46),21)
			UI.image(preview,"key_e",Rect2(177,295,62,66))
		_:
			var width := 97 if code == "Shift" else 62
			var left := 176.0 - width/2.0
			UI.image(preview,"key_dark",Rect2(left,295,width,66))
			label(preview,code,Rect2(left,298,width,46),22,PAPER)


func select(key: String, sfx := true) -> void:
	selection = key
	if not skills: current_item = key
	if sfx: Audio.effect(self,"01_paper_flip",-21)
	for k in slots:
		var active: bool = k == key
		var slot: Button = slots[k]
		slot.add_theme_stylebox_override("normal",Trim.box(Color("3a5e47") if active else Color("0e2927"),GOLD if active else Color("9a7a50"),2 if active else 1,9))
	action = null
	clear(preview)
	if key.is_empty():
		var illustration := Control.new()
		preview.add_child(illustration)
		illustration.draw.connect(draw_satchel.bind(illustration,Vector2(176,175),3.5))
		label(preview,"背包还是空的" if not skills else "还没有解锁技能",Rect2(0,278,352,41),22)
		label(preview,"先去棚里找找吧",Rect2(0,328,352,34),18,WINE)
		return
	label(preview,TITLES[key],Rect2(0,13,352,44),28)
	paint_icon(preview,key,Rect2(41,71,270,208))
	var target = host.records.target()
	if skills:
		var cue: Array = CUES[key]
		if key in ["egg","banana","choco","date"] and not rhythm:
			cue = ["E","经典模式自动加工，亮绿灯后取走"]
		elif key=="rest" and round_no>=2:
			cue = ["空格","空手休息 5 秒   ·   每次扣 3 分"]
		keycap(cue[0])
		label(preview,cue[1],Rect2(1,356,350,55),17)
		return
	var use := ""
	match key:
		"uvlamp":
			if can_light():
				use = "关灯    L" if target.lamp_on else "开灯    L"
				label(preview,"让纸张和箱盖上的暗记显形",Rect2(0,292,352,37),18,WINE)
			else: label(preview,"调查时使用",Rect2(0,313,352,37),19,WINE)
		"bell":
			if location=="ending" and target.stage=="gate":
				label(preview,"点门旁的铃铛通行",Rect2(0,313,352,37),19,WINE)
				return
			elif location=="dorm": use = "查看"
		"note_book_front":
			var turn := control_button(preview,"翻到背面",Rect2(64,342,224,54),flip_notebook.bind(true))
			UI.skin(turn)
			turn.name = "TurnNote"
			return
		"key": use = "用钥匙开门" if target.art.ready_door else "查看"
		"wool","feed":
			if location == "dorm": use = "查看"
	if not use.is_empty():
		action = control_button(preview,use,Rect2(64,342,224,54),use_item.bind(key))
		UI.skin(action)
		action.name = "UseItem"
	elif key!="uvlamp":
		label(preview,"已收好",Rect2(0,313,352,37),19,WINE)


func flip_notebook(back: bool) -> void:
	Audio.effect(self,"01_paper_flip",-18)
	clear(preview)
	paint_icon(preview,"note_book_back" if back else "note_book_front",Rect2(24,1,304,325))
	var turn := control_button(preview,"翻回正面" if back else "翻到背面",Rect2(64,342,224,54),flip_notebook.bind(not back))
	UI.skin(turn)
	turn.name = "TurnNote"


func use_item(key: String) -> void:
	var target = host.records.target()
	host.dismiss()
	if key=="uvlamp" and can_light():
		target.toggle_lamp()
	elif location=="dorm":
		if target.overlay.visible: target.close()
		target.inspect_slot(key)
