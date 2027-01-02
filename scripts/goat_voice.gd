extends AudioStreamPlayer

const DIRECTORY := "res://assets/goat_broadcast/"
var active_id := ""
var clips: Dictionary[String, AudioStream] = {}


func _ready() -> void:
	volume_db = -8.0
	add_to_group("story_voices")


func _exit_tree() -> void:
	stop()
	stream = null
	clips.clear()


func duration_for(id: String) -> float:
	var clip := load_clip(id)
	return clip.get_length() if clip else 0.0


func speak(id: String, from_position := 0.0) -> float:
	var clip := load_clip(id)
	if clip == null or from_position >= clip.get_length():
		return 0.0
	stop()
	active_id = id
	stream = clip
	play(maxf(from_position, 0.0))
	return clip.get_length()


func playback_snapshot() -> Dictionary:
	# Godot 暂停声道时 playing 为 false，仍需保存正在播放的对白和播放点。
	if not playing and not (stream_paused and has_stream_playback()):
		return {}
	return {"id": active_id, "at": get_playback_position()}


func restore_playback(data: Dictionary) -> void:
	stop()
	speak(str(data.get("id", "")), float(data.get("at", 0.0)))


func load_clip(id: String) -> AudioStream:
	if not id.is_valid_identifier():
		return null
	if not clips.has(id):
		for extension in [".wav", ".mp3"]:
			var path: String = DIRECTORY + id + extension
			if ResourceLoader.exists(path, "AudioStream"):
				clips[id] = load(path) as AudioStream
				break
		if not clips.has(id):
			clips[id] = null
	return clips[id]
