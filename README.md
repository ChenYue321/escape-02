# ESCAPE_02

一个**纯兴趣驱动的个人 Godot 项目** —— 没有排期、没有甲方，纯粹因为想做一个密室逃脱/环境叙事向的场景而写。

目前仍是早期原型：以手工搭建的 3D 室内场景为主体，探索程序化生成几何体（电线、管道）与写实 PBR 材质的组合效果。已经能走动、开关灯、开门、坐下，还有一小段"坐好按 E 进入电脑界面"的过场，但离完整的解谜游戏还很远。

> 可玩的 demo：[Releases](https://github.com/ChenYue321/escape-02/releases)（macOS / Windows / Linux）。
>
> 项目主页：[chenyue321.github.io/escape-02](https://chenyue321.github.io/escape-02/)（截图、操作方式与路线图）。

![Godot](https://img.shields.io/badge/Godot-4.7-478cbf)
![Status](https://img.shields.io/badge/status-prototype-orange)
![License](https://img.shields.io/badge/license-MIT-green)

---

## 技术栈

| 项 | 配置 |
| --- | --- |
| 引擎 | Godot 4.7（Forward+ 渲染后端） |
| 物理 | Jolt Physics |
| 语言 | GDScript |
| 美术 | 手工搭建的低多边形几何 + 公开 PBR 贴图 |

## 当前进度（以下包含剧透）

<details>
<summary>点开查看当前进度</summary>

目前的主体是一间可自由行走的封闭房间（`Scenes/main.tscn`，1602 个节点，含实例化的子场景），外加菜单、暂停、单存档和一小段屏幕过场：

- **房间**：房间地面是花岗岩地砖，天花板是深色灰泥，四面墙是白色灰泥；走廊地面换成白色方形瓷砖，左右墙下段换成带竖向接缝的米色抹灰，走廊天花板与房间共用同一套深色灰泥；踢脚线处有电源插座；`RoomCollision` 提供 8 个盒形碰撞体（地面/天花板/四面墙；门那面墙拆成左右两段 + 门楣）
  - 地面 `granite_floor.tres` 的 `uv1_scale = (4.8, 3.2, 1.0)`：BoxMesh 顶面 U/V 范围不同，补偿后是 8×8 块约 1 m 的方砖
  - 走廊地面 `white_square_tiles.tres` 使用 2K PBR 白色方形瓷砖（albedo / normal / roughness / AO），world triplanar 铺贴，约 0.5 m 方砖
  - 走廊左右墙下段 `Corridor Wall 1b / 2b` 使用 `plastered_wall_02.tres`（4K PBR 抹灰，triplanar）；上段 `1a / 2a` 仍用白色灰泥
  - 走廊天花板沿 30 m 长边（Z）均匀布置 5 个 0.3 m 方形灯，做法和房间顶灯一致（发光面板 + `OmniLight3D`）；目前常亮，没有单独开关
  - 5 盏走廊灯全部开启阴影；走廊墙体、地板、天花板和关闭的 Storage Room Door 会挡住光线，不会把 Initial Room 或 Storage Room 整体照亮
  - 两扇门底部都加了 2 cm 高的门底密封条，关闭时不会从门缝漏光
  - 走廊 `CorridorCollision` 有碰撞的是地面、天花板、左右墙和靠房间门一端的墙（远端不再封墙，改成通往楼梯间的洞口）；门洞留 1.1 × 2.1 m，碰撞体本身不可见
  - 走廊左侧 `Corridor Wall 2a / 2b` 和右侧 `Corridor Wall 1a / 1b` 在 `z = 14` 对称开门：左侧门挂在 `Storage Room/Storage Room Door`，右侧门挂在 `Observation Room/Observation Room Door`，门扇/双面把手/开关门操作完全一致；两侧墙体和碰撞都在门洞处断开
  - 走廊尽头（z = 34 m）接一部双跑折返（dog-leg）的封闭楼梯间，节点直接内联在主场景里（根级 `Stairwell`，与 `Corridor 1` 并列，不再是独立 tscn）：井道 4.8 × 6.45 m、净高 6 m（后墙 `Wall Back Lower/Upper` 已后移到中心 z = 40.5 m、内表面 z = 40.45 m；`Mid Landing` 主体/盖面/碰撞随之后延到 z = 40.45 m，深 2.05 m，前缘仍从 z = 38.4 m 起；左右墙上/下段与天花板延到外表面 z = 40.55 m，地板与碰撞延到内表面 z = 40.45 m；后墙壁灯 `Stair Back Light` 随之从 z = 39.4 m 移到 z = 40.25 m；楼梯踏步、斜坡、梯段底板、栏杆均保持原位）；8 级右梯（每级 0.1875 m、踏面 0.3 m）从 z = 36 m 升 1.5 m 到 z = 38.4 m 的半平台，转 180° 后 9 级左梯再升 1.6875 m 回到二层平台（顶面 3.1875 m）：第 9 级 `Step L09`（x −2.35~−0.25、z 35.2625~36.0、踏面 0.7375 m）兼作平台收口，二层平台拆成主体（z 33.7625~35.2625，1.5 m 深）和靠栏杆一侧的收边条 `Upper Landing Strip`（x −0.25~2.4、z 35.2625~35.7625，0.5 m 深），接缝落在瓷砖缝（z = 35.5）上；栏杆（`Balcony Top` + 6 根立柱，z ≈ 35.739）立在收边条前缘内侧 2.3 cm，平台底面盖板 `Upper Landing Underside` 覆盖主体 + 收边条，门后的壁龛地面补了一块瓷砖网格 `Alcove Floor`（z 33.5~33.7625）；门、门框、壁龛、二层栏杆、二层后墙和前墙上段都跟着抬高 0.1875 m，二层平台底面仍是 2.8 m，入口段净高不变，两跑之间留 0.5 m 宽的梯井、两侧做钢栏杆和立柱，梯段底板 0.33 m 厚、下方架空（二层平台 0.2 m 厚）；二层平台正面（走廊门洞正上方）在墙上开 1.11 × 2.15 m 门洞，复用 `Scenes/props/door_common.tscn`（门框/门扇/把手/开关门动画都与其他房间一致，门后是 0.5 m 深的黑暗壁龛）；楼梯间自带墙、地、天花板和三盏灯（门洞上方壁灯、井道吊灯、后墙壁灯），墙下段沿用抹灰、上段沿用白色灰泥，与走廊材质对齐
  - 楼梯间地板只从 z = 34 m 起铺（6.45 m 长，到后墙内表面 z = 40.45 m），与走廊地板正好对接、不再重叠，交界处的瓷砖图案连续，没有 z-fighting 黑缝；半平台的抹灰主体做到 1.48 m 高、瓷砖盖面单独叠在上面，顶面不再共面闪烁；梯段底板加厚到 0.33 m 并上移 3.5 cm，底板顶面贴住踏步鼻口，侧面不再露出缝洞
  - 楼梯的碰撞不是逐级台阶，而是每一跑一整块沿坡度斜置的隐形盒形碰撞体（右梯 2.1 × 0.33 × 2.83 m、左梯 2.1 × 0.33 × 3.18 m，约 32°），上表面贴着该跑每级踏步的鼻线，角色胶囊能平滑走上去，不会卡在台阶竖直面上；踏步只做视觉，脚底最多比踏面高出一个踏步高（约 19 cm）；半平台、二层平台各有一块实体盒碰撞（二层平台碰撞覆盖 z 33.7625~35.2625、厚 0.3875 m；`Step L09` 的碰撞盒只垫在 z 35.2625~35.7、顶面 3.1875，前端与左梯斜碰撞的上端齐平，z 35.7~36.0 只靠斜碰撞——碰撞盒若铺到 z 36 会在斜坡上方立出 0.1875 m 的竖直面、角色在 z ≈ 36.3 被卡住；收边条有独立碰撞，栏杆屏障 `Balcony Barrier` 在 z 35.7825），架空底板下面也是实心的，走不进梯段底下
  - 楼梯间是根级节点、与 `Corridor 1` 并列（不塞回走廊里，免得被走廊那套按名字找子节点的逻辑带偏），但**跟着走廊一起开关**：`FacilityUI._apply_corridor_state()` 同时切它的 `visible` 和碰撞层，走廊 DISABLE 时楼梯间整体消失、ENABLE 后原样恢复（门把手命中盒 layer = 2，不参与清零，恢复时也不会被记成 1）；它自己挂 `room_info.gd`（LOCATION = `STAIRWELL`，STATUS = `SAFE`），站在楼梯或平台上扫描仪会读到 STAIRWELL
  - `corridor_1.exe` 运行而房间未启用时，门洞由 `Corridor 1/Storage Door Block` 和 `Corridor 1/Observation Door Block` 的两块补墙封住：下段 1.5 m 沿用 2b 抹灰、上段 0.6 m 沿用 2a 白色灰泥，接缝与现有墙面对齐，并带独立碰撞；对应 `storage_room.exe` / `observation_room.exe` 启用后补墙隐藏、门和门牌出现。楼梯间同理：`Corridor 1/Stairwell Seal` 用下 1.5 m 抹灰 + 上 0.65 m 白色灰泥把走廊尽头封到 2.15 m 的洞顶，只在「走廊开、`stairwell.exe` 关」时出现
  - 走廊原先右墙的三块黑板告示屏（`Corridor 1/Notice Screen 1–3`，连同 `MatNoticeScreen`、告示屏网格与 `ME.`→`THE COMPUTER.` 换字彩蛋脚本 `script/notice_screen_swap.gd`）已于 2026-12-20 整体删除，走廊墙面不再有电子告示；规则与氛围线索由门外的亚克力告示承载——Initial Room 在走廊门旁、Storage Room 与 Observation Room Part A 分别在各自走廊门旁，Observation Room Part B 的墙外是空夹、墙内是悬浮纸张
  - `Storage Room` 外壳：内部 x 约 -12～-2.5 m、z 约 10.55～17.45 m、墙高 3.4 m；地板/天花板/四面墙和门口门槛都有碰撞，外壳与走廊一起显示/隐藏
  - 外壳的墙/地板/天花板接缝做了 1 cm 的隐藏搭接（只在墙体内部重叠，内表面仍齐平），避免三面交接处出现针孔漏光
  - Storage Room 门牌 `Storage Room/Door plate` 使用程序化拉丝铁皮纹理 + Source Sans 3 文字贴图（`texture/door/storage_room_plate.png`），四角带螺钉和压边
  - Storage Room 顶灯 `Storage Room/Storage Room Ceiling/Storage Light`：0.5 m 方形发光面板 + 0.8 能量 / 6.5 m 范围的暖色顶灯；开关挂在 `Corridor Wall 2a Far` 朝向 Storage Room 的一侧（节点本身在 `Storage Room/Storage Light Switch` 下），位置在门内左手边，初始打开
  - Storage Room 档案柜 `Storage Room/File Cabinet`：可复用预制体 `Scenes/props/file_cabinet.tscn`，模型本体是单个 `ArrayMesh`（10 个材质面），白漆柜体 + 三层关闭抽屉 + 最下层拉开的彩色档案夹；柜体和拉开抽屉各有一块碰撞
  - Storage Room 大型档案柜 `Storage Room/Large File Cabinet`：可复用预制体 `Scenes/props/file_cabinet_large.tscn`，同一套白漆/镀铬/标签/档案夹材质；单个 `ArrayMesh`（10 个材质面）做成 2 列 × 4 层共 8 个抽屉，左下拉开露出彩色档案，柜体和拉出抽屉各有一块碰撞
  - Storage Room 4×6 档案墙 `Storage Room/File Cabinet 4x6`：可复用预制体 `Scenes/props/file_cabinet_4x6.tscn`，4 列 × 6 层共 24 个抽屉、全部关闭；单个 `ArrayMesh`（4 个材质面）复用同一套白漆/镀铬/标签材质，柜体一块碰撞，放在远端墙前
  - Storage Room 纸箱三态：`Scenes/props/cardboard_box_sealed.tscn` / `cardboard_box_half_open.tscn` / `cardboard_box_open.tscn`，约 0.46 m（18 英寸）立方；半开是长边两片打开、短边两片关闭（闭合两片在中线留 4 cm 缝，开口两片底边贴合箱口），全开四片都翻到外侧；每个都是单个 `ArrayMesh`，带一块柜体碰撞，程序化瓦楞纸贴图和半透明封箱带
  - Storage Room 打印纸堆：`Storage Room/Paper Pile`，文件柜顶上一叠 A4 打印纸（约 0.21 × 0.30 m，40 层，顶层一张微微歪斜），单个 `ArrayMesh` + 一块盒形碰撞，程序化白色纸纤维贴图
  - **Observation Room**：与 Storage Room 隔着走廊左右镜像（x 约 +2.5～+12.1 m，z 约 10.55～17.45 m），在 `Corridor Wall 1a / 1b` 一侧开门；房间外壳、门、门牌、顶灯、灯开关、碰撞和 `RoomInfo` 全部按 Storage Room 镜像复制，但内部**没有任何家具、纸箱或纸堆**。门牌用独立贴图 `texture/door/observation_room_plate.png`（文字 `OBSERVATION ROOM`），顶灯为 `Observation Room/.../Observation Light`；默认 `STATUS SAFE`、`NO. OF ANOMALIES 0`
  - 电脑和台灯各有独立碰撞：电脑机箱 / 显示器 / 键盘，台灯底座 / 支杆 / 灯罩，都不能再穿过去
  - 台灯 `Scenes/props/desk_lamp.tscn` 做了轻度细化：底座增加橡胶垫、锥形底座和金属压边，关节增加铰链盖与调节旋钮，灯罩顶部增加顶盖、红色开关按钮和灯泡座；原有灯光、开关交互和碰撞保持不变
- **门**：`Initial Room/Door` —— 后墙拆成三段留出 1.1 × 2.1 m 门洞，含门框、门板、三只铰链、把手与门头灯
  - 共用门体制成 `Scenes/props/door_common.tscn`（门框、门板、合页、把手、门底密封、HandleHit 和随门转动的 Hanging Sign）
  - `Initial Room/Door` 是一个 Node3D 包装层：内含 `Door Common` 实例，外加 Door Lamp / Door Lamp Glow / Door Light；`Storage Room/Storage Room Door` 和 `Observation Room/Observation Room Door` 同样用包装层，但只放 `Door Common`
  - Character 的外部信号路径已改为 `Initial Room/Door/Door Common/DoorPivot/...`
  - **可开关**：对着任意一面的把手按 `E`，把手先绕自身轴转 45°，随后整扇门绕合页竖轴向外推开 110°；门开着时再次交互，把手先转回，再把门关回 0°
  - 按下 `E` 的同时播放 `audio/sfx/door_knob.mp3`，录音开头的静音已剪掉，所以咔哒声和把手转动是同步的
  - **每次从虚空被送回，门都会自动关回原位**（把手归零、恢复可交互）
  - 门板两面各有一套对称把手（面板、圆座、把手柄），背面把手和正面共用 `HandlePivot`，转动同步；背面也有交互碰撞，可以从走廊侧开门
  - 第一条下落彩蛋旁白触发前，门上的 **Don't Open 告示牌**（`Initial Room/Door/DoorPivot/Hanging Sign`，木板 + 纸面 + 手写文字 + 钉头 + 两根由 `wire.gd` 生成的吊绳）完全不可见；触发后仅当 `Corridor 1` 不可见时整块出现，`Corridor 1` 可见时大部分收起、只保留钉子
  - 纸上的字是 `texture/door/notice_dont_open.png`——用 Caveat 渲染的「Don't open!」，带轻微倾斜，透明背景叠在纸面上
  - 门与墙体碰撞都拆好了，门开后人可以走出去；**门外没有地面**，走出去会直接掉下去
  - 掉出世界时发出 `fell_out_of_world` 信号，并播放 `Character/FallVoice` 上挂的音频；期间一直下坠，**等语音播完**再黑屏复位到出生点，复位时位置、朝向、俯仰和蹲姿全部重置
  - 如果玩家已经运行过 `corridor_1.exe`，再掉入虚空不会播放彩蛋旁白、也不会进入彩蛋房间，只正常黑屏复位回房间
  - 旁白只有前两次坠落有；**第三次起没有语音，掉落 4 秒后直接送回**
- **Initial Room 走廊门旁的亚克力插纸夹**：`Corridor 1/Initial Room Notice Holder` 挂在 `Wall1 Left` 朝走廊的那一面（中心 x = −1.05、y = 1.56、z = 4.001，紧挨门框一侧；从走廊看向门时位于门的左手边），是一块贴近墙壁的真实 3D 道具，不是发光提示。2026-12-23 从房间内侧移到外侧并向门框外挪了一点：门向外开时门扇在走廊占 x ≈ −0.83～−0.46、z ≈ 3.94～4.84，原 x = −0.8 会与打开的门扇穿插
  - 可复用硬件预制体是 `Scenes/props/acrylic_sign_holder.tscn`（根节点 `Acrylic Sign Holder`，约 0.252 × 0.344 × 0.011 m）：`Hardware/BackPlate` 透明背板、`Hardware/FrontCover` 微凸前盖、左右透明护轨 `Hardware/SideRailLeft` / `SideRailRight`、底轨 `Hardware/BottomRail`，以及 `Hardware/Fasteners` 下四角的 `Washer*` 垫片与 `Cap*` 螺栓头。前盖/护轨用 `shaders/acrylic_holder.gdshader`（`texture/notice/acrylic_front.tres` / `acrylic_edge.tres`：淡蓝白 tint、Fresnel 边缘反光、清漆高光与粗糙度）；紧固件用 `texture/notice/acrylic_fastener.tres`。几何全部是 `BoxMesh`/`CylinderMesh`，不靠贴图模拟透明塑料；无碰撞，不会挡住玩家
  - 纸面单独做成 `Scenes/props/notice_initial_room.tscn`（根节点 `Notice Initial Room`，内含硬件实例 `Holder`、`PaperBacking` 和纸面 `NoticePaper`；主场景以 `Corridor 1/Initial Room Notice Holder` 实例它，绕 Y 轴 180° 使正面朝 +Z 走廊）。`NoticePaper` 是 `QuadMesh` 0.214 × 0.303 m，贴在塑料背板前面、前盖后面，材质 `texture/notice/initial_room_notice.tres` 使用 `texture/notice/initial_room_notice.png`（1024 × 1448）：略微泛黄的打印纸，带细微纤维/水渍、两条横向折痕和右上角轻微折角；`Share Tech Mono` 等宽打字机字，内容为大写小字抬头 `FACILITY MANAGEMENT` + `DOC. NO. 001`、大标题 `Initial Room`、一条墨蓝色分隔线，下方 `Status: Stable` 与 `Classification: Safe`。纸材质带很弱的暖色自发光（emission `(1.0, 0.92, 0.78)` × 0.085），门扇在走廊投下阴影时纸面仍可读
  - 换文案时只改纸张场景的贴图/材质即可，硬件可继续复用；2026-12-17 已做 Initial Room、Observation Room Part A 与 Observation Room Part B 的告示/插纸夹，走廊里的三块黑板屏已于 2026-12-20 删除
- **Observation Room Part A 走廊门旁的同款插纸夹**：`Corridor 1/Observation Room Part A Notice Holder`，挂在 `Corridor Wall 1a Near` 朝走廊的那一面（x = 2.399、z = 13.18，紧挨门框一侧；中心 y = 1.70，整块落在 y = 1.5 腰线以上的浅色墙面内）。节点绕 Y 轴转 +90°，使告示夹正面朝 −X（走廊），硬件直接复用 `Scenes/props/acrylic_sign_holder.tscn`
  - 纸张单独做成 `Scenes/props/notice_observation_room_part_a.tscn`（根节点 `Notice Observation Room Part A`），材质 `texture/notice/observation_room_part_a_notice.tres` 使用 `texture/notice/observation_room_part_a_notice.png`（1024 × 1448）：同样的泛黄打印纸、折痕与右上折角；抬头 `FACILITY MANAGEMENT` + `DOC. NO. 002`；标题分两行——第一行 `Observation Room`（96 px），第二行 `Part A`（86 px，比房间名小一号）；墨蓝色分隔线，以及下方与 Initial Room 完全相同的 `Status: Stable` 和 `Classification: Safe`（78 px）
  - 这张纸靠门处的墙面照度偏低，材质带很弱的暖色自发光（emission `(1.0, 0.92, 0.78)` × 0.085）补偿照度，让普通纸张在暗墙上仍有接近初始房间的暖白可读性，不产生光晕；同为无碰撞的场景道具
- **Observation Room Part B 的空插纸夹与悬浮告示**：`Observation Room/Observation Room Part a/Observation Room Part B Empty Notice Holder` 直接复用 `Scenes/props/acrylic_sign_holder.tscn`，挂在 `Observation Room Wall 3 Right` 朝 Part A 内部（−Z）的那一面（中心 x = 4.3775、y = 1.70、z = 17.449，门框与右侧观察窗之间的墙垛上），不旋转；没有任何纸张、纸背板或文字，只是一只空的透明插纸夹
  - 同一隔墙的另一面（Part B 内部）、门打开后正前方飘着 `Observation Room/Observation Room Part b/Observation Room Part B Floating Notice`，没有随告示夹移动。纸张场景 `Scenes/props/notice_observation_room_part_b.tscn`（根节点 `Notice Observation Room Part B`，`NoticePaper` 与背面 `NoticeBack` 两张 0.214 × 0.303 m 的 `QuadMesh`，无碰撞）。世界位置 (3.45, 1.55, 18.15)，比玩家视线略低、位于门洞中线上；根节点欧拉角 (0.05, 0.30, −0.16) rad（前后倾约 2.9°、左右偏转约 17°、侧倾约 9°），不是正对门
  - 正面材质 `texture/notice/observation_room_part_b_notice.tres` 用 `texture/notice/observation_room_part_b_notice.png`（1024 × 1448）：沿用同款泛黄打印纸、折痕与右上折角，抬头 `FACILITY MANAGEMENT` + `DOC. NO. 003`，标题分两行 `Observation Room`（96 px）与 `Part B`（86 px，比房间名小一号），墨蓝色分隔线，下方与 Initial Room 一样的 `Status:` / `Classification:` 排版；字段名保持干净深色，冒号后的值以及其下多行区域被大量错位、微旋转、互相重叠的砖红/炭黑 `ERROR`、`DANGER` 叠印覆盖，密集处彼此遮挡但近看仍能勉强辨认单个词
  - 背面材质 `texture/notice/observation_room_part_b_notice_back.tres` 用 `texture/notice/observation_room_part_b_notice_back.png`（横向镜像后高度虚化的透印效果）：从纸背后经过时只看到泛黄纸背和失焦的镜像字影，不会读到正面那样锐利的镜像文字。正反面材质都带很弱的暖色自发光（`(1.0, 0.92, 0.78)` × 0.045）补偿 Part B 的冷色暗光，近看仍是实体纸张
- **Storage Room 走廊门旁的插纸夹（2026-12-23 新增）**：`Corridor 1/Storage Room Notice Holder` 挂在 `Corridor Wall 2a Far` 朝走廊的那一面（x = −2.399、y = 1.70、z = 14.82，紧挨 Storage Room 门框远侧，与右墙 Observation Part A 告示镜像），节点绕 Y 轴让正面朝 +X。硬件复用 `Scenes/props/acrylic_sign_holder.tscn`；纸张场景 `Scenes/props/notice_storage_room.tscn`（根节点 `Notice Storage Room`），材质 `texture/notice/storage_room_notice.tres` 使用 `texture/notice/storage_room_notice.png`（1024 × 1448）：同款泛黄打印纸、折痕与右上折角；抬头 `FACILITY MANAGEMENT` + `DOC. NO. 004`，大标题 `Storage Room`（126 px），墨蓝色分隔线，下方 `Status: Stable` 与 `Classification: Safe`（78 px）。走廊灯下照度足够，材质不带自发光；无碰撞
- **旁白与字幕**：`Character/FallVoice` 按**第几次掉下去**依次播 `fall_voices` 里的音频——第 1 次 `fall_01.mp3`（24 秒）、第 2 次 `fall_02.mp3`（12 秒），两条用完后第三次起就没有旁白；每条的字幕时间轴在同名 JSON 里，按秒数逐句推到 `HUD/UIRoot/Subtitle`
- **主菜单**：`Scenes/menu.tscn` 是项目启动场景。背景不是图片，而是把 `main.tscn` 整个实例化进来——删掉玩家、HUD、暂停菜单和 `WorldState`，隐藏所有 `Light3D`，只留显示器在黑暗里闪，所以背景是活的
  - 布局按参考图：左上角手写体标题 `ESCAPE-02`，下面 `START / CONTINUE / SETTING / EXIT` 左对齐，选中项前面加箭头
  - `CONTINUE` 只在 `user://save.cfg` 存在时插到 `START` 下面；新游戏按 `START` 会把旧存档清掉
  - 菜单与暂停菜单统一使用随包携带的 `Share Tech Mono`（OFL），三个平台不再依赖系统手写字体
  - `SETTING` 是**整页切换**（不是弹出小窗），里面是一组入口：`AUDIO` / `DISPLAY` / `CONTROLS` / `ACCESSIBILITY` / `KEY BINDING` / `BACK`；页面切换时交叉淡入 0.18 秒。这些页的行全部由 `menu.gd` 顶部的 `PAGES` 表驱动生成，加一项设置只要往表里加一行
  - **AUDIO**：`MASTER` / `VOICE` / `SFX` / `AMBIENCE` 四条滑条。后三条总线在运行时由 `Settings` 创建（`AudioServer.add_bus`）并发送到 Master，旁白走 Voice、开关/门/彩蛋按钮/扫描仪扫掠“嘀嗒”走 SFX、雪花底噪走 Ambience。Master 上由 `Settings` 幂等挂一个保护性 `AudioEffectHardLimiter`（ceiling -1 dBFS、pre_gain 0、release 0.1 s），只削峰、不改变各类声音的相对平衡（详见下方「音频混音约定」）
  - **DISPLAY**：`BRIGHTNESS`（相机曝光 0.6~1.8，菜单背景会实时预览）、`FOV`（65~100）、`3D QUALITY`（PERFORMANCE / BALANCED / SHARP）、`MAX FPS`（UNLIMITED / 30 / 60 / 120 / 144 循环）、`V-SYNC`、`FULLSCREEN`
  - **CONTROLS**：`SENSITIVITY`、`INVERT Y`、`CROUCH`（HOLD / TOGGLE）、`CROSSHAIR`（FOCUS / DOT / CROSS）、以及通往 `KEY BINDING` 的入口
  - **ACCESSIBILITY**：`REDUCE FLICKER`（把 CRT 闪烁最低亮度抬到 75% 并禁用连闪，对光敏人群更安全）、`SUBTITLE BG`（字幕底衬不透明度，0 = 不加底）、`CAMERA SWAY`（走路时镜头晃动幅度，0–200%，默认 100%）、`HELD BOB`（移动时手持物上下晃动幅度，0–200%，默认 100%）、`INVENTORY OPACITY`（屏幕左侧物品栏不透明度，0–100%，默认 100%）、`INVENTORY SIZE`（物品栏大小倍率，50–150%，默认 75% = 48 px 槽位；编号、图标一起缩放）
  - `KEY BINDING`：`MOVE FORWARD / BACK / LEFT / RIGHT / JUMP / INTERACT / CROUCH` 七个动作各占一行，点当前绑定开始监听，按新键或鼠标键立刻生效并落盘；监听时按 Esc 撤销。键盘用**物理键码**（`physical_keycode`），换键盘布局不会错位。底部有 `RESTORE DEFAULTS`，把所有动作还原成 `project.godot` 里的原始绑定（默认值在 `Settings` 启动时快照下来）
  - 所有设置即时生效并写进 `user://settings.cfg`；相机 FOV / 曝光 / 反转 Y / 蹲下方式在进入游戏时由 `player.gd` 读取，字幕底衬和 `CROSSHAIR` 样式由 `hud.gd` 读取
  - 相机取景由 `menu.gd` 的导出参数控制：`camera_position` / `camera_target` / `camera_fov`
- **暂停菜单**：游戏里按 `Esc` 打开 `PauseMenu`（`CanvasLayer`，layer 100），`RESUME / SETTING / EXIT`，背后压一层半透明灰罩；`SETTING` 直接复用主菜单的设置页（`settings_only` 模式，不建 3D 背景）。推镜过场期间暂停被临时禁用，进入屏幕内容后恢复可用
- **initial_room.exe**：`EXECUTABLES` 列表和 `ENVIRONMENT` 文件夹里都一开始就有一行 `initial_room.exe`（主列表里排第一）。它没有 `DISABLE/ENABLE` 框、没有打开 SYNC 详情页的三角，文字起始位置和同样没有三角的 `corridor_1.exe` 对齐（x=10）；悬停时整行反色高亮，但整行不可交互。文件夹里固定显示 `[OPERATING]`，鼠标悬停时和别的文件行一样整行反色高亮（伪装成可双击启动的样子），但双击不会有任何效果，并计入 `n OBJECTS`。旧存档读回时也会自动补上。
- **单存档**：暂停菜单的 `EXIT` 把玩家位姿、两盏房间灯、Storage Room / Observation Room 顶灯、四扇门、Corridor/Storage Room / Observation Room 的运行状态、执行文件/记录/计数、扫描仪是否已拾取、扫描仪去过哪些房间、Part b 的失重分解进度、电脑已吸收的数据（DataStore）、U 盘状态（桌上 / 手持 / 已被吸收）写进 `user://save.cfg`，然后回标题页；标题页检测到存档才生成 `CONTINUE`，按下读回。游戏里直接关窗口（`Cmd+Q` / 红叉）也会先落一份档。没有多存档槽，`START` 会清掉旧档
  - 读档时先恢复 Corridor/Storage Room / Observation Room 的可见性和碰撞，再把玩家放回保存位置，所以站在 corridor 或 Storage Room 里存档，Continue 后不会消失/掉落
  - 旧存档没有环境段时按玩家 x/z 推断区域；如果存档是在掉落途中写的（y 为负），会把玩家放回该区域地面，区域外回默认出生点，避免重复掉落
  - 通用扩展：环境/执行文件状态以 `FacilityUI` 的状态字典整体保存；所有 `HandleHit` 门和 `lamp_switch.gd` 灯自动按场景路径存取；新房间的特殊物件加入 `save_state` 组并实现 `capture_save` / `apply_save` 即可，不用改 `save_game.gd`。目前用它存两样东西：`ScannerPickup`（是否已拾取，读档后桌面模型保持隐藏、手持视图保持显示）和 `Room Decompose`（是否已触发 + 已推进的时间，读档后用 0.2 秒步长快进回原状态）
  - 门节点改名（`Door Common` → `<名字> Door Assembly`）后，旧存档里的路径由 `save_game.gd` 的 `LEGACY_DOOR_PATHS` 自动迁移，不会丢开门状态
  - 进入屏幕内容前也会先存一次；在屏幕里退出再 `CONTINUE`，会回到坐下之前的房间（屏幕内容始终在主场景里，不再有独立的黑屏场景）
- **镜头覆盖层**：`HUD/Camera Filter` 是常驻的轻量全屏 CanvasItem 着色器（`shaders/camera_filter.gdshader`）——只保留很淡的暗角、静态颗粒和轻微去饱和；没有鱼眼、色差、扫描线、走带抖动或跟踪带，避免 3D 眩晕。`HUD/InventoryBar` 挂在它前面，和 3D 场景一起吃这同一层滤镜
- **贴近屏幕**：先按 E 坐上凳子；**只有坐着时**把视线对准电脑屏幕才会出现 `[E] Use computer` 焦点，站着时电脑的交互层关闭，无法交互。按 E 后相机在 2.8 秒内推近到「显示器屏幕占画面高度约 85%」的距离：显示器边框、桌面和房间边缘仍然看得见。随后显示器材质切换成 `SubViewport` 里的 2D 雪花 → CRT，全程不切换场景
- **屏幕内部**：`screen_void.tscn` 现在是 `SubViewport` 里的 **1152×836** 内容（1.378:1，和 3D 显示器屏幕的 0.31 × 0.225 m 一致），不是全屏 2D 场景：雪花先退成黑色（显示器底噪同步淡出，CRT 通电时完全静音），再"通电"成一块绿色 CRT，带扫描线、暗角和轻微球面弯曲；CRT 断电、雪花回来时底噪同步淡入。它被直接贴到 3D 显示器屏幕上，所以房间和显示器边框一直都在。屏幕里是 `FACILITY CONTROL` 主页面：左上标题、右上设备本地时间/日期（精确到秒）、三张圆角文件夹卡片、`EXECUTABLES` / `0 OBJECTS`、底部 `NODE STATUS: OPERATIONAL`；`EXECUTABLES` 标题右侧有 `EXPAND` 小按钮，点一下后上方三张卡片先用 0.20 秒渐隐，`EXECUTABLES` 标题、计数、按钮和下方列表在 0.10 秒后以 0.38 秒缓入缓出整体上移到页面上端（`EXECUTABLES` 到 y=170、列表区 y=214~736，整 9 行），给 exe 行让出更多空间，按钮变成 `COLLAPSE`；再点则列表和标题用 0.40 秒缓入缓出滑回原位，卡片从 0.28 秒起用 0.22 秒渐显，按钮变回 `EXPAND`。过渡期间只响应再次点击 `EXPAND/COLLAPSE` 中途反向，忽略其它点击和悬停。展开时列表用底部分页页脚（`< 当前页/总页数 >`）翻页，折叠时用右侧滚动条上下滚。展开状态只在本次通电有效，重新进入屏幕默认折叠。鼠标会在屏幕放大后释放；悬停卡片时黑色底和绿色标注互换；双击卡片后，两条分割线之间的内容淡出，标题下方显示打开的文件夹名；文件夹名左侧的 `<` 单击可返回上一层。离开提示使用和起身提示同一套 HUD 字幕（底部，5 秒）；暂停菜单仍然用主场景的。按住当前 `CROUCH` 绑定（默认 `Shift`）原地倒放：CRT 断电 → 雪花回来 → 相机退回坐姿 → 人站起来。2D 排版直接在 `ScreenVoid` 的 1152×836 画布上做，比例固定；屏幕高度占比由 `Character/ScreenTrance` 的 `close_up_screen_height` 控制。
  - 右下角分割线下方常驻红色圆点 + `Unauthorized access`，亮 1.5 秒、熄 0.5 秒循环；电脑页面出现时会从「亮」重新开始
  - `ENVIRONMENT` 文件夹里固定是 `initial_room.exe` 一行；`corridor_1.exe` 运行后，下面依次会多出 `storage_room.exe`、`observation_room.exe`、`stairwell.exe`，最后一行文件下方是那条比底部主分割线更短、更淡的次分割线；相邻两行 exe 之间各有一条**次次级分割线**，左右两端比次级线再缩进 24 px、亮度更低；文件行周围有不可见矩形悬停区，悬停时整行绿底黑字反色；`PROCESSES` 暂时为空
  - 双击 `corridor_1.exe` 会播放 `[.]` 到 `[......]` 三遍，随后变为 `[OPERATING]`，主页面计数 0→1，`EXECUTABLES` 下方出现该文件行和 `DISABLE` 小框，点击小框同样播放加载动画后变为 `ENABLE`；`storage_room.exe` / `observation_room.exe` / `stairwell.exe` 同样会播放加载动画并变为 `[OPERATING]`，计数依次 +1，主页面再出现对应的行
  - 主页面 `EXECUTABLES` 不再按预设三行占位：每个 exe 首次启动时把名字追加进 `_executable_order`，主页面只显示已启动的 exe，并按这个点击顺序每行 58 px **紧凑排列**（`MAIN_ROW_PITCH`）：标题靠到 `x = 64`，`EXPAND` 小按钮紧跟在它右侧（`x = 220~350`）。默认折叠时列表从 `y = 476` 开始、高 290 px（正好 5 整行，476~766）；点 `EXPAND` 后三张卡片先用 0.20 秒渐隐，标题、计数、按钮和列表在 0.10 秒后以 0.38 秒缓入缓出上移到 `y = 170` / `y = 214~736`（高 522 px，正好 9 整行），按钮变成 `COLLAPSE`；点 `COLLAPSE` 时标题和列表以 0.40 秒缓入缓出滑回 `y = 440` / `y = 476~766`，三张卡片从 0.28 秒起用 0.22 秒渐显，按钮变回 `EXPAND`。过渡是正弦缓入缓出：展开时卡片先退场、列表稍后追上；收起时列表先落位、卡片随后浮现；折叠动画期间滚动条按列表顶边/高度实时伸缩，底部的 `▲N ABOVE` / `▼M MORE` 提示和切边线随可视行数同步刷新（例如 14 行时 `▼5 MORE` 逐步变成 `▼9 MORE`）。过渡期间只允许再次点击移动中的 `EXPAND/COLLAPSE` 中途反向（按按钮当前所在位置命中），其它点击、滚轮、翻页、滚动条拖动和卡片/行悬停都被忽略，过渡结束才恢复。**折叠模式是滚动**：列表右侧常显自绘滚动条（`script/terminal_scroll_bar.gd`，原生滚动条隐藏但仍保留滚动能力）；不可滚时整条是暗色满高滑块和暗箭头，仍然看得见；内容超过可视行数时滑块按比例变短变亮，还能滚的方向的箭头点亮；支持鼠标滚轮（每格一行 58 px）、点击上下箭头滚一行、点击轨道跳转、按住拖动滑块，松手吸附到整行。可滚时底部 `NODE STATUS` 栏中间显示 `▲ N ABOVE` / `▼ M MORE`，列表底部出现一条切边线；滚到一端时对应一侧的提示和箭头隐去，全部见底则提示清空。折叠期间打开文件夹或进入详情子页时滚动条、提示和切边线隐藏，返回列表保留滚动位置。**展开模式是翻页**：滚动条隐藏且不响应滚轮/拖动，每页最多 9 整行（`EXPANDED_ROWS_PER_PAGE`，末页不足 9 行时顶部对齐），底部 `NODE STATUS` 栏中间改为显示 `script/terminal_pager.gd` 的 `< 当前页/总页数 >`（例如 5 行时 `< 1/1 >`，10 行时 `< 1/2 >`）。前后箭头可点击翻页；可用方向与页码同为亮绿，悬停更亮，到首页/末页时对应箭头变暗并失效。翻页后列表固定停在顶部、行按当前页重新定位；展开期间打开文件夹或进入详情子页时分页页脚隐藏，返回后仍停在原来那一页；切换折叠/展开或重新进入屏幕会回到第 1 页。被隐藏的房间行不会留下空位。展开/折叠只是本次通电期间的界面状态，不写存档，重新进入屏幕默认折叠。存档会一并保存 `executable_order`，读档后保持原顺序
  - `RECORDS` 按操作记录 `[date][time] XXX.exe ...`：首次启动 / `Disabled` / `Enabled` / `Confirmed.` / `Understood.`，时间取运行设备本地时间；文件名从当前文件行读取，方便以后增加其他可执行文件
  - 只有带小三角（SYNC 详情子页入口）的房间 exe 才有 `CONFIRM` 按钮：`storage_room.exe` 与 `observation_room.exe`（`StorageMainConfirmButton` / `ObservationMainConfirmButton`，`x = 718~848`、与 `DISABLE/ENABLE` 同高同宽，`y = 行顶 + 6`）；没有小三角的 `corridor_1.exe`、`stairwell.exe`、`initial_room.exe` 不创建 `CONFIRM` 按钮，`ENABLE/DISABLE` 仍保持在右侧 `x = 860~990` 与其它行对齐。`CONFIRM` 常态暗底绿字，悬停反色；点一下锁定确认态，移开鼠标后仍保持反色，再点一下解除，解除不删除记录。确认期间该行的 `ENABLE/DISABLE` 点击被忽略（`_is_row_confirmed()` 同时在按钮入口和启动协程里拦截，不会改游戏状态；没有 SYNC 详情页的 exe 也不接受确认态），其他未确认行照常可操作；storage 与 observation 的确认态互相独立。进入确认态时往 `RECORDS` 追加 `[时间戳] <exe> Confirmed.` 与 `<exe> Understood.` 两条记录；确认态随存档保存为 `confirmed_executables`（数组），读档后按钮反色与锁定一起恢复（旧存档里 corridor_1/stairwell 等无三角 exe 的确认项会被忽略）
  - **SYNC 前置锁定**：带 `SYNC WITH SCANNER` 逻辑的 exe（目前为 `storage_room.exe` 与 `observation_room.exe`）在所有 SYNC 行完成前，主列表右侧的 `DISABLE/ENABLE` 保留文字但整体压暗（`ACTION_LOCKED_COLOR` alpha 0.32、面板边框 alpha 0.28，`_action_locked`）且点击无效：按钮入口、`_start_main_action()` / `_start_observation_main_action()` 协程，以及 `_set_storage_enabled()` / `_set_observation_enabled()` 都检查 `_is_exe_sync_locked()` / `_is_exe_synced()`；悬停整行时 action 仍保持暗色。`storage_room.exe` 唯一的 SYNC 行出结果即解锁；`observation_room.exe` 必须 **PART A 与 PART B 两行都完成**才解锁，只完成 PART A 仍保持锁定。SYNC 进行中仍锁；`_on_exe_sync_requested()` 等 `play_sync()` 结束后调用 `_sync_main_actions()` 立即恢复正常亮色；`_refresh_main_rows()` 末尾也同步一次，保证从详情子页返回后锁态样式不丢。`corridor_1.exe`、`stairwell.exe`、`initial_room.exe` 没有 SYNC 逻辑，不受锁定影响。SYNC 结果仍只在本次进程有效（不存盘），重启后需要重新 SYNC；与 CONFIRM 同时存在时 CONFIRM 锁定优先，SYNC 不会解除已确认的 CONFIRM
  - `corridor_1.exe` 和场景里的 `Corridor 1` 绑定：默认 `Corridor 1` 隐藏且没有碰撞，走出门会直接掉落；首次显示 `[OPERATING]` 时 `Corridor 1` 出现；主页面 `DISABLE` 隐藏视觉和碰撞并清掉 Environment 的 `[OPERATING]`，`ENABLE` 恢复
  - `storage_room.exe` 和场景里的 `Storage Room` 绑定：只有 `corridor_1.exe` 处于 `[OPERATING]` 时才出现在 `ENVIRONMENT` 里；双击运行后 `Storage Room` 出现，顶灯亮起、所有碰撞恢复，主页面出现第二行和独立的 `DISABLE/ENABLE`；它不控制 `Corridor 1`。一旦出现过的 exe 行都不会再消失；`Corridor 1` 的 `DISABLE` 会把 `Storage Room` 藏起来，但 storage 行保留，右侧状态和主页面按钮变成红色 `[ERROR]` 且不可交互；重新 `ENABLE` corridor 后按钮恢复 `ENABLE`，但 Storage Room 仍保持关闭，直到再次启用
  - `storage_room.exe` / `observation_room.exe` / `corridor_1.exe` 的启动动画互不阻塞：一个还在播 `[....]` 时可以直接双击启动另一个，多个 exe 可以同时进入 `[OPERATING]`
  - `observation_room.exe` 与 `Observation Room` 采用同一套逻辑：走廊运行后出现在 `ENVIRONMENT`（第三行），首次双击后镜像房间出现、顶灯亮起、门洞补墙隐藏，主页面出现第三行和独立的 `DISABLE/ENABLE`；`Corridor 1` 的 `DISABLE` 同样会隐藏它并显示 `[ERROR]`，重新启用后需再次启动 `observation_room.exe`。**数据门槛**：电脑的 `DataStore`（`data_store.gd`，group `data_store`）里没有 `observation_room` 这条数据时（U 盘只是插在 `USBPort` 里、还没被吸收完不算有数据；场景里完全没有 DataStore 时才退回旧规则 `USB Drive.is_inserted()`）双击 `observation_room.exe`，`[.]`→`[......]` 播放完三遍后不会变成 `[OPERATING]`：`ObservationFileStatus` 换成红色的 `[NO RELEVANT DATA]`（`ERROR_RED`）亮灭各 0.22 s 闪 3 遍后清空隐藏（`_observation_denied` 在闪烁期间保持，结束后复位），房间不出现、不记 `started`、不加对象计数、主页面不出现 observation 行；同时往 RECORDS 追加一条失败记录 `[时间戳] Observation Room failed to operate.`（每次被拒的尝试各记一条）；`_refresh_file_rows()` 在 `_observation_denied` 时保持该行空白，悬停也不改颜色。等 U 盘被吸收、数据写入电脑之后再双击，就按原逻辑出现 `[OPERATING]`、房间、主行与记录（不要求关掉重开）。`save_game.gd` 的 extra_states 键：实现了 `save_key()` 的节点用固定键（U 盘返回 `usb_drive`，不再随挂到场景根后的路径变化），读档时先按旧路径键 `Storage Room/USB Drive` 找不到再按固定键找
  - `stairwell.exe` 与场景根级的 `Stairwell` 绑定：走廊运行后出现在 `ENVIRONMENT`（第四行），双击后楼梯间整体出现、三盏吸顶灯亮起、所有碰撞和楼梯可走，`Corridor 1/Stairwell Seal` 补墙同时隐藏；主页面出现第四行和独立的 `DISABLE/ENABLE`。它是楼梯间的总开关：`DISABLE` 会把楼梯间和灯一起藏掉并重新立起封墙（走廊尽头不会露出虚空），`ENABLE` 再放出来；关掉 `corridor_1.exe` 时它跟走廊一起消失并在存档里记为关闭，重新启用走廊后要在 `ENVIRONMENT` 里再启动一次。存档键 `stairwell_operating` / `stairwell_row_revealed`，旧存档按玩家所在区域（走廊尽头 `z ∈ [34, 40.55)`）推断
  - 每一行 exe 左侧的小三角（向右、常态绿色，悬停随整行变亮）点击后不再在主列表里内联展开，而是打开一个**独立的详情子页**：主列表和卡片淡出到后面，标题下方显示 `< exe 文件名`（`<` 单击返回），下面是绿色 `SCANNER SYNC` 小标题和一条细分割线，再把该 exe 的 `SYNC WITH SCANNER` 菜单铺开在详情区里。原来的 `STABLE / ANOMALOUS / CRITICAL` 三按钮和 `EXIT` 已移除，启用/禁用房间仍由主列表右侧的 `DISABLE/ENABLE` 负责。详情页期间主列表不再被内联菜单挤开；返回后保持原来的展开/折叠状态、列表滚动位置和已有同步结果。`stairwell.exe` 和 `corridor_1.exe` 一样**没有左侧小三角、没有详情子页、没有 SYNC**（不创建 status menu，名称与 corridor 一样左侧起排）
  - `SYNC WITH SCANNER` 是 `Scenes/ui/exe_status_menu.tscn` 的可复用组件（`script/exe_status_menu.gd`）：在主列表里只画三角，点三角发出 `detail_requested(exe_name)`，`FacilityUI` 把**同一个菜单实例** `reparent` 到 `FacilityUI/ExeDetailContent` 并 `set_detail_mode(true)`（隐藏三角、铺开内部 `Dropdown`，位置 `DETAIL_MENU_POS = (70, 238)`，画布 1152×836）；返回时 `set_detail_mode(false)` 再挂回 `ExecutablesList`。菜单平时黑底白字、悬停反色成白底黑字；点击按钮发出 `sync_requested(exe_name, target)`。点击后的行为：如果扫描仪没被带着来过这个房间，按钮文字变成红色的 `NO RELEVANT DATA` 闪 3 次再恢复；来过的话按钮变成 `SYNCHRONIZING` + 1~6 个点循环 3 轮，然后按钮消失、原处显示 `STATUS: <状态>` 和 `NO. OF ANOMALIES: <数量>`（SAFE 亮绿、ANOMALOUS 黄、CRITICAL 红；左边标签列保持绿色）。每一行互相独立：动画播放时其它行照常可点（可同时跑多个 exe / PART A+B），出过结果的行不再响应点击、结果一直保留（PART A 和 PART B 可以同时显示）；动画期间 `FacilityUI.is_syncing()` 为 true，`ScreenTrance` 会忽略按住 `CROUCH` 的离开操作，所以不能中途退出电脑界面。扫描仪在 `held_scanner.gd` 里按 `room_info.location` 记录去过的房间，并随存档保存。详情页沿用旧 STATUS 的排版：左边一列绿色标签、右边按钮（按钮从 x=342 开始）。`storage_room.exe` 的详情是一行 `SYNC WITH SCANNER`；`observation_room.exe` 的详情是**上下两行**，左边分别写着绿色的 `PART A` / `PART B`，右边各一个 `SYNC WITH SCANNER` 按钮（`set_sync_rows()` 可放任意多行）。新 exe 只要在 `_setup_exe_status_menus()` 里按同样方式注册即可
  - 带边框按钮统一用 `script/bordered_hover_button.gd`：常态是「电脑背景色填充 + 状态色边框/文字」，悬停和选中时 fill/ink 互换；组件新增 `set_active(bool)`，选中态会锁住反色（移开鼠标也不恢复，直到再点解除），目前只由 `CONFIRM` 按钮使用；`FacilityUI` 会自动更新这个组的 hover（详情子页只更新详情区内的按钮），以后新增的边框按钮只要挂这个组件就自带反色。主页面 DISABLE/ENABLE、`EXPAND/COLLAPSE` 和文件夹卡片原有的反色保持原样
  - 门上的 `Don't Open`：第一条下落彩蛋语音触发前完全隐藏；触发后 `Corridor 1` 不可见时整块牌子出现，`Corridor 1` 可见时只保留钉子
- **彩蛋房间**：第二次坠落时玩家会被送进 `Scenes/escape01_room.tscn`。房间实例化在 `(2000, 0, 0)` 的独立空间里，不与主场景重叠；原场景的 18 个网格各有凸包碰撞体，展台和按钮另有自己的碰撞
  - **睁眼之后**才开始播放 `audio/voice/easter_01.mp3`（旁白吐槽这个房间），**说完之后**房间中央才升起展台：金色底座 + 黑漆柱 + 发光红环 + 红色亮面按钮
  - 展台和按钮都有实体碰撞（底座 / 柱身 / 按钮球三个形状，层 1），玩家撞得到；按钮另有层 2 的交互球
  - 对着按钮按 `E` 就送回主场景并销毁房间实例（`easter_egg_duration` 设为 0 表示只能靠按钮出来）
- **转场**：`ScreenFade`（autoload）用 `shaders/iris_fade.gdshader` 做睁眼式黑幕，**初始是全黑的**，由每个场景自己决定何时睁眼——菜单在 `menu.gd` 里张开，游戏场景由 `player.gd` 的 `_ready()` 张开（所以从菜单进来的转场是黑幕合上 → 换场景 → 睁开，中间不会漏出黑屏）；**黑幕完全退开之前不能移动、不能交互、不能转视角**（`ScreenFade.is_busy()` 统一判断，只保留 ESC 放光标）
- **顶灯**：0.8 × 0.8 m 的正方形白色发光面板，紧贴天花板；面板下方是 `OmniLight3D`，面板材质带自发光；墙上的开关同时控制灯和面板发光，开局默认亮着
- **开关音效与按键**：`lamp_switch.gd` 在运行时给每个开关挂一个 `AudioStreamPlayer3D`，**开灯放 `switch_on`、关灯放 `switch_off`**，与初始状态无关（开局同步状态时不发声）。两个录音开头的空白都已剪掉，按 E 和"咔哒"是同一帧；墙上开关的按键会随状态缩进/凸出（不做补间）。开关走 `SFX` 总线，默认 `sound_volume_db = -14.0`（按瞬态交互类校准）
- **书桌**：桌面与四条桌腿，桌面为木纹材质，桌面带碰撞体（可以跳上去）
- **电脑**：仿 90 年代米色卧式主机 + 大头 CRT，预制体是 `Scenes/props/computer.tscn`（主场景里挂在 `Desk/Computer/Model`）。机箱前脸有带边框的 5.25" 驱动器位、3.5" 软驱、电源/复位键、LED、前/侧/顶散热格栅和圆角前缘，右侧有一个 USB 口；显示器有较窄的圆角前框、深色内框、凹陷雪花屏、可旋转底座、方正后箱 + 背板、调节旋钮、电源键和侧/顶散热格栅；键盘是独立键帽阵列（主键区、功能行、导航区、小键盘、宽空格/回车），带指示灯、键盘线与电源线
- **老式 U 盘**：可复用预制体 `Scenes/props/usb_drive.tscn`（15 个 MeshInstance3D、8 个材质，全用内置 BoxMesh / TorusMesh / PlaneMesh 按尺寸建模）：金属 USB-A 插头（19 × 9 × 14 mm，顶面两个方孔）+ 银灰卡环 + 深蓝机身（58 × 12 × 19.6 mm）+ 白标签（蓝色色带 + 文字贴图 `texture/computer/usb_label_text.png`：门牌同款 Source Sans 3 Bold、字距 0.02 em 的压印字，两行 OBSERVATION / ROOM（1024 × 666、墨色 #1b1d21 + 右下 2 px 浅色压边，仿门牌的车刻字），贴在标签上方用 `PlaneMesh` 0.02 × 0.013 m + ALPHA 材质，镂空透明不遮蓝条；贴图把文字区整体转了 180°，因为 `PlaneMesh` 的 v=0 落在机身本地 −Z；标签整体（白底 `Label`、蓝条 `Label Stripe`、文字 `Label Text`）绕 Y 轴转了 180°——蓝条在本地 −Z、文字 `Transform3D(-1,0,0, 0,1,0, 0,0,-1, …)`，所以静置在柜顶时从玩家一侧看字是倒的，拿在手里翻转 180° 后正好正读）+ 琥珀色 LED + 银灰尾盖与钥匙环；插头朝 +X，原点在插头尖端中心，便于对准插口。按主机本地尺度做：插头截面 9 × 14 mm，比主机 USB 口的黑色内框（Computer 本地 `USBInner` 0.011 × 0.017，即 11 × 17 mm）每边小约 0.5 mm。主场景挂在 `Storage Room/USB Drive`（父节点是房间，随房间显隐/开关走），静置位在 File Cabinet 柜顶、Paper Pile 正前方：父空间原点 (-5.584, 1.4062, 16.96235)、yaw 12°（basis 行主序 0.9781476, 0, 0.2079117, 0, 1, 0, -0.2079117, 0, 0.9781476），底面贴柜顶 y=1.40，与纸堆 AABB 间隙约 4.5 cm；脚本 `script/usb_drive.gd` 管七个内部状态（DESK / PICKUP / HELD / INSERT / INSERTED / ABSORBING / ABSORBED）：
  - **拾取**：`UsbDrive/Pickup`（StaticBody3D，layer 2，脚本 `usb_pickup.gd`）在焦点里显示 `[E] Pick up the USB drive`；按 E 调 `pick_up()`，0.38 s 补间飞到相机本地 `hand_local_position`（默认 (0.0869, -0.0647, -0.1778)）与 `hand_local_euler_degrees`（(88, 14, 20)，YXZ，= 原姿态再绕机身 Y 轴自转 180°），之后每帧跟随相机（呼吸晃动 + 与扫描仪同源的走路上下拖动：按玩家水平速度与是否着地/被冻结驱动相位和包络，走路项 y=sin(相位×2)×0.006×包络，和呼吸项一起乘以 `HELD BOB`，停下后包络平滑衰减；进 ScreenTrance 隐藏）；位置在画面右下、比原先更靠近镜头（中心约在 1152×648 的 (875, 480)，长约 1.4 倍），标签面朝镜头、金属插头朝屏幕左侧；物品栏同一时刻只手持一件，切到 U 盘时扫描仪同时收起，所以实际握持一直用 `hand_local_position`（`hand_local_position_with_scanner` / `_scanner_shift` 只为将来允许多手持预留：`_scanner_shown()` 问物品栏 `is_held("scanner")`，并在「刚切到 U 盘」的首帧把偏移直接对齐 0、`_time` 归零，不会再从 0.15 s 前的偏移滑过去——之前切到 U 盘时会往右挪一下就是这个偏移在退回去）；拿起瞬间就脱离房间父节点、挂到场景根（保持世界位姿），所以握持/已插状态不受房间显隐影响
  - **插入**：`Initial Room/Desk/Computer/USBPort`（StaticBody3D，`script/usb_port.gd`）只在 U 盘拿在手上（`can_insert()`）时才 layer=2，并且只有这一个条件让 `can_interact()` 返回 true、显示 `[E] Insert the USB drive`；唯一的交互就是调 `insert()`，其余时候既不进入焦点/提示，调 `interact()` 也无效。玩家的交互判定（瞄准、0.15 s 粘滞、提示、按 E）统一尊重可选的 `can_interact()`：插入一开始立刻清掉焦点，0.15 s 宽限期也不会把接口留成没有动词的 `[E]`；切到扫描仪、空手或 U 盘被吸收后同理。插入分两段补间（模仿「先找位置再插入」）：先 `insert_approach_duration`（0.45 s，smoothstep + 0.012 m 起落弧线，四元数 slerp 对准）移到 `insert_approach_world_transform`（单位基 + (0.133654874, 0.7655, -2.40428103)，即最开始建模时停在口沿外的位置），再 `insert_slide_duration`（0.75 s，smoothstep 纯平移、不加抬升）沿插口轴线插 16.9 mm 到世界坐标的 `inserted_world_transform`（单位基 + (0.11674036, 0.76549997, -2.40428114)，即原来插到底的世界位；旧名 inserted_transform 是 Desk 本地 (0.11674036, 0.11549997, 0.09571886)；插头尖端在 Computer 未缩放本地 (0.213706, 0.045, 0.115)，比口沿 x=0.2325 深 0.018794）；完成后 pickup/port 层清零、提示消失，并发出 `insert_completed` 触发吸收流程（见下）
  - **碰撞盒**：`USBPort` 的 `usb_path` 现在是 `../../../../Storage Room/USB Drive`（U 盘父节点从 Desk 换成了 Storage Room）；`BoxShape3D_usb_pickup` (0.1, 0.06, 0.06) 在 Pickup 的局部 (0.041, 0, 0)（= 驱动原点右侧，罩住整根 U 盘并向外留出约 2–3 cm 余量，方便瞄准；这只是 layer 2 的交互盒，不挡人）；`BoxShape3D_usb_port` (0.06, 0.05, 0.06) 在 USBPort（Computer 本地 (0.245, 0.045, 0.115)，比机箱碰撞面凸出约 4 cm，从上往下瞄准也能命中）；`player.gd` 的 `_aim_at_interactable()` 采样射线命中没有 `interact()` 的碰撞体（墙、机箱……）时跳过，不当目标也不算遮挡
  - **数据化吸收**：U 盘插到底后 `USBPort`（`usb_port.gd`）等 `absorb_delay`（0.35 s）再调 `drive.absorb()`：U 盘进入 ABSORBING，从插头尖端（口内端）向钥匙环尾端逐格解离，同时断口发亮，绿色光点从机身表面飞进 USB 口内；约 `absorb_duration`（2.1 s）后本体完全消失，尾部粒子再飞约 0.6 s 才清干净。完成后进入 ABSORBED：自身隐藏、碰撞层清零、离开物品栏（后面的槽位前移），端口空出、恢复无提示不可插入状态（一次性数据钥匙，不会再被拿起）；发出 `absorbed(data_id)`，`USBPort` 把 `data_id` 写进电脑的 `DataStore` 并发 `data_absorbed(data_id)`。演出实现：`usb_drive.gd` 吸收开始时把 U 盘各网格的材质临时换成 `shaders/data_absorb.gdshader`（每个网格按本地方向计算到解离前沿的距离，按 1.7 mm 像素格丢弃，前沿 6 mm 带宽内发绿白光），在插口处放一盏冷绿色微光 OmniLight3D（峰值 0.3，随解离渐强再熄灭——刻意压暗不刺眼），并用挂在场景根上的 MultiMeshInstance3D 播 84 颗加色小方块粒子（每颗 0.64 s，先绕着机身聚拢再被吸进口内 0.011 × 0.017 m 的口径里）；`apply_save("desk")` 会还原原材质，重复流程安全。复用：新钥匙在 `usb_drive.gd` 上改导出变量 `data_id`（默认 `observation_room`，需要的话再改 `absorb_duration`）即可；新端口把 `data_store_path` 指向自己的 DataStore（留空则在父节点 Computer 下自动查找或延迟创建一个），沿用 `insert() / absorb() / insert_completed / absorbed` 接口。`observation_room.exe` 的启动闸门因此查的是电脑里有没有 `observation_room` 数据，而不是 U 盘是否还插着
  - **存档**：U 盘在 `save_state` 组内，`capture_save()/apply_save()` 读写 `{"state": "desk" | "held" | "absorbed"}`（拾取/插入动画途中按目标态存：DESK 存 desk，PICKUP / HELD 存 held，INSERT / INSERTED / ABSORBING / ABSORBED 都存 absorbed），并且实现了 `save_key() -> "usb_drive"`（拿起/插入后节点脱离 `Storage Room` 挂到场景根，路径会变），所以 extra_states 的固定键是 `usb_drive`，读档先试旧路径键 `Storage Room/USB Drive` 再试固定键；apply `desk` 时回到房间父节点、恢复场景里的局部位姿与原始材质、pickup layer=2；apply `held` 时挂到场景根，按当前相机位姿重摆且 port layer=2；apply `absorbed`（含迁移旧档的 `inserted` / `absorbing`）时清理残留粒子、挂到场景根、落到世界插入位、所有碰撞层清零并隐藏，同时补写一次电脑的 DataStore（吸收中途存档、读档后数据不会丢）。电脑的 `DataStore`（`script/data_store.gd`，由 `USBPort` 自动创建并挂在 `Computer` 节点下，group `data_store` + `save_state`，`save_key() -> "computer_data"`）存已吸收的 `data_id` 列表，内容 `{"data": [...]}`，`store_data(id)` 不重复记，`has_data(id)` / `stored_data()` 供其它系统查询
  - 机身各面都有细节，拔出来平放也成立
  - 外壳材质用面粉微距贴图冒充老塑料——diffuse 做 albedo、GL 法线做表面颗粒、roughness 做哑光，世界坐标三平面映射（2.5 次/米），所以机箱、显示器、键盘的颗粒粗细一致
  - 两档泛黄：`pc_plastic.tres`（键帽和局部浅色件，轻微氧化）与 `pc_plastic_aged.tres`（机箱、显示器外壳、键盘底座，更黄的旧塑料）；泛黄靠 `albedo_color` 乘在贴图上实现
  - 显示器、键盘保留原先的 0.31 × 0.225 m 屏幕尺寸和坐标，`ScreenTrance`、屏幕 UI、交互碰撞都不受影响；线缆由短圆柱段拼成
  - 屏幕底噪 `Static Noise`：6 秒无缝循环的雪花声，走 `Ambience` 总线、`volume_db = +5 dB`，以显示器为球心，半径 = 到门那面墙的垂直距离（6.43 m），球内用 Godot 内置的**反比衰减**（`unit_size` 1 m），并在半径内线性淡出，超出半径即静音；桌面正前方 1 m 处 RMS 约 -31 dBFS
  - 屏幕是**绿色荧光无信号雪花屏**：`shaders/crt_static.gdshader` 程序化生成噪点 + 扫描线 + 滚动亮带 + 暗角；色调取自 GREEN PHOSPHOR 参考但整体调深：暗部 `#071009`、主体 `#45A85A`、亮部 `#83D995`
  - **会不定时抽一下**：`Desk/Computer/Model/Monitor` 挂 `crt_flicker.gd`，只驱动屏幕着色器的 `brightness`（不照亮周围）。脚本里还留了可选的 `light_path`，指一盏灯就能连它一起闪
- **物品栏（屏幕左侧竖排）**：逻辑在主场景根级节点 `Inventory`（`script/inventory.gd`，group `inventory` + `save_state`），只存「槽位顺序 + 当前手持格」；显示在 `HUD/InventoryBar`（`script/inventory_bar.gd`，Control 自绘，`mouse_filter=IGNORE`；挂在 `HUD` 下、`Camera Filter` 之前，和场景一起吃同一层镜头滤镜）。屏幕最左侧是一列**无底框、无边框、无光晕**的槽位：整列贴着屏幕左缘、**垂直居中**（`top=(屏高-总高)/2`），槽位 64×64、间距 10 为基准（默认倍率 0.75 → 实际 48 px、间距 7.5 px）；每格左上角内侧是编号（与电脑屏幕 FACILITY CONTROL 同款 VT323，基准 22px，缩到 0.75× 时 17px，荧光绿 `Color(0.514,0.851,0.584,0.96)` + 深绿 3px 描边），格内是物品缩略图（`texture/ui/icon_scanner.png`、`texture/ui/icon_usb_drive.png`，256×256；加载时只取亮度并归一化成单色剪影图，保留碟盘/屏幕/标签等内部明暗细节，再垫一层极淡的暗影让浅色墙面上也有轮廓），待机时乘暗绿 `Color(0.62,0.82,0.68,0.62)`；物品多到放不下时整列等比缩小。**当前手持格**只靠两处变化标出（`inventory_bar.gd` 每帧把槽位顺序和 `Inventory.selected_slot()` 一起算进重绘签名，数字键切换或按 0 空手都会立刻重绘）：编号变暖琥珀 `Color(1,0.85,0.45)`（与 `[E]` 提示同色系），剪影提亮成暖象牙色 `Color(1.0,0.90,0.66,0.98)`；没有亮边和光晕，空手时所有格都是待机态。只有物品栏里有东西时才显示；凑近屏幕看终端（`screen_trance._set_focus_hud_visible(false)` 调 `InventoryBar.set_hud_allowed(false)`）时一并隐藏，退出时一起恢复。`inventory_bar.gd` 每帧读 `Settings` 的 `inventory_opacity`（0–1）与 `inventory_scale`（0.5–1.5），分别作用为 `modulate.a` 与 `SLOT_SIZE / SLOT_GAP` 的倍率（设置页 ACCESSIBILITY 两个滑条实时生效并存进 `user://settings.cfg` 的 `[access]` 段）。槽位按「拿起的先后顺序」排（`acquire(id)` 追加，已有则返回原槽位）：先扫描仪 → 1 号位，再 U 盘 → 2 号位，依此类推。**空手（刚开局或按了 0）时拾起物品会自动拿上它**（`acquire` 里 `_selected == 0` → `_selected = _order.size()`）；已经拿着东西时再捡到的新物品只进物品栏、不换手（拿着扫描仪捡 U 盘 → U 盘只出现在 2 号格，右下角没有）。键盘 `1..9` / 小键盘 `1..9` → 手持对应槽位（`player.gd` 的 `_unhandled_input` 把数字键交给 `Inventory.select_digit(digit)`，没有那个槽位就忽略）；`0` → 空手。不在手持格上的物品：右下角不可见、不跟随镜头、没有碰撞、不提供任何功能——`usb_drive.gd` 用 `_held_by_inventory()`（`Inventory.is_held("usb_drive")`；`can_insert()` 也要手持才为真，`usb_port` 层随之归零），`held_scanner.gd` 用 `_shown` + `_is_held_now()` + `_apply_held_state()`（不在手持格就不渲染、`texture_rect` 隐藏、不刷新房间信息、不计 CRITICAL，切回来重新判定）。进终端屏幕时它与物品栏、U 盘、准星同一时机隐藏/显现：`ScreenTrance` 用 `_focus_hud_visible`（`_set_focus_hud_visible()` 里置位，推镜一开始 false、退出动画完全结束才 true），扫描仪的 `_texture_rect.visible` 和 U 盘的 `visible` 都读它（没有该字段的旧场景退回 `_in_screen`）。U 盘插进电脑后离开物品栏（`remove_item("usb_drive")`）：后面的槽位前移、编号减一，若原来正拿着它则变成空手。存档：`Inventory` 在 `save_state` 组里，`save_key() -> "inventory"`，内容 `{"order": [...], "selected": n}`；旧档没有该字段时由扫描仪拾取 / U 盘 `apply_save` 里的 `acquire(...)` 补建物品栏顺序。以后加新的可拾取物品：拾取时 `inv.acquire("新 id")`，物品脚本里按 `inv.is_held("新 id")` 决定是否表现为「拿在手上」，在 `inventory_bar.gd` 的 `ICONS` 里加缩略图即可。
- **台灯**：灯罩、支架、底座 + `SpotLight3D`
  - 可复用预制体：`Scenes/props/desk_lamp.tscn`；主场景以 `Lamp` 实例挂在 `Initial Room/Desk` 下
- **扫描仪**：书桌左侧的旧式工业手持扫描仪，预制体 `Scenes/props/scanner.tscn`，约 80 × 145 × 24 mm；没有碰撞，可拾取；拿起后会实时读取玩家所在房间的信息
  - 深黑橄榄金属机壳 + 黄铜包边/黄铜底座/铆钉，黑色胶木面板；上部是一颗半球形绿色雷达罩（`shaders/scanner_radar.gdshader` 按球面局部坐标生成网格/扫描线/回波），嵌在黄铜领口里，外侧三根钢丝护笼在顶部交汇到黄铜小尖
  - 下部是一块灰色矩形平面显示屏，使用与电脑 CRT 相同的 VT323 字体显示 `LOCATION:`、`STATUS:`、`NO. OF ANOMALIES:` 和 `PICKUP:` 四行（字体保持 33px / pixel_size 0.00022 / 横向缩放 0.85 不变；为塞进第四行小屏加高：`DisplayBezel` 0.064 × 0.0435 m、`DisplayScreen` 0.058 × 0.0375 m，屏幕 z 占 0.00775~0.04525 m，四行仍完整落在屏内，不遮雷达罩/铭牌/螺丝），预留最长状态 `ANOMALOUS` 与三位异常计数的空间；下方是黄铜铭牌和扬声器格栅。侧面是棕色皮革握把 + 黄铜铆钉，右侧黄铜扫描扳机，前侧黄铜鸡眼/皮革腕带、老式圆形多针接口和 `RAD-7` 黄铜小牌；背面有钢制皮带夹，顶部后方是短黄铜伸缩天线 + 弹簧圈
  - 面板只缩进 2.2 mm，外圈 1.5 mm 黄铜包边；去掉原来的黑色密封圈/底圈，雷达罩、护笼、天线杆、腕带、显示屏都压进或穿过机身，避免悬空大缝
  - 对着它按 `INTERACT` 绑定（默认 `E`）可拾取：桌面模型隐藏，屏幕右下角出现手持视图（独立透明 SubViewport），并提示 `Scanner active — it reads the room you are in`。手持视图不参与主世界碰撞/焦点，进入电脑界面时会临时隐藏，其他交互照常；移动时手持视图上下轻晃，幅度由 ACCESSIBILITY 的 HELD BOB 控制
  - 手持时不需要任何按键：每 **0.2 秒**检测一次玩家位置，找到包含该点的最小房间（都不包含时取最近的房间）；房间变化时把 `LOCATION` / `STATUS` / `NO. OF ANOMALIES` 实时写进扫描仪小屏（位置行优先整行显示；放不下时先把 `LOCATION:` 和完整房间名分成两行（房间名不再被从中间拆开），名字本身一行也放不下才退回普通按词换行，下面的行跟着下移；异常数量是自定义文字且放不下时显示 `N/A`）。换房间时矩形屏先清空，屏幕左上角出现一个闪烁的方块光标；半球雷达的扫描线在 **1 秒**内加速到 **10 倍**再平滑回到原速（仅在扫描仪非 CRITICAL 状态时；CRITICAL 的加速/恢复过程独占速度倍率，不与换房扫描叠乘）；扫描结束后光标消失，新房间的 `LOCATION` / `STATUS` / `NO. OF ANOMALIES`（以及 `PICKUP` 行）在 **0.3 秒**内一个字母一个字母地"打"出来（平时扫描线仍是固定速度，光标只在扫描过程中出现）

  - **雷达扫掠「嘀嗒」声**：拿在手上时，半球雷达的扫掠线每完整转过一圈（2π）就响一声很轻的「嘀嗒」。`scanner_display.gd` 在每帧积分 `_sweep_angle` 的地方直接检测跨越整圈，发出 `sweep_revolved` 信号；`held_scanner.gd` 在 `_ready` 里用 `_setup_tick_sound()` 创建 `AudioStreamPlayer`（节点名 `ScannerTick`，走 **SFX** 总线，-11 dB，最大复音 3）并连接该信号。`_tick_player.stream` 直接 `preload` 外部音频 `audio/sfx/scanner_tick.wav`：来源是 CC0 雷达音效 `584179__unfa__radar.flac`（unfa），只取开头 **68 ms** 的主脉冲（后面的回声与静音全部截掉），单声道 48 kHz / 16-bit PCM，以 **0.60×** 放慢降调——基频从约 1320 Hz 降到约 **794 Hz**，成片约 **113 ms**，结尾 18 ms 余弦淡出到零，峰值归一化到 0.62。最初为对齐旧的 32 ms 合成音把播放增益压到 -19 dB，试听后发现太轻，现按音量校准设想 1 上调到 **-11 dB**。节奏完全跟随同一个扫掠积分：正常 0.85 rad/s 时约 **7.4 秒**一声；普通换房间的 1 秒扫描加速到 10 倍、CRITICAL 在 2.5 秒内升到 20 倍（满速约 **0.37 秒**一声）时，「嘀嗒」间隔随实际转速连续缩短，减速后自动拉长；CRITICAL 加速/恢复过程不与换房扫描倍率叠乘，变红后进出 CRITICAL 房间不会出现额外超速。只有扫描仪此刻真的显示在画面上才响：未拾取、切到空手/U 盘、进入电脑界面被隐藏、退出过场动画期间都不播放；桌面和世界里的扫描仪实例没有连接播放器，不会出声

  - **天线顶球（拾取提示灯）**：天线顶端的球改成了灰白色小灯泡（`MatAntennaBulb`，albedo 0.46/0.46/0.44）。当扫描仪**手持**时，若玩家所在房间（`room_info.contains_point(物品位置, false)`，房间必须可见）里有没被拿走的「电脑可交互可拾取物」——在 `computer_pickup` 组里且 `is_pickup_hint_active()` 为真（目前是 `Storage Room/USB Drive` 处于 desk 态）——灯泡开始明灭暖白光，**越近闪得越频繁**：0.9 m 内每个周期 0.36 s，4.5 m 外 1.55 s（距离取相机到物品的距离，按 0.9~4.5 m 线性插值频率）；每个周期亮 34% 的时间，亮度按正弦平方柔和起落。亮起时灯丝自发光（暖白 (1, 0.8, 0.54) × 1.6）、天线尖的小 OmniLight（`BulbLight`，range 0.22、峰值 0.6）把天线杆和底座也映暖一点，外加一张始终朝向相机的加色光晕 `BulbHalo`（billboard QuadMesh，0.026 m）。离开房间、物品被拿走或被拿起后立即熄灭并平滑变暗；只有手持视图（独立 SubViewport 世界）里的那台扫描仪会亮，桌上的扫描仪恒灭。`held_scanner.gd` 每帧调 `_update_pickup_hint()`，`scanner_display.gd` 里是 `set_pickup_hint(active, distance, direction)` / `_update_bulb` / `_apply_bulb`；新可拾取物只要进 `computer_pickup` 组并实现 `is_pickup_hint_active() -> bool` 即可复用。拾取提示同时有三处演出：① 小屏第四行 `PICKUP:`：没有目标时显示 `PICKUP: —`，有目标时显示相对玩家视角的水平方向词 + 距离（一位小数，单位 M），例如 `PICKUP: AHEAD 2.8M`、`RIGHT` / `LEFT` / `BEHIND`（±45° 内为 AHEAD、±135° 外为 BEHIND，其余按左右分）；四方位词是因为 VT323 没有箭头字形；文字实时更新，若正在逐字显示则改目标字符串避免闪烁。② 半球雷达上新增一个暖金色方向亮点（着色器 `pickup_active` / `pickup_angle` / `pickup_radius` / `pickup_strength` 四个 uniform）：在球面局部坐标里 `+x` 是屏幕右、`+z` 是屏幕下（玩家背后），所以 `(右, 前)` 方向映射为 `angle = atan2(-前, 右)`；亮点半径随距离从 0.32（近）线性增大到 0.58（≥6 m 封顶），亮度和天线灯泡同节奏（亮度系数 0.38 + 0.62 × 灯泡亮度，熄灭间隙也保留底亮），核心 + 光晕 + 呼吸环，四个方向都不会被护笼/边缘挡住；CRITICAL 时随雷达整体转红。③ `held_scanner._view_horizontal_axes()` 从主相机取水平右/前轴（俯仰不影响方向，相机无效时退回玩家朝向）算出方向传给扫描仪。
- **Part b 的分块与"碎裂"预留**：北墙 `Wall 5`、东墙 `Wall 6`、西侧封头 `Wall 1 Header 2`、地面 `Floor 2`、天花板 `Ceiling 2` 目前都拆成若干**齐平的盒形块**（4 / 4 / 3 / 4 / 4 块），材质沿用原来的灰泥 / 瓷砖，视觉和碰撞都和不分块时一样（碰撞始终是原来的整块盒子）。另外 `tools/gen_wall_shards.gd` 可以把这些面重新切成不规则多边形碎块（三角形到七边形），做真正的"碎裂"效果；但那套 `ArrayMesh` 碎块在同一套灯光下会明显偏暗（法线、侧壁、切线都排查过），所以现阶段先不启用，网格文件也已清理，需要时改 `GAP` / `DEPTH_JITTER` / `BUILD_SIDES` 重新生成即可。
- **Part b 的失重分解**：`Observation Room Part b` 下挂 `Room Decompose`（`script/room_decompose.gd`）。玩家在 Part b 的 AABB 内连续待满 **5 秒**后，墙块、地面、天花板、家具、散落器械、顶灯（灯板和光源一起）、手术灯、地板污渍共 58 个物体会一起缓缓漂开——速度很慢（约 0.5–1.5 cm/s，4 秒内缓入满速）；先纯平移、等拉开约 0.25 m 之后才开始极缓慢的自转（0.02 rad/s、上限约 14°），看起来是"慢慢散架"而不是"炸开"。漂移方向只取**没有其他场景的一侧**（东 +X、北 +Z、上下），水平分量强制 ≥ 0，靠近共用墙（西/南）的分块只向上漂，所以共用墙不会被碰穿；家具碰撞还挂在 `LabCollision` 下，脚本给对应形状施加与家具**完全相同**的位移（含分离修正）。每帧最多 16 轮 AABB 分离迭代并留 1.2 cm 间隙，58 个物体两两不重叠（实测 0 对穿插；自转在拉开距离后才开始，实测 5 秒时转角 0°、60 秒时约 17°，全程 0 对穿插）。分离修正带指数衰减（`exp(-1.6*delta)`），不会越积越多导致物体越漂越快。地板也参与漂移，所以玩家站久了会跟着掉下去——需要的话可以把地板排除。
- **扫描仪的 CRITICAL 反应**：`held_scanner.gd` 里对任何 `STATUS = CRITICAL` 的房间计时，待满 **5 秒**后调用 `scanner_display.gd` 的 `set_critical(true)`：半球雷达扫描线在 2.5 秒内渐变加速到 **20 倍**，雷达罩（着色器 `critical` 参数）、矩形屏和全部文字转红；屏幕底色会压暗（albedo≈0.11/0.012/0.012、自发光只留 0.35），文字按「位置 / 状态 / 异常数量」用三档更亮的红（`RED_BRIGHT / RED_MID / RED_DIM`，第四行 PICKUP 随第三行用 `RED_DIM`），保证在红色屏幕上仍可辨认。离开房间或房间状态变成非 CRITICAL 后自动恢复绿色。CRITICAL 的加速/恢复过程独占雷达速度倍率，不再与换房间的扫描加速（scan_mult）相乘（否则变红后进出会叠成 20×10 的异常加速）；正常绿色状态下的换房间扫描仍按 1→10→1 倍。如果这个房间的失重分解已经开始过（`Room Decompose.has_fractured()` 为真，例如 Part b 的墙面已经裂开），离开后再回来不再等 5 秒：一进门就 `set_critical(true)`，直接开始加速、颜色仍按 2.5 秒的 ramp 逐渐变红；未裂开的 CRITICAL 房间照旧要待满 5 秒。
- **房间信息**：`Initial Room` / `Corridor 1` / `Storage Room` / `Observation Room Part a` / `Observation Room Part b` / `Stairwell` 都挂 `script/room_info.gd`（观测室拆成两间登记：Part a 是 `SAFE`/0，Part b 是 `CRITICAL`，异常数量用自定义文字 `NOT APPLICABLE`，扫描仪上放不下时显示 `N/A`），导出 `LOCATION`（留空时用 Node3D 名字）、`STATUS`（默认 `SAFE`）、`NO. OF ANOMALIES`（默认 0）；同等级的 Node3D 新房间也挂同一个脚本即可。脚本会在 `_ready` 时根据房间内的网格算出 AABB 并**向内收 10 cm**（网格包围盒会把墙体也算进去，不收的话站在 Part b 靠走廊一侧会被判成走廊）；判定是**三级**的：① 先找**三维包含**（x/z 在范围内、y 也在这一层的高度范围内，带 0.25 m 余量）里体积最小的房间——以后做一上一下叠放的房间时，站在下层不会被判成上层；② 没有三维包含时，退回**同一列里垂直最近**的房间：地板漂走后玩家掉到房间高度以下、或者贴着墙站，仍然算在原来那间；③ 连同一列都没有才退回水平和距离最近的房间。扫描仪每 0.2 秒就用 `find_for_point(玩家位置)` 走这套判定。两条补充规则：① 被关掉的房间（`visible == false`，比如没启用的走廊/楼梯间）直接不参与判定——模型虽然藏了，节点还在树里，按坐标照样能把自己算成最近的房间，站在走廊尽头贴着墙会被误报成 STAIRWELL；② 房间可以导出 `bounds_min` / `bounds_max` 手动指定水平范围，覆盖自动包围盒：楼梯间门后的壁龛其实在走廊天花板上方，自动包围盒会把 z 33.4~33.95 这段走廊也算进楼梯间，所以楼梯间显式写成 `(-2.4, 0, 34)`~`(2.4, 6, 40.45)`。
- **第一人称控制器**：`Character`（`CharacterBody3D`）+ 胶囊碰撞体 + `script/player.gd`，相机位于 1.6 m 眼高；走路时镜头轻微上下/左右晃动，幅度由 ACCESSIBILITY 的 CAMERA SWAY 控制
- **凳子**：`Stool`（紧贴桌前，凳沿与桌沿相距 10 cm，人挤不过去）——凳面用桌面木纹材质、凳腿用桌腿材质，无靠背；按 `E` 平滑坐下，坐着时只能转视角（仍可对别的东西按 `E`），按 `Shift` 平滑起身；坐下后对准电脑屏幕按 `E` 进入屏幕过场
- **交互焦点**：`HUD/UIRoot/Crosshair`（`CanvasLayer` + 自绘 `Control`），默认 `FOCUS` 档**平时完全不显示**；视线落到可交互物上时，标记才在物体表面浮出（小圆点 + 细环，带淡入和跟随），提示文字贴在标记旁边
- **交互瞄准**：以视线中心为轴、默认 ±2.2° 的小圆锥（5×5 采样、2.5 m），取最靠近中心的可交互物，并带 0.15 秒粘滞；不用把中心精确压在把手上，稍微偏一点也能选中。参数在 `Character` 节点 Inspector 的「交互瞄准」分组
- **交互**：焦点物体按 `E` 触发；提示会显示当前绑定的键和物体自己的动词（`[E] Open` / `[E] Turn on` / `[E] Sit down`）
  - 顶灯：按门边墙上的按钮 `Initial Room/Wall1 Right/Top Light Switch`（开局**默认亮着**）
  - 台灯：直接对着台灯按 `E`（开局**默认熄灭**）
  - 灯的默认状态直接由场景里 `Light3D` 的 `visible` 决定，开关在 `_ready()` 时按它同步自发光灯片和按键位置
- **环境**：`WorldEnvironment`（Filmic 色调映射、微弱冷色环境光、SSAO、辉光），见 `environment/room_env.tres`

> 说明：角色**没有可见的身体模型**——相机位于胶囊体内部，第一人称下本来就看不到自己，只有投影会落在地上。交互已经能用，但还没有真正的解谜目标；黑屏之后的内容也还没接上。

</details>

## 操作方式

| 输入 | 行为 |
| --- | --- |
| `W` / `A` / `S` / `D` | 前 / 左 / 后 / 右移动（默认 4 m/s） |
| `空格` | 跳跃（0.5 m） |
| `Shift`（按住） | 蹲下：胶囊 1.8 → 1.15 m，眼高 1.6 → 0.95 m，移速降到 45%（设置里可改成 TOGGLE） |
| `E`（对准凳子） | 坐下：0.4 秒补间挪到座位，视点降到座面以上 0.65 m，只能转视角不能移动 |
| `Shift`（坐着时） | 起身，**不需要对准凳子**；坐上后屏幕下方会弹出 5 秒的字幕提示 `Press [shift] to stand up`，这一次按键不会触发蹲下 |
| 移动鼠标 | 转动视角（左右转身体，上下只转相机，俯仰限制 ±89°） |
| `ESC` | 打开/关闭暂停菜单（`RESUME / SETTING / EXIT`）；转场黑幕期间只释放鼠标 |
| 鼠标左键 | 在游戏里重新捕获鼠标 |
| `E` | 与视线焦点的物体交互（门把手、门边的电灯按钮、台灯本身、凳子） |
| 坐着并对准电脑屏幕按 `E` | 进入电脑界面：相机推近 → 屏幕里切换成 2D 雪花/CRT；站着时电脑不可交互 |
| `E`（对准扫描仪） | 拾取扫描仪：桌面模型消失，右下角出现手持视图并放入物品栏 1 号位；手持时其他交互不受影响 |
| `1`…`9`（主键盘 / 小键盘） | 手持物品栏对应槽位的物品（按拿起的先后顺序排号）；没有那个槽位就忽略 |
| `0` | 空手：右下角不显示任何手持物品（物品仍留在物品栏里） |
| 贴近屏幕后按住 `CROUCH` 绑定（默认 `Shift`） | 原地倒放：CRT 断电 → 雪花回来 → 相机退回坐姿 → 起身 |

默认没有常驻准星：平时屏幕上只有场景，视线落到可交互物上时才会在物体表面浮出焦点标记和 `[E] 动词` 提示。标记的形状、淡入淡出和跟随手感由 `script/crosshair.gd` 的导出参数控制；瞄准容差、粘滞时间和判定距离在 `Character` 节点的「交互瞄准」分组里。

`SETTING → CONTROLS → CROSSHAIR` 有三档，切换即时生效：

- `FOCUS`（默认）：没有中心准星，只在物体上出标记
- `DOT`：FOCUS + 没有焦点时在屏幕中心留一个小而清晰的白点，并轻微呼吸（给需要中心参考点、但不想要十字的玩家；呼吸是为了不被误认成屏幕上的灰）
- `CROSS`：原来的十字准星——固定在屏幕中心，指到可交互物时变金色并张开，提示回到屏幕正下方

### 给新物体加交互

不需要继承任何基类：只要一个 `CollisionObject3D` 实现了 `interact(user)` 方法，就会被视线锥识别。

1. 在目标物体旁建一个 `StaticBody3D`，加 `CollisionShape3D`，碰撞层设为 **2（interactable）**、mask 设为 0 —— 玩家撞不到它，但视线锥看得到
2. 挂一个脚本，实现 `func interact(user: Node3D) -> void:`
3. 想给提示加动词，再实现 `func interact_prompt() -> String:`（例如 `"Open"`），HUD 会拼成 `[E] Open`；按键文字自动取设置里实际绑定的键，不写死 `E`
4. 焦点标记的位置和提示文字由 `player.gd` 的 `_update_focus()` 发出，视觉在 `crosshair.gd` 和 `hud.gd` 里调
5. 可拾取进物品栏的物品：拾取点里调 `get_tree().get_first_node_in_group("inventory").acquire("物品 id")`，物品脚本里用 `Inventory.is_held("物品 id")` 决定是否表现为「拿在手上」（右下角可见 / 有碰撞 / 能交互），并往 `inventory_bar.gd` 的 `ICONS` 里加一张缩略图

### 场景节点引用约定

跨父级的场景节点（`Screen`、`Static Noise`、`LampSwitch`、`Top Light Switch`、`HandleHit`、`Stool`、`PauseMenu` 等）不要写 `Initial Room/Desk/...` 这种父路径。统一在 `script/scene_nodes.gd` 里加名字常量，用按名字的查找：

```gdscript
const SceneNodes := preload("res://script/scene_nodes.gd")
var screen := SceneNodes.find(world, SceneNodes.SCREEN) as MeshInstance3D
```

查找是递归的；找不到或出现同名节点会 `push_warning`，不会再静默失效。脚本自己的子节点仍然用 `$Child`。

### 网格尺寸约定

所有 `MeshInstance3D` 的尺寸都写在 `PrimitiveMesh` 自己的 `size`（盒/棱柱）或 `top_radius`/`bottom_radius`/`height`（圆柱）上，节点的 `transform` 只放**位置和旋转**，`scale` 保持 `1:1:1`。原因：改了 `scale` 的节点在检视器里调 `size` 不会有任何反应，人工改尺寸时会以为没生效。

唯一留 `scale` 的两类情况：① `Initial Room/Desk/Computer` 这类**实例化的外部模型**（缩放整棵子树，改不到源场景内部）；② `Floor Stain 8/9` 这种**椭圆水渍**（`CylinderMesh` 只有单个 `radius`，表达不了 XZ 两个半径）。新增几何请按同样规则写。


按键映射定义在项目设置的 `input/` 段，可在 `项目 → 项目设置 → 输入映射` 中改键或加重绑定（比如手柄）。

## 目录结构

```
escape-02/
├── project.godot          # 项目配置（渲染后端、物理引擎、ETC2/ASTC 导入）
├── export_presets.cfg     # macOS / Windows / Linux 导出预设
├── docs/                  # GitHub Pages 项目介绍网站（纯静态）
├── Scenes/
│   ├── menu.tscn          # 主菜单（项目启动场景）
│   ├── main.tscn          # 游戏场景：房间 / 书桌 / 电脑 / 灯 / 凳子
│   ├── pause_menu.tscn    # 暂停菜单（CanvasLayer）
│   ├── screen_void.tscn   # 显示器屏幕里的 2D 内容（SubViewport）
│   └── escape01_room.tscn # 彩蛋房间（由 escape-01 导入，已补 18 个碰撞体）
├── script/
│   ├── player.gd          # 第一人称控制器：移动、跳跃、蹲/坐、坠落、视线锥交互
│   ├── hud.gd             # HUD：交互反馈、[E] 提示、字幕
│   ├── crosshair.gd       # 交互反馈：FOCUS/DOT 的焦点标记 + 原来的 CROSS 准星
│   ├── lamp_switch.gd     # 开关灯：Light3D、自发光灯片、按键缩进、音效
│   ├── door.gd            # 门把手交互：先转把手，再推开门
│   ├── sit_spot.gd        # 凳子：按 E 坐下
│   ├── computer_interact.gd # 坐着时电脑的 E 交互碰撞 → 开始进入屏幕
│   ├── scanner_display.gd # 扫描仪小屏四行信息（LOCATION/STATUS/ANOMALIES/PICKUP，自动换行 / 数字或 N/A）+ 雷达扫掠整圈信号
│   ├── room_info.gd       # 房间元信息：LOCATION / STATUS / ANOMALIES + AABB 定位
│   ├── scanner_pickup.gd  # 扫描仪拾取：隐藏桌面模型并显示手持视图
│   ├── held_scanner.gd    # 屏幕右下角手持扫描仪（独立 SubViewport）+ 拾取提示 + 雷达整圈“嘀嗒”声
│   ├── data_store.gd      # 电脑「已吸收数据」存储：data_id 列表 + 存档
│   ├── inventory.gd       # 物品栏逻辑：槽位顺序 + 当前手持格 + 存档
│   ├── inventory_bar.gd   # 物品栏 HUD：贴着屏幕左缘的无框单色荧光剪影 + VT323 编号 + 手持提亮（共用镜头滤镜）
│   ├── screen_trance.gd   # 坐姿 + 对准电脑按 E → 推镜 / SubViewport / 原地返回
│   ├── scene_nodes.gd     # 场景节点名常量 + 按名字查找（不写父路径）
│   ├── screen_void.gd     # 屏幕里的 2D 雪花/CRT（1152×836 画布）
│   ├── facility_ui.gd     # FACILITY CONTROL 主页面：时间/日期、卡片悬停和打开
│   ├── terminal_scroll_bar.gd # EXECUTABLES 折叠模式自绘滚动条：滑块/箭头/整行吸附与底部提示
│   ├── terminal_pager.gd  # EXECUTABLES 展开模式底部分页页脚：< 当前页/总页数 > 与前后翻页箭头
│   ├── exe_status_menu.gd # EXECUTABLES 行：三角 / SYNC 详情菜单（主列表与详情页复用）
│   ├── bordered_hover_button.gd # 圆角边框按钮：悬停/选中自动反色
│   ├── folder_card.gd     # 圆角文件夹卡片：悬停反色
│   ├── folder_icon.gd     # 主页面上的线框文件夹图标
│   ├── menu.gd            # 主菜单：3D 背景 + START/CONTINUE/SETTING/EXIT
│   ├── pause_menu.gd      # 暂停菜单：RESUME / SETTING / EXIT
│   ├── save_game.gd       # autoload SaveGame：单存档读写
│   ├── screen_fade.gd     # autoload：睁眼式全屏转场
│   ├── game_settings.gd   # autoload Settings：音频/显示/控制/辅助/键位
│   ├── crt_flicker.gd     # 显示器闪烁：只驱动屏幕着色器亮度（可选带一盏灯）
│   ├── pedestal.gd        # 彩蛋房间展台：说完旁白后升起
│   ├── easter_button.gd   # 彩蛋按钮：按 E 送回主场景
│   └── wire.gd            # @tool：把 Path3D 曲线生成为管状网格
├── tools/
│   └── process_voice.sh   # 旁白批处理：降调 / 滤波 / 回声 / 响度归一
├── fonts/
│   ├── ShareTechMono-Regular.ttf # 全平台菜单字体（OFL）
│   ├── Caveat-Bold.ttf    # Don't Open 告示牌用字体（OFL）
│   ├── SourceSans3-VariableFont_wght.ttf # Storage Room 门牌文字（OFL）
│   ├── VT323-Regular.ttf  # FACILITY CONTROL 页面字体（OFL）
│   ├── OFL-ShareTechMono.txt # Share Tech Mono 许可见
│   ├── OFL-Caveat.txt     # Caveat 许可见
│   ├── OFL-SourceSans3.txt # Source Sans 3 许可见
│   └── OFL-VT323.txt      # VT323 的许可见
├── environment/
│   └── room_env.tres      # 环境资源：环境光、色调映射、SSAO、辉光
├── shaders/
│   ├── data_absorb.gdshader # U 盘数据化吸收：像素格解离 + 断口发光
│   ├── acrylic_holder.gdshader # 亚克力告示夹前盖：边缘淡蓝白反光 + 轻微高光
│   ├── iris_fade.gdshader # 转场用：从中心张开的椭圆黑幕
│   ├── crt_static.gdshader # 显示器雪花屏
│   ├── camera_filter.gdshader # 轻量镜头覆盖层：暗角 / 静态颗粒 / 去饱和
│   ├── snow_2d.gdshader   # 屏幕内部用的 2D 雪花
│   ├── void_crt.gdshader  # 屏幕内部的 CRT：荧光屏 / 扫描线 / 球面弯曲
│   └── screen_ui.gdshader # 把 SubViewport 贴到 3D 显示器屏幕
├── audio/voice/
│   ├── fall_01.mp3        # 第 1 次坠落的旁白
│   ├── fall_01.json       # 对应字幕时间轴
│   ├── fall_02.mp3        # 第 2 次坠落的旁白
│   ├── fall_02.json       # 对应字幕时间轴
│   ├── easter_01.mp3      # 彩蛋房间里的吐槽
│   └── easter_01.json     # 对应字幕时间轴
├── audio/sfx/
│   ├── switch_on.mp3      # 灯亮音效（CC0，已剪掉开头空白）
│   ├── switch_off.mp3     # 灯灭音效（CC0，已剪掉开头空白）
│   ├── door_knob.mp3      # 门把手音效（自录，已剪掉开头 1.26 秒空白）
│   ├── scanner_tick.wav   # 手持扫描仪雷达整圈的「嘀嗒」声（CC0 unfa 雷达音效，截取开头 68 ms 并 0.60× 降调）
│   └── tv_static.wav      # 显示器雪花底噪（6 秒无缝循环，取原素材中段）
├── texture/
│   ├── computer/          # 电脑外壳的米色粗塑料（albedo / normal / roughness）
│   ├── notice/            # 门旁告示：泛黄打印纸（Initial Room / Storage Room / Observation Room Part A / Part B 正面与背面）、亚克力前盖/背板/护轨/紧固件材质与贴图
│   ├── door/              # 告示牌文字贴图 + Storage Room / Observation Room 铁皮门牌贴图
│   ├── floor/             # 花岗岩地砖 / 白色方形瓷砖 PBR 贴图 + granite_floor.tres / white_square_tiles.tres
│   ├── wall/              # 白色灰泥 / 米色抹灰 PBR 贴图 + stucco_wall.tres / stucco_ceiling.tres / plastered_wall_02.tres
│   ├── ceiling/           # 天花板 PBR 贴图
│   ├── table/             # 木纹桌面 PBR 贴图
│   ├── concrete_floor_1k/ # 混凝土地面（含位移贴图）
│   ├── concrete_floor_worn_001_1k/
│   └── *.tres             # StandardMaterial3D 材质资源
└── icon.svg
```

## 核心脚本：`script/wire.gd`

场景里所有的电线、电源线都由这一个脚本生成，思路是"给定一条曲线，输出一根管子"：

- 标注 `@tool`，在编辑器内即可实时预览，无需运行游戏
- 沿 `Path3D` 的贝塞尔曲线等距采样（`rings` 段），每段按圆周切分（`sides` 边）生成顶点环
- 用切线 × 向上向量的正交基构建截面，并对切线近似垂直向上的情况做了退化处理
- 通过 `SurfaceTool` 提交三角面，支持在 Inspector 中调整 `radius` / `rings` / `sides`
- 改动曲线后点击 **Refresh Wire** 按钮重新生成网格

扩展用法：任意场景中新建 `Path3D` → 挂上该脚本 → 调整曲线控制点即可。

## 运行方式

不想自己开引擎的话，可以直接到 [Releases](https://github.com/ChenYue321/escape-02/releases) 下载 macOS / Windows / Linux（x86_64 与 arm64）demo 包。

1. 安装 **Godot 4.7**（标准版即可，无需 .NET 版本）
2. 在项目管理器中导入本仓库根目录的 `project.godot`
3. 首次打开时等待资源导入（`texture/` 约 25MB，会同时生成 S3TC 与 ETC2/ASTC 版本）
4. 按 `F5` 运行，或 `F6` 仅运行当前场景

`.godot/` 为引擎生成的导入缓存，已被 `.gitignore` 排除，无需提交。

## 已知限制

- 还没有完整的解谜链路：门、灯、凳子和屏幕过场之外，暂时没有可推进的目标
- 黑屏之后的新内容还没做；现在按住 `Shift` 可以倒放回房间
- 没有拾取、背包、门锁等系统
- 场景以基础几何体 + 少量程序化网格拼装，尚无自建模型
- 主要在 macOS 上开发；macOS 与 Linux arm64 已实机验证，Windows 与 Linux x86_64 还没有在对应系统上跑过
- 只做了键鼠，没有手柄支持

## Roadmap（想到哪做到哪）

- [x] 第一人称控制 + 碰撞体
- [x] 射线交互系统（灯、门、凳子）
- [x] 暂停菜单 + 单存档 + CONTINUE
- [x] 屏幕过场 / 屏幕内部 2D
- [x] 环境音效与旁白（开关、门、雪花底噪、坠落语音）
- [ ] 黑屏之后的内容
- [ ] 至少一条完整的解谜链路
- [ ] 氛围音乐
- [ ] 体积雾 / 更细的光照调优
- [ ] Windows / Linux x86_64 实机验证 / 手柄支持

## 人声处理约定

所有旁白/人声统一走 `tools/process_voice.sh`，现在是"老式座机听筒里的旁白"：

1. 降调 1.5 个半音（速度不变）——让录音不那么"像自己"
2. 340 Hz 高通 + 3.2 kHz 低通——老式电话的窄频带，去掉低频和齿音
3. 1.6 kHz +6 dB、2.5 kHz +3 dB——电话听筒的中频鼻音/箱声
4. 4:1 压缩 + tanh 软削波——像听筒被推得很响，带一点轻微失真
5. 削波后再收一次 330 Hz–3.1 kHz——不要带外高频
6. 单条 12 ms、5% 的极短反射——一点点听筒腔体感，不是房间混响
7. 很轻的 pink noise 线路底噪
8. 响度归一到 **-25 LUFS / 峰值 -3 dB**
9. 112 kbps 单声道 48 kHz MP3 输出（Godot 不认 `.m4a`）

```bash
tools/process_voice.sh ~/Downloads/某句台词.m4a audio/voice/xxx.mp3
```

脚本里的 `PITCH`、`TARGET_LUFS`、`HIGHPASS` / `LOWPASS`、`PHONE_PEAK_GAIN`、`ECHO_DECAY` 都可以直接改；`fall_01` / `fall_02` / `easter_01` 已经按这条链从原始 m4a 重新处理过。

## 音频混音约定

`Settings` 启动时在运行时创建 `Voice` / `SFX` / `Ambience` 三条总线（全部发送到 `Master`），并在 Master 上幂等挂一个 `AudioEffectHardLimiter`（ceiling -1 dBFS、pre_gain 0 dB、release 0.1 s）。它只负责削掉超过 -1 dBFS 的峰值，**不参与下面的相对平衡**。四条音量滑条分别控制这四条总线。素材本身不重编码，统一按「类别 → 典型距离目标」用播放器 / 总线增益定标：

| 类别 | 声音 | 总线 | 增益 | 典型位置（换算或实测） |
|---|---|---|---|---|
| 持续底噪 | 显示器 `Static Noise`（`tv_static.wav`，RMS -34.7 dBFS / peak -21.9 dBFS） | Ambience | +5 dB | 正前方 1 m RMS ≈ **-31.2 dBFS**，1.5 m ≈ -35.5，2 m ≈ -39.0；`unit_size` 1 m、`max_distance` 6.43 m 内线性淡出 |
| 瞬态交互 | 门 `door_knob.mp3`（attack peak -3.3 dBFS） | SFX | 默认 **-11 dB** | 1 m 峰值 ≈ -11.7 dBFS，1.5 m ≈ -11.9，2 m ≈ -12.2；1.5 m 处主脉冲 RMS ≈ -28.3 dBFS，短促不糊场 |
| 瞬态交互 | 墙面 / 台灯开关 `switch_on/off.mp3`（peak +0.3 / -0.5 dBFS） | SFX | 默认 **-14 dB** | 1.5 m 峰值 ≈ -11.5 / -12.3 dBFS，和门同一档 |
| 瞬态交互 | 彩蛋大红按钮（复用 `switch_on.mp3`，pitch 0.75） | SFX | `press_volume_db = -14 dB` | 1.5 m 峰值约 **-12 dBFS** |
| 稀疏提示 | 扫描仪雷达嘀嗒 `scanner_tick.wav`（RMS -14.5 dBFS / peak -4.1 dBFS） | SFX | **-11 dB** | 2D 播放，常速峰值 ≈ **-15.1 dBFS**；约 7.4 s 一声，加速时更密但不抢戏 |
| 旁白 | `Character/FallVoice`（`fall_01` / `fall_02` / `easter_01`，处理后约 -25 LUFS、峰值 -3 dBFS） | Voice | **+9 dB** | 约 **-15.9 ~ -16.6 LUFS**（贴近 -16 LUFS）；部分句子瞬态峰值超过 0 dBFS，由 Master limiter 削到 -1 dBFS |

关于 3D 衰减：门、开关、彩蛋按钮都是 `AudioStreamPlayer3D` 的默认 `unit_size = 10 m`、`max_db = +3 dB`（**不是 1 m**），所以近距离反而会被抬到约 +2 dB，再在各自 `max_distance`（门 20 m / 开关 18 m / 彩蛋按钮 10 m）内线性淡出。上表已按 Godot 4.7 的实际公式计入：`gain_db = min(20·log10(unit_size / dist), max_db)`，若 `max_distance > 0` 再加 `20·log10(max(0, 1 - dist / max_distance))`。

验收记录（2026-12-17 实机）：Master 上只有 1 个 `AudioEffectHardLimiter`（ceiling -1.0 dBFS / pre_gain 0.0 / release 0.1），重复调用 `_ensure_buses()` 不会叠加；`Static Noise` 运行时 `bus=Ambience`、`volume_db=5`、`unit_size=1`、`max_distance=6.43`、`playing=true`；`FallVoice` 为 `bus=Voice`、`volume_db=9`；主场景 5 扇门的 `HandleHit` 都是 `sound_volume_db=-11`，4 个开关都是 `-14`；彩蛋按钮 `PressSound` 运行时 `bus=SFX`、`volume_db=-14`、`unit_size=10`、`max_distance=10`、`pitch=0.75`。用幅度 1.0 的 1 kHz 正弦以 +9 dB 灌入 Master，限幅后输出峰值 **-0.9999 dBFS**（max |x| = 0.89126），超过 -1 dB 的样本数为 0。测试前备份存档 / 设置，测试后还原并核对哈希一致。

## 素材说明

`texture/` 下的 PBR 贴图取自公开素材库（ambientCG / Poly Haven 系列命名格式），主体为 CC0 授权。由于本仓库为公开仓库，**如需再分发或商用，请自行核对其原始授权条款**；`texture/*.tres` 材质与场景文件均为本项目原创。

`fonts/ShareTechMono-Regular.ttf` 为 Share Tech Mono 字体，`fonts/Caveat-Bold.ttf` 为 Caveat 字体，`fonts/SourceSans3-VariableFont_wght.ttf` 为 Source Sans 3 字体，`fonts/VT323-Regular.ttf` 为 VT323 字体，均遵循 SIL Open Font License 1.1；完整许可见 `fonts/OFL-ShareTechMono.txt`、`fonts/OFL-Caveat.txt`、`fonts/OFL-SourceSans3.txt` 和 `fonts/OFL-VT323.txt`。

## License

代码以 [MIT License](LICENSE) 开源，随便用，不必打招呼。

需要说明的是，MIT 只覆盖本仓库中的原创部分（脚本、场景、材质资源等）；`texture/` 下的第三方贴图与 `fonts/` 下的 Share Tech Mono、Caveat、Source Sans 3、VT323 仍遵循其原始授权条款，不在 MIT 覆盖范围内。

---

*这是一个个人兴趣项目，代码与结构会持续变动，不保证稳定性。*
