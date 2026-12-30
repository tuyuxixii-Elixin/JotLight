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
