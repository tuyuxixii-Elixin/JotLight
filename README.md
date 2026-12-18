# 优畜评优手册 · 关卡一试玩指南

**JotLight059 · v0.2.0**　[下载本分支最新 ZIP](https://github.com/tuyuxixii-Elixin/JotLight/archive/refs/heads/update/level1-v0.2.0.zip) · [打开试玩分支](https://github.com/tuyuxixii-Elixin/JotLight/tree/update/level1-v0.2.0) · [获取 Godot](https://godotengine.org/download/archive/)

你是编号 059。用 160 秒完成尽可能多的牛奶订单，同时给自己留出休息的时间。第一次试玩，先试着交出一瓶原味牛奶。

## 从下载到开玩

**只想试玩的组员不需要安装 Git，也不用改代码。** ZIP 是 Godot 工程，需要用 Godot 4.8 stable 标准版打开。已经拿到组内转发的 ZIP 可以直接从第 2 步开始。

1. **选对版本。** 点击上面的下载链接。也可以在 GitHub 仓库左上方点分支名，搜索并选中 `update/level1-v0.2.0`，再点绿色 **Code → Download ZIP**。合并前从 `main` 下载可能拿到旧版。
2. **解压游戏。** Windows 下右击游戏 ZIP →「全部提取」，解压到新的文件夹。打开里面的文件夹，直到同时看到 `project.godot`、`scenes` 和 `scripts`。保留整套目录。
3. **打开 Godot。** 在官方存档页选择 4.8 stable 和自己的系统。Windows 64 位选标准版，解压引擎压缩包后双击名称不带 `_console` 的 Godot 程序。已经装好对应版本可直接启动。
4. **导入项目。** 在项目管理器点「导入 / Import」，选择刚才解压出的 `project.godot`，确认导入并编辑。若回到项目列表，双击 JotLight059。第一次加载请等资源扫描结束。
5. **开始试玩。** 按 **F5** 或点编辑器右上角的运行项目 ▶。看到「优畜评优手册」和「开始考核」后，先读规则，再点按钮。计时从这里开始。结束后可点「重新开始」，按 **F8** 停止运行。

## 怎么确认打开的是新版

开场有教学面板。进入后左上角显示评优分 35 和皮质醇条，场上有原味、红枣、巧克力、香蕉、鸡蛋五台机器。只有原味机时，请检查是否打开了旧项目。

| 遇到的问题 | 处理方法 |
| --- | --- |
| 下载出现 404 | 登录有仓库权限的 GitHub 账号，确认分支已发布。若用组内 ZIP，可直接解压。 |
| 找不到游戏 EXE | 工程包里没有独立游戏程序。启动 Godot，再导入 project.godot。 |
| F5 无反应或提示选择主场景 | 确认已进入编辑器，试 Fn + F5 或右上角 ▶。若询问主场景，选 scenes/workroom.tscn。 |
| 按键无效 | 点击「开始考核」后点一下游戏画面，切换到英文输入法。 |
| 之前下载过旧版 | ZIP 不会自动同步。重新下载到新目录，按路径选中新项目，保留自己改过的旧工程。 |

## 第一单怎么做

用 WASD 或方向键走到岛台上侧的进料口，按 E 取原奶。绕到左下方原味机，按 E 投料。加工 4 秒后，在 3 秒内按 E 取出，再去岛台上侧的交付窗口按 E 交单。

- Q 放下手持物，靠近地面物品按 E 捡回。
- 空手绕过左侧隔墙下端，在休息垫上按住空格 5 秒，皮质醇降低 15。松手或离开会中断，订单继续计时。
- 交付成功加 5 分，皮质醇加 3。订单超时、机器过载、错味各增加 10 点皮质醇。结算中的失败订单仅统计超时。
- 局内评优从 35 分开始，皮质醇首次达到 60、80、100 各扣 10 分。达到 100 提前结束。正常结算中的广播评分与局内得分独立。

## 开发入口

| 文件 | 负责内容 |
| --- | --- |
| scenes/workroom.tscn | 工位、碰撞、HUD、结算面板 |
| scenes/player.tscn、scripts/player.gd | 移动、放下和拾取 |
| scenes/plain_machine.tscn、scripts/plain_machine.gd | 五种口味共用机台，实例单独配置 |
| scripts/milk_source.gd、scripts/delivery_window.gd | 取奶与交付 |
| scripts/order_manager.gd、scripts/game_manager.gd | 订单、阶段、压力、评分与结算 |
| scripts/rest_pad.gd | 休息计时 |
| scripts/start_screen.gd、scripts/phase_broadcast.gd | 开场与阶段广播 |

## 提交前检查

保留 .gd.uid 和 .import 文件，忽略 .godot 缓存。修改同一场景前先和组员协调。首次导入完成后，在项目根目录用 Godot 4.8 编辑器可执行文件运行以下命令。若未配置 PATH，将 godot 换为可执行文件路径。

```sh
godot --headless --path . --quit-after 90 --script res://tests/smoke.gd
```

须看到 `PASS: JotLight059` 且无脚本错误。测试直接设置手持物和时间，覆盖开局、交付计分、重复跨档、阶段切换、正常结算、重开和标本结局。合并前请手动走完第一单，检查机台碰撞、休息中断及多订单时的界面遮挡。
