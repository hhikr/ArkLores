# 证据板（Evidence Board）设计文档

> 面向《明日方舟》与《明日方舟：终末地》考据读者的**可溯源推理画布与可播放推演演示系统**。
> 本文约定证据板的视觉规范、Manim 启发的可播放推演引擎、移动端手势交互、分镜数据模型，以及与 ArkLores 现有模块（阅读器、书签、泰拉年表、剧情问答 Agent、剧情美术包、补充资料）的集成方案。

## 1. 定位与核心理念

证据板不是通用思维导图，而是围绕“**原文出处 → 证据关联 → 假说验证 → 动态讲解**”构建的剧情考据工作台：

1. **每条证据可溯源**：画布上的引文、人物、CG、年表节点均绑定稳定引用（`LibraryRef` 与行号/片段），随时一键跳回原剧情高亮处，不脱离文本空谈推论。
2. **静态关系图 × 动态推演片**：考据不仅用于自己整理，也用于向同好讲清思路。证据板原生支持将拓扑关系编排为分镜步骤，以 Manim 风格的渐进动画播放，支持单步讲解、自动播放与纯净录屏。
3. **与既有模块形成闭环**：阅读器与书签负责“采证”，证据板负责“编排与推演”，泰拉年表负责“时序校验”，问答 Agent 负责“一键生成初稿与反向查证”，我的资料与轻量 JSON 包负责“沉淀与分享”。

---

## 2. 视觉设计：方舟关系图谱 × ArkLores 工业风

整体视觉融合《明日方舟》游戏内“关系图谱”的六边形簇与工业铭牌语言，以及 ArkLores 0.17 起确立的纸墨工业风体系（见 `docs/DESIGN.md`），并严格遵守全部守卫测试约束（`test/guards/design_rules_test.dart`、`square_shapes_test.dart`、`floating_docks_test.dart`）。

### 2.1 三级缩放视图（LOD）

画布按缩放比例平滑切换信息密度，避免节点一多就变成难以辨认的密麻蛛网：

| 层级 | 缩放范围 | 视觉呈现 | 信息重点 |
| --- | --- | --- | --- |
| **LOD 0（远景簇视图）** | `scale < 0.55` | 六边形网格簇（Hex Cluster）：`1.5 px` 锐利外轮廓折线、低密度点阵底纹（dot-grid fill）、低不透明度单色几何阵营/专题水印、高对比黑底工业铭牌（粗体中文名 `heading()` + 宽体大写英文副标 `label()` / 装饰 `eyebrow()` + `*UPDATED` 或证据计数角标 `field()`） | 阵营/专题划分、跨簇主干连线、更新状态 |
| **LOD 1（中景证据视图）** | `0.55 ≤ scale < 1.35` | 吸附于六边形格心的直角/切角方形节点卡（可交互卡右下切角 `CutBorder`，参考 `8 px` 切角）：顶栏为编号/时间索引条（`IndexTag`），主体区为立绘/CG/引文摘要/`???` 剪影，底栏为实体墨色铭牌（粗体中文名 + 宽体英文副标） | 证据内容、人物/CG 识别、因果与矛盾连线 |
| **LOD 2（近景检视视图）** | `scale ≥ 1.35` 或单卡聚焦 | 在 LOD 1 基础上展开完整引文片段（`readingStyle()`）、精确出处行号（`story_id:L120-L128`）、关联泰拉年份与快捷动作条（回原文 / 看立绘 / 问 AI） | 细节核对与逐句考据 |

**游戏内关系图谱视觉参考（宏观 LOD 0）：**

![宏观层参考：罗德岛、炎、龙门、巴别塔、莱塔尼亚六边形簇与工业铭牌](images/evidence_board_ref_01_macro_rhodes.jpg)
*图 1（宏观层）：六边形外轮廓折线、点阵底纹、阵营几何水印与黑底高对比工业铭牌（粗体中文名 + 宽体大写英文副标 + `*UPDATED` 徽标）。*

![宏观广角参考：多阵营六边形蜂窝领地与区域区分](images/evidence_board_ref_02_macro_factions.jpg)
*图 2（宏观广角）：多阵营六边形蜂窝领地排布与外框/点阵视觉分区。在 ArkLores 中以纸墨主色、唯一强调色与边框/点阵密度编码替代高饱和多色，满足守卫测试约束。*

### 2.2 节点卡片形态

所有节点卡尺寸按六边形网格模数对齐，字号一律 `≥ 12` 逻辑像素（装饰性 `eyebrow` 除外）：

