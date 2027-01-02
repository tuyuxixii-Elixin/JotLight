extends RefCounted

# 只供联调。用与读档相同的入口重建场景，不把测试状态写入玩家的章节记录。
const SCENES := ["棚内","解锁","门口","第一轮","一轮结算","第二轮","二轮结算",
	"第三轮","最终定级","门禁","展厅","复检","破局","标本"]
const TIMES := [90,120,150]
const AFTER := [270,150,0]
const TARGETS := [5,8,10]
const TOTALS := [8,12,18]
const ENTRY_SCORE := [35,45,59]
const POINTS := [
	[],
	["自由调查","羊毛已拾取","料桶已挪开","持灯查终审函","持灯查料箱","开锁前","铃铛与手抄本","出门前","开场广播","培养名录","59 分单","阿泽劝说","新割的草","争吵","质问","阿泽离开","关门","空草铺"],
	["宿舍解锁"],
	["工作间广播","想起阿泽","评委回应","查看手抄记录","禁止浪费","推门前"],
	["规则公示","正式生产","未达标结算","手册","动图教学","实操练习"],
	["林默的反应","第二轮公告"],
	["规则公示","正式生产","未达标结算","进阶教学","实操练习"],
	["林默的反应","评委催促","阿泽手记","第三轮公告","林默回应"],
	["规则公示","正式生产","未达标结算","第三轮结算","暂停验收"],
	["最终读数","对照记录","紫光显影后","铃铛","复检广播"],
	["门旁铃铛","门禁放行","进入展厅"],
	["展厅入口","查看 No.031","同棚担保档案","双线索已读"],
	["木桶","复检室对白","选择问题","分数之谜","阿泽的下落","桶底的秘密","评委催促","终局二选一","二次确认"],
	["拒绝复检","怀表碎裂","解锁柜门","晨光出口"],
	["皮质醇满值","确认复检","标本归档"]
]
const END_KEYS := [
	["final","papers","revealed","bell","recall"],
	["gate","pass","echo"],
	["gallery","gallery_clue","gallery_clue","gallery"],
	["review_bucket","review_intro","review","review_answer","review_answer","review_answer","review_prompt","review_choice","review_confirm"],
	["refusal","refusal","refusal","rescued"],
	["archive_notice","archive_notice","archive"]
]

static func phase_for(s: int) -> int:
	return 1 if s <= 5 else (2 if s <= 7 else 3)


static func defaults(s: int, step: int) -> Array:
	var p := phase_for(s) - 1
	var done := s in [5,7] or (s == 8 and step == 3)
	var delivered: int = TARGETS[p] if done else (TARGETS[p]-1 if s in [4,6,8] and step == 2 else 0)
	var score: int = ([45,59,77][p] if done else ENTRY_SCORE[p]) if s < 9 else 77
	var pressure := 60 if s == 8 and step == 4 else 15
	return [TIMES[p],delivered,score,pressure]


static func record(s: int, step: int, values: Array, rhythm := true) -> Dictionary:
	var seconds: int = values[0]
	var count: int = values[1]
	var points: int = values[2]
	var pressure: int = values[3]
	var run := {"has_bell":true, "has_wool":true, "from_prologue":true,
		"cortisol":pressure, "estimated_score":points, "workshop_tutorial_seen":true}
	if s == 1 and step >= 8:
		return {"kind":"dorm","run":{},"data":{"phase":"intro","index":step-8}}
	if s <= 3:
		var mark := step if s == 1 else 7
		run.has_wool = mark >= 1
		run.has_bell = mark >= 6
		run.from_prologue = false
		run.cortisol = (5 if mark >= 1 else 0) + (5 if mark >= 4 else 0) + (5 if mark >= 6 else 0)
		var found := []
		if mark >= 4: found.append("letter")
		if mark >= 5: found.append("crate")
		var data := {"phase":"room","has_lamp":mark>=3,"has_room_key":mark>=7, "cabinet_open":mark>=3,
			"found":found,"cleared":mark>=2,"rules_read":mark>=7,"lamp_on":false}
		if s == 1:
			if mark == 3: data.sheet = {"page":"letter","body":"好像还有一层印子，似乎需要灯光才能看清。","action":"翻到背面"}
			if mark in [4,5]: data.sheet = {"page":"crate","body":"059……是我的编号。" if mark==5 else "","action":"试开料箱"}
			if mark == 6: data.sheet = {"page":"record","body":"……他连这个都记着。","action":"翻到背面"}
		if s > 1:
			data.phase = "door_wait" if s == 3 and step == 5 else "exit"
			data.review_jump = true
			data.index = (1 if s == 3 else 0) + step
		return {"kind":"dorm","run":run,"data":data}
	if s < 9:
		var p := phase_for(s) - 1
		var stage := "ready"
		var line := 0
		if s in [5,7]:
			stage = "result"
			line = step
		elif step == 1 or (s==8 and step==4):
			stage = "running"
		elif step == 2 or (s==8 and step==3):
			stage = "result"
		elif s == 4:
			stage = ["ready","running","result","manual","tutorial","practice"][step]
		elif s == 6:
			stage = ["ready","running","result","briefing","practice"][step]
		var entry := {"phase":p+1,"score":ENTRY_SCORE[p],"cortisol":15,"stage":"ready",
			"rhythm":rhythm,"delivered":[0,5,13][p],"penalties":[[],[30],[30,60]][p]}
		var data := {"phase":p+1,"stage":stage,"rhythm":rhythm,"score":points,"raw_score":points,
			"level_delivered":count,"delivered":count+[0,5,13][p],"cortisol":pressure,
			"time_left":AFTER[p]+seconds,"practice_completed":true,"result_index":line,
			"penalties":entry.penalties,"round_entry":entry,"voice_time":0.0}
		if stage == "running" and count > 0:
			data.orders = {"order_id":count,"pending":[],"delay":0.0}
		return {"kind":"exam","run":run,"data":data}
	var state := {"stage":END_KEYS[s-9][step],"delivered":23}
	if s == 11:
		if step in [1,2]:
			state.gallery_clue = "cabinet" if step == 1 else "guarantee"
			state.gallery_read = [state.gallery_clue]
		if step == 3: state.gallery_read = ["cabinet","guarantee"]
	if s >= 12: state.gallery_read = ["cabinet","guarantee"]
	if s == 12 and step in [3,4,5]: state.active_question = step - 3
	if s > 12 or (s==12 and step>=6): state.review_read = [0,1,2]
	if s == 13: state.refusal_step = mini(step,2)
	if s == 14:
		state.archive_from_review = step != 0
		run.specimen = true
		if step == 0: run.cortisol = 100
	return {"kind":"ending","run":run,"data":state}
