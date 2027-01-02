extends Label
const UI = preload("res://scripts/game_ui.gd")
const WorkshopPrint = preload("res://scripts/workshop_print.gd")

@onready var manager = $"../../GameManager"

const Cue = preload("res://scripts/cue.gd")
const GoatVoice = preload("res://scripts/goat_voice.gd")
const Audio = preload("res://scripts/game_audio.gd")
const LINES := ["", "059，考核开始。请按订单生产。", "第二关考核开始。请按新订单生产。", "第三关考核开始。注意交付时限。"]
const VOICE_LINES := {
	"relief": "……手没那么抖了。",
	"late": "过去 30 秒内无有效交付，请尽快恢复生产。",
	"strain": "检测到活体杂味上升，请加强自我管理。",
	"quota": "本轮最低生产要求已满足。请继续生产。",
	"quota_final": "最低生产要求已满足。还有订单未完成。",
	"idle": "已记录非生产行为，请尽快恢复生产。",
	"breath": "明明只是想喘口气……",
	"locked": "检出过量活体杂味，暂停验收。请自行恢复至标准状态。",
	"worry": "这样下去……订单怎么办？",
	"resumed": "产出验收已恢复，请继续生产。",
	"first_delivery": "做得不错，059。保持这个节奏。",
	"level_two_opening": "请同时保证生产效率与产出鲜度。",
	"machine_overload": "检测到过载异常，请提高操作效率。",
	"orders_pending": "还有订单未完成。",
	"keep_producing": "请保持连续、稳定、纯净的产出。",
}
const ORDER_REMINDER := "还有订单未完成。"
const FINAL_CAPTION_SECONDS := 2.3
const FADE_IN_SECONDS := 0.2
const FADE_OUT_SECONDS := 0.45
const ORDER_CUE_MARGIN := 0.25
var last_phase := 0
var countdown := 0.0
var warn_next := false
var rested := false
var rest_time := 0.0
var fade: Tween
var badge: TextureRect
var panel := StyleBoxEmpty.new()
var bell := Cue.new()
var voice := GoatVoice.new()
var pending_voices: Array[String] = []
var overload_reported := false
var interval := 0
var prior_deliveries := 0


func _ready() -> void:
	add_child(bell)
	bell.volume_db = -7.0
	add_child(voice)
	# 占用右上方计时和冲刺栏下方的提示位。
	position = Vector2(907,145)
	size = Vector2(364,94)
	WorkshopPrint.backing(self, "res://assets/ui/relic/location.png")
	badge = UI.image(self, "icon_broadcast", Rect2(20,27,40,40))
	badge.name = "Loudspeaker"
	badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	panel.content_margin_right = 28.0
	add_theme_stylebox_override("normal",panel)
	horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_theme_font_size_override("font_size",19)
	add_theme_constant_override("line_spacing",2)
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	clip_text = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	hide()


func _process(delta: float) -> void:
	if not manager.phase_running:
		hide()
		return
	var has_orders: bool = not manager.order_manager.orders.is_empty()
	if last_phase == 3 and visible and not has_orders and text.ends_with(ORDER_REMINDER):
		clear_caption()
	if rest_time > 0:
		rest_time -= delta
		return
	if manager.current_phase != last_phase:
		last_phase = manager.current_phase
		match last_phase:
			2: pending_voices.append("level_two_opening")
			3:
				interval = 0
				prior_deliveries = 0
				enqueue("keep_producing")
				if manager.acceptance_paused():
					switch_acceptance(true)
			_: announce(LINES[last_phase])
		countdown = 8.0
		warn_next = true
	elif last_phase == 3:
		var period := floori((manager.round_duration() - manager.level_time_left()) / 30.0)
		if period > interval:
			# 按完整的 30 秒区间核对，不因读档、暂停或休息重置。
			if manager.level_delivered == prior_deliveries and (has_orders or manager.order_manager.order_id < manager.order_manager.order_limit()):
				enqueue("late")
			interval = period
			prior_deliveries = manager.level_delivered
		countdown -= delta
		if countdown <= 0 and not voice.playing:
			var warning: bool = manager.acceptance_paused() and warn_next and pending_voices.is_empty()
			if warning:
				announce("当前暂停验收。请空手休息，恢复至标准状态。")
			elif has_orders and manager.level_time_left() <= 60.0 and manager.level_time_left() >= FINAL_CAPTION_SECONDS + FADE_IN_SECONDS + FADE_OUT_SECONDS:
				if "orders_pending" not in pending_voices:
					pending_voices.append("orders_pending")
			warn_next = not warning
			countdown = 3.0 + 5.0 * clampf(manager.level_time_left() / manager.round_duration(),0,1)
	if not pending_voices.is_empty():
		play_pending_voice()


