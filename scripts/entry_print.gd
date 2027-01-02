extends RefCounted

# 同一套贴图供门前对白、等待点击和三维门扇使用。位置均以原画为坐标系。
const ENTRY := preload("res://assets/feishu/sc_entry.png")
const HANDLE := preload("res://assets/ui/relic/handle.png")
const HANDLE_BOUNDS := Rect2(655,365,158,92)
const LEAF := Rect2i(462,144,353,468)
static var base: Texture2D
static var lever := Rect2()
static var leaf: Texture2D
static var frame: Texture2D
static var handle_mask := BitMap.new()


static func hit_handle(point: Vector2) -> bool:
	prepare()
	return lever.has_point(point) and handle_mask.get_bitv(Vector2i(point-lever.position))


static func prepare() -> void:
	if base: return
	var art := ENTRY.get_image()
	if art.is_compressed(): art.decompress()
	# 清掉导入原图的缩略层；分层后保留旧层会在远端混入原门面。
	art.clear_mipmaps()
	art.convert(Image.FORMAT_RGBA8)
	var extent := HANDLE.get_size()
	extent *= minf(143.0 / extent.x, 86.0 / extent.y)
	lever = Rect2(Vector2(734,408)-extent/2.0, extent)
	# 热区跟随握把和转轴的透明边缘，并为触摸留少量余量。
	var mask := HANDLE.get_image()
	if mask.is_compressed(): mask.decompress()
	mask.resize(ceili(extent.x),ceili(extent.y))
	handle_mask.create_from_image_alpha(mask,0.25)
	handle_mask.grow_mask(5,Rect2i(Vector2i.ZERO,mask.get_size()))
	# 仅在原把手和投影内部沿金属表面补色；新把手使用自身透明通道。
	for x in range(655,814):
		var high := lerpf(387,364,smoothstep(708,743,x))
		var low := lerpf(458,475,smoothstep(714,741,x))
		for y in range(int(high),int(low)):
			var alpha := smoothstep(656,675,x)*(1.0-smoothstep(804,814,x))
			alpha *= smoothstep(high,high+9,y)*(1.0-smoothstep(low-13,low,y))
			var metal := art.get_pixel(x,int(high)).lerp(art.get_pixel(x,int(low)),(y-high)/(low-high))
			var grain := art.get_pixel(528+x%76,y).r - art.get_pixel(528+x%76,y+2).r
			metal += Color(grain,grain,grain,0)*0.4
			art.set_pixel(x,y,art.get_pixel(x,y).lerp(metal,alpha))
	base = ImageTexture.create_from_image(art)
	# 顶角贴合门框弧度。门楣保留在墙上，推门时不会跟着转。
	var wood := art.get_region(LEAF)
	art.fill_rect(LEAF,Color.TRANSPARENT)
	for i in 53:
		for j in 53:
			var outside := smoothstep(51.0,52.0,Vector2(52-i,52-j).length())
			if outside == 0.0: continue
			for x in [i,LEAF.size.x-1-i]:
				var color := wood.get_pixel(x,j)
				wood.set_pixel(x,j,Color(color,1.0-outside))
				art.set_pixel(LEAF.position.x+x,LEAF.position.y+j,Color(color,outside))
	# 左侧合页的圆柱固定在框上，矩形连接片随门板转。
	for y in [212,470]:
		var pin := Rect2i(LEAF.position.x, y, 10, 78)
		art.blit_rect(wood,Rect2i(pin.position-LEAF.position,pin.size),pin.position)
	art.fix_alpha_edges()
	wood.fix_alpha_edges()
	leaf = ImageTexture.create_from_image(wood)
	frame = ImageTexture.create_from_image(art)


static func paint(canvas: CanvasItem, seconds := -1.0, hovered := false, tint := Color.WHITE) -> void:
	prepare()
	canvas.draw_texture(base,Vector2.ZERO,tint)
	canvas.draw_texture_rect(HANDLE,Rect2(lever.position+Vector2(-2,5),lever.size),false,Color("0f0b08a3"))
	canvas.draw_texture_rect(HANDLE,lever,false,tint)
	if seconds < 0: return
	# 轻轻扩散的两圈光标只在等待点击时可见，给出唯一的操作目标。
	var at := Vector2(726,409)
	if hovered:
		canvas.draw_texture_rect(HANDLE,lever,false,Color(1.5,1.35,1.12,0.92))
	for i in 2:
		var p := fposmod(seconds*0.64+0.5*i,1.0)
		var alpha := (1-p)*0.78 if not hovered else 0.0
		canvas.draw_arc(at,24+p*44,0,TAU,72,Color("ffdc93",alpha),2,true)