- **原文证据卡（`quote`）**：顶栏显示故事集简名与行号范围（`field()`）；主体为台词引文（左侧 `3 px` `trace` 竖线标出原文引用感），若含说话人则展示说话人名与小型立绘头像区；底栏显示出处章名。
- **人物卡（`character`）**：主体为半身立绘裁切（复用 `PortraitImage`，直角底色面板，底对齐），底栏为高对比墨色铭牌（中文名 + 英文/代号副标）。
- **剧情美术 / CG 卡（`cg`）**：主体为 16:9 场景或 CG 缩略图（复用 `StoryArtImage` / `StoryArtComposite`），顶栏标 `CG` / `SCENE` 编号，底栏显示相册标题或场景名；收口可沿用阅读器 CG 段的斜线纹装饰细节。
- **年表事件卡（`timeline`）**：顶栏以强调色块或墨色标签标出泰拉年份与时期（如 `1098 年 · 7 月`），平行世界事件（`parallel = true`）叠加 `Hatch` 斜线纹边条标注“平行世界”。
- **未证实假说卡（`hypothesis`）**：采用方舟关系图谱的 **`???` 剪影卡**风格——主体铺设 `Hatch` 斜线纹与中心高对比 `???` 标识（`heading(22)`），外框为 `1.5 px` 等距虚线；待验证后可通过 `ReplacementTransform` 原位揭晓为确认的人物卡或结论卡。
- **推论结论卡（`conclusion`）**：主体为考据者总结的论断正文，右侧或顶栏显示判定状态印章：
  - **成立（`verified`）**：墨色实线框（`textPrimary` `1.5 px`）+ 墨色角标。
  - **不成立 / 已证伪（`refuted`）**：强调色块（`accentPrimary` 填底 + `onAccent` 墨字）+ 斜向划除线。
  - **存疑 / 冲突（`disputed`）**：强调色小旗（`kbFlag` 风格）+ 双线边框。

**游戏内关系图谱视觉参考（微观 LOD 1 节点卡与轴向连线）：**

![微观层参考：六边形晶格、方卡节点、??? 灰影卡与轴向直线](images/evidence_board_ref_03_micro_nodes.jpg)
*图 3（微观层）：吸附于六边形晶格的方形节点卡、顶部索引条、底部黑底铭牌、`???` 未证实假说剪影卡，以及沿六边形主轴走线的锐利直线连接。*

### 2.3 连线与轴向几何

游戏内关系图谱的“发光直线”在 ArkLores 中转译为**锐利高对比轴向直线**（不使用模糊发光、投影或渐变，保证性能与工业风一致性）：

- **六边形轴向走线**：连线优先沿六边形三组主轴（0° / 60° / 120°）走直线或单折线，端点精确落在节点卡边界的中点端口，视觉上像精密电路或战术沙盘。
- **五种关系语义（严禁红/绿/琥珀色编码）**：

| 关系类型 | 线型与线宽 | 颜色 Token | 语义说明 |
| --- | --- | --- | --- |
| `supports`（佐证 / 因果） | `1.5 px` 实线 + 实心三角箭头 | `trace`（浅色墨 / 深色方舟蓝） | 原文证据支撑某推论，或事件 A 导致事件 B |
| `timeline`（时间先后） | `1 px` 实线 + 中点年份铭牌 | `textSecondary` | 按泰拉年表或剧情内时间推导的先后关系 |
| `contradicts`（矛盾 / 冲突） | `2 px` 双轨虚线 + 中点强调色块标签（`冲突`） | 线 `textPrimary`，块 `accentPrimary` + `onAccent` | 两处原文说法冲突，或时间线倒置 |
| `identity`（同一人 / 关联马甲） | `1.5 px` 点划线 + 中点实心菱形 | `trace` | 人物异格、化名或“疑似同一人”（可关联 `entry_links` 的 `same_person`） |
| `hypothesis`（待证关联） | `1.5 px` 稀疏虚线 + 空心箭头 | `cardBorder` | 尚无直接原文锤实的推测链路 |

### 2.4 双主题映射与守卫测试合规

| 视觉元素 | 浅色主题（`EndfieldThemeTokens`） | 深色主题（`ArkThemeTokens`） | 规范依据 |
| --- | --- | --- | --- |
| 画布底面 | `#F4F4F2`（`bgPrimary`）+ 极淡墨色六边形点阵 | `#191919`（`bgPrimary`）+ 极淡浅灰六边形点阵 | `DESIGN.md` §1 |
| 卡片面板 | `#FFFFFF`（`cardSurface`）+ `1 px` `#8E8E8A` 框 | `#222222`（`cardSurface`）+ `1 px` `#6E6E6E` 框 | 对比度 ≥ 3:1 |
| 铭牌底条 | `#161616`（`tagBackground`）+ `#FFFFFF` 字 | `#3A3A3A` / `#0D0D0D` 高对比条 + `#EDEDED` 字 | 工业铭牌辨识度 |
| 活跃连线 / 聚焦线 | `#161616`（`trace`，浅色不用黄色画细线） | `#0BA0D0`（`trace` / `accentPrimary`） | `DESIGN.md` §1 |
| 强调填充 / 警示块 | `#F8D439`（`accentPrimary`）+ `#161616`（`onAccent`） | `#0BA0D0`（`accentPrimary`）+ `#0D0D0D`（`onAccent`） | 唯一强调色原则 |
| 删除确认 | `#B3261E`（`danger`，仅用于删除按钮与确认） | `#FF8A7A`（`danger`，仅用于删除） | `design_rules_test.dart` |

**守卫测试硬约束**：整个证据板模块不得使用 `BorderRadius.circular` / `BoxShape.circle` / `ClipOval`、`BoxShadow` / `elevation > 0`、`Colors.red|green|amber|orange`、`CircularProgressIndicator`、`AppBar`、`_rounded`/`_outlined` 图标、回弹曲线（`easeOutBack` / `bounce` / `elastic`）及小于 `12` 的可读字号；所有加载用 `LoadingView` / `BusyMark`，所有按钮用 `AppButton` / `SquareIconButton`，所有弹窗用 `showAppSheet` / `showAppDialog` / `confirmAction`。

