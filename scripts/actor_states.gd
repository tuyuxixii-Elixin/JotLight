extends RefCounted
# 各角色共用一张透明图集。实际可见框包含耳尖和衣袖，腰部收在对白框后。
const CELLS := {
	"aze_startled": ["aze", Rect2(84, 6, 583, 710)],
	"aze_hurt": ["aze", Rect2(839, 3, 490, 710)],
	"aze_smile": ["aze", Rect2(1499, 4, 591, 720)],
	"lin_anger": ["lin", Rect2(178, 0, 465, 500)],
	"lin_shock": ["lin", Rect2(883, 0, 454, 500)],
	"lin_base": ["linmo", Rect2(155, 0, 640, 685)],
	"judge": ["judge", Rect2(110, 14, 832, 790)],
	"lin_relief": ["lin", Rect2(182, 512, 456, 502)],
	"lin_resolve": ["lin", Rect2(883, 510, 465, 504)],
	"aze_spec": ["spec", Rect2(32, 16, 451, 1484)],
	"lin_spec": ["spec", Rect2(498, 16, 504, 1484)]
}
static var cache := {}

# 只在对话中出场。所有半身像共享一条腰线和同一个中心点。
const HEIGHT := 370.0
const CENTER_X := 285.0
const WAIST := 565.0

static func expression(speaker: String, line: String) -> String:
	if speaker.begins_with("阿泽"): return "aze_hurt"
	if "山羊" in speaker: return "judge"
	if speaker != "林默": return ""
	if "阿泽的声音" in line: return "lin_shock"
	if "我们回去吧" in line: return "lin_relief"
	return "lin_base"


static func apply_pose(face: TextureRect, key: String, shadow := false) -> void:
	face.texture = portrait(key)
	face.visible = face.texture != null
	if not face.visible: return
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_SCALE
	face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	face.size = Vector2(HEIGHT * face.texture.get_size().aspect(), HEIGHT)
	face.position = Vector2(CENTER_X - face.size.x * 0.5, WAIST - HEIGHT)
	face.modulate = Color("0e0b0a") if shadow else Color.WHITE
	face.material = null
	if key == "lin_base":
		var matte := ShaderMaterial.new()
		matte.shader = preload("res://scripts/ending_portrait_mask.gdshader")
		matte.set_shader_parameter("trim_haze",true)
		face.material = matte


static func portrait(key: String) -> Texture2D:
	if not CELLS.has(key): return null
	if not cache.has(key):
		var cell := AtlasTexture.new()
		var sheet: String = CELLS[key][0]
		if sheet not in ["linmo", "judge"]: sheet = "state_" + sheet
		cell.atlas = load("res://assets/cast/%s.png" % sheet)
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
