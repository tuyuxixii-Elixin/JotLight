extends RefCounted

# 只存能用 JSON 还原的游戏数据。控件、信号和碰撞检测由新场景重新建立。
const STAGES := {
	"manual": "考核手册", "tutorial": "操作教学", "briefing": "进阶教学",
	"practice": "实操练习", "ready": "开考确认", "running": "生产考核", "result": "本关结算",
}


static func capture(game) -> Dictionary:
	var room = game.get_parent()
	var screen = room.get_node_or_null("StartScreen")
	var queue = game.order_manager
	var stage := "ready"
	var data := {
		"phase": game.current_phase, "rhythm": queue.rhythm,
		"raw_score": game.raw_score, "rest_streak": game.rest_streak,
		"violations": game.violations.duplicate(), "round_seconds": game.round_duration(),
		"score": game.score, "cortisol": game.cortisol, "penalties": game.triggered_levels.duplicate(),
		"time_left": game.time_left, "level_delivered": game.level_delivered,
		"delivered": room.get_node("DeliveryWindow").delivered_count,
		"practice_completed": game.practice_completed, "orders": queue.queue_snapshot(),
	}
	if screen != null and not screen.is_queued_for_deletion():
		var tutorial = screen.get_node_or_null("WorkshopTutorial")
		data.rhythm = screen.rhythm
		data.page = screen.active_page
		stage = "manual"
		if tutorial != null and not tutorial.is_queued_for_deletion():
			stage = "tutorial"
			data.tutorial_page = tutorial.page
	elif game.practicing:
		stage = "practice"
		var lesson = game.practice_overlay
		data.practice = {"delivered": lesson.delivered, "step": lesson.step, "sprint_ready": lesson.sprint_ready}
	elif game.phase_running:
		stage = "running"
	elif is_instance_valid(game.level_briefing):
		stage = "briefing"
		data.tutorial_page = game.level_briefing.get_node("AdvancedTutorial").page
	elif is_instance_valid(game.level_transition) and game.level_transition.is_result:
		stage = "result"
		var sheet = game.level_transition
		data.result_index = sheet.result_index
		data.result_paused = sheet.result_paused
		# 暂停时 playing 为假，但语音流和播放位置依然有效。-1 只表示没有待播放的语音。
		var voice: AudioStreamPlayer = sheet.result_voice
		data.voice_time = voice.get_playback_position() if voice.has_stream_playback() else -1.0
	if stage in ["running", "result"]:
		data.round_entry = game.round_entry.duplicate(true)
	data.stage = stage
	data.label = "第 %d 关 · %s" % [game.current_phase, STAGES[stage]]
	if stage == "running":
		data.label = "第%d关 · 考核剩余 %d 秒" % [game.current_phase, ceili(game.level_time_left())]

	var player = room.get_node("Player")
	data.player = {
		"x": player.position.x, "y": player.position.y, "facing": player.facing,
		"held_item": player.held_item, "cooldown": player.cooldown, "boost_left": player.boost_left,
	}
	if player.walking:
		data.player.target_x = player.agent.target_position.x
		data.player.target_y = player.agent.target_position.y
	var pad = room.get_node("RestPad")
	data.player.rest_remaining = pad.timer.time_left
	data.player.rest_completed = pad.completed
	var floor_art = room.get_node("WorkshopFloor")
	data.floor = {
		"tile_steps": floor_art.tile_steps, "on_tile": floor_art.on_tile,
		"note": floor_art.note.text, "note_time": floor_art.note_time,
	}
	var voice = room.get_node("HUD/PhaseBroadcast")
	data.broadcast = {
		"last_phase": voice.last_phase, "countdown": voice.countdown,
		"warn_next": voice.warn_next, "rested": voice.rested,
		"overload_reported": voice.overload_reported,
		"interval": voice.interval, "prior_deliveries": voice.prior_deliveries,
	}
	data.machines = {}
	for machine in room.get_tree().get_nodes_in_group("machines"):
		if machine.available and machine.state_index() != 0:
			data.machines[machine.flavor] = machine.batch_snapshot()
	return data


