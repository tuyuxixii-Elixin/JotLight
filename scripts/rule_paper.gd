extends RefCounted

# 飞书 P02 更新原图。只在绘制时略过透明留白，不重排纸上的印刷文字。
const SHEETS := [
	Rect2(24,12,908,1258), Rect2(80,108,782,1080),
	Rect2(27,30,898,1239), Rect2(27,9,900,1254)
]
const CAPTIONS := ["定级细则", "禁止浪费", "禁止触碰绿色区域", "禁止不稳定产出"]
const EFFECTS := [
	"连续三天低于 60 分须复检。达到 85 分可申请特邀终审。",
	"按 Q 丢弃一瓶原奶或成品，预估分扣 3 分。",
	"空手在绿色休息垫上休息满 5 秒，预估分扣 3 分。中断不扣分。",
	"皮质醇达到 60 暂停验收，低于 60 恢复。已发订单不延期。"
]

static func place(parent: Node, rect: Rect2, phase: int) -> TextureRect:
	var index := clampi(phase,0,3)
	var paper := TextureRect.new()
	var atlas := AtlasTexture.new()
	atlas.atlas = load("res://assets/props/rules_%d.png" % index)
	atlas.region = SHEETS[index]
	paper.name = "RulePaper%d" % index
	paper.texture = atlas
	paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paper.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	paper.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	paper.position = rect.position
	paper.size = rect.size
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(paper)
	return paper
