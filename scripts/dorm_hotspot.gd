extends Button

var shape_test: Callable

func _has_point(point: Vector2) -> bool:
	return shape_test.call(point + position) if shape_test.is_valid() else Rect2(Vector2.ZERO,size).has_point(point)

