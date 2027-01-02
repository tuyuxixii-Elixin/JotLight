extends RefCounted

# 只把贴图作为底层，保留实时文字和原有鼠标交互。
const JUDGE = preload("res://assets/feishu/icon_judge.png")
const WATCH = preload("res://assets/feishu/icon_watch.png")
const DOT_MATRIX_FONT = preload("res://assets/fonts/shiver.tres")
const FLAVORS := {"原味":"plain","鸡蛋":"egg","红枣":"jujube","巧克力":"chocolate","香蕉":"banana"}

static func emblem(parent: Node, rect: Rect2) -> TextureRect:
	var icon := TextureRect.new()
	icon.name = "JudgeBadge"
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.texture = JUDGE
	icon.position = rect.position
	icon.size = rect.size
	parent.add_child(icon)
	return icon


static func tex(key: String) -> Texture2D:
	if key == "title": return load("res://assets/ui/title_ledger.png")
	return load("res://assets/ui/ui_" + key + ".png")


static func image(parent: Node,key: String,rect: Rect2,behind := false) -> TextureRect:
	var item := TextureRect.new()
	item.position = rect.position
	item.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(item)
	item.texture = tex(key)
	item.size = rect.size
	if key == "title":
		item.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		item.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if rect.size.x > 500:
			var shadow := item.duplicate() as TextureRect
			shadow.position += Vector2(2, 4)
			shadow.modulate = Color("291913e5")
			parent.add_child(shadow)
			parent.move_child(shadow, item.get_index())
	if behind:
		parent.move_child(item,0)
	return item


static func skin(b: Button, kind := "button"):
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var plain := kind == "button"
	# 贴图底部有铆钉底座，字要对准上方的彩色按钮面。小转轮另有独立数字层。
	var base := roundf(b.size.y * 0.18) if plain and b.size.y >= 40 else 0.0
	for key in ["normal","hover","pressed","disabled"]:
		var style := StyleBoxTexture.new()
		style.texture = tex(kind+"_"+("normal" if not plain and key=="disabled" else key))
		style.content_margin_left = 0
		style.content_margin_right = 0
		style.content_margin_top = 0
		style.content_margin_bottom = base
		b.add_theme_stylebox_override(key,style)
		b.add_theme_color_override("font_"+key+"_color",Color("3b2315" if key == "hover" else "fff3da") if plain else Color.TRANSPARENT)
	b.add_theme_color_override("font_color",Color("fff3da") if plain else Color.TRANSPARENT)
	b.add_theme_color_override("font_focus_color",Color("fff3da") if plain else Color.TRANSPARENT)
	b.add_theme_stylebox_override("focus",StyleBoxEmpty.new())


# Shiver 的数字比行框中心低约十分之一字高。数字框以可见笔画居中，
# 不改变中文、按钮或正文的基线。
static func number(label: Label, bounds: Rect2, px: int) -> void:
	bounds.position.y -= roundf(px * 0.10)
	ink(label, bounds, px, DOT_MATRIX_FONT)


static func ink(l: Label,rect: Rect2,px: int,font: Font = null):
	l.clip_text = true
	l.position = rect.position
	l.size = rect.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size",px)
	if font != null: l.add_theme_font_override("font",font)
	l.add_theme_color_override("font_color",Color("3b291c"))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