static func restore(game, data: Dictionary) -> void:
	var room = game.get_parent()
	var screen = room.get_node("StartScreen")
	var phase := clampi(int(data.get("phase", 1)), 1, 3)
	var stage := str(data.get("stage", "ready"))
	if data.get("chapter_start", false):
		stage = "manual" if phase == 1 else "ready"
	if phase == 1 and stage in ["manual", "tutorial"]:
		screen.restore_manual({"stage": stage, "rhythm": data.get("rhythm", true),
			"page": data.get("page", 0), "tutorial_page": data.get("tutorial_page", 0)})
		game.get_tree().paused = true
		return

	# 时间在原游戏中为三关合计。单独进入关卡时也要扣除前面整关的时间。
	var level_end: float = game.LEVEL_ENDS[phase - 1]
	var level_start: float = level_end + game.DURATIONS[phase - 1]
	var remain := float(data.get("time_left", level_start))
	if stage == "result":
		remain = level_end
	game.time_left = clampf(remain, level_end, level_start)
	if phase > 1:
		game.setup_level(phase)
	screen.prepare_workshop(data.get("rhythm", true))
	restore_values(game, data, stage)
	game.round_entry = data.get("round_entry", {}).duplicate(true)
	game.update_score()

	match stage:
		"running":
			game.phase_running = true
			game.get_tree().paused = false
			if not data.has("orders"):
				game.order_manager.fill_orders()
			game.start_round_music(game.round_duration() - game.level_time_left())
		"practice":
			game.start_practice()
			game.practice_overlay.restore_step(data.get("practice", {}))
			game.get_tree().paused = false
		"briefing":
			game.show_level_briefing()
			var tutorial = game.level_briefing.get_node("AdvancedTutorial")
			tutorial.show_page(clampi(int(data.get("tutorial_page", 0)), 0, tutorial.PAGES.size() - 1))
		"result":
			game.phase_running = true
			var voice_time := float(data.get("voice_time", 0.0))
			game.end_level(voice_time >= 0.0, int(data.get("result_index", 0)), maxf(0.0, voice_time))
			game.level_transition.set_result_paused(bool(data.get("result_paused", false)))
		_:
			# 倒计时内读档也回到确认页，避免玩家尚未准备好就开始计时。
			game.show_level_start()
	game.update_hand()
	game.update_quota()
	game.refresh_acceptance()
	game.update_display()
	game.update_score()


static func restore_values(game, data: Dictionary, stage: String) -> void:
	var room = game.get_parent()
	game.raw_score = int(data.get("raw_score", data.get("score", game.score)))
	game.rest_streak = maxi(0, int(data.get("rest_streak", 0)))
	for key in game.violations:
		game.violations[key] = int(data.get("violations", {}).get(key, 0))
	game.triggered_levels.clear()
	game.cortisol = clampi(int(data.get("cortisol", game.cortisol)), 0, game.run_state.CORTISOL_LIMIT - 1)
	var applied := PackedInt32Array(data.get("penalties", []))
	for threshold in game.PENALTIES:
		# 曾经触发的扣分档位，即使通过休息降下去了也不能重复计算。
		if game.cortisol >= threshold or threshold in applied:
			game.triggered_levels.append(threshold)
	game.change_cortisol(0)
	game.level_delivered = int(data.get("level_delivered", 0))
	game.practice_completed = data.get("practice_completed", false)
	var delivery = room.get_node("DeliveryWindow")
	delivery.delivered_count = int(data.get("delivered", 0))
	delivery.update_prompt()
	game.order_manager.restore_queue(data.get("orders", {}), stage == "running")
	restore_floor(game, room, data)
	restore_player(room, data.get("player", {}))
	var batches: Dictionary = data.get("machines", {})
	for machine in room.get_tree().get_nodes_in_group("machines"):
		if machine.available and batches.has(machine.flavor):
			machine.restore_batch(batches[machine.flavor])


static func restore_floor(game, room, data: Dictionary) -> void:
	var floor_art = room.get_node("WorkshopFloor")
	var saved: Dictionary = data.get("floor", {})
	floor_art.tile_steps = int(saved.get("tile_steps", 0))
	floor_art.on_tile = saved.get("on_tile", false)
	floor_art.note.text = saved.get("note", "")
	floor_art.note_time = float(saved.get("note_time", 0.0))
	game.run_state.tile_clue = floor_art.tile_steps >= 3
	floor_art.queue_redraw()
	var voice = room.get_node("HUD/PhaseBroadcast")
	var radio: Dictionary = data.get("broadcast", {})
	voice.interval = int(radio.get("interval", 0))
	voice.prior_deliveries = int(radio.get("prior_deliveries", 0))
	voice.last_phase = int(radio.get("last_phase", 0))
	voice.countdown = float(radio.get("countdown", 0.0))
	voice.warn_next = radio.get("warn_next", false)
	voice.rested = radio.get("rested", false)
	voice.overload_reported = radio.get("overload_reported", false)


static func restore_player(room, saved: Dictionary) -> void:
	if saved.is_empty():
		return
	var player = room.get_node("Player")
	player.position = Vector2(saved.x, saved.y)
	player.facing = clampi(int(saved.facing), 0, 3)
	player.cooldown = float(saved.cooldown)
	player.boost_left = float(saved.boost_left)
	player.held_item = saved.held_item
	if saved.has("target_x"):
		player.agent.target_position = Vector2(saved.target_x, saved.target_y)
		player.marker.position = player.agent.target_position
		player.marker.show()
		player.walking = true
	if saved.get("rest_remaining", 0.0) > 0.0:
		var pad = room.get_node("RestPad")
		var duration: float = pad.timer.wait_time
		pad.timer.start(saved.rest_remaining)
		pad.timer.wait_time = duration
		pad.completed = saved.rest_completed
