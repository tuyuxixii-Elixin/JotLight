extends Control

const ActorStates = preload("res://scripts/actor_states.gd")
const Props = preload("res://scripts/props.gd")
const ENTRY := preload("res://assets/feishu/sc_entry.png")
const GATE := preload("res://assets/feishu/gate_off.png")
const GALLERY := preload("res://assets/ending/sc_gallery.png")
const GALLERY_OPEN := preload("res://assets/ending/sc_gallery_open.png")
const REVIEW := preload("res://assets/ending/sc_review.png")
const EXIT := preload("res://assets/ending/sc_exit.png")
const REVIEW_ARCHIVE := preload("res://assets/ending/sc_specimen.png")
var armed := false
const SCREEN := Rect2(0,0,1280,720)
# 展柜顶灯投影的中轴与玻璃面几何中心有偏移，鞋底和投影都跟随同一落点。
const CABINET_FOOT := Vector2(1070, 475)
const PANE := Rect2(952, 187, 235, 278)
var mode := ""
var unlocked := false
var opening := 0.0
var entry_progress := 0.0
var reduce_flashes := false
var bell := Vector2.ZERO
var bell_home := Vector2.ZERO
var time := 0.0
var refusal_step := 0
var beyond_gate: Texture2D
var markers: Array[Rect2] = []


func _process(delta):
	if mode == "gate" or not markers.is_empty():
		time += delta
		queue_redraw()


func rect(x,y,w,h,color):
	draw_rect(Rect2(x,y,w,h),Color(color))


func _ready():
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

const LOCKED := preload("res://assets/feishu/gate_red.png")
const GREEN := preload("res://assets/feishu/gate_green.png")
const DISPLAY := preload("res://assets/ui/ui_rating_display.png")


func _draw():
	match mode:
		"archive":
			rect(0,0,1280,720,"0a1214")
			draw_texture_rect(REVIEW_ARCHIVE, Rect2(245, 0, 1280, 720), false)
			var specimen := ActorStates.specimen("林默")
			var width := 310.0 * specimen.get_size().aspect()
			case_shadow(Vector2(885, 472))
			draw_texture_rect(specimen, Rect2(885.0 - width / 2.0, 164, width, 310), false, Color("cbdfe1"))
			glass(Rect2(698, 150, 365, 338))
			for i in range(256):
				draw_rect(Rect2(i*5,0,5,720),Color(0.025,0.061,0.072,0.97-0.94*smoothstep(87,159,i)))
		"final":
			draw_texture_rect(ENTRY,SCREEN,false)
			rect(0,0,1280,720,"06171bc9")
			draw_texture_rect(DISPLAY,Rect2(405,173,470,258),false)
		"papers":
			draw_texture_rect(ENTRY,SCREEN,false)
			rect(0,0,1280,720,"090d0cc2")
		"bell":
			draw_texture_rect(GATE, SCREEN, false)
			rect(0,0,1280,720,"060d0ce5")
			Props.paint(self, "bell", Rect2(478, 107, 324, 324))
		"gate":
			draw_gate()
		"black":
			draw_rect(SCREEN,Color.BLACK)
		"gallery", "gallery_clue":
			draw_gallery(false)
		"review_bucket", "review_etching", "review_intro", "review", "review_answer", "review_prompt", "review_choice", "review_confirm", "archive_notice":
			draw_texture_rect(REVIEW, SCREEN, false)
		"refusal":
			match refusal_step:
				0: draw_texture_rect(REVIEW, SCREEN, false)
				1: draw_texture_rect(REVIEW, SCREEN, false)
				2: draw_gallery(true)
		"rescued":
			draw_texture_rect(EXIT, SCREEN, false)
			# 让两人同框，半身从画面底部出画，中央保留日出和归途。
			var lin := ActorStates.portrait("lin_relief")
			var aze := ActorStates.portrait("aze_smile")
			var left_width := ActorStates.HEIGHT * lin.get_size().aspect()
			var right_width := ActorStates.HEIGHT * aze.get_size().aspect()
			draw_texture_rect(lin, Rect2(20, 720 - ActorStates.HEIGHT, left_width, ActorStates.HEIGHT), false, Color("fff2dc"))
			# 笑脸图集在腰带处结束。用同一角色原立绘的裤腰衔接，手套仍完整压在前景。
			var pose := Rect2(1260 - right_width, SCREEN.end.y - ActorStates.HEIGHT, right_width, ActorStates.HEIGHT)
			draw_aze_waist(pose)
			draw_texture_rect(aze, pose, false, Color("fff2dc"))
		"failure","end":
			draw_texture_rect(ENTRY,SCREEN,false)
			rect(0,0,1280,720,"031014ed")


func draw_aze_waist(pose: Rect2) -> void:
	# 从原画裤褶内侧取样，沿裤缝重新勾边，避开全身立绘的白底和两侧垂下的手。
	var art := ActorStates.living("阿泽")
	var seams := PackedVector2Array([Vector2(233,697),Vector2(373,697),Vector2(393,754),Vector2(210,754)])
	var joint := pose.position + Vector2(303,667) * pose.size.y / 720.0
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	for point in seams:
		points.append(joint + (point - Vector2(303,697)) * 0.5)
		uv.append(point / art.get_size())
	draw_polygon(points, PackedColorArray([Color("fff2dc")]), uv, art)
	for i in [0,1]:
		draw_line(points[i],points[3-i],Color("2a160e"),3.6,true)


