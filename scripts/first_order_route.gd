extends Node2D

const GOLD := Color("ffdb79")
const SHADOW := Color("36251cee")
const DOT_SPACING := 23.0
const CORNER_SIDES := [Vector2.UP + Vector2.LEFT, Vector2.UP + Vector2.RIGHT,
	Vector2.DOWN + Vector2.RIGHT, Vector2.DOWN + Vector2.LEFT]

@onready var player = $"../Player"
@onready var floor_art = $"../WorkshopFloor"

var path := PackedVector2Array()
var distance_remaining := 0.0
var last_origin := Vector2.INF
var destination: Node2D


func show_route(station: Node2D) -> void:
	var map := get_world_2d().navigation_map
	if NavigationServer2D.map_get_iteration_id(map) == 0:
		return
	var origin: Vector2 = player.global_position
	if not path.is_empty() and destination == station and origin.distance_squared_to(last_origin) < 64.0:
		show()
		return
	destination = station
	last_origin = origin
	var goal := station.global_position
	path = NavigationServer2D.map_get_path(map, origin, goal, true)
	var mat: Rect2 = floor_art.warning_mat.grow(9.0)
	if floor_art.mat_active() and not mat.has_point(origin) and not mat.has_point(goal) and path_crosses_rect(path, mat):
		path = detour_around_mat(map, origin, goal, mat, path)
	distance_remaining = path_length(path)
	visible = not path.is_empty()
	queue_redraw()


func detour_around_mat(map: RID, origin: Vector2, goal: Vector2, mat: Rect2, fallback: PackedVector2Array) -> PackedVector2Array:
	var corners := PackedVector2Array()
	for side in CORNER_SIDES:
		corners.append(mat.get_center() + side * (mat.size / 2.0 + Vector2(4, 4)))
	var from_player: Array[PackedVector2Array] = []
	var to_station: Array[PackedVector2Array] = []
	for corner in corners:
		from_player.append(NavigationServer2D.map_get_path(map, origin, corner, true))
		to_station.append(NavigationServer2D.map_get_path(map, corner, goal, true))
	var best := fallback
	var shortest := INF
	for first in corners.size():
		for last in [first, posmod(first + 1, 4), posmod(first - 1, 4)]:
			if from_player[first].is_empty() or to_station[last].is_empty():
				continue
			var candidate := from_player[first].duplicate()
			if first != last:
				candidate.append_array(NavigationServer2D.map_get_path(map, corners[first], corners[last], true))
			candidate.append_array(to_station[last])
			if candidate.size() < 2 or path_crosses_rect(candidate, mat):
				continue
			var length := path_length(candidate)
			if length < shortest:
				best = candidate
				shortest = length
	return best


func path_length(points: PackedVector2Array) -> float:
	var length := 0.0
	for i in range(1, points.size()):
		length += points[i - 1].distance_to(points[i])
	return length


func path_crosses_rect(points: PackedVector2Array, rect: Rect2) -> bool:
	var boundary := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y),
		rect.end, Vector2(rect.position.x, rect.end.y), rect.position])
	for point in points:
		if rect.has_point(point):
			return true
	for i in range(1, points.size()):
		for side in range(1, boundary.size()):
			if Geometry2D.segment_intersects_segment(points[i - 1], points[i], boundary[side - 1], boundary[side]) != null:
				return true
	return false


func _draw() -> void:
	if path.is_empty():
		return
	# 路线在角色脚前开始，终点留出一圈，便于看清站位。
	var walked := 0.0
	var next_dot := 32.0
	var dot_index := 0
	for i in range(1, path.size()):
		var start := path[i - 1]
		var end := path[i]
		var length := start.distance_to(end)
		var direction := start.direction_to(end)
		while next_dot <= walked + length and next_dot < distance_remaining - 19.0:
			var point := to_local(start + direction * (next_dot - walked))
			if dot_index % 3 == 2:
				draw_chevron(point, direction)
			else:
				draw_circle(point, 6.0, SHADOW, true, -1.0, true)
				draw_circle(point, 3.9, GOLD, true, -1.0, true)
			dot_index += 1
			next_dot += DOT_SPACING
		walked += length
	var target := to_local(path[-1])
	draw_arc(target, 14.0, 0.0, TAU, 32, SHADOW, 5.0, true)
	draw_arc(target, 14.0, 0.0, TAU, 32, GOLD, 2.3, true)
	draw_circle(target, 3.8, GOLD, true, -1.0, true)


func draw_chevron(point: Vector2, forward: Vector2) -> void:
	var wing := forward.orthogonal() * 6.0
	var back := point - forward * 5.0
	var tip := point + forward * 4.0
	var points := PackedVector2Array([back + wing, tip, back - wing])
	draw_polyline(points, SHADOW, 6.0, true)
	draw_polyline(points, GOLD, 3.0, true)
