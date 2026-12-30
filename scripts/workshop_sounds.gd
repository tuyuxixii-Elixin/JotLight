extends Node

const Cue = preload("res://scripts/cue.gd")
const Audio = preload("res://scripts/game_audio.gd")
const EFFECTS := {
	"delivery": preload("res://assets/workshop/sfx/sfx_stamp.wav"),
	"spill": preload("res://assets/workshop/sfx/sfx_spill.wav"),
	"alarm": preload("res://assets/workshop/sfx/sfx_alarm.wav"),
}
const LEVELS_DB := {"delivery": -6.0, "spill": -8.0, "alarm": -4.0}
var players: Dictionary[String, AudioStreamPlayer] = {}
var ready_cue := Cue.new()
var floor_loops: Array[AudioStreamPlayer] = []
var motor: AudioStreamPlayer
var step_elapsed := 0.0
var next_step := 0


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
	floor_loops.append(Audio.loop(self, "11_hum_loop", -19.0))
	floor_loops.append(Audio.loop(self, "11_light_loop", -22.0))
	motor = Audio.loop(self, "08_motor_loop", -18.0)


func _process(_delta: float) -> void:
	var game = get_parent()
	var active: bool = (game.phase_running or game.practicing) and not get_tree().paused
	if get_tree().paused:
		return
	for sound in floor_loops:
		update_loop(sound, active)
	var processing := false
	if active:
		for station in get_tree().get_nodes_in_group("machines"):
			if station.visible and station.has_milk and not station.is_finished:
				processing = true
				break
	motor.volume_db = [-18.0, -15.0, -13.0][maxi(0, game.current_phase - 1)]
	update_loop(motor, processing)


func update_loop(sound: AudioStreamPlayer, active: bool) -> void:
	if active and not sound.playing:
		sound.play()
	elif not active and sound.playing:
		sound.stop()


func action(id: String, volume := -11.0) -> void:
	Audio.effect(self, id, volume)


func footsteps(delta: float, moving: bool, sprinting: bool) -> void:
	if not moving:
		step_elapsed = 0.0
		return
	step_elapsed += delta
	if step_elapsed < (0.23 if sprinting else 0.38):
		return
	step_elapsed = 0.0
	next_step = (next_step + randi_range(1, 2)) % 3
	action("06_step_%d" % (next_step + 1), -20.0)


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
	for sound in floor_loops:
		sound.stop()
	motor.stop()