---

## 3. 可播放推演引擎（Manim 启发动画系统）

证据板内置一套轻量的声明式动画引擎，将静态的“节点 + 连线”转化为可逐幕播放的动态推演演示。所有动画由单一 `AnimationController` 驱动的确定性时间轴控制，支持随时暂停、单步回退与拖动进度条。

### 3.1 五大核心动效原语

| 动效原语 | 灵感来源 | Flutter 实现机制 | 曲线与时长 | 考据演出用途 |
| --- | --- | --- | --- | --- |
| **`Create`**（路径擦入） | Manim `Create` | `CustomPainter` 中对节点外框、六边形簇边界、轴向连线 `Path` 调用 `computeMetrics()`，按进度 `t ∈ [0, 1]` 执行 `extractPath(0, length * t)` 渐进绘制 | `Motion.mech`（`420–600 ms`） | 画出新出场的证据框、现场连接因果线 |
| **`FocusOn` / `Circumscribe`**（聚光与框选） | Manim `FocusOn` / `Circumscribe` | 非当前幕的节点与连线平滑降透明度至 `0.25`；目标节点/子图外围生成一条临时扫描框 `Path`，沿 `PathMetrics` 顺时针扫过一圈（前缘 `2 px` `trace` 线 + 四角准星短线），扫完收束为选中态 | 淡出 `Motion.ease`（`240 ms`）；框选 `Motion.snap`（`380 ms`） | 突出本幕重点台词，消除其余节点干扰 |
| **`ReplacementTransform`**（揭示与证伪） | Manim `ReplacementTransform` | 同一格位内前后两张卡片通过 `ClipRect` 垂直擦除（快门感）+ 外框尺寸线性插值切换：**揭示模式**将 `???` 剪影卡擦开露出人物立绘/结论卡；**证伪模式**在原卡上叠加 `accentPrimary` `已证伪` 角标并用 `PathMetrics` 擦出一道 `2 px` 斜向划除线 | `Motion.shutter`（`360–480 ms`） | 身份揭晓（“某神秘人 → 真实干员”）、推翻旧假说 |
| **`LaggedStart`**（错峰链式激活） | Manim `LaggedStart` | 对同一步骤内多个节点或连续边，按序号计算错峰区间 `[i * lag, i * lag + span]`（默认 `lag = 90 ms`），依次触发 `Create` 或高亮 | 各子项独立 `Motion.snap` | 多条独立线索同时汇聚指向同一结论、展示时间线连环事件 |
| **`MoveCamera`**（镜头运镜） | Manim `MoveCamera` | 根据当前幕目标节点集合的包围盒（Bounding Box）+ 安全边距计算目标 `(tx, ty, scale)`，对画布 `Matrix4` 执行无回弹 S 曲线插值；末幕支持 **`Overview`（全景拉远）**，自动适配全图包围盒并点亮全部节点与主干链路 | `Motion.ease`（`500–720 ms`） | 从单条线索平滑推拉到另一阵营、结尾全景收束 |

> **减少动态效果降级**：所有原语的时长统一经过 `Motion.of(context, duration)`；当系统开启“减少动态效果”时，各幕直接瞬时切换至目标状态（镜头到位、非焦点降暗、卡片就位），仍保留完整的单步阅读与纯净演示体验。

### 3.2 三种播放模式

1. **手动单步（Manual Step）**：默认演示模式。每幕播完后自动停驻，等待读者点击“下一步”或翻页推进，适合考据者自己复盘或对着屏幕讲解。
2. **自动播放（Auto-Play）**：按每幕 `durationMs` 自动衔接下一幕；若未手设时长，则根据当前幕字幕字数自动估算停留时间（`clamp(1800 + chars * 75, 2000, 7500) ms`）。支持 `0.75× / 1× / 1.5×` 倍速切换与随时暂停。
3. **纯净演示模式（Clean Presentation）**：专为录屏（发 B 站 / 社交媒体）与投屏设计。开启后通过 `BarsAway` 风格平移隐藏顶栏、编辑工具、步进按钮与网格辅助坐标，仅保留：
   - 全屏铺到系统栏下的证据板画布；
   - 底部极简字幕条（黑底高对比工业条，可一键关闭）；
   - 屏幕最底沿一条 `2 px` `trace` 细进度线。
   - 轻点画面中央呼出/收起暂停浮层，双击或按系统返回键退出纯净模式。

### 3.3 零门槛自动编排 vs 轻量分镜微调

- **默认零配置**：用户哪怕从未编辑过分镜，只要画布上有节点与连线，点“播放”即可直接演示。系统实时按以下三种预设策略之一自动生成默认分镜序列（可在播放设置里一键切换）：
  1. **因果拓扑序（默认）**：对有向边执行 Kahn 拓扑排序——先逐组 `Create` 入度为 0 的原文证据节点，再 `LaggedStart` 沿边推进至中间推论与揭示节点（`ReplacementTransform`），最后追加一幕 `Overview` 拉远全景。
  2. **泰拉时间序**：按节点绑定的 `yearFrom` / `TimelineEvent.sort` 从古至今依次 `MoveCamera` + `Create`（无年份节点置于末尾或附着于关联事件之后），适合编年史梳理。
  3. **创建顺序**：严格按考据者添加节点的 `createdAt` 顺序回放“破案过程”。
