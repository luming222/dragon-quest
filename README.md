# Dragon Quest

一个基于 Godot 开发的单人动作 RPG 原型项目，当前聚焦于五行主题战斗、关卡竖切验证，以及 PC / Mobile 共用一套内容与交互框架。

项目目标不是做一个单纯的数值砍杀原型，而是验证一条更明确的战斗体验路线：

- 以拼刀 / Clash 窗口为核心节奏
- 通过技能释放与时机命中触发共鸣
- 用五行国家建立战斗身份、关卡气质与叙事差异

## 项目概述

- 类型：单人动作 RPG
- 视角：第三人称越肩跟随，自由环视与锁敌
- 引擎：Godot 4.6
- 当前状态：玩法原型与竖切验证阶段

项目核心方向包括：

- 以拼刀 / Clash 时机为中心的近战战斗
- 技能与 Clash 窗口结合触发共鸣
- 五行国家与元素身份差异化设计
- 同时兼顾 PC 与移动端操作适配

## 当前内容

仓库目前包含以下原型模块：

- 玩家、敌人、伙伴等基础角色逻辑
- 战斗管理与技能表现
- HUD 与触屏操作 UI
- 关卡、地形与运行管理脚本
- 五行相关设计文档与竖切路线稿

## 当前原型重点

当前版本主要在验证以下问题：

- Clash 战斗是否足够形成独特记忆点
- 土国竖切能否在 10 分钟内建立世界观、伙伴关系与 Boss 命题
- PC 与移动端是否能共享同一套核心玩法框架
- 风格化东方气质是否能与五行玩法方向统一起来

## 当前可演示内容

默认入口 `scenes/EarthPass.tscn` 是土国山河图。照影江两岸共 8 个据点、6 个宝箱和 3 处祈愿点，东西两座栈桥和中间的宽桥均可双向通行。加入南境后，地图外接矩形为 164 × 348 个游戏单位，含水域和不可通行的山体。

**镜湖南境**：从落枫坪转身向南，经镜湖路碑，沿南山古道上坡。环湖路连接听风岭、白芦渡、栖云寺，三处亭下均可按 E 点灯，不限顺序。点齐后在白芦渡栈桥尽头乘船，登岛进入澄心塔底层钟堂。根据地名谜面敲钟，完成后到原处乘船返回。三灯及解谜完成状态随角色存档，奖励只发一次；登岛不影响北岸主线。M 打开山河图后可切换两幅分区地图，拖动查看地形，点按标记。

**听竹涧水磨**：按 M，在照影江地图左下方点选轮形标记。走竹桥或从桥东浅滩涉水，南岸桥头往西的绞盘可按 E 开关水闸。首次开闸获得清灵露与 5 灵砂，闸门状态与奖励记录随角色存档。

接近巡逻守卫就会交战，不需要读碑。远离据点可脱战，守卫回到原位且保留剩余生命。任意肃清 3 个不同据点即可进入北面的负岳殿决战，也可以继续探索。残碑、石堆和军旗提供可选祈愿，不限制顺序。

行囊包含兵魂、灵核、护符和药品。三种基础兵器均可直接切换，已有对应兵魂时自动装备：青锋对应长剑，破阵对应长枪，守夜对应重锤。卸下兵魂保留当前基础兵器。装备、快捷切换和读档使用同一套外观、招式和属性。旧存档根据已穿戴的兵魂恢复。

击破敌人获得修为和灵砂，每升一级生命上限增加 3，并可分配一个修行点，等级上限 30。装备可强化三次，每次增加初始属性的 25%。重复装备折算为 6 灵砂。通关后重开会轮换掉落。

角色等级、修行点、行囊、穿戴、强化、灵砂和通关次数自动保存在 `user://earth_journey_v1.json`，另存上一版备份。关卡位置、敌人、剧情选择、技能修习和宝箱状态随重开重置。暂停菜单可切换精细与轻量光影。精细模式启用屏幕空间反射、间接光和体积雾，不是硬件光线追踪。

四次选择影响当局属性、共鸣、伙伴对白和决战。神将有三个阶段，山甲生效时正面输出会降低。红圈或紫圈的内圈涨到外缘时攻击落地，在命中前 0.38 秒内招架可获得护盾，并打开 1.12 秒的共鸣窗口。此时施放任意技能可无视冷却和灵力消耗，触发一次反震。

## 实机录像与截图

![听竹涧水磨](screenshots/creek_mill.png)

[从桥东浅滩涉水](screenshots/creek_ford.png)

![听风岭远眺镜湖](screenshots/lake_ridge.png)

[南境地图](screenshots/lake_atlas.png) · [白芦渡集市](screenshots/lake_ferry.png) · [渡船登岛](screenshots/lake_boat.png) · [澄心钟堂](screenshots/lake_bells.png)

以下画面由 Godot 从游戏视口直接截取。[慢走、跑步和越肩锁敌实机录像](screenshots/chase.mp4) 使用模拟输入，前五秒为侧面审查机位，之后为正常游戏镜头。[桥面视角](screenshots/chase_bridge.png) · [近战视角](screenshots/chase_fight.png)

