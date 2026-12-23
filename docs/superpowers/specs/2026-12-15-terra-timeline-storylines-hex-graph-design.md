# 泰拉年表与曲谱统一六边形图谱与知识库链接设计

- 日期：2026-12-15
- 范围：泰拉年表（`TerraTimelinePage`）、所有故事 · 曲谱（`StoryMovementsPage` / `StorylineDetailPage`）、共享六边形图谱引擎、知识库与《大地巡旅》出处链接
- 状态：待审批

---

## 1. 目标与背景

当前 App 中存在两个核心体验短板：
1. **空间与呈现受限**：泰拉年表目前是单列纵向筛选列表，曲谱二级页也是竖屏单轴列表，在细长比例手机上难以同时看清跨年代/跨故事集的拓扑结构、主支线先后顺序与并发事件关系。
2. **知识库关联覆盖不足**：`terra_timeline_sources` 共约 1,075 行（约 1,206 条）出处，当前构建器 [terra_timeline_importer.dart](file:///c:/Users/hhikr/Desktop/ArkLores/lib/core/gamedata/build/terra_timeline_importer.dart) 仅匹配标准两段格式 `<code> <name>/BEG|END|NBT`（约 49.3%），导致干员档案、干员密录、干员模组、集成战略结局与收藏品、生息演算、活动文本、带二级后缀的剧情以及已打包在仓库 `assets/materials/terra.json.gz` 中的 193 条《大地巡旅》出处全部退化为不可点击的灰色纯文本。

本次改造建设一套复用于**泰拉年表**与**所有故事 · 曲谱**的原生 Flutter 默认横屏沉浸式六边形图谱引擎，并把年表出处全面接入本地知识库条目与内置《大地巡旅》正文。

---

## 2. 范围界定（Goals / Non-Goals / Anti-Goals）

### Goals
- **统一图谱引擎**：泰拉年表宏观/微观视图与曲谱宏观/微观视图共用一套六边形点阵网格、区块/节点渲染、严格沿密铺边寻路、交互相机、角落 HUD 与右侧 40% 详情抽屉组件。
- **默认横屏沉浸式浏览**：进入年表或曲谱自动切换横屏并隐藏系统栏，单击空白处可收起全部 HUD；提供一键切换竖屏模式的退路；从抽屉跳转阅读器/条目页时自动恢复竖屏并在返回时还原横屏。
- **严格克制的机械动效**：所有层级缩放、抽屉滑入、相机避让、筛选高亮均使用 `Motion.snap` / `Motion.mech` / `Motion.ease`，响应用户操作且支持系统减少动效设置。
- **全量出处直连**：通过「构建期预解析 + 客户端运行时兼容兜底 + 《大地巡旅》章节直达定位」，覆盖剧情（含二级后缀与结局）、干员密录、干员档案、模组、悖论模拟、集成战略、生息演算、活动文本、时装、情报处理室、《大地巡旅》、内置 Wiki 与外部视频链接；并在故事集页/干员页提供反向入口。

### Non-Goals（本阶段明确不做）
- **暂不开发证据板**：证据板的交互、播放动效与数据模型留待后续单独规划。
- **不改动 `gamedataSchemaVersion`**：当前仍保持 `5`，保证与已分发知识库、补丁机制和旧客户端完全兼容。
- **不在「补充资料」页开放《大地巡旅》整本书浏览或目录导航**：保持原页行为不变。

### Anti-Goals（出现即视为实现失败）
- 出现任何无操作常驻循环动画（流动光点、呼吸发光、旋转加载）。
- 出现非正六边形的拉伸多边形、围绕小正方形卡片的小六边形外框、或偏离背景点阵密铺边的任意角度直线。
- 连线贴着区块外轮廓绕行，或从微观肖像卡片的上/下角偏心穿出。
- 在生产代码中引入圆角、投影、弹簧/回弹曲线、或小于 `12px` 的可读文字（违反 `test/guards/`）。
- 把《大地巡旅》做成带全书目录和上下章翻页的电子书阅读器。

---

## 3. 硬性约束

- **设计守卫**：必须全部通过 [design_rules_test.dart](file:///c:/Users/hhikr/Desktop/ArkLores/test/guards/design_rules_test.dart)、[square_shapes_test.dart](file:///c:/Users/hhikr/Desktop/ArkLores/test/guards/square_shapes_test.dart)、[floating_docks_test.dart](file:///c:/Users/hhikr/Desktop/ArkLores/test/guards/floating_docks_test.dart) 和 [no_special_case_test.dart](file:///c:/Users/hhikr/Desktop/ArkLores/test/guards/no_special_case_test.dart)。
- **动效规范**：仅允许 [motion.dart](file:///c:/Users/hhikr/Desktop/ArkLores/lib/shared/theme/motion.dart) 中的 `Motion.snap` / `Motion.mech` / `Motion.ease` 及 `Motion.of(context, ...)`。
- **触控与字号**：所有可点击按钮触控热区至少 `48×48`；可读文字字号不小于 `12`。
- **数据动态性**：图谱布局必须从真实数据库（`terra_timeline`、`storylines`、`storyline_nodes`、`collections`）动态计算，不能硬编码仅适用于当前版本的固定节点数量或手工坐标，以保证上游更新新年代、新曲谱、新故事集时自动排布不重叠。

---

## 4. 方案比选与最终选型

### 4.1 知识库与《大地巡旅》出处链接方案

| 方案 | 做法 | 权衡 | 结论 |
| --- | --- | --- | --- |
| 方案 A：仅客户端运行时解析 | 不改建库脚本，打开抽屉时查本地多表 | 旧库立即可用，但无法在故事集/干员/肉鸽页提供反向年表入口，也无法在构建期做覆盖率回归测试，AI 工具无法受益 | 否决 |
| 方案 B：仅构建期预解析入库 | 在 `terra_timeline_sources` 写死全部关联（含《大地巡旅》段落号） | 零运行时查询，但旧库在下次建库更新前不可用，且把独立分发的 `terra.json.gz` 与游戏知识库强耦合 | 否决 |
| **方案 C：混合双层解析（选定）** | 游戏解包条目在构建期预解析写入可选列，同时客户端复用同一套解析器对旧库做运行时兜底；《大地巡旅》由客户端按章节直连本地 `MaterialStore('terra')` 并自动定位高亮段落 | 装完新 App 立即可用、不升 schema 版本、建库后自动解锁双向反向索引与 AI 工具支持、《大地巡旅》与游戏库解耦且不破坏版权边界 | **采用** |

### 4.2 图谱渲染与布局方案

- **统一采用原生 Flutter `CustomPainter` + 分层 `Stack` 混合方案**（已在 v8 原生 Demo 验证）：
  - 底层点阵纸与矢量连线/六边形区块用 `CustomPainter` + `RepaintBoundary` 绘制，保证高刷帧率；
  - 宏观铭牌、微观 `54×54` 肖像卡片、四角 HUD、右侧 40% 详情抽屉使用 Flutter 原生 Widget，直接复用项目字体、图片缓存、按压反馈（`PressHold`）、实体下划线点击与立绘预览卡片（`showAnchoredCard`）。

---

## 5. 视觉与几何规范（已确认的 v8 样式）

### 5.0 主题策略（已确认）
- 横屏六边形图谱页（点阵纸、区块、卡片、四角 HUD、右侧 `#16181C` 详情抽屉）与现有全屏美术查看器 [story_art_viewer.dart](file:///c:/Users/hhikr/Desktop/ArkLores/lib/features/library/story_art_viewer.dart) 一致，**固定使用这套冷灰点阵 + 蓝色主链 + 深色抽屉配色**，在图谱路由内部局部覆写 `themeProvider` 为 `AppTheme.ark`，保证复用的 `AppButton`、`showAnchoredCard` 等组件在 App 处于浅色主题时同样清晰可读。
- 切换至竖屏列表退路时，不覆写主题，正常跟随 App 浅色/深色主题。

### 5.1 点阵纸底图
- 背景为平滑冷灰渐变（`#C8CCD2 → #A4AAB2 → #868D96`），不画任何六边形网格线。
- 仅在平顶正六边形密铺的每一个顶点处绘制 `2×2` 微点（深墨 24% + 顶部 `1×1` 高光 20%）。

### 5.2 统一两档克制连线色板（宏观与微观完全一致）
- **默认 / 分支连线**：深墨灰 `Color(0xBA323944)`，线宽 `1.4px`，无发光。
- **激活 / 当前聚焦主链**：克制方舟蓝 `Color(0xE80C7EA8)`，线宽 `1.85px`，无发光。
- **平行世界 / 虚线分支**：静谧灰 `Color(0x964A5260)`，线宽 `1.35px`，虚线 `5px / 3.5px`。
- 方向指示使用实线箭头折角（chevron），端点在宏观区块处为 `4.6×4.6` 方口端子，在微观折点处为 `3×3` 顶点方标。

### 5.3 宏观区块（年代 / 曲谱）
- 由真实平顶正六边形单元融合而成（共用内部边不描边，仅描外轮廓），区块单元数按真实事件数或故事集数分档（如 1 / 2 / 3 / 4 / 6–7 格）。
- 内部填充：低饱和半透明底色 + `5px` 间距半调点阵 + 低透明白色大写水印；平行世界区块叠加 `45°` 斜线纹（`Hatch` 风格）。
- 跨边铭牌：纯黑 `#141518` 直角工业牌，顶部跨出粗体带黑描边中文主标题，内部包含副标题、细分隔线、状态徽标与真实计数。
- **严格中心出线与禁止贴边寻路**：
  - 寻路图 `_HexVertexGraph` 仅沿真实 `0° / +60° / -60°` 密铺边行走；
  - 所有区块自身的全部六边形边（含内部边与外轮廓边）均加入硬禁止集合 `blockedEdges`，连线从区块左右居中凸顶点（`0°` 右尖端 / `180°` 左尖端）直接向外走出，相邻年代区块保持 `Δcol = 3` 的标准密铺间隔，形成干净的 `0° → ±60° → 0°` 三段折线，绝不沿区块边框滑行或绕行。

### 5.4 微观卡片（事件 / 故事集）
- 紧凑 1:1 纯正方形肖像卡：`54×54` 肖像/CG + 细边框（未选中 `#E5E7EB` `1.4px`，选中 `#0BA0D0` `2.2px`）+ 左上角极小日期/编号色条徽标 + 紧贴底部的单行黑底（选中为蓝底）标题条，画布上绝不出现多行正文，也不套小六边形外框。
- 跨曲谱前置/后续入口卡：紧凑直角黑框卡片（宽 `116px`），顶部显示 `▲ 前置 · 所属分类` / `▼ 后续 · 所属分类` 与外跳图标，下方单行故事集名。
- **严格居中进出线与交错主链**：
  - 每张微观肖像卡片的 `54×54` 图片中心点严格落在背景密铺的一个真实六边形单元中心 `_hexCenter(h, r, origin)` 上；
  - 横向主链连线固定从左侧卡片的 `(cx + r, cy) → (cx + 2r, cy)` 水平穿出，并从右侧卡片的 `(cx - 2r, cy) → (cx - r, cy)` 水平穿入，保证连线 100% 从每张肖像的垂直正中水平进出；
  - 主链节点在水平推进的同时在垂直方向呈上下交错（相邻节点间隔 `Δcol = 5..6`、垂直落差 `3–4` 个密铺半行，即约 `47–69px`），使相邻卡片间呈现紧凑的密铺折线阶梯，同时避免上下分支卡片重叠。

### 5.5 真实数据拓扑映射
- **泰拉年表**：
  - **宏观**：按 `terra_timeline` 的真实年代分组（14 个时期/年份段）从左到右呈小幅上下交错链排列；`parallel = 1` 的平行世界事件统一归入底部独立虚线区块（不重复计入各正常年代计数，点击该区块可集中查看全部平行世界事件）；底部提供快速年代跳转条，左下提供「曲谱叠加」开关，可将任意一条曲谱（如 `为了明日`）涉及的年代区块与连线高亮显示。
  - **微观主链与分支确定性规则（实现方建议，待复核）**：
    - 进入单个年代（如 `1097 年` 共 126 条事件）后，顶部按真实月份/阶段分组显示横向阶段标尺，按 `time_label` 分桶（保持 PRTS `sort` 顺序）：
      1. 同年代中 `parallel = 1` 的事件在微观视图中额外以虚线 `ALT` 下分支卡片锚定在相近时间节点下方，便于按年份阅读时对照；
      2. 非平行事件在每个 `time_label` 桶内，每个水平主链锚点**最多上下各挂 1 张分支卡片**（优先将含 `story_id` 的主线/活动剧情放在水平交错主链上，干员档案/《大地巡旅》/同日并发次要事件挂在上下分支）；
      3. 当单个 `time_label` 桶（如 `时间未知` 或早期纯《大地巡旅》年代）超过 3 条事件时，超出部分依次顺延到水平交错主链上继续推进，避免出现超高纵向节点塔；
    - 右缘提供进入下一年代的边界入口牌（如 `1098 年 · 46 事件 →`），左缘提供返回上一年代的边界入口牌。
- **所有故事 · 曲谱**：
  - **宏观**：读取 `storylines` 与 `storyline_nodes` 的真实跨线引用（某曲谱的 `BEFORE`/`AFTER` 节点指向另一曲谱的 `STORY_SET` 集合）：核心主线 `为了明日` 居中，双向强关联曲谱（`方舟`、`燎原`、`薪火重燃`）环绕左侧，单向/链式关联曲谱（`摘取未来 → 山雪银铁`、`为了明日 → 海渊一瞥`、`为了明日 → 那被祝福的 ↔ 高塔迷影`）按真实边连接；无跨线的独立连续线（`岁岁今朝`、`霓虹之下`）与离散合集（`夏日律动`、`泰拉奇谈`）自然排布在右侧外围，不画分隔虚线、不造假边。
  - **微观**：进入单条曲谱（如 `燎原`）后，连续型（`CONTINUE`）曲谱将 `STORY_SET` 主集按 `sort_order` 沿交错主链展开，每集关联的 `BEFORE` 挂在上方、`AFTER` 挂在下方；点击前置/后续入口卡可直接跳转到该故事集所属曲谱或直接打开该故事集。离散型（`DISCRETE`）曲谱不画虚假主链连线，以紧凑多行点阵网格展示各故事集卡片。

### 5.6 四角极简 HUD 与右侧 40% 详情抽屉
- **四角 HUD**：左上 `[< | ⌂ 视图名]`、右上 `[搜索 | 旋屏]`、左下紧凑状态牌（宏观为曲谱叠加/拓扑摘要，微观为当前年代/曲谱计数），总占屏面积控制在 8% 以内。
- **右侧 40% 详情抽屉**：宽约 `356px`（小屏按 `min(368, width * 0.42)` 自适应），左边界 `2px` 强调色边线，深色不透明底 `#16181C`（96%）：
  - **年表事件抽屉**：顶部为肖像缩略图 + 完整日期徽标 + 所属曲谱标签 + 事件标题 + 关闭按钮；中部为可滚动正文（支持下划线人名点击弹立绘预览卡）+ 知识库出处列表（每条标明类型标签：`剧情` / `密录` / `干员` / `模组` / `肉鸽` / `生息` / `资料` / `大地巡旅` / `Wiki` / `外链`，均可点击直达）；底部为「问 AI」按钮与 `< 当前/总数 >` 顺序翻页控制（证据板按钮暂不显示，待后续证据板功能接入时再启用）。
    - **「问 AI」行为（已确认）**：点击后恢复系统方向与系统栏，切换至主界面问答标签页（Tab 1，`AiChatPage`），通过新增的跨标签预填信号（如 `askDraftRequestProvider`）保留当前会话并将该事件的日期、摘要和 `record:timeline/<id>` 引用**预填到输入框（不自动发送）**，方便用户补充追问；若尚未配置模型 API Key，则显示提示并引导进入 API 设置页。
  - **曲谱故事集抽屉**：点击微观故事集卡片时展开，展示该故事集封面/代表图、类型与上线月份、字数与篇数、关联年表事件数（可一键跳年表对应年份），以及「进入故事集」主按钮与「阅读首篇/继续阅读」快捷入口。

---

## 6. 动效与性能优化设计

| 交互场景 | 时长 | 曲线 | 具体行为 |
| --- | --- | --- | --- |
| 宏观 → 微观下钻 | `200ms` + `280ms` | `Motion.snap` | 第一段聚焦区块中心放大至 `1.35x` 并淡出其他区块；第二段微观图谱 `0.88x → 1.0x` 淡入，共享点阵纸底图不闪烁 |
| 微观 → 宏观返回 | `240ms` | `Motion.mech` | 逆向收回到对应区块居中位置；支持 `<`、`⌂` 及双指捏合缩小超阈值返回 |
| 节点选中态变化 | `120ms` | `Motion.ease` | 卡片边框与底条变色，无缩放弹跳 |
| 抽屉滑入 / 滑出 | `280ms` / `240ms` | `Motion.snap` / `Motion.mech` | 沿右边缘水平平移；抽屉打开时若选中卡片落入右侧 40% 遮挡区，相机同步在 `280ms` 内左移使其落入左侧 60% 中央 |
| 抽屉 `< / >` 切节点 | `240ms` | `Motion.snap` | 抽屉保持开启仅替换内容，画布平滑平移对准新节点 |
| HUD 隐藏 / 唤回 | `200ms` | `Motion.mech` / `Motion.snap` | 单击画布空白处，四角 HUD 与底部年代条沿各自贴靠边缘移出/移回 |
| 曲谱叠加 / 搜索高亮 | `200ms` | `Motion.ease` | 命中节点/链路切为蓝色，其余降透明至 `0.38`，不重排坐标 |
| 双击空白处复位 | `240ms` | `Motion.snap` | 相机平移缩放回当前视图默认视口 |

- **手势与阻尼**：单指拖动平移，松手后仅做短距离线性减速停稳（无弹性回弹）；双指以两指中点为中心缩放，宏观 `0.65x–1.8x`、微观 `0.75x–1.6x`。
- **减少动效**：全部时长通过 `Motion.of(context, ...)` 读取，开启系统减少动效时立即到位。
- **渲染性能**：
  - 点阵底图与矢量路径分别放进独立 `RepaintBoundary`；拖拽缩放仅更新外层 `Transform` 矩阵，不每帧重跑寻路。
  - 微观节点与标签按当前视口外扩 `1.5×` 卡片尺寸做可见区裁剪，保证 100+ 节点的年代（如 `1097 年`）流畅滚动。

---

## 7. 沉浸式横屏与竖屏退路设计

1. **自动横屏与跨页方向衔接（实现方建议，待复核）**：
   - 新增共享方向管理组件（如 `ImmersiveGraphScope`，结合 `RouteObserver` / `RouteAware`）：
     - 页面 `initState` 时若默认横屏模式，调用 `SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight])` 与 `SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky)`；
     - 当从抽屉推入阅读器（`StoryReaderPage`）、干员页（`OperatorPage`）、条目页（`EntryPage`）、补充资料页（`MaterialReaderPage`）、故事集页（`CollectionPage`）或轻量 Wiki 页前，先调用 `SystemChrome.setPreferredOrientations([])` 恢复未锁定的全局方向策略并恢复 `SystemUiMode.edgeToEdge`（系统开启竖屏锁定的手机会自动切回竖屏，平板或开启自动旋转的设备则尊重当前物理握持方向，避免误锁平板）；
     - 当子页面 `pop` 返回图谱页（`didPopNext`）时，自动恢复离开前用户的方向选择（横屏或手动切换的竖屏）；
     - 图谱页 `dispose` 时彻底还原 `setPreferredOrientations([])` 与 `edgeToEdge` 系统栏。
2. **安全区与边缘防误触**：
   - 点阵纸铺满物理全屏；四角 HUD、底部年代条和右侧抽屉内容均遵循 `MediaQuery.paddingOf(context)` 避开挖孔屏与手势条。
   - 画布最左侧 `20px` 保留给系统边缘返回手势，不触发画布拖拽。
3. **竖屏退路**：
   - 点击右上角 `screen_rotation_sharp` 图标可在「横屏图谱」与「竖屏紧凑视图」之间切换：
     - 泰拉年表竖屏模式复用精简后的列表视图（但同样升级接入全新双层出处链接与人名下划线点击）；
     - 曲谱竖屏模式复用现有的 `StoryMovementsPage` / `StorylineDetailPage` 列表视图；
   - 方向选择保存在会话态，随时可切回横屏图谱。

---

## 8. 知识库与《大地巡旅》混合双层链接设计

### 8.1 表结构向后兼容扩展（`terra_timeline_sources`）

在 `terra_timeline_sources` 新增三个可空列（保留原有 `story_id` 列，不改动 `gamedataSchemaVersion`）：

```sql
ALTER / CREATE TABLE terra_timeline_sources (
  event_id    TEXT NOT NULL,
  sort        INTEGER NOT NULL,
  label       TEXT NOT NULL,
  target      TEXT,
  story_id    TEXT,
  link_kind   TEXT,   -- 'story' | 'entry' | 'collection' | 'material' | 'wiki' | 'url'
  link_id     TEXT,   -- story_id / entry.id / collection.id / material doc title hint / url
  link_anchor TEXT,   -- 干员档案分节名 / 模组名 / 大地巡旅小节名 / Wiki 锚点
  PRIMARY KEY (event_id, sort)
);
```

- 读取 `loadTerraTimeline` 时先检查表列（`PRAGMA table_info`）：若旧库无新列则平滑置空，由客户端运行时解析器按需补齐。
- 新增 `CREATE INDEX IF NOT EXISTS idx_terra_timeline_sources_link ON terra_timeline_sources(link_kind, link_id)` 支持反向查询（故事集/干员/肉鸽条目 → 引用该条目的年表事件列表）。

### 8.2 解析器规则（构建期 `terra_timeline_importer.dart` 与客户端兜底共享同一套纯 Dart 规则）

同时修正 `_parseSources`：**不再丢弃 `[https://... 标题]` 中的外部 URL**，保留进 `target`（以 `http://` 或 `https://` 开头）。

按以下确定性优先级依次解析每一条出处（零模糊猜测，仅在唯一精确命中时绑定）：

1. **标准及扩展剧情（`link_kind = 'story'`）**
   - 现有 `<code> <name>/BEG|END|NBT` 规则；
   - **修复二级后缀**：当 `parts.length >= 3` 且 `parts[1]` 为 `BEG|END|NBT`（如 `15-17 “她”/END/SP2`），截断二级后缀按标准规则匹配 `story_catalog`；
   - **干员密录**：匹配 `target` 形如 `<干员名>/干员密录/<序号>` 或 `label` 含 `干员密录：<故事名>`，在 `collections(kind='memory')` 关联的 `story_catalog` 中按干员名 + 故事名唯一精确匹配；
   - **集成战略/生息演算剧情**：对 `RO\d+-END-\d+/NBT`、`RA-END-\d+/NBT` 先按 `story_catalog` 代码/标题匹配，未命中则转入下方第 3 步匹配 `roguelike_ending` / `sandbox_act`。
2. **干员档案 / 模组 / 悖论模拟（`link_kind = 'entry'`）**
   - `target` 含 `#干员档案`、`#档案`、`#语音` 或 `label` 含 `档案资料` / `基础档案` / `晋升记录`：按 `#` 前的干员名在 `entries(type='operator')` 精确匹配，`link_id = entry.id`，`link_anchor = 分节名`（如 `档案资料四`），点击打开 `OperatorPage` 并滚动定位到对应档案分节；
   - `label` 含 `模组` 或 `target` 的 `#` 后为模组名（如 `阿米娅#DWDB-221E`）：在 `entries(type='module')` 中按模组名（且通过 `entry_links` 验证归属干员名）精确匹配，点击打开 `EntryPage`；
   - `label` / `target` 含 `悖论模拟`：在 `entries(type='operator_stage')` 中按所属干员精确匹配，点击打开 `EntryPage`。
3. **集成战略 / 生息演算条目（`link_kind = 'entry'`）**
   - 根据 `label` 前缀或 `target` 主题名（`傀影与猩红孤钻`、`水月与深蓝之树`、`探索者的银凇止境`、`萨卡兹的无终奇语`、`岁的界园志异`、`沙中之火`、`沙洲遗闻`）先定位对应 `collection_id`（`kind IN ('roguelike', 'sandbox')`）；
   - 再提取结局名（如 `结局四 - 无中生有`、`终始`、`所见`、`憧憬未来`）、收藏品/珍藏名（如 `高卢长袍`、`克莱布拉松子爵的请柬`、`乌萨斯弯刀`、`“游禽的左眼”`）或事件名，在该 `collection_id` 的 `entries(type IN ('roguelike_ending', 'roguelike_item', 'roguelike_scene', 'roguelike_tip', 'roguelike_squad', 'sandbox_act', 'sandbox_event', 'sandbox_item'))` 中按名称精确/规范化匹配（去除书名号、全半角引号和前缀 `收藏品：`），唯一命中即绑定 `EntryPage`。
4. **活动文本 / 时装 / 物品 / 情报处理室（`link_kind = 'entry'` 或 `'collection'`）**
   - `target` 为 `情报处理室#<故事集名>`：在 `collections` 中精确匹配同名集合，绑定 `link_kind = 'collection'`，点击直开 `CollectionPage`；
   - `target` 为 `<活动名>/<子页>#<词条名>` 或 `时装回廊/<系列名>`：在对应活动集合或 `entries(type IN ('activity_text', 'archive_file', 'archive_log', 'archive_book', 'archive_news', 'skin', 'skin_brand', 'item', 'worldview'))` 中按名称唯一匹配，点击直开 `EntryPage`。
5. **《大地巡旅》（`link_kind = 'material'`，客户端实时定位仓库内置 `assets/materials/terra.json.gz`）**
   - 当 `target` 以 `大地巡旅` 开头或 `label` 以 `大地巡旅：` 开头时，识别为 `link_kind = 'material'`，提取章节号、章节标题与 `§` 后小节名（如 `5.17 大炎纵览`、`5.19 卡兹戴尔`、`5.1.1 塔拉：寻找明天，遇见昨天`、`附录 泰拉纪年§历法与记年`）；
   - 点击时在本地已加载的 `MaterialStore`（`sourceId == 'terra'`，共 96 篇）中按以下顺序确定目标文档与高亮段落：
     1. 优先按章名精确匹配 `MaterialDocument.title`（去章节编号前缀，如 `5.17 大炎纵览` → `大炎纵览`）；若未命中，则匹配文档内各 block 的 `heading`（如 `5.1.1 塔拉` 命中 `维多利亚` 下的 `塔拉` 小节）；
     2. 在命中文档（或命中小节范围内），使用当前年表事件的年份（如 `1097`）、正文命中实体名与关键词（排除停用词）对各段落计分，取最高分的连续 `1–3` 个段落作为高亮区间 `[start, end]`；若无显著关键词命中，则定位到命中小节的首段或该章首段；
     3. 打开 `MaterialReaderPage(pageId: doc.id, start: start, end: end, showFullChapter: true)`：展示**该被引用的单章正文**并自动滚动高亮到 `[start, end]`，**不提供全书目录和上下章切换**；「补充资料」主标签页中《大地巡旅》依然保持不开放全文浏览，避免形成通用电子书阅读器。
6. **兜底跳转（`link_kind = 'wiki'` / `'url'`）**
   - 若 `target` 为 `http://` / `https://` 外部链接（如 B 站特别映像 PV）：标明 `url`，点击调用系统打开外部链接（并保留长按复制）；
   - 若 `target` 为非空 PRTS 页面名且以上本地库均未命中（如站外 `ORACLE_DATABASE`、`泰拉记事` 网页活动）：标明 `wiki`；点击后**推入独立的轻量内置 WebView 页**（复用 `WikiSiteAdapter` 主题同步脚本，顶栏带返回、关闭与「在 Wiki 标签页打开」按钮），不清空当前图谱路由栈，按返回键即可回到刚才的横屏图谱节点（实现方建议，待复核）。

### 8.3 实体识别、缩略图解析与双向联动
- **正文实体与立绘预览（实现方建议，待复核）**：右侧年表事件抽屉正文直接复用阅读器与问答现有的 `highlightNamesProvider` + `showPortraitPreview`（无本地美术包时自动降级，保持全 App 行为一致）；为 `showAnchoredCard` 与 `PortraitSheet` 补充横屏高度上限适配，从立绘卡点「更多」或进入干员/条目页前先恢复未锁定方向。
- **微观事件缩略图优先级**（纯本地查询，无网络依赖）：
  1. 若该事件关联了已解析的 `story_id`，从本地 `arklores_story_art_zh.db` 取该篇剧情的首张 CG / 场景图；
  2. 否则取正文首位命中角色（且本地 `portrait_bases` 存在立绘）的头像裁切；
  3. 否则显示该年代/平行世界的简洁工业占位方块（如平行世界显示 `???`）。
- **反向入口与多事件限定筛选模式（实现方建议，待复核）**：
  - `CollectionPage`（故事集页）顶部增加「在曲谱中查看」（当该集合属于某条曲谱时）与「年表事件（N 条）」（当有年表事件引用该集合下任意剧情或集合本身时）；
  - `OperatorPage`（干员页）与 `EntryPage`（肉鸽/模组等条目页）当存在反向年表引用时，在信息区提供「年表相关事件（N 条）」入口；
  - 当反向入口（含曲谱抽屉跳年表）命中的事件数 `N > 1` 时，年表以**限定筛选模式**打开：自动聚焦首条命中事件并展开抽屉，画布高亮命中节点、淡化非命中节点，顶部显示可一键关闭的筛选标签（如 `筛选：阿米娅（12 条）×`），抽屉底部的 `< 1/N >` 支持**跨年代**顺序翻阅全部 N 条关联事件；
  - `TimelineTool`（AI 问答工具）同步输出扩展后的 `entry_id` / `collection_id` 提示，使问答也能感知干员档案与肉鸽出处。

---

## 9. 留给实现者决定的细节

以下细节无需再次确认，实现时由开发者按工程最佳实践自行定夺：
- 共享图谱引擎的内部文件拆分与 Provider 组织方式（建议放在 `lib/features/library/hex_graph/` 与 `lib/core/library/`）；
- 宏观与微观动态布局算法的具体行列步进常量微调（需满足：严格六边形顶点对齐、中心出线、`Δcol` 间隔防贴边、所有节点零重叠、且支持任意数量年代/曲谱/事件）；
- 搜索面板在横屏下的具体交互形态（顶部窄输入栏 + 左侧浮层命中列表，点中直接飞向节点）；
- `OperatorPage` 接收可选 `focusSection` 参数时的滚动实现方式；
- 旧版临时测试文件 [tactical_hex_demo_spike_test.dart](file:///c:/Users/hhikr/Desktop/ArkLores/test/features/library/tactical_hex_demo_spike_test.dart) 在正式实现和正式测试落地后删除清理。

---

## 10. 验证与验收标准

1. **构建期与解析器单元测试**：
   - 覆盖标准剧情、二级后缀剧情（`15-17 “她”/END/SP2`）、干员密录、干员档案、干员模组、悖论模拟、集成战略结局与收藏品、生息演算结局、情报处理室、活动文本、《大地巡旅》章节与小节定位、外部 URL 保留及旧库无新列时的降级兼容。
   - 针对实时 PRTS 泰拉年表样本做回归统计，确认本地可直达出处显著提升（目标覆盖剧情 + 干员/模组/密录 + 集成战略/生息 + 活动/情报 + 《大地巡旅》）。
2. **图谱几何与交互 Widget 测试**：
   - 宏观与微观视图在 20:9 横屏下的原生截图验收（验证中心出线、零贴边绕行、零重叠、抽屉避让相机平移、单击空白处隐藏/唤回 HUD、旋屏切换竖屏退路、减少动效模式无异常）。
   - 全量 `test/guards/` 守卫测试与 `flutter analyze` 零错误通过。
