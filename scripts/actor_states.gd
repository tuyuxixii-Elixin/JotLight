extends RefCounted
# 各角色共用一张透明图集。实际可见框包含耳尖和衣袖，腰部收在对白框后。
const CELLS := {
	"aze_startled": ["aze", Rect2(84, 6, 583, 710)],
	"aze_hurt": ["aze", Rect2(839, 3, 490, 710)],
	"aze_smile": ["aze", Rect2(1499, 4, 591, 720)],
	"lin_anger": ["lin", Rect2(178, 0, 465, 500)],
	"lin_shock": ["lin", Rect2(893, 0, 423, 500)],
	"lin_hope": ["lin", Rect2(182, 512, 456, 502)],
	"lin_resolve": ["lin", Rect2(883, 510, 465, 504)],
	"aze_spec": ["spec", Rect2(32, 16, 451, 1484)],
	"lin_spec": ["spec", Rect2(498, 16, 504, 1484)]
}
static var cache := {}

# 对白的表演提示不进入存档，恢复某一句时重新选帧。
static func expression(speaker: String, line: String) -> String:
	if speaker == "阿泽的旧声":
		return "aze_hurt" if "想你能留" in line else "aze_startled"
	if speaker == "阿泽": return "aze_startled" if "？" in line else "aze_smile"
	if speaker != "林默": return ""
	for cue in ["怎么会", "为什么连", "你怎么不动", "这里装的是什么", "明明是为了", "不管我做多少", "……阿泽。", "怎么可能", "同一扇门", "被划掉", "标准化处理"]:
		if cue in line: return "lin_shock"
	for cue in ["你们先", "当成杂味", "为什么还要继续", "根本没想", "复检改变"]:
		if cue in line: return "lin_anger"
	for cue in ["已经到优秀线", "已经过 60", "我们回去吧", "能去找阿泽", "可以留棚"]:
		if cue in line: return "lin_hope"
	for cue in ["再努力", "只差", "配得上", "没有往复检室", "阿泽说", "我知道了", "我得", "我要", "别停", "最终校准"]:
		if cue in line: return "lin_resolve"
	return ""


static func portrait(key: String) -> Texture2D:
	if not CELLS.has(key): return null
	if not cache.has(key):
		var cell := AtlasTexture.new()
		cell.atlas = load("res://assets/cast/state_%s.png" % CELLS[key][0])
		cell.region = CELLS[key][1]
		cell.filter_clip = true
		cache[key] = cell
	return cache[key]


static func specimen(who: String) -> Texture2D:
	return portrait("aze_spec" if who == "阿泽" else "lin_spec")


static func living(who: String) -> Texture2D:
	if cache.has(who): return cache[who]
	var src := load("res://assets/cast/aze.png" if who == "阿泽" else "res://assets/cast/linmo.png") as Texture2D
	var img := src.get_image()
	if img.is_compressed(): img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	if who == "阿泽":
		var mask := preload("res://assets/cast/aze_shadow.png").get_image()
		if mask.is_compressed(): mask.decompress()
		mask.convert(Image.FORMAT_RGBA8)
		var cut := Image.create_empty(img.get_width(),img.get_height(),false,Image.FORMAT_RGBA8)
		cut.blit_rect_mask(img,mask,Rect2i(Vector2i.ZERO,img.get_size()),Vector2i.ZERO)
		img = cut
	var rect := Rect2i(271,0,563,1517) if who == "阿泽" else Rect2i(172,0,605,1520)
	var trimmed := img.get_region(rect)
	trimmed.generate_mipmaps()
	cache[who] = ImageTexture.create_from_image(trimmed)
	return cache[who]