![越肩跟随](screenshots/chase_road.png)

![近战锁敌](screenshots/chase_fight.png)

以下是角色与装备对照图，部分使用改为越肩跟随之前的镜头。

![行者近景](screenshots/walker_portrait.png)

![同机位全身，左旧右新](screenshots/walker_compare.png)

[长枪](screenshots/walker_lance.png) · [重锤](screenshots/walker_maul.png) · [与明同框](screenshots/walker_pass.png)

下方为上一版地图和招式的操作参考。

![拖动视野框](screenshots/ink_survey.png)

![掠影追击](screenshots/ink_riposte.png)

`screenshots/main.png`、`play.png` 和 `x3.png` 至 `x5.png` 是视觉目标参考，不代表当前运行效果。

## 还有哪些没做

**目前能从土国出生点一路打到三阶段首领并通关，还不是可上架的完整游戏。** 以下按建议开发顺序排列，未完成项不算作本版功能。

| 模块 | 现在可以体验 | 还没做完 |
| --- | --- | --- |
| 人物与动作 | 13 骨蒙皮；慢走、跑步、后退和横移接入动捕；疾跑由跑步调整 | 脸部表情、眼口细节、手指与肩背骨骼、衣摆碰撞、坡面落脚；急转、起跳和收招仍需打磨 |
| 战斗 | 三套连段、招架共鸣、破势、闪避追击 | 待机和战斗仍由程序驱动；缺少成套战斗动捕、分方向受击和差异化敌人动作 |
| 地图与剧情 | 北岸主线、南境高差地形、三灯支线、渡船、钟堂解谜 | 其余四国、绕障导航、更多可进入建筑和居民互动；尚未实现大世界异步分区加载 |
| 成长与存档 | 等级、行囊、穿戴和强化可跨局保存 | 暂不能从中断位置继续；据点、宝箱和本局剧情选择会随重开重置 |
| 画面与声音 | 水墨材质、屏幕空间反射、体积雾、风声、水声、钟声 | 无硬件光追；远近模型分级、对白配音、空间音效和混战性能仍待完善 |
| 发布验证 | 本地 Godot 编辑器可运行，触控做过桌面模拟 | 独立安装包、干净设备启动、手机真机测试、目标硬件帧时间测试、素材授权与署名复核 |

**下一步建议**：丰富原有区域的地形、可进入空间和场景互动，同时检查人物滑步、穿模和跟随镜头。详细验收方法见[对标与迭代清单](docs/ink_quality_review.md)。录像按固定帧率输出，不代表游戏在目标设备能稳定达到 60 FPS。

## 运行方式

1. 首次运行请用 Godot 4.6 导入 `project.godot` 并等资源导入完成。
2. 按 F5。此 Windows 工作区也可双击 `Play.cmd`，它查找相邻的 `godot-master/bin` 或 PATH 里的 `godot`。
3. 如需对照旧原型，打开 `scenes/Main.tscn` 并按 F6。新关卡不依赖旧主场景。

## PC 默认键位

- 移动：W / A / S / D，按住 Ctrl 慢走
- 探索疾跑：按住 Shift。触屏将摇杆推到外圈
- 锁定敌人：Tab 循环切换，最后一次取消锁定
- 行囊：B 或 I，方向键选择，回车使用或穿脱，H 强化，1 / 2 / 3 分配修行点
- 快捷用药：Q 回春丹，R 清灵露，均有 3 秒共用冷却
- 自由视角：移动鼠标或按方向键，滚轮调整视距；C 或鼠标中键回正。按住 Alt 临时释放光标，可点击界面和拖动小地图。触屏在右侧空白处拖动。
- 山河图：M 或点右侧小地图，点击大图标记目标，再次打开可取消标记；虚线指向目标，不绕障
- 观山：拖动小地图或山河图的视野框，松手停留，滚轮调整高度，点“标记此地”设目标。Esc、Home、移动或点“返回行者”恢复跟随
- 人物近景：探索时按 P 或点头像，左右拖动旋转，滚轮或右下按钮切换全身与近景，Esc 返回
- 互动：靠近宝箱或祈愿点按 E 或点提示
- 轻攻击：左键连按或按住，三种武器各有五式。长剑依次为拂柳、回锋、穿云、挑月、旋风
- 重攻击：右键；第 2 至 4 式后接重击可变招撼山
- 闪避：Space。在预警圈内、命中前最后 0.16 秒闪避可触发掠影，接左键追击两次，随后从第三式续招
- 破势：连击累积敌人血条下的金色架势条，重击积累更快。满条打断蓄力，并打开 1.62 秒破势期
- 招架：F
- 跳跃与二段跳：J
- 岩障 / 回潮 / 焚天：1 / 2 / 3
- 切换长剑 / 长枪 / 重锤：4 / 5 / 6。也可点击左上兵器名循环切换，或在人物近景中点选左下图标
- 选项：数字键、方向键与回车或直接点击
- 暂停与继续：Esc

