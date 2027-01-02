extends Control

const UI = preload("res://scripts/game_ui.gd")
const CREAM := Color("ffedc3")
const INK := Color("462513")
const CALENDAR := preload("res://assets/ui/relic/calendar.png")
const PRESSURE := preload("res://assets/ui/relic/pressure.png")
const LOCATION := preload("res://assets/ui/relic/location.png")
const PIN := preload("res://assets/ui/relic/pin.png")
var issue: Label
var caption: Label
var meter: Label
var reading := -1


static func location_plate(title: String) -> Control:
	var plate := TextureRect.new()
	plate.name = "Location"
	plate.mouse_filter = MOUSE_FILTER_IGNORE
	plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plate.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	plate.texture = LOCATION
	plate.size = Vector2(268,62)
	var pin := TextureRect.new()
	pin.mouse_filter = MOUSE_FILTER_IGNORE
	pin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pin.texture = PIN
	pin.position = Vector2(29,12)
	pin.size = Vector2(25,37)
	plate.add_child(pin)
	var label := Label.new()
	label.name = "Place"
	plate.add_child(label)
	UI.ink(label,Rect2(58,5,186,52),19 if title.length() <= 9 else 16)
	label.add_theme_color_override("font_color",CREAM)
	label.text = title
	return plate


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	issue = print_block(Rect2(4,20,70,48),25,INK)
	issue.text = "059"
	caption = print_block(Rect2(80,15,161,63),17,CREAM)
	meter = print_block(Rect2(52,90,133,38),16,INK)
	edition(false)


func print_block(area: Rect2, px: int, tint: Color) -> Label:
	var l := Label.new()
	add_child(l)
	UI.ink(l,area,px)
	l.add_theme_color_override("font_color",tint)
	return l


func edition(night: bool, cortisol := -1) -> void:
	reading = cortisol
	caption.text = "牧场夜报 · 第六日" if night else "牧场日报 · 第七日"
	meter.visible = reading >= 0
	meter.text = "皮质醇  %d / 100" % reading if meter.visible else ""
	size = Vector2(268,137 if meter.visible else 85)
	queue_redraw()


func _draw() -> void:
	draw_texture_rect(CALENDAR,Rect2(0,0,268,85),false)
	if reading >= 0: draw_texture_rect(PRESSURE,Rect2(4,72,198,65),false)
