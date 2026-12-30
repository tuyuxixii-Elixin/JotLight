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
	"rules": [preload("res://assets/props/rules_0.png"), Rect2(0.025,0.009375,0.94583333,0.9828125)],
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

# 评分单左右两边有残留印刷边线。只去除最外侧空白，保留上下撕口和纸面原字。
# 坐标相对原图透明边界，兼容不同导入尺寸。各镜头共用一次处理结果。
static func clean_paper(tex: AtlasTexture, receipt: bool) -> void:
	var source := tex.atlas.get_image()
	if source == null or source.is_empty():
		return
	if source.is_compressed() and source.decompress() != OK:
		return
	source.clear_mipmaps()
	var area := tex.region
	if receipt:
		area.position.x += area.size.x * 0.057
		area.size.x *= 0.906
	var paper := source.get_region(Rect2i(area))
	paper.convert(Image.FORMAT_RGBA8)
	var w := paper.get_width()
	var h := paper.get_height()
	if receipt:
		# 原撕口与「丰饶牧场」和编号几乎相交，不能按颜色抠字。
		# 用单据自身中部的空白纸纹托住原字，锯齿只切在空白边距内。
		var margin := roundi(h * 0.05)
		for x in w:
			var header := x >= w * 0.31 and x <= w * 0.64
			var number := x >= w * 0.42 and x <= w * 0.56
			for y in margin:
				var t := float(y) / h
				var blank := paper.get_pixel(x, y + int(h * 0.46))
				var top := paper.get_pixel(x, y)
				var bottom := paper.get_pixel(x, h - 1 - y)
				var blend := smoothstep(0.034, 0.05, t)
				var keep_top := smoothstep(0.023, 0.025, t) if header else blend
				var keep_bottom := smoothstep(0.027, 0.03, t) if number else blend
				paper.set_pixel(x, y, blank.lerp(top, keep_top * top.a))
				paper.set_pixel(x, h - 1 - y, blank.lerp(bottom, keep_bottom * bottom.a))
			var depth := pingpong((x + 0.5) * 16.0 / w, 1.0) * h * 0.017
			var cut := floori(depth)
			paper.fill_rect(Rect2i(x, 0, 1, cut), Color.TRANSPARENT)
			paper.fill_rect(Rect2i(x, h - cut, 1, cut), Color.TRANSPARENT)
			for y in [cut, h - 1 - cut]:
				var edge := paper.get_pixel(x, y)
				edge.a = 1.0 - (depth - cut)
				paper.set_pixel(x, y, edge)
	else:
		# 手抄本与函件轮廓不规则，轻收低透明度的底色，不截去装订环。
		var pixels := paper.get_data()
		for i in range(3, pixels.size(), 4):
			if pixels[i] < 255:
				pixels[i] = roundi(smoothstep(65.0, 229.0, pixels[i]) * 255.0)
		# 信纸背面的部分笔画带透明度。只补齐两条实边之间的纸芯，保留纸角和线圈的空隙。
		if tex.atlas == REGIONS.letter_back[0] or tex.atlas == REGIONS.letter_front[0]:
			for y in h:
				var left := 4 * (y * w) + 3
				var right := left + 4 * (w - 1)
				while left < right and pixels[left] < 246: left += 4
				while left < right and pixels[right] < 246: right -= 4
				for i in range(left, right, 4): pixels[i] = 255
		paper.set_data(w, h, false, Image.FORMAT_RGBA8, pixels)
	paper.fix_alpha_edges()
	paper.generate_mipmaps()
	tex.atlas = ImageTexture.create_from_image(paper)
	tex.region = Rect2(0, 0, w, h)
	tex.filter_clip = true


static func get_art(key: String) -> Texture2D:
	if not cache.has(key):
		var tex := AtlasTexture.new()
		tex.atlas = REGIONS[key][0]
		var size := tex.atlas.get_size()
		var uv: Rect2 = REGIONS[key][1]
		tex.region = Rect2(uv.position * size,uv.size * size)
		if key in ["score_slip", "note_book_front", "note_book_back", "letter_front", "letter_back"]:
			clean_paper(tex, key == "score_slip")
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

