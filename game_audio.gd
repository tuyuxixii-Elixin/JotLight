extends Node

const EFFECTS := "res://assets/workshop/sfx/jotlight/"
const MUSIC := "res://assets/music/"
const DEFAULT_TRACK_DB := -11.0
# The workshop WAVs are already mixed at background level. Match their
# average loudness across rounds without changing the quieter story tracks.
const TRACK_LEVELS_DB := {"line_1": 1.0, "line_2": 0.0, "line_3": -2.0}
var track := ""
var player := AudioStreamPlayer.new()
var fade: Tween
var gain := -50.0
var duck_db := 0.0
var dialogue_paused := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(player)


func _exit_tree() -> void:
	player.stop()
	player.stream = null


func _process(delta: float) -> void:
	var state = get_parent()
	player.stream_paused = dialogue_paused or (state.menu and state.menu.sheet.visible)
	var talking := false
	for voice: AudioStreamPlayer in get_tree().get_nodes_in_group("story_voices"):
		if voice.playing and not voice.stream_paused:
			talking = true
			break
	duck_db = move_toward(duck_db, -5.0 if talking else 0.0, delta * (34.0 if talking else 10.0))
	player.volume_db = gain + duck_db


func start(id: String, looping := true, seconds := 0.4, offset := 0.0) -> void:
	if track == id and player.playing:
		return
	stop()
	var clip := load(MUSIC + id + ".wav") as AudioStreamWAV
	clip = clip.duplicate()
	clip.loop_mode = AudioStreamWAV.LOOP_FORWARD if looping else AudioStreamWAV.LOOP_DISABLED
	if looping:
		clip.loop_end = roundi(clip.get_length() * clip.mix_rate)
	var track_db: float = TRACK_LEVELS_DB.get(id, DEFAULT_TRACK_DB)
	player.stream = clip
	player.volume_db = -46.0 if seconds > 0.0 else track_db
	gain = player.volume_db
	track = id
	player.play(fposmod(offset, clip.get_length()))
	if seconds > 0.0:
		fade = create_tween()
		fade.tween_property(self, "gain", track_db, seconds)


func stop(seconds := 0.0) -> void:
	if fade:
		fade.kill()
	if seconds > 0.0 and player.playing:
		track = ""
		fade = create_tween()
		fade.tween_property(self, "gain", -50.0, seconds)
		fade.tween_callback(player.stop)
		return
	player.stop()
	track = ""
	gain = -50.0


static func effect(owner: Node, id: String, volume := -10.0) -> AudioStreamPlayer:
	var sound := AudioStreamPlayer.new()
	sound.stream = load(EFFECTS + id + ".wav") as AudioStream
	sound.volume_db = volume
	owner.add_child(sound)
	sound.finished.connect(sound.queue_free)
	sound.play()
	return sound


static func loop(owner: Node, id: String, volume: float) -> AudioStreamPlayer:
	var sound := AudioStreamPlayer.new()
	var clip := load(EFFECTS + id + ".wav") as AudioStreamWAV
	clip = clip.duplicate()
	clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
	clip.loop_end = roundi(clip.get_length() * clip.mix_rate)
	sound.stream = clip
	sound.volume_db = volume
	sound.process_mode = Node.PROCESS_MODE_PAUSABLE
	owner.add_child(sound)
	return sound
