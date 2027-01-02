extends Control

# 调查内容落在实物上。档案沿用展厅里的夹板，刻字以桶身木纹为底。
const UI = preload("res://scripts/game_ui.gd")
const ROOM = preload("res://assets/ending/sc_review.png")
const CENTER := Vector2(640, 273)
const WOOD := Rect2(16, 549, 197, 76)
var etching := false


func _init(header: String, detail: String, carved := false) -> void:
	name = "BucketBase" if carved else "ExamRecord"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(1280, 720)
	etching = carved
	if carved:
		# 略偏的亮沿和暗字形成木纹上的凹痕。
		for shift in [-2, 1]:
			var color := Color("281107") if shift < 0 else Color("fcd59d")
			print_line(header, 202 + shift, 37, color)
			print_line(detail, 286 + shift, 33, color)
		return
	UI.image(self, "result_clipboard", Rect2(458, 12, 364, 516))
	print_line(header, 135, 30, Color("593224"))
	var rows := detail.split("\n")
	var status := rows[rows.size() - 1]
	for i in rows.size() - 1:
		print_line(rows[i], 207 + 46 * i, 22, Color("543928"))
	var seal := print_line(status, 362, 27, Color("962b21"))
	seal.pivot_offset = seal.size * 0.5
	seal.rotation_degrees = -5.0


func print_line(words: String, y: int, pixels: int, ink: Color) -> Label:
	var line := Label.new()
	line.text = words
	line.position = Vector2(452, y)
	line.size = Vector2(376, 54)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_theme_font_size_override("font_size", pixels)
	line.add_theme_color_override("font_color", ink)
	add_child(line)
	return line


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("080f14a6"))
	if not etching:
		return
	# 从原桶中两道箍之间取木纹。镜像拼接上下两段，避免压扁纹理。
	draw_circle(CENTER + Vector2(0, 5), 238, Color("100906ae"), true, -1, true)
	draw_circle(CENTER, 233, Color("251817"), true, -1, true)
	for band in [-1, 0, 1]:
		var grain := PackedVector2Array()
		var surface := PackedVector2Array()
		var top := asin(maxf(-1.0, (band * 72.0 - 36.0) / 92.0))
		var bottom := asin(minf(1.0, (band * 72.0 + 36.0) / 92.0))
		for side in [1, -1]:
			for j in 33:
				if side < 0 and ((band == 1 and j == 0) or (band == -1 and j == 32)):
					continue
				var angle := lerpf(top, bottom, (j if side > 0 else 32 - j) / 32.0)
				var dir := Vector2(side * cos(angle), sin(angle))
				var sample := dir * 92.0
				sample.y = sample.y if band == 0 else band * 72.0 - sample.y
				surface.append(CENTER + dir * 222)
				grain.append((WOOD.get_center() + sample) / size)
		draw_polygon(surface, PackedColorArray([Color("ffe8ca")]), grain, ROOM)
	for ring in [[225, 12, "443027"], [230, 2, "aa8550"], [220, 2, "19100d"], [208, 4, "291b18"]]:
		draw_arc(CENTER, ring[0], 0, TAU, 96, Color(ring[2]), ring[1], true)
	for i in 12:
		var nail := CENTER + 225.0 * Vector2.from_angle(TAU * i / 12)
		draw_circle(nail, 5, Color("160f0d"), true, -1, true)
		draw_circle(nail, 3.6, Color("886848"), true, -1, true)
		draw_circle(nail - Vector2(1, 1), 1.4, Color("deb987"), true, -1, true)