func draw_gallery(open: bool) -> void:
	draw_texture_rect(GALLERY_OPEN if open else GALLERY, SCREEN, false)
	if has_node("AzeCabinet"):
		case_shadow(CABINET_FOOT - Vector2(0, 2))
	# 只标出尚可调查的实物，不在画面顶部复制物件操作。
	for area in markers:
		var pulse := 0.6 if reduce_flashes else 0.5 + 0.5 * cos(3.5 * time)
		var tip := Vector2(area.get_center().x, area.position.y - 16.0 - pulse * 4)
		draw_circle(tip, 14.0 + pulse * 2, Color("402419b0"), true, -1, true)
		var pin := PackedVector2Array([tip + Vector2.UP * 8, tip + Vector2.RIGHT * 6,
				tip + Vector2.DOWN * 8, tip + Vector2.LEFT * 6, tip + Vector2.UP * 8])
		draw_polyline(pin, Color("ffda81"), 1.8, true)
		draw_circle(tip, 2.0, Color("fff2af"), true, -1, true)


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


const EYE := Vector2(526, 360)
const HINGE := 234.0
const FRAME_RIGHT := 667.0
const SILL := 667.0
const FOCAL := 915.0


func gate_project(p: Vector2, arc: float) -> Vector2:
	var radius := p.x - HINGE
	var face := Vector2(HINGE + radius * cos(arc), p.y)
	return EYE + (face - EYE) * (FOCAL / (FOCAL + radius * sin(arc)))


func swing_gate(scale_in: float) -> void:
	# 圆拱两端加密采样。将有把手的整扇铁门绕左轴投向深处，铰链中心不动。
	var edge := PackedVector2Array()
	for i in 11:
		var center := Vector2(HINGE + 105, 155)
		edge.append(center + Vector2.from_angle(PI + i * PI / 20.0) * 105.0)
	for i in range(1, 13):
		edge.append(Vector2(lerpf(HINGE + 105, FRAME_RIGHT - 105, i / 13.0), 50))
	for i in 11:
		var center := Vector2(FRAME_RIGHT - 105, 155)
		edge.append(center + Vector2.from_angle(-PI * 0.5 + i * PI / 20.0) * 105.0)
	var aperture := edge.duplicate()
	aperture.append_array(PackedVector2Array([Vector2(FRAME_RIGHT, SILL), Vector2(HINGE, SILL)]))
	var view := PackedVector2Array()
	# 门后的展厅比门框远，视差小。推到门内时与下一幕以相同的透视点衔接。
	var focus := EYE.lerp(SCREEN.get_center(), entry_progress)
	var right_post := focus.x + (FRAME_RIGHT - EYE.x) * scale_in
	var pan := maxf(0.0, PANE.end.x + 8.0 - right_post)
	for p in aperture:
		var projected := focus + (p - EYE) * scale_in
		view.append((projected + Vector2(pan, 0)) / SCREEN.size)
	var tint := Color("889697").lerp(Color.WHITE, entry_progress)
	draw_polygon(aperture, PackedColorArray([tint]), view, beyond_gate)
	aperture.append(aperture[0])
	draw_polyline(aperture, Color("1c1513"), 3.5, true)
	var arc := 1.548 * opening
	var shade := Color.WHITE.lerp(Color("87715a"), sin(arc))
	for i in edge.size() - 1:
		var a := edge[i]
		var b := edge[i + 1]
		var projection := PackedVector2Array()
		var source := PackedVector2Array()
		for p: Vector2 in [a, b, Vector2(b.x, SILL), Vector2(a.x, SILL)]:
			projection.append(gate_project(p, arc))
			source.append(p / SCREEN.size)
		draw_polygon(projection, PackedColorArray([shade]), source, GREEN)
	var head := gate_project(edge[-1], arc)
	var foot := gate_project(Vector2(FRAME_RIGHT, SILL), arc)
	draw_line(head, foot, Color("271712"), 2.2, true)
	# 铰轴压在门页上层，避免转动时露出墙缝。
	for y in [160, 454]:
		var hinge := Rect2(222, y, 28, 116)
		draw_texture_rect_region(GREEN, hinge, hinge)


func draw_gate():
	var scale_in := 1.0 / (1.0 - 0.84 * entry_progress)
	var focus := EYE.lerp(SCREEN.get_center(), entry_progress)
	draw_set_transform(focus - EYE * scale_in, 0, Vector2.ONE * scale_in)
	draw_texture_rect(GREEN if unlocked else (LOCKED if armed else GATE),SCREEN,false)
	if opening > 0:
		swing_gate(scale_in)
	draw_set_transform(Vector2.ZERO)
	if unlocked:
		return
	# 感应屏仅显示状态，唯一可点的铃铛在左侧。
	draw_circle(bell_home,83,Color("0c1a1ee6"))
	draw_circle(bell_home,82,Color("c59750"),false,2,true)
	var phase := 0.4 if reduce_flashes else fmod(time, 1.7) / 1.7
	draw_circle(bell_home, 83.0 + 17.0 * phase, Color(Color("ffdf8a"), 0.9 - 0.9 * phase), false, 2, true)
	var hook := bell_home + Vector2(6,-60)
	draw_circle(hook,10,Color("271c13"),true,-1,true)
	draw_circle(hook,8,Color("af7f4d"),true,-1,true)
	draw_circle(hook + Vector2(-2,-2),4,Color("f5d89f"),true,-1,true)
	Props.paint(self,"bell",Rect2(bell-Vector2(74,74),Vector2(148,148)))
