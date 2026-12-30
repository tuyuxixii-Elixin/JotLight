extends RefCounted

const STAY_THRESHOLD := 60
const EXCELLENCE_THRESHOLD := 85
const OPENING_THOUGHT := "要进终审找阿泽，我得先把分数提上去。"
const SECOND_ROUND_RECORD := "阶段数据不得用于正式定级  ·  最终校准待执行"
const AZE_NOTE := "阿泽的手抄记录  ·  别信他们说的达标"
const RESULT_NOTICES := {
	1: "阶段记录不构成本日正式定级。\n第二轮生产考核即将开始。",
	2: "正式定级将在全部考核结束后\n自动完成。请勿提前离岗。",
	3: "本日生产考核结束，等待最终定级。",
}


static func result_thought(level: int, score: int, opening_score: int) -> String:
	if level == 3:
		return "阿泽……这次，我能去找你吗？"
	if level == 1:
		if score >= EXCELLENCE_THRESHOLD:
			return "已经到优秀线了？……等今天定级，就能去找阿泽了。"
		if score >= STAY_THRESHOLD:
			return "已经过 60 了？那我是不是可以留棚了？"
		if score > opening_score:
			return "还没到 60……不过已经比刚才高了。再努力一点。"
		return "还没到 60……还有两轮，我得再想想办法。"
	if score >= EXCELLENCE_THRESHOLD:
		return "已经超过优秀线了。为什么还要继续？"
	if score >= STAY_THRESHOLD:
		return "明明已经够留棚了……还得继续吗？再坚持一轮，也许能到 85。"
	if score == STAY_THRESHOLD - 1:
		return "又是 59……只差一分！还有最后一轮。"
	if score >= 55:
		return "只差一点……我究竟还要做多少？"
	return "怎么还是没到 60……我已经尽力了。"


static func thought_voice(level: int, score: int, opening_score: int) -> String:
	if level == 1 and score < STAY_THRESHOLD:
		return "linmo_08" if score > opening_score else "linmo_09"
	if level != 2 or score >= EXCELLENCE_THRESHOLD:
		return ""
	if score >= STAY_THRESHOLD:
		return "linmo_13"
	if score == STAY_THRESHOLD - 1:
		return "linmo_12"
	return "linmo_11" if score >= 55 else "linmo_10"


# 一句一镜。已有音频随字幕播放，其余台词保持阅读节奏，由玩家确认推进。
static func result_lines(level: int, score: int, opening_score: int, passed: bool) -> Array:
	if not passed:
		return [["山羊广播", "本轮有效交付不足。请重新完成本轮考核。", ""]]
	var line := ["林默", result_thought(level, score, opening_score), thought_voice(level, score, opening_score)]
	match level:
		1:
			return [line, ["山羊广播", RESULT_NOTICES[1].replace("\n", ""), "stage_two_notice"]]
		2:
			return [line,
				["山羊广播", RESULT_NOTICES[2].replace("\n", ""), "stage_two_result"],
				["林默", "阿泽说，别信他们说的达标……", "linmo_14"],
				["山羊广播", "第三轮补充条款已下发。检测到牲畜存在过量情绪残留时，将暂停其产出验收。请自行恢复至标准状态，相关订单不予延期。", ""],
				["林默", "可是不继续做，就会来不及……", ""]]
		_:
			return [["山羊广播", RESULT_NOTICES[3], "production_end"]]