## 开发与测试

以下命令在项目根目录执行，`godot` 代表 Godot 4.6 编辑器可执行程序。第二项测试需要图形窗口。模拟输入按敌人的蓄力计时行动，通关时间不代表正常玩家体验时长。

```powershell
godot --headless --fixed-fps 60 --script tests/pass_smoke.gd
godot --fixed-fps 60 --resolution 960x540 --script tests/pass_input.gd --audio-driver Dummy -- --touch
godot --headless --script tests/journey_smoke.gd
godot --fixed-fps 30 --resolution 1280x720 --script tests/creek_smoke.gd -- --capture
godot --fixed-fps 30 --script tests/region_smoke.gd --audio-driver Dummy -- --capture
godot --headless --fixed-fps 60 --script tests/pose_smoke.gd
godot --fixed-fps 60 --resolution 1280x720 --script tests/walker_review.gd
godot --fixed-fps 30 --resolution 1280x720 --write-movie .godot/wardrobe.avi --script tests/wardrobe_preview.gd
```

第一项验证不读碑通关、开箱、加点、强化、装备、招架共鸣、首领阶段和胜利重开。第二项验证鼠标、触控、背包、祈愿、受击和失败重开。第三项使用独立临时存档测试属性、消耗和损坏恢复。第四项验证近景、地图、连击、三座桥、八处脱战重入和乱序祈愿，截图写入 `.godot/`。也可以移除 `-- --capture` 后以 `--headless` 运行。用 `godot -- --touch` 在桌面预览触控布局。

后三项分别验证待机、收招和双脚落地，输出固定机位多角度截图，以及录制换装短片。后两项需要图形窗口。脚本运行使用隔离的角色数据，不读取玩家存档。

资源已导入，无需启动建模软件。重建步骤和图像提示词见 [土国素材制作](tools/earth_art.md)。

## 移动与镜头

动作来源：[The 100STYLE Dataset - Ian Mason](https://www.ianxmason.com/100style/)，[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)。使用 Neutral 的 FW、FR、BR、SR 四段，截取稳定步态、去除根运动、重采样、镜像并重定向至行者骨架。发布时需保留此署名、许可链接和修改说明。

运行游戏不需要原始 BVH。要重建资源，取得[原始数据](https://zenodo.org/records/8127870)中 100STYLE.zip 的 Neutral 目录，并使用已安装 NumPy 的 Python 运行 `python tools/bake_gait.py 路径/100STYLE/Neutral`。

```powershell
godot --headless --fixed-fps 120 --script tests/gait_smoke.gd
godot --fixed-fps 60 --resolution 1280x720 --script tests/chase_smoke.gd --audio-driver Dummy -- --capture
godot --fixed-fps 60 --resolution 1280x720 --write-movie .godot/chase.avi --script tests/chase_preview.gd
```

第一项验证同侧手脚反向摆动、支撑期脚底滑动、慢走按键和高刷新率下的匀速跟随。第二项验证自由镜头、菜单恢复、触屏和锁敌构图。第三项录制侧面步态和第三人称实机。

## 南境复测

运行 `godot --headless --fixed-fps 60 --script tests/lake_smoke.gd`，模拟从起点南下、环湖、点灯、进出栈桥、登岛、敲钟和原路返回。需要截图时去掉 `--headless` 并在末尾加 `-- --capture`。模型重建：`blender -b --factory-startup --python tools/earth_art.py -- --lake`；声音重建：`python tools/lake_audio.py`。

## 目录结构

- `scenes/`：主要场景资源
- `scripts/`：角色与主流程脚本
- `combat/`：战斗管理逻辑
- `skills/`：技能行为脚本
- `ui/`：HUD 与触控 UI
- `world/`：关卡、地形、运行管理
- `data/`：元素、词缀、装备等数据配置
- `docs/`：设计文档、视觉方向、竖切方案

## 核心文档

- `docs/design.md`：整体玩法与系统设计草案
- `docs/earth_nation_intro.md`：土国开场内容稿
- `docs/earth_nation_vertical_slice.md`：土国 10 分钟竖切路线
- `docs/visual_direction.md`：整体视觉风格方向
- `docs/grass_rework_plan.md`：草地与场景表现调整计划

## 设计方向

当前设计强调：

- 先承受，再理解，再反击
- 五行不是单纯属性换皮，而是节奏、反馈与战斗身份的差异
- 世界、伙伴关系与 Boss 设计共同服务整体旅途气质

后续将继续补全：

- 国家主题竖切内容
- 角色与场景视觉统一
- 技能演化与数据驱动配置
- 更完整的战斗与成长循环

## 开发路线

接下来的开发重点会集中在：

- 打磨主战斗循环与敌人节奏差异
- 补强土国竖切中的场景表达与伙伴互动
- 统一角色、环境与特效的视觉语言
- 逐步把原型脚本和配置迁移为更稳定的数据驱动结构
