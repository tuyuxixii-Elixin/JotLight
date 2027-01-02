extends Control

# 原稿 1521 × 186，按等比绘制。纸张、署名、对白、播放键共用同一套布局。
const UI = preload("res://scripts/game_ui.gd")
const BOUNDS := Rect2(66,527,1148,182)
const INK := Color("412316")
const CREAM := Color("fff0c4")
const SHEET = preload("res://assets/ui/relic/paper.png")
const NAME = preload("res://assets/ui/relic/banner.png")
const FAST = preload("res://assets/ui/relic/fast.png")
const PAUSE = preload("res://assets/ui/relic/pause.png")
const PLAY = preload("res://assets/ui/relic/play.png")
var words: Label
var speaker := Label.new()
var sheet := NinePatchRect.new()
var nameplate := NinePatchRect.new()
var next_button := Button.new()
var skip_button := Button.new()
var pause_button := Button.new()
var with_controls := false
var silent := false


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# 两端的麦穗、折角和铆钉只做等比缩放，宽度差留给空白纸面。
	mount(sheet,"Parchment",SHEET,Rect2(0,20,size.x,158),205)
	mount(nameplate,"Cartouche",NAME,Rect2(48,2,184,40),150)
	add_child(speaker)
	UI.ink(speaker,Rect2(48,2,184,40),18)
	speaker.add_theme_color_override("font_color",CREAM)
	if words == null:
		words = Label.new()
		add_child(words)
	else:
		words.reparent(self,false)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_theme_constant_override("line_spacing",-1)
	setup(pause_button,"Pause",PAUSE,"暂停或恢复（P）")
	setup(next_button,"Next",PLAY,"下一句（空格）")
	setup(skip_button,"Skip",FAST,"跳过本段对白（鼠标右键）")
	skip_button.draw.connect(draw_mouse)
	resized.connect(layout)
	layout()


func mount(plate: NinePatchRect, id: String, art: Texture2D, area: Rect2, endcap: int) -> void:
	plate.name = id
	plate.mouse_filter = MOUSE_FILTER_IGNORE
	plate.texture = art
	plate.position = area.position
	plate.scale = Vector2.ONE * area.size.y / art.get_height()
	plate.size = area.size / plate.scale
	plate.patch_margin_left = endcap
	plate.patch_margin_right = endcap
	add_child(plate)


func setup(b: Button, id: String, icon: Texture2D, tip: String) -> void:
	b.name = id
	b.focus_mode = FOCUS_NONE
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.tooltip_text = tip
	b.icon = icon
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width",24)
	b.add_theme_constant_override("h_separation",5)
	b.add_theme_font_size_override("font_size",17)
	for mode in ["normal","hover","pressed","focus","disabled"]:
		var style := StyleBoxEmpty.new()
		if b == skip_button: style.content_margin_right = 22
		b.add_theme_stylebox_override(mode,style)
	b.add_theme_color_override("font_color",INK)
	b.add_theme_color_override("font_disabled_color", INK)
	b.add_theme_color_override("icon_disabled_color",Color.WHITE)
	for mode in ["hover","pressed","focus"]:
		b.add_theme_color_override("font_"+mode+"_color",Color("a32d1b"))
	add_child(b)
	if not with_controls: b.hide()


func draw_mouse() -> void:
	var edge := Color("732d1a")
	var center := Vector2(skip_button.size.x - 15,skip_button.size.y/2)
	var outline := StyleBoxFlat.new()
	outline.draw_center = false
	outline.border_color = edge
	outline.set_border_width_all(2)
	outline.set_corner_radius_all(7)
	skip_button.draw_style_box(outline,Rect2(center-Vector2(7,10),Vector2(14,20)))
	skip_button.draw_line(center-Vector2(0,9),center,edge,1.5,true)
	skip_button.draw_line(center-Vector2(6,0),center+Vector2(6,0),edge,1.5,true)
	skip_button.draw_colored_polygon(PackedVector2Array([center,center+Vector2(0,-9),center+Vector2(4,-7),center+Vector2(6,-4),center+Vector2(6,0)]),edge)


func bind_controls(on_next: Callable, on_skip: Callable, on_pause: Callable, paused := false, next_title := "下一句") -> void:
	var actions := [on_next,on_skip,on_pause]
	var buttons := [next_button,skip_button,pause_button]
	with_controls = on_next.is_valid() or on_skip.is_valid() or on_pause.is_valid()
	for i in buttons.size():
		var b: Button = buttons[i]
		for connection in b.pressed.get_connections(): b.pressed.disconnect(connection.callable)
		b.visible = with_controls and not silent
		b.disabled = not actions[i].is_valid()
		b.modulate.a = 0.46 if b.disabled else 1.0
		b.mouse_default_cursor_shape = CURSOR_ARROW if b.disabled else CURSOR_POINTING_HAND
		if not b.disabled:
			b.pressed.connect(actions[i])
	next_button.text = next_title
	next_button.tooltip_text = next_title + "（空格）"
	skip_button.text = "跳过"
	skip_button.tooltip_text = "当前没有可跳过的后续对白" if skip_button.disabled else "跳过本段对白（鼠标右键）"
	set_paused(paused)
	layout()


func set_paused(paused: bool) -> void:
	pause_button.text = "恢复" if paused else "暂停"
	pause_button.icon = PLAY if paused else PAUSE


func set_silent(value: bool) -> void:
	silent = value
	sheet.visible = not silent
	nameplate.visible = not silent and not speaker.text.is_empty()
	speaker.visible = not silent
	words.visible = not silent
	for button in [pause_button, next_button, skip_button]:
		button.visible = with_controls and not silent
	layout()


func layout() -> void:
	if words == null: return
	UI.ink(words,Rect2(115,49,size.x-230,68 if with_controls else 100),21 if with_controls else 22)
	words.add_theme_color_override("font_color",INK)
	# 右下角折页的菱形铆钉占 106 px，给右键图案再留一指宽。
	var x := size.x-116.0
	for b: Button in [skip_button,next_button,pause_button]:
		if not b.visible: continue
		b.size = Vector2(maxf(98.0 if b == skip_button else 86.0, b.get_combined_minimum_size().x+12),33)
		x -= b.size.x
		b.position = Vector2(x,117)
		x -= 4
	queue_redraw()


func set_speaker(speaker_name: String, _on_right := false) -> void:
	speaker.text = speaker_name
	nameplate.visible = not silent and not speaker_name.is_empty()
