extends RefCounted
# 飞书 C02 的 grip.json 数据，方向顺序与 Player.Facing 一致。
# 每帧偏移以 1024 px 方形原始帧中心为原点。
const IDLE := [
	{
		"body": preload("res://assets/motion/carry_idle_south_body.png"),
		"hands": preload("res://assets/motion/carry_idle_south_hands.png"),
		"grips": [Vector2(-14,140), Vector2(-14,140), Vector2(-14,137), Vector2(-14,134), Vector2(-14,132), Vector2(-14,132), Vector2(-14,135), Vector2(-14,138)],
		"fps": 10,
	},
	{
		"body": preload("res://assets/motion/carry_idle_west_body.png"),
		"hands": preload("res://assets/motion/carry_idle_west_hands.png"),
		"grips": [Vector2(-216,126), Vector2(-216,126), Vector2(-216,123), Vector2(-216,120), Vector2(-216,118), Vector2(-216,118), Vector2(-216,121), Vector2(-216,124)],
		"fps": 10,
	},
	{
		"body": preload("res://assets/motion/carry_idle_east_body.png"),
		"hands": preload("res://assets/motion/carry_idle_east_hands.png"),
		"grips": [Vector2(216,126), Vector2(216,126), Vector2(216,123), Vector2(216,120), Vector2(216,118), Vector2(216,118), Vector2(216,121), Vector2(216,124)],
		"fps": 10,
	},
	{
		"body": preload("res://assets/motion/carry_idle_north_body.png"),
		"hands": preload("res://assets/motion/carry_idle_north_hands.png"),
		"grips": [Vector2(0,72), Vector2(0,72), Vector2(0,69), Vector2(0,66), Vector2(0,64), Vector2(0,64), Vector2(0,67), Vector2(0,70)],
		"fps": 10,
	},
]
const RUN := [
	{
		"body": preload("res://assets/motion/carry_run_south_body.png"),
		"hands": preload("res://assets/motion/carry_run_south_hands.png"),
		"grips": [Vector2(0,142), Vector2(0,130), Vector2(0,142), Vector2(0,130)],
		"fps": 10,
	},
	{
		"body": preload("res://assets/motion/carry_run_west_body.png"),
		"hands": preload("res://assets/motion/carry_run_west_hands.png"),
		"grips": [Vector2(-222,128), Vector2(-222,116), Vector2(-222,128), Vector2(-222,116)],
		"fps": 10,
	},
	{
		"body": preload("res://assets/motion/carry_run_east_body.png"),
		"hands": preload("res://assets/motion/carry_run_east_hands.png"),
		"grips": [Vector2(222,128), Vector2(222,116), Vector2(222,128), Vector2(222,116)],
		"fps": 10,
	},
	{
		"body": preload("res://assets/motion/carry_run_north_body.png"),
		"hands": preload("res://assets/motion/carry_run_north_hands.png"),
		"grips": [Vector2(0,76), Vector2(0,64), Vector2(0,76), Vector2(0,64)],
		"fps": 10,
	},
]
