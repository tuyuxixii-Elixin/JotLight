extends RefCounted

# 全部场景共用一张干净的羊皮纸。印刷文字使用原稿 1086 × 1448 的坐标，
# 缩放时以纸面为基准，避免手册缩略图、放大页和紫光显影各自偏移。
const STOCK = preload("res://assets/props/rules_0.png")
const REUSE_PAPER := true
const CROP := Rect2(32, 12, 1022, 1424)
const MASKED_LINE := Rect2(241, 932, 723, 66)
const CAPTIONS := ["丰饶牧场定级细则", "禁止浪费", "禁止触碰绿色区域", "禁止不稳定产出"]
const EFFECTS := [
    "连续三日低于 60 分须复检。\n达到 85 分可申请特邀终审。",
    "按 Q 丢弃原奶或成品，\n每瓶扣 3 分。",
    "绿砖上空手长按空格 5 秒，\n完成休息扣 3 分。\n路过或中断不扣分。",
    "皮质醇达到 60 暂停交付，\n低于 60 恢复。\n已发订单继续计时。"
]
const TERMS := [
    [],
    ["第一轮考核   ·   补充条款一",
        "请勿打碎手中的牛奶。", "若订单已经消失，而牛奶仍在您的手中，", "请不要怀疑计时器。",
        "您曾经有足够的时间。", "主动打碎牛奶，每次扣除预估定级3分。", "本条款自第一轮考核起持续生效。"],
    ["第二轮考核   ·   补充条款二",
        "若您在工作间内发现绿色地砖，", "请立即绕行。", "即使您闻到了青草的气味，也请不要停留。",
        "请记住，这里从未有过草地。", "触碰绿色地砖将扣除预估定级分数。", "此前公布的所有规则仍然有效。"],
    ["第三轮考核   ·   补充条款三",
        "若您感到恐惧或不适，请查看仪表。", "若仪表显示正常，请继续工作。", "",
        "您并未感到恐惧或不适。", "皮质醇达到60时暂停交付，低于60恢复。", "此前公布的所有规则仍然有效。"]
]


static func fit(bounds: Rect2) -> Transform2D:
    var ratio := minf(bounds.size.x / CROP.size.x, bounds.size.y / CROP.size.y)
    return Transform2D(0.0, Vector2.ONE * ratio, 0.0, bounds.get_center() - CROP.get_center() * ratio)


static func ink_bounds(bounds: Rect2) -> Rect2:
    var line := fit(bounds) * MASKED_LINE
    # 文字显示留足高度，但不遮到下方规则三。
    return Rect2(line.position.x, line.get_center().y - 15, line.size.x, 30)


class Letterpress extends Control:
    const FACE = preload("res://assets/fonts/shiver.tres")
    const OLD = preload("res://assets/props/rules_0.png")
    const INK := Color("301e15")
    const RED := Color("902d1e")
    var index: int
    var placement: Transform2D

    func row(words: String, y: float, px: int, weight := 0, tint := INK, left := 0.0, width := 1086.0) -> void:
        if words.is_empty(): return
        var align := HORIZONTAL_ALIGNMENT_CENTER if left == 0.0 else HORIZONTAL_ALIGNMENT_LEFT
        var font_px := px
        while font_px > 22 and FACE.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x > width - 4:
            font_px -= 1
        var baseline := y + (FACE.get_ascent(font_px) - FACE.get_descent(font_px)) * 0.5
        var origin := Vector2(left, baseline)
        if weight > 0:
            draw_string_outline(FACE, origin, words, align, width, font_px, weight, tint)
        draw_string(FACE, origin, words, align, width, font_px, tint)

    func _draw() -> void:
        draw_set_transform_matrix(placement)
        if REUSE_PAPER:
            # 老版底纸的红绸已印好。用下方空白纸纹铺排正文，保留原封边与蹄印。
            draw_texture_rect_region(OLD, Rect2(96, 284, 896, 702), Rect2(90, 862, 730, 156))
        else:
            row(CAPTIONS[0], 216, 65, 2, Color("fff0d6"))
        if index == 0:
            general()
        else:
            var text: Array = TERMS[index]
            row(text[0], 370, 40)
            row(CAPTIONS[index], 505, 59, 2)
            for i in 3:
                row(text[1 + i], 630 + 74 * i, 38, 0, INK, 139, 820)
            row(text[4], 878, 40, 1, INK, 139, 820)
            row(text[5], 1022, 37, 1, RED)
            row(text[6], 1142, 32)
        draw_set_transform(Vector2.ZERO)

    func general() -> void:
        row("欢迎来到丰饶牧场。", 337, 37, 1, INK, 110, 866)
        row("为了确保每一位成员都能获得公平、公正的评价，", 397, 34, 0, INK, 110, 866)
        row("请仔细阅读并牢记以下规则。", 446, 34, 0, INK, 110, 866)
        row("规则一", 526, 35, 1, INK, 110, 132)
        row("本日定级达到85.00分及以上者，可申请特邀终审。", 526, 31, 0, INK, 247, 738)
        row("通过者将迁入向阳暖棚，并获得一次为同棚伙伴", 575, 31, 0, INK, 247, 738)
        row("免除复检的机会。", 624, 31, 0, INK, 247, 738)
        row("若您连续三日定级低于60.00分，请于24小时内", 692, 31, 0, INK, 247, 738)
        row("自行前往复检室。", 741, 31, 0, INK, 247, 738)
        row("请不必担心。", 806, 32, 0, INK, 247, 738)
        row("每一位前往复检室的成员，都将得到妥善处理。", 863, 31, 1, INK, 247, 738)
        # 仅复用旧纸上被抹去的墨迹。末行缩短，给蹄印留空。
        var stains := [Rect2(206,439,662,82), Rect2(208,527,662,115),
            Rect2(208,651,662,79), Rect2(205,735,600,109)]
        for i in 4:
            var area := MASKED_LINE
            area.position.y += 90 * i
            if i == 3: area.size.x = 505
            row("规则" + "二三四五"[i], area.get_center().y, 33, 0, INK, 110, 130)
            draw_texture_rect_region(OLD, area, stains[i], Color(1, 1, 1, 0.87))


static func place(parent: Node, rect: Rect2, phase: int) -> TextureRect:
    var index := clampi(phase, 0, 3)
    var paper := TextureRect.new()
    var atlas := AtlasTexture.new()
    atlas.atlas = STOCK
    atlas.region = Rect2(24, 12, 908, 1258) if REUSE_PAPER else CROP
    paper.name = "RulePaper%d" % index
    paper.texture = atlas
    paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    paper.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    paper.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    paper.position = rect.position
    paper.size = rect.size
    paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
    parent.add_child(paper)
    var print_layer := Letterpress.new()
    print_layer.name = "Print"
    print_layer.index = index
    print_layer.placement = fit(Rect2(Vector2.ZERO, rect.size))
    print_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
    paper.add_child(print_layer)
    print_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    return paper