func enqueue(id: String) -> void:
	if id not in pending_voices:
		pending_voices.append(id)


func switch_acceptance(locked: bool) -> void:
	for id in ["locked", "worry", "resumed"]:
		pending_voices.erase(id)
	enqueue("locked" if locked else "resumed")
	if locked:
		enqueue("worry")


func announce(line: String) -> void:
	if not voice.playing and not manager.order_manager.pending_arrival_cue and manager.order_manager.arrival_cooldown <= 0:
		bell.chime(420.0 if last_phase == 3 else 680.0, 0.26)
	caption("山羊评委广播\n" + line, "fff0cd", FINAL_CAPTION_SECONDS if last_phase == 3 else 4.0)


func first_delivery() -> void:
	pending_voices.append("first_delivery")


func first_overload() -> void:
	if overload_reported:
		return
	overload_reported = true
	pending_voices.append("machine_overload")


func play_pending_voice() -> void:
	if (fade and fade.is_running()) or voice.playing:
		return
	var id: String = pending_voices.front()
	if id == "orders_pending" and manager.order_manager.orders.is_empty():
		pending_voices.pop_front()
		return
	var duration := maxf(FINAL_CAPTION_SECONDS, voice.duration_for(id))
	if manager.level_time_left() <= duration + ORDER_CUE_MARGIN:
		pending_voices.pop_front()
		return
	var orders = manager.order_manager
	# 只有当前提示铃已结束，且下一次派单前能播完时，才占用广播栏。
	if orders.pending_arrival_cue or orders.arrival_cooldown > 0.0:
		return
	if not manager.acceptance_paused() and orders.order_id < orders.order_limit() and orders.orders.size() < orders.capacity and orders.delay > 0.0 and orders.delay <= duration + ORDER_CUE_MARGIN:
		return
	pending_voices.pop_front()
	if voice.speak(id) <= 0.0:
		play_notice_sound(id)
	if id in ["worry", "breath", "relief"]:
		caption("林默\n" + VOICE_LINES[id], "fae298", duration, 17)
	else:
		caption("山羊评委广播\n" + VOICE_LINES[id], "fff0cd", duration, 16)


# 保留订单提示音的优先权。没有对应录音的提示沿用机台与门禁声源。
func play_notice_sound(id: String) -> void:
	match id:
		"locked": Audio.effect(self, "05_locked", -14.0)
		"resumed": Audio.effect(self, "05_unlock", -14.0)
		"strain", "idle", "late": bell.chime(335.0, 0.42)
		"quota", "quota_final": bell.chime(940.0, 0.36)
		"worry", "breath": Audio.effect(self, "11_breath", -19.0)


func end_broadcast() -> void:
	pending_voices.clear()
	rest_time = 0.0
	bell.stop()
	voice.stop()
	clear_caption()


func clear_caption() -> void:
	if fade:
		fade.kill()
	hide()


func first_rest() -> void:
	if rested or manager.game_finished or manager.practicing: return
	rested = true
	preload("res://scripts/game_audio.gd").effect(self, "12_bell", -15.0)
	if voice.playing:
		enqueue("relief")
		return
	rest_time = 2.4
	caption(VOICE_LINES.relief, "f1be84", 1.6)


func caption(message: String, colour: String, duration: float, font_size := 19) -> void:
	if fade: fade.kill()
	badge.visible = message.begins_with("山羊评委")
	panel.content_margin_left = 68.0 if badge.visible else panel.content_margin_right
	horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if badge.visible else HORIZONTAL_ALIGNMENT_CENTER
	# 固定标题和一至两行正文的版心，长广播保留完整末行。
	if message.length() > 25:
		font_size = mini(16, font_size)
	text = message
	add_theme_font_size_override("font_size", font_size)
	add_theme_color_override("font_color",Color(colour))
	show()
	modulate.a = 0.0
	fade = create_tween()
	fade.tween_property(self, "modulate:a", 1.0, FADE_IN_SECONDS)
	fade.tween_interval(duration)
	fade.tween_property(self, "modulate:a", 0.0, FADE_OUT_SECONDS)
	fade.tween_callback(hide)
