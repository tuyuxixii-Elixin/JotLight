extends Control

const DialogueView = preload("res://scripts/dialogue_view.gd")
const Actors = preload("res://scripts/actor_states.gd")
const DIALOGUE_BOUNDS := Rect2(66, 550, 1148, 150)
const PORTRAIT_HEIGHT := 388.0
# The waist sits just behind the parchment's top edge.
const PORTRAIT_BOTTOM := DIALOGUE_BOUNDS.position.y + 35.0
const PORTRAITS := {
	"林默": [preload("res://assets/cast/linmo.png"), Rect2(110, 0, 815, 760)],
	"山羊广播": [preload("res://assets/cast/judge.png"), Rect2(110, 14, 832, 790)],
	"阿泽": [preload("res://assets/cast/aze.png"), Rect2(292, 0, 535, 744)],
}
const AZE_SILHOUETTE = preload("res://assets/cast/aze_shadow.png")
const CUTOUT = preload("res://scripts/ending_portrait_mask.gdshader")

var speaker_name: String
var words: String


func _init(character: String, text: String) -> void:
	speaker_name = character
	words = text


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var is_aze := speaker_name.begins_with("阿泽")
	var art_key := "阿泽" if is_aze else speaker_name
	var on_right := art_key != "林默"
	var expression := Actors.expression(speaker_name, words)
	var framing := Actors.portrait(expression) as AtlasTexture
	if not framing:
		var source: Array = PORTRAITS[art_key]
		framing = AtlasTexture.new()
		framing.atlas = source[0]
		framing.region = source[1]
		framing.filter_clip = true
	var width := PORTRAIT_HEIGHT * framing.region.size.aspect()
	var center_x := 975.0 if on_right else 305.0
	var portrait := TextureRect.new()
	portrait.name = "Portrait"
	portrait.texture = framing
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.position = Vector2(center_x - width * 0.5, PORTRAIT_BOTTOM - PORTRAIT_HEIGHT)
	portrait.size = Vector2(width, PORTRAIT_HEIGHT)
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if expression.is_empty() and (is_aze or art_key == "林默"):
		var matte := ShaderMaterial.new()
		matte.shader = CUTOUT
		matte.set_shader_parameter("silhouette", AZE_SILHOUETTE)
		matte.set_shader_parameter("trim_haze", art_key == "林默")
		portrait.material = matte
	add_child(portrait)

	var box := DialogueView.new()
	box.name = "Line"
	box.position = DIALOGUE_BOUNDS.position
	box.size = DIALOGUE_BOUNDS.size
	add_child(box)
	box.set_speaker(speaker_name, on_right)
	box.words.text = words