- **轻量分镜胶片条（Step Filmstrip）**：需要精细控制节奏时，在编辑态点击底部“分镜”按钮，从下往上展开一块与阅读器进度面板同风格的悬浮板，横向排列每幕缩略胶片（编号 + 动作图标 + 节点数）：
  - 长按拖拽调整幕序；
  - 点击某幕即可修改本幕绑定的节点/连线、切换动效预设（`Create` / `FocusOn` / `Reveal` / `Overview`）、勾选或改写自动字幕、调节停留时长；
  - 支持“从当前排布重置分镜”随时回到自动编排。

---

## 4. 移动端手势与人机交互设计（Mobile HCI）

手机屏幕空间有限，传统桌面端白板的“细线拖拽连接 + 自由像素摆放”在单手触屏上极易误触和凌乱。证据板针对移动端做五项专门设计：

### 4.1 六边形网格吸附（Hex Snap）

- 画布底层采用**平顶六边形轴向坐标系（Axial Coordinates `(q, r)`）**。
- 新建或拖动节点时，实时高亮最近的空六边形格位轮廓；松手后以 `Motion.row`（`200 ms`）吸附到位，彻底消除卡片重叠、对不齐与反复微调的痛苦。
- 若将节点拖入某个六边形簇（Cluster）的轮廓范围内，自动归属该簇；拖出则解除归属。
- 缩放超过阈值进入 LOD 0 时，支持整簇拖动，簇内所有节点同步平移其 `(q, r)` 偏移量。

### 4.2 零误触“两点式连线”（Two-Tap Linking）

- 移动端不要求手指从极小的锚点拖出一条线跨屏找目标：
  1. 单击选中源节点 A，底部浮板（`DockScaffold` 风格）切出节点上下文操作：`连线` / `编辑` / `查原文` / `更多`。
  2. 点击 `连线` 进入**连线态**：节点 A 亮起 `trace` 框，其余可连节点亮出切角端口热区，空六边形格位也可点击。
  3. 点击目标节点 B（或点击任意空六边形格位立即新建节点 B 并连线），随即在底部弹出简洁的关系选择条（`佐证` / `时间先后` / `矛盾` / `同一人` / `待证` + 方向反转按钮），点选即完成连接。
- 桌面端或平板外接鼠标时，保留“从节点边缘拖线到目标”的快捷方式，两种方式底层复用同一套建边逻辑。

### 4.3 手势分层与防误触约定

- **单指拖空白处**：平移画布。
- **双指捏合**：以双指中点为锚点缩放画布（`0.25×` 至 `2.0×`）；双指触摸期间自动取消单指节点选中或长按，避免手势冲突（与 `story_art_viewer.dart` 的双指保护思路一致）。
- **单指轻点节点**：选中节点（再次轻点已选中节点打开详情/原文快捷卡）；按压反馈统一走 `PressHold`（`kPressTimeout = 100 ms`，超过 `kTouchSlop` 立即取消按压态）。
- **长按节点（或选中后拖动）**：进入节点位置拖动，触发轻触感反馈并显示六边形吸附预览格。
- **双击空白处**：在“适配全图（Overview）”与“1.0× 标准倍率”之间平滑切换；双击某节点则直接缩放至 LOD 2 聚焦该节点。
- **触控热区**：底部浮板按钮、连线端口、分镜胶片项、播放控制钮热区一律 `≥ 48×48`（`DESIGN.md` §4）。

### 4.4 双视图实时同步（画布 ↔ 大纲 / 年表）

在手机上整理 20 条以上证据时，纯画布难以快速通览全文。顶栏提供 `SegmentedChoice` 一键切换三种视图，共享同一份 Riverpod 状态，零数据拷贝：

1. **画布视图（Canvas）**：六边形关系图谱与 Manim 播放主舞台。
2. **大纲视图（Outline）**：符合 ArkLores 列表规范的细线分隔列表（`PressRow` + `FoldBlock`），按簇分组列出全部节点、引文全文、连出的关系标签与状态印章；支持搜索高亮（`SearchMarks`）、快速增删改、一键调序。
3. **年表视图（Timeline）**：按节点绑定的泰拉年份（`yearFrom` / `TimelineEvent.sort`）纵向展开，直接标出时间线矛盾边与平行世界标记（详见 §6.2）。

### 4.5 播放态手势与“暂停即溯源”

- **三分屏点按区**：在手动单步或暂停态下，轻点画布左侧 30% = 上一幕，右侧 30% = 下一幕，中央 40% = 暂停/继续播放（参考阅读器与电子书直觉）。
- **暂停即溯源（Pause-to-Jump-to-Reader）**：播放中途随时暂停后，直接轻点当前高亮的证据卡，弹出贴卡小面板（复用 `showAnchoredCard`，见 `portrait_preview.dart`），显示完整引文与“跳回原文”按钮；点击后推入 `StoryReaderPage` 并高亮对应行，阅读完毕返回时画布精确停留在刚才暂停的幕数与镜头位置。
- **页面框架**：编辑态使用 `DockScaffold` 风格（顶部精简悬浮条放返回、标题与视图切换，底部几块分开的 `48×48` 悬浮控制板，避开系统手势条），最大化画布可视面积；面板展开时控件不让开。

---

## 5. 数据模型、分镜系统与持久化存储

### 5.1 双库隔离与版本迁移

