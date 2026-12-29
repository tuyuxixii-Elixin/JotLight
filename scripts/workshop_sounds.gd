extends Node

const Cue = preload("res://scripts/cue.gd")
const EFFECTS := {
	"delivery": preload("res://assets/workshop/sfx/sfx_stamp.wav"),
	"spill": preload("res://assets/workshop/sfx/sfx_spill.wav"),
	"alarm": preload("res://assets/workshop/sfx/sfx_alarm.wav"),
}
const LEVELS_DB := {"delivery": -6.0, "spill": -8.0, "alarm": -4.0}
var players: Dictionary[String, AudioStreamPlayer] = {}
var ready_cue := Cue.new()


func _ready() -> void:
	# 最后一项练习可能立即打开确认页，短音仍应播完。Esc 手册会暂停此节点。
	process_mode = Node.PROCESS_MODE_ALWAYS
	for id in EFFECTS:
		var player := AudioStreamPlayer.new()
		player.stream = EFFECTS[id]
		player.volume_db = LEVELS_DB[id]
		add_child(player)
		players[id] = player
	ready_cue.volume_db = -2.0
	add_child(ready_cue)


func play_effect(id: String) -> void:
	var player := players[id]
	if id == "alarm" and player.playing:
		return
	player.play()


func bottle_ready() -> void:
	if not ready_cue.playing:
		ready_cue.chime(1520.0, 0.32)


func stop_all() -> void:
	for player in players.values():
		player.stop()
	ready_cue.stop()
