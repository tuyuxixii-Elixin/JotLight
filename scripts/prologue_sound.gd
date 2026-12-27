extends Node
# 每一类声音有独立播放器。环境音只在此场景生效。
const CLIPS := {
	"bell": preload("res://assets/prologue/bell.ogg"),
	"bell_night": preload("res://assets/prologue/bell_night.ogg"),
	"hum": preload("res://assets/prologue/hum.ogg"),
	"watch": preload("res://assets/prologue/watch.ogg"),
	"uv": preload("res://assets/prologue/uv.ogg"),
	"breath": preload("res://assets/prologue/breath.ogg"),
	"fluorescent": preload("res://assets/prologue/fluorescent.ogg"),
	"door_departure": preload("res://assets/prologue/door_departure.wav"),
	"door_wind": preload("res://assets/prologue/door_wind.wav"),
	"gate_open": preload("res://assets/prologue/gate_open.ogg")
}
var tracks := {}
var target := {"hum":-26.0, "fluorescent":-65.0}

func _ready():
	for key in CLIPS:
		var player := AudioStreamPlayer.new()
		add_child(player)
		tracks[key] = player
		player.stream = CLIPS[key]
		if key in target:
			player.stream = player.stream.duplicate()
			player.stream.loop = true
			player.volume_db = -62
			player.play()

func _process(delta):
	for key in target:
		var p: AudioStreamPlayer = tracks[key]
		p.volume_db = move_toward(p.volume_db,target[key],delta*37)

func cue(key: String, gain := -8.0):
	var p: AudioStreamPlayer = tracks[key]
	if p.playing: return
	p.volume_db = gain
	p.play()

func pause_story(value: bool):
	for key in tracks:
		if key not in target:
			tracks[key].stream_paused = value

func morning():
	for key in ["bell_night","breath","door_departure"]:
		tracks[key].stop()
	target.hum = -22.0

func hall():
	tracks.uv.stop()
	tracks.door_wind.stop()
	target.hum = -15.0
	target.fluorescent = -26.0

func fade():
	target.hum = -65.0
	target.fluorescent = -65.0
