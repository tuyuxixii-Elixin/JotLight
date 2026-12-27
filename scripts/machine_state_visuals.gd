extends RefCounted

# 状态索引与工位素材一致。所有图形都画在同一朝向的机身上，坐标以机身为准。
const PROCESSING := 1
const READY := 2
const OVERLOAD := 3
const AMBER := Color("ffc96c")
const GREEN := Color("aaf7a1")
const RED := Color("ff6956")


static func draw_state(
	plate: CanvasItem,
	art: Rect2,
	lamp_uv: Vector2,
	state: int,
	state_elapsed: float,
	glass_uv := Rect2()
) -> void:
	var lamp := art.position + art.size * lamp_uv
	var glass := Rect2(art.position + art.size * glass_uv.position, art.size * glass_uv.size)
	match state:
		PROCESSING:
			var glow := 0.8 + 0.2 * sin(state_elapsed * TAU / 1.4)
			draw_lamp(plate, lamp, AMBER, glow)
			if glass.has_area():
				draw_liquid(plate, glass, state_elapsed)
		READY:
			draw_lamp(plate, lamp, GREEN, 1.0)
			plate.draw_arc(lamp, 8.0, PI * 1.1, PI * 1.9, 10, Color(GREEN, 0.63), 1.35, true)
			if glass.has_area():
				draw_surface(plate, glass, 0.0, 0.0, Color("fff5c9bf"))
		OVERLOAD:
			var glow := 0.75 + 0.25 * sin(state_elapsed * TAU / 0.42)
			draw_lamp(plate, lamp, RED, glow)
			var lid := art.position + art.size * Vector2(0.53, 0.20)
			draw_steam(plate, lid, state_elapsed)


static func draw_lamp(plate: CanvasItem, center: Vector2, tint: Color, strength: float) -> void:
	plate.draw_circle(center, 11.0, Color(tint, 0.10 * strength), true, -1.0, true)
	plate.draw_circle(center, 8.0, Color(tint, 0.19 * strength), true, -1.0, true)
	plate.draw_circle(center, 5.0, tint.darkened(0.3 * (1.0 - strength)), true, -1.0, true)
	plate.draw_circle(center + Vector2(-1.2, -1.7), 1.7, tint.lightened(0.53), true, -1.0, true)


static func draw_liquid(plate: CanvasItem, glass: Rect2, elapsed: float) -> void:
	draw_surface(plate, glass, elapsed, 1.0, Color("ffeeacbd"))
	for index in range(5):
		var rise := fposmod(elapsed * (0.48 + 0.04 * index) + 0.31 * index, 1.0)
		var drift := 0.045 * sin(elapsed * 4.0 + index)
		var center := glass.position + glass.size * Vector2(0.18 + 0.15 * index + drift, 0.83 - 0.60 * rise)
		var bubble := Color(1.0, 0.95, 0.75, 0.65 * sin(rise * PI))
		plate.draw_circle(center, 1.25 + 0.2 * (index % 3), bubble, false, 1.0, true)


static func draw_surface(plate: CanvasItem, glass: Rect2, elapsed: float, ripple: float, tint: Color) -> void:
	var curve := PackedVector2Array()
	for index in range(11):
		var fraction := float(index) / 10.0
		var x := lerpf(0.10, 0.90, fraction)
		var y := 0.27 + 0.12 * sin(fraction * PI)
		var wave := ripple * 0.045 * sin(fraction * TAU * 1.5 + elapsed * 5.0)
		curve.append(glass.position + glass.size * Vector2(x, y + wave))
	plate.draw_polyline(curve, tint, 1.35, true)


static func draw_steam(plate: CanvasItem, origin: Vector2, elapsed: float) -> void:
	for index in range(3):
		var phase := fposmod(elapsed * 1.35 + 0.31 * index, 1.0)
		var coil := PackedVector2Array()
		for sample in range(9):
			var along := float(sample) / 8.0
			var x := (index - 1) * 8.0 + sin(along * TAU * 0.85 + phase * PI) * (3.0 + 3.0 * phase)
			var y := -(phase * 15.0 + along * (11.0 + 7.0 * phase))
			coil.append(origin + Vector2(x, y))
		var alpha := 0.82 - 0.57 * phase
		plate.draw_polyline(coil, Color(0.29, 0.20, 0.18, alpha * 0.74), 4.0, true)
		plate.draw_polyline(coil, Color(1.0, 0.85, 0.73, alpha), 2.0, true)
