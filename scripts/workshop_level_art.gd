extends RefCounted

const SOURCE_SIZE := Vector2(1017, 1546)
const PORTS_FRAME := Rect2(12, 624, 993, 301)
const REST_FRAME := Rect2(197, 173, 625, 1148)
const STATES := ["idle", "processing", "ready", "overload"]
const MIXERS := {
	"PlainMachine": "plain",
	"EggMachine": "egg",
	"BananaMachine": "banana",
	"ChocolateMachine": "chocolate",
	"RedDateMachine": "date",
}
# Align each frame to the idle machine's base, leaving room for the drawn steam.
const MACHINE_REGISTRATION := {
	"plain": [Rect2(216, 127, 643, 1372), Vector4(0, -1, 1, -6)],
	"egg": [Rect2(216, 120, 641, 1378), Vector4(0, 4, -2, 1)],
	"banana": [Rect2(48, 125, 865, 1295), Vector4(0, 4, 4, 66)],
	"chocolate": [Rect2(183, 118, 727, 1299), Vector4(0, 2, -3, 58)],
	"date": [Rect2(181, 117, 731, 1300), Vector4(0, 3, 2, 60)],
}


static func texture_for(level: int, piece: String) -> Texture2D:
	return load("res://assets/workshop/round_%d/%s.png" % [level, piece]) as Texture2D


static func prop_texture(level: int, piece: String, region: Rect2) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = texture_for(level, piece)
	var scale := atlas.atlas.get_size() / SOURCE_SIZE
	atlas.region = Rect2(region.position * scale, region.size * scale)
	atlas.filter_clip = true
	return atlas


static func apply_machine(machine, level: int, kind: String) -> void:
	var frames: Array[Texture2D] = []
	var regions: Array[Rect2] = []
	var idle: Rect2 = MACHINE_REGISTRATION[kind][0]
	var offsets: Vector4 = MACHINE_REGISTRATION[kind][1]
	for index in STATES.size():
		var texture := texture_for(level, kind + "_" + STATES[index])
		var scale := texture.get_size() / SOURCE_SIZE
		var source_origin := idle.position + Vector2(0, offsets[index])
		frames.append(texture)
		regions.append(Rect2(source_origin * scale, idle.size * scale))
	machine.set_level_art(frames, regions)