遵循 `lib/core/userdata/user_data_store.dart` 的架构约定：
- 官方知识库（`arklores_gamedata_zh.db` / `arklores_endfield_zh.db`）保持只读且整文件替换，**永不与用户库 `ATTACH` 或建立外键**。
- 证据板数据全部存入独立用户库 `userdata/arklores_user.db`，通过 `userDataMigrations` 在现有 **v5（`bookmarks` 表）之后追加 v6 迁移步骤**（只追加、不改已发布版本）。
- 所有指向剧情、资料、年表、个人笔记的证据一律存稳定的引用字符串（`LibraryRef` 或扩展前缀）+ 行号/段号 + 原文片段（`snippet`）。知识库更新后，复用 `reanchorLine` 按片段自动重定位行号；若目标已被删除，优雅提示“当前知识库中已找不到该条目”，不崩溃、不丢失用户批注。

### 5.2 SQLite 表结构设计（v6 迁移草案）

```sql
-- 1. 证据板主表
CREATE TABLE evidence_boards (
  id          TEXT PRIMARY KEY,          -- 'eb' + base36 timestamp + serial
  title       TEXT NOT NULL,
  subtitle    TEXT NOT NULL DEFAULT '',  -- 英文/代号副标，用于铭牌
  game_scope  TEXT NOT NULL DEFAULT 'all', -- 'arknights' | 'endfield' | 'all'
  auto_flow   TEXT NOT NULL DEFAULT 'topo', -- 默认分镜策略: 'topo' | 'timeline' | 'created'
  created_at  INTEGER NOT NULL,
  updated_at  INTEGER NOT NULL
);
CREATE INDEX idx_evidence_boards_updated ON evidence_boards(updated_at);

-- 2. 六边形簇（阵营 / 专题分组）
CREATE TABLE evidence_clusters (
  id          TEXT PRIMARY KEY,
  board_id    TEXT NOT NULL,
  title       TEXT NOT NULL,
  subtitle    TEXT NOT NULL DEFAULT '',
  emblem_key  TEXT NOT NULL DEFAULT '',  -- 可选几何水印标识
  style_code  INTEGER NOT NULL DEFAULT 0, -- 边框/点阵密度样式编号（不用红绿）
  sort_order  INTEGER NOT NULL DEFAULT 0,
  updated_at  INTEGER NOT NULL
);
CREATE INDEX idx_evidence_clusters_board ON evidence_clusters(board_id, sort_order);

-- 3. 证据节点
CREATE TABLE evidence_nodes (
  id                TEXT PRIMARY KEY,
  board_id          TEXT NOT NULL,
  cluster_id        TEXT,                 -- 所属簇，可为空
  kind              TEXT NOT NULL,        -- 'quote'|'character'|'cg'|'timeline'|'hypothesis'|'conclusion'
  status            TEXT NOT NULL DEFAULT 'verified', -- 'unverified'|'verified'|'refuted'|'disputed'
  title             TEXT NOT NULL,
  subtitle          TEXT NOT NULL DEFAULT '',
  body              TEXT NOT NULL DEFAULT '', -- 考据批注或结论正文
  -- 溯源引用（均可选，按 kind 填充）
  ref               TEXT NOT NULL DEFAULT '', -- LibraryRef（story:/record:/document:/user:）或 material:/wiki:
  line_start        INTEGER,              -- 0-based 起始行号 / 起始段号
  line_end          INTEGER,              -- 0-based 结束行号 / 结束段号
  speaker           TEXT NOT NULL DEFAULT '',
  snippet           TEXT NOT NULL DEFAULT '', -- 用于 reanchorLine 重定位与离线预览
  -- 美术元信息（只存规范 ID，不存图片二进制）
  portrait_sprite   TEXT NOT NULL DEFAULT '', -- 如 'char_002_amiya_1#5$1'
  art_category      TEXT NOT NULL DEFAULT '', -- 'background'|'illustration'|'item'
  art_image         TEXT NOT NULL DEFAULT '', -- story_art_events.image 规范名
  -- 泰拉年表锚点
  timeline_event_id TEXT NOT NULL DEFAULT '', -- 如 'timeline/<hash>'
  year_from         INTEGER,
  year_to           INTEGER,
  is_parallel       INTEGER NOT NULL DEFAULT 0,
  -- 六边形轴向坐标
  hex_q             INTEGER NOT NULL DEFAULT 0,
  hex_r             INTEGER NOT NULL DEFAULT 0,
  created_at        INTEGER NOT NULL,
  updated_at        INTEGER NOT NULL
);
CREATE INDEX idx_evidence_nodes_board ON evidence_nodes(board_id);
CREATE INDEX idx_evidence_nodes_ref ON evidence_nodes(ref);

-- 4. 证据关系边
CREATE TABLE evidence_edges (
  id           TEXT PRIMARY KEY,
  board_id     TEXT NOT NULL,
  from_node_id TEXT NOT NULL,
  to_node_id   TEXT NOT NULL,
  kind         TEXT NOT NULL DEFAULT 'supports', -- 'supports'|'timeline'|'contradicts'|'identity'|'hypothesis'
  label        TEXT NOT NULL DEFAULT '',
  is_directed  INTEGER NOT NULL DEFAULT 1,
  created_at   INTEGER NOT NULL
);
CREATE INDEX idx_evidence_edges_board ON evidence_edges(board_id);

-- 5. 分镜步骤表（空表时运行时按 evidence_boards.auto_flow 自动生成）
CREATE TABLE evidence_steps (
  id                    TEXT PRIMARY KEY,
  board_id              TEXT NOT NULL,
  seq                   INTEGER NOT NULL, -- 0, 1, 2...
  title                 TEXT NOT NULL DEFAULT '',
  caption               TEXT NOT NULL DEFAULT '', -- 底部字幕文本
  caption_auto          INTEGER NOT NULL DEFAULT 1, -- 1=自动取主节点引文/结论
  focus_node_ids_json   TEXT NOT NULL DEFAULT '[]', -- 本幕高亮/出场的节点 ID 数组
  focus_edge_ids_json   TEXT NOT NULL DEFAULT '[]', -- 本幕绘制/高亮的边 ID 数组
  action_type           TEXT NOT NULL DEFAULT 'create', -- 'create'|'focus'|'reveal'|'refute'|'lagged'|'overview'
  transform_from_id     TEXT,             -- ReplacementTransform 源节点（如 ??? 假说卡）
  transform_to_id       TEXT,             -- ReplacementTransform 目标节点（如确认结论卡）
  camera_mode           TEXT NOT NULL DEFAULT 'auto_fit', -- 'auto_fit'|'overview'|'manual'
  camera_q              REAL,             -- manual 模式下的目标中心坐标
  camera_r              REAL,
  camera_zoom           REAL,
  duration_ms           INTEGER NOT NULL DEFAULT 0, -- 0=按字数自动估算
  lag_ms                INTEGER NOT NULL DEFAULT 90 -- LaggedStart 错峰间隔
);
CREATE INDEX idx_evidence_steps_board ON evidence_steps(board_id, seq);
```

