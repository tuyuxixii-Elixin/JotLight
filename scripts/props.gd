extends RefCounted
# 原文件不变。用原图透明边界的归一化坐标建立图集，允许修改导入分辨率。
const REGIONS := {
	"bell": [preload("res://assets/props/prop_bell.png"), Rect2(0.25292969,0.09375000,0.56542969,0.74414062)],
	"crate_close": [preload("res://assets/props/prop_crate_green_closed.jpg"), Rect2(0.02340892,0.02265625,0.95683980,0.95390625)],
	"crate_open": [preload("res://assets/props/prop_crate_green_open.jpg"), Rect2(0.02187500,0.01850628,0.95546875,0.96232650)],
	"feed": [preload("res://assets/props/prop_feed.png"), Rect2(0.10208333,0.21319444,0.80416667,0.59444444)],
	"letter_back": [preload("res://assets/props/prop_letter_back.png"), Rect2(0.16040609,0.15527950,0.67258883,0.69371118)],
	"letter_front": [preload("res://assets/props/prop_letter_front.png"), Rect2(0.15025381,0.12228261,0.71015228,0.75504658)],
	"note_book_back": [preload("res://assets/props/prop_note_book_back.png"), Rect2(0.15037594,0.11069340,0.71136174,0.80075188)],
	"note_book_front": [preload("res://assets/props/prop_note_book_front.png"), Rect2(0.15037594,0.11069340,0.71136174,0.80075188)],
	"rules": [preload("res://assets/props/prop_rules.png"), Rect2(0.13604061,0.11607143,0.73553299,0.77833851)],
	"score_slip": [preload("res://assets/props/prop_score_slip.png"), Rect2(0.25928218,0.06757783,0.48391089,0.87129841)],
	"uvlamp": [preload("res://assets/props/prop_uvlamp.png"), Rect2(0.13085938,0.28125000,0.80175781,0.48535156)],
	"wool": [preload("res://assets/props/prop_wool.png"), Rect2(0.02635914,0.02909091,0.94783086,0.94121212)],
	"spr_bottle_banana": [preload("res://assets/motion/bottle_banana.png"), Rect2(0.3046875,0.10546875,0.39794922,0.79736328)],
	"spr_bottle_base": [preload("res://assets/props/spr_bottle_base.png"), Rect2(0.30419922,0.10400391,0.39941406,0.79931641)],
	"spr_bottle_date": [preload("res://assets/props/spr_bottle_date.png"), Rect2(0.30419922,0.10400391,0.40087891,0.79931641)],
	"spr_bottle_eggmilk": [preload("res://assets/props/spr_bottle_eggmilk.png"), Rect2(0.30468750,0.10546875,0.39794922,0.79736328)],
	"spr_bottle_milk": [preload("res://assets/props/spr_bottle_milk.png"), Rect2(0.30468750,0.10546875,0.39794922,0.79736328)],
	"spr_glass_bottle_choco": [preload("res://assets/props/spr_glass_bottle_choco.png"), Rect2(0.30419922,0.10351562,0.40039062,0.79980469)],
}

static var cache := {}


static func get_art(key: String) -> Texture2D:
	if not cache.has(key):
		var tex := AtlasTexture.new()
		tex.atlas = REGIONS[key][0]
		var size := tex.atlas.get_size()
		var uv: Rect2 = REGIONS[key][1]
		tex.region = Rect2(uv.position * size,uv.size * size)
		cache[key] = tex
	return cache[key]


static func put(parent: Node, key: String, bounds: Rect2) -> TextureRect:
	var view := TextureRect.new()
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	view.texture = get_art(key)
	view.position = bounds.position
	view.size = bounds.size
	parent.add_child(view)
	return view


static func paint(canvas: CanvasItem, key: String, bounds: Rect2, tint := Color.WHITE):
	var tex := get_art(key)
	var fit := bounds.size / tex.get_size()
	var size := tex.get_size() * minf(fit.x,fit.y)
	canvas.draw_texture_rect(tex,Rect2(bounds.get_center()-size/2.0,size),false,tint)
