extends Control

const DialogueView = preload("res://scripts/dialogue_view.gd")
const Actors = preload("res://scripts/actor_states.gd")
const DIALOGUE_BOUNDS := DialogueView.BOUNDS
const PORTRAIT_HEIGHT := Actors.HEIGHT
const PAPER_EDGE := DIALOGUE_BOUNDS.position.y + 20.0
var speaker_name: String
var words: String
var show_actor: bool
var box := DialogueView.new()
var portrait := TextureRect.new()


func _init(character: String, text: String, actor_visible := false) -> void:
	speaker_name = character
	words = text
	show_actor = actor_visible
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.name = "Portrait"
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.hide()
	add_child(portrait)
	box.name = "Line"
	box.position = DIALOGUE_BOUNDS.position
	box.size = DIALOGUE_BOUNDS.size
	add_child(box)


func _ready() -> void:
	if show_actor: Actors.apply_pose(portrait,Actors.expression(speaker_name,words))
	box.set_speaker(speaker_name)
	box.words.text = words


func bind_controls(on_next: Callable, on_skip: Callable, on_pause: Callable, paused := false, next_title := "下一句") -> void:
	box.bind_controls(on_next,on_skip,on_pause,paused,next_title)