### 5.3 引用格式兼容表

证据节点的 `ref` 字段统一兼容 ArkLores 全站的五类出处格式，并由统一的导航路由器分发打开：

| 引用前缀 | 示例 | 打开目标 |
| --- | --- | --- |
| `story:<story_id>` | `story:obt/main/level_main_14-01_beg.txt` | `StoryReaderPage(storyId:, highlightStart:, highlightEnd:, snippet:)` |
| `record:timeline/<hash>` | `record:timeline/a1b2c3d4` | `TerraTimelinePage(focusEventId: 'timeline/a1b2c3d4')` |
| `record:<id>` | `record:char_002_amiya/profile_1` | `showCitedRecord(context, ref, id)`（含官方梗概跳阅读器） |
| `document:<entityId>/<type>` / `user:<id>` | `user:m1a2b3` | 对应条目页或我的资料阅读页 |
| `material:<docId>@<ver>:<pStart>-<pEnd>` | `material:terra@1:12-14` | 补充资料阅读页（预置资料《大地巡旅》仅展示引用段落） |
| `wiki:<site>:<page>@<ver>:<pStart>-<pEnd>` | `wiki:prts:巴别塔@12345:1-3` | Wiki 快照弹窗或通过 `wikiOpenRequestProvider` 切至 Wiki 标签 |

---

## 6. 与 ArkLores 现有模块的深度集成

### 6.1 剧情阅读器与书签（`StoryReaderPage` / `BookmarksPage` / `UserDataStore`）

- **阅读器“钉到证据板”**：
  - 在 `StoryReaderPage`（`lib/features/ai/story_reader_page.dart`）的长按台词操作或书签面板旁，增加“钉到证据板”动作（支持单行或选中连续多行 `highlightStart..highlightEnd`）。
  - 弹出轻量 `showAppSheet` 选择目标证据板（默认置顶最近编辑的一块，也可一键新建），自动填入 `LibraryRef.story(storyId)`、`lineStart`/`lineEnd`、`speaker`、`snippet`。
  - 若当前为明日方舟剧情且库内含立绘/美术事件表，自动查 `story_line_portraits` 写入该句确切差分 `portrait_sprite`，或查 `story_art_events` 提示“是否以当前 CG/场景作为节点封面”。
- **书签批量转证据板**：
  - 在 `BookmarksPage`（`lib/features/ai/bookmarks_page.dart`）顶栏现有“导出到我的资料（`bookmarks-export`）”旁增加“生成证据板”按钮。
  - 支持将当前筛选结果或勾选的多条 `BookmarkEntry` 一键批量导入为证据节点：按故事集自动建簇，书签的 `note` 自动成为节点批注 `body`，按故事集或创建时间排布于六边形网格。
- **双向溯源**：
  - 阅读器内已被某证据板引用的台词行，可在右侧行号旁显示一个极小的方形标记，点击查看所属证据板；
  - 证据板内任意台词节点点击“回原文”，直接复用 `openStoryReader` 跳转并高亮，经 `reanchorLine` 抵御知识库增删行变化。

### 6.2 泰拉年表（`terra_timeline*` / `TerraTimelinePage`）

- **自动推断年份锚点**：
  - 新增或导入明日方舟剧情节点时，自动查询知识库 `terra_timeline_sources` 表中 `story_id = ?` 的记录，关联对应的 `TimelineEvent`（`lib/core/gamedata/terra_timeline.dart`），把 `era`、`period`、`yearFrom`、`yearTo`、`parallel` 自动写入节点作为默认时间锚点（用户可手动覆盖）。
  - 在 `TerraTimelinePage`（`lib/features/library/terra_timeline_page.dart`）的每条事件卡片上，新增“加入证据板”操作，直接生成 `kind = 'timeline'`、`ref = 'record:timeline/<hash>'` 的年表节点。
- **时间线矛盾自动检测**：
  - 当画布中存在一条有向因果/佐证边 `A → B`（`kind = 'supports'` 或 `'timeline'`）时，引擎在本地执行轻量规则检查：
    1. **时间倒置**：`A.yearFrom != null && B.yearTo != null && A.yearFrom > B.yearTo`（因在果之后）。
    2. **世界线混用**：`A.isParallel != B.isParallel`（把标注为 `parallel = true` 的平行世界事件与主世界事件直接连成因果）。
  - 命中规则时，不在画布上强行报错，而是在该边中点挂出强调色警示小旗（`时间倒置` / `平行世界`），点击可展开说明——并明确提示“泰拉年表日期为 PRTS 编者推断，细节以剧情原文为准”（与 `ASK_AGENT.md` §3.3 一致）。

### 6.3 剧情问答 Agent（`AskChatNotifier` / `LoreAgentLoop` / `story_answer_body.dart`）

- **AI 答案一键转为可播放证据板**：
  - 在问答气泡底部（`chat_bubble.dart` / `story_answer_body.dart`，现有“提要”“复核”按钮旁）新增**“转为证据板”**按钮。
  - 无需额外消耗模型 Token，直接解析该条答案已有的结构化 JSON（`lore_answer_json.dart` 中的 `verdict`、`entries` 小节标题 `heading`、正文 `text` 与经过 `SeenLines` 核实过的 `cite` 元组）：
    1. 每个 `heading` 自动建立一个六边形簇（Cluster）；
    2. 每条核实过的 `cite`（`story_id:a-b`、`record:<id>`、`record:timeline/<hash>`、`material:...`、`wiki:...`）去重后生成对应的证据节点，并从本地库补全台词片段、说话人与立绘元信息；
    3. 每条 `entry.text` 生成一条结论卡，与它引用的所有证据卡自动建立 `supports` 边；若有 `verdict`，额外生成顶层总结论卡；
    4. 按答案段落顺序自动生成分镜步骤（每小节先 `Create` 原文证据 → `LaggedStart` 连线汇聚到本段结论 → 结尾 `Overview` 全景），打开即是一部可播放的考据演示片。
- **画布反向召唤 AI 查证 / 找反证**：
  - 在画布中选中单个 `???` 假说卡、某条 `contradicts` 矛盾边，或框选一组关联子图，点击底部操作条的**“让 AI 查证”**（可选预设意图：“核实这个推论” / “寻找反证与遗漏” / “补全时间先后”）。
  - 代码将选中节点的标题、批注、关系及已绑定的原文出处拼装为清晰的用户提问，通过 `mainTabRequestProvider` 切换至“问答”标签并交由标准 `AskChatNotifier.sendMessage` → `StoryQaAgent.run` 执行（完整复用现有拟定、泰拉年表、按名字取材、`SeenLines` 出处核对与上下文压缩机制，**不增加特殊问题类型分支**，遵守 `ASK_AGENT.md` §1 原则）。
  - 问答完成后，答案底部提供**“回贴到原证据板”**快捷按钮：将新核实出的证据追加到原画布，并允许一键对原 `???` 假说卡触发 `ReplacementTransform`（设为 `verified` 揭晓或 `refuted` 证伪）。

### 6.4 剧情立绘与剧情美术（`docs/PORTRAITS.md` / `StoryArtPack`）

- **立绘与美术复用**：
  - 当用户已安装标准版或高清版剧情美术包（`story_art_pack.dart`，`storyArtVariantInUseProvider`）且明日方舟知识库包含立绘/美术事件表时：
    - 台词证据卡自动按 `(story_id, line_start)` 查 `story_line_portraits` 展示该句确切差分；人物卡按说话人查 `speaker_names.top_group` 展示最常用立绘，使用 `PortraitImage` 渲染（复用其 24 张合成缓存）。
    - CG / 场景证据卡按 `(art_category, art_image)` 使用 `StoryArtImage`（按显示宽度解码，不浪费内存）渲染 16:9 缩略图。
  - 点击人物卡立绘可打开 `portrait_sheet.dart` 立绘大卡片；点击 CG 卡图片可推入 `story_art_viewer.dart` 全屏查看器。
- **缺失与终末地降级**：
  - 未安装剧情美术包、缺失个别差分或处理终末地（`ef/`）剧情时，人物卡与 CG 卡自动降级为 `Hatch` 斜线纹底纹 + 角色/场景索引铭牌，功能与播放完全不受影响。
  - 包含剧情美术的证据板在信息面板与导出页脚统一复用 `docs/PORTRAITS.md` 约定的剧情美术署名。

### 6.5 补充资料与无版权图轻量分享（`docs/MATERIALS.md` / `UserMaterial`）

- **导出为结构化 Markdown 并沉淀为“我的资料”**：
  - 一键将整块证据板按分镜顺序（或大纲簇顺序）导出为结构化 Markdown：包含标题、阵营/专题分节、逐条推论正文、原文引文块、关系说明与文末完整出处表。
  - 支持“复制到剪贴板”、“导出 `.md` 文件”，或直接**“保存到我的资料”**（调用 `UserDataStore.saveMaterial`）。保存后用户可在资料页开启其“参与问答”开关并建立向量索引，使自己的考据结论成为后续 AI 问答的可检索资料（遵循 `MATERIALS.md` 来源说明约定，默认标明“个人考据整理”）。
- **分享轻量级证据板包（`.arkboard.json`）**：
  - 用于玩家之间互传完整可播放的考据演示包。JSON 格式只序列化：
    - 元数据（`schema_version: 1`、标题、游戏范围、默认分镜策略）；
    - 簇、节点文本、六边形坐标 `(q, r)`、连线拓扑与分镜脚本；
    - 证据的 `ref` + `line_start/line_end` + 极短 `snippet`（用于重定位）；
    - 立绘/CG 的规范 ID 字符串（如 `char_002_amiya_1#5$1`）。
  - **严格版权边界**：分享包**永不嵌入任何立绘/CG 二进制图片**，也**不嵌入预置资料（如《大地巡旅》）的正文全文**（仅存 `material:<docId>@<ver>:<pStart>-<pEnd>` 引用，呼应 `MATERIALS.md` 的预置资料版权规避规则）。
  - 接收方导入 `.arkboard.json`（体积通常仅 `5–50 KB`）后，ArkLores 自动结合接收方本机的知识库与剧情美术包实时还原全部引文、立绘与 CG，打开即可直接播放完整 Manim 推演动画。

---

## 7. 入口布局、性能约束与实施路线

### 7.1 App 入口位置

不增加 `MainShell` 底部第五个主标签（保持 `LOOKUP / ASK / LIBRARY / SETTINGS` 四栏结构），采用“一个总入口 + 四处随手采证入口”：

- **总入口（证据板列表页）**：置于“资料”标签下的“我的资料”页顶部（与个人资料、书签、阅读历史并列），列表采用细线分隔行（`PressRow`），展示标题、节点数/步数（`field()`）、最近更新时间与快捷播放按钮。
- **四处随手入口**：
  1. `StoryReaderPage`：长按台词行 → “钉到证据板”；
  2. `BookmarksPage`：顶栏 → “生成证据板”；
  3. `TerraTimelinePage`：年表事件 → “加入证据板”；
  4. `AiChatPage`（答案卡片底部）：与“提要 / 复核”并列 → “转为证据板”。

### 7.2 渲染与性能约束

遵循 `docs/DESIGN.md` §4 的流畅度底线（保障 120Hz 手机不掉帧）：

- **视口裁剪（Viewport Culling）**：画布根据当前相机逆矩阵计算可见世界坐标矩形并外扩 `200 px`，仅构建与绘制落在可见区域内的六边形簇与节点卡；离屏节点不参与 `Widget` 树构建。
- **四层 `RepaintBoundary` 隔离**：
  1. 静态底纹层（六边形点阵网格，仅在缩放跨越阈值或尺寸变化时重绘）；
  2. 簇轮廓与连线动画层（单个 `CustomPainter`，集中处理 `PathMetrics` 擦入与脉冲扫描，不给每条边单独挂 `AnimationController`）；
  3. 节点卡片层（单卡内部文字排版缓存，播放 `MoveCamera` 平移缩放时只改外层变换矩阵，不触发布局重排）；
  4. 悬浮 HUD 与字幕层（播放控件与字幕独立合成）。
- **图片内存控制**：LOD 0 远景不解码节点立绘与 CG；LOD 1/2 复用 `PortraitImage` 与 `StoryArtImage` 现有的按显示宽度解码与 LRU 缓存机制，切出证据板页时随 `TickerMode` 暂停后台动画。

### 7.3 分期实施路线（Roadmap）

| 阶段 | 交付范围 | 验收标准 |
| --- | --- | --- |
| **Phase 1：静态证据板与采证闭环（MVP）** | `user_data_store.dart` v6 迁移；六边形吸附画布（LOD 0/1/2）+ 大纲视图双切；两点式连线；阅读器“钉到证据板”、书签批量导入与回跳原文 | 离线单测覆盖 v6 迁移与 `reanchorLine` 溯源；全部守卫测试通过；100 节点画布平移缩放无掉帧 |
| **Phase 2：Manim 推演引擎与分镜系统** | `Create` / `FocusOn` / `ReplacementTransform` / `LaggedStart` / `MoveCamera` 五大原语；三种自动分镜生成；轻量分镜胶片条；手动/自动/纯净演示模式；暂停即溯源 | 减少动效降级测试通过；纯净模式录屏无多余 UI 遮挡；暂停回原文再返回精确恢复当前幕 |
| **Phase 3：年表校验与 AI 闭环** | 证据板内年表视图、自动匹配 `terra_timeline_sources` 与时间倒置/平行世界预警；AI 答案一键转可播放证据板；画布选中假说/冲突边反向召唤 `StoryQaAgent` 查证并回贴 | Mock LLM 离线测试覆盖“答案 JSON → 证据板拓扑 + 默认分镜”转换与“查证回贴”全链路 |
| **Phase 4：美术增强与分享生态** | 接入 `StoryArtPack` 渲染立绘差分卡与 CG 缩略图（含缺失/终末地降级）；导出 Markdown 到“我的资料”；`.arkboard.json` 无版权图导入导出与跨版本知识库重定位 | 验证分享包不含任何图片二进制与预置资料全文；跨版本导入后引文重定位正常 |
