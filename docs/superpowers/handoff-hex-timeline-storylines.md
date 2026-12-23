# 泰拉年表与曲谱横屏六边形图谱 — 工程交接文档

**更新日期**：2026-12-19  
**仓库路径**：`c:\Users\hhikr\Desktop\ArkLores`  
**当前分支**：`feat/hex-timeline-storylines`（基于 `7f3aad6`，HEAD：`e900a26`）

---

## 1. 背景与参考文档

本分支实现了「泰拉年表（`TerraTimelinePage`）」与「所有故事 → 曲谱（`StoryMovementsPage`）」统一的默认横屏沉浸式六边形点阵图谱引擎，以及年表出处与本地知识库、内置《大地巡旅》的双向链接。

核心设计规范与实施计划均已落盘，接手前建议先读：

- 设计规范：`docs/superpowers/specs/2026-12-15-terra-timeline-storylines-hex-graph-design.md`
- 实施计划：`docs/superpowers/plans/2026-12-15-terra-timeline-storylines-hex-graph.md`

---

## 2. Git 状态与工作区边界（务必注意）

### 2.1 本分支提交记录（`7f3aad6..e900a26`，共 10 个提交，可独立编译通过）

```text
e900a26 fix(hex-graph): resolve code review findings for stacked scopes, async material load, scroll focus, and layout
66b3c1c chore(library): include StoryArchives queries, l10n, and shelf entry required by storylines hex graph
b63b8f5 feat(library): add reverse timeline and storyline links and production hex graph tests
2dd4aba feat(storylines): unify StoryMovementsPage onto shared landscape hex graph engine
2907188 feat(timeline): redesign TerraTimelinePage with landscape hex graph and full source linking
82115ce feat(hex-graph): add interactive viewport, camera avoidance, HUD chrome, and landscape portrait preview
c5293bb feat(hex-graph): add shared hex tessellation geometry, edge router, and painters
4d44a8d feat(hex-graph): add immersive orientation scope, inline wiki page, and ask draft handoff
e872c6c feat(timeline): match bundled Terra Lore chapters and support citation-scrolled chapter view
c43d1c9 feat(timeline): add deterministic dual-layer knowledge base source resolver
```

### 2.2 工作区中原有未提交改动（禁止误 revert，也不要随本功能混交）

以下未提交文件属于本任务之前已经存在的美术源切回 Arkwaifu、自动化建库脚本、文档与本地打包脚本改动，与图谱功能无关：

- `android/gradle.properties`
- `docs/GAMEDATA_BUILD_PIPELINE.md`、`docs/KNOWN_ISSUES.md`、`docs/PORTRAITS.md`
- `lib/features/materials/materials_page.dart`
- `test/features/ai/ux_issue33_and_bookmarks_test.dart`
- `tools/install_local.ps1`、`tools/release_app.ps1`
- `tools/kb_bot/kb_bot.py`、`tools/kb_bot/test_kb_bot.py`
- `tools/portraits/*`（含删除的 `fetch_assets.py` 与新增的 `fetch_arkwaifu.py`）
- `docs/superpowers/`（未跟踪的设计/计划/交接文档）

---

## 3. 代码结构与职责总览

### 3.1 数据层：知识库出处双层解析 + 《大地巡旅》匹配

| 文件 | 职责 |
|---|---|
| `lib/core/gamedata/terra_timeline.dart` | 新增 `TimelineLinkKind`、`ResolvedTimelineLink`；`TimelineSource` 增加可选 `linkKind` / `linkId` / `linkAnchor`；`loadTerraTimeline` 通过 `PRAGMA table_info(terra_timeline_sources)` 探测列结构，兼容旧 5 列数据库；新增 `timelineEventIdsForCollection`、`timelineEventIdsForEntry`、`formatTimelineSourceHint`。`gamedataSchemaVersion` 保持 `5` 不变。 |
| `lib/core/gamedata/terra_timeline_source_resolver.dart` | 确定性出处解析器（构建期 `terra_timeline_importer.dart` 与客户端旧库运行时回退共享同一套规则），按精确规则解析剧情、干员档案/模组/悖论模拟、集成战略/生息演算条目、活动/情报处理室合集、内置《大地巡旅》、站内 PRTS Wiki 与外部 URL。 |
| `lib/core/gamedata/build/terra_timeline_importer.dart` | 保留 `[https://... label]` 外部 URL，建库时调用 `TerraTimelineSourceResolver` 写入扩展列与联合索引 `idx_terra_timeline_sources_link`。 |
| `lib/core/llm/tools/timeline_tool.dart` | 在 AI 工具输出中透出 `formatTimelineSourceHint`。 |
| `lib/core/library/terra_material_matcher.dart` | 将年表中的《大地巡旅》出处标签（支持 `大地巡旅：`、`《大地巡旅》`、`《明日方舟官方设定集：大地巡旅》`、章号 `4.x`/`5.x` 区分种族与国家同名章节、`§` 子节锚点）匹配到内置 `sourceId == 'terra'` 文档及最相关段落区间。 |
| `lib/features/library/material_pages.dart` | `MaterialReaderPage` 新增 `showFullChapter`（默认 `false`）。仅在年表出处跳转时传入 `true`，展示该单章全文并自动滚动到高亮引用段落，不提供全书目录或前后章翻页。`SupplementalMaterialsView` 保持原样未改。 |

### 3.2 跨页交接与沉浸式方向管理

| 文件 | 职责 |
|---|---|
| `lib/main.dart` | 暴露全局 `appRouteObserver` 并挂载到 `MaterialApp.navigatorObservers`。 |
| `lib/features/library/hex_graph/immersive_graph_scope.dart` | 基于 `RouteAware` 管理横屏锁定（`landscapeLeft/Right`）与 `SystemUiMode.immersiveSticky`；内部通过静态活跃集合 `_activeLandscapeScopes` 防止多层图谱路由（如曲谱 → 泰拉年表）弹出时 `dispose()` 误覆盖下层图谱的横屏状态；提供 `pushSubpageFromGraph` 统一释放方向并推入竖屏/常规子页。 |
| `lib/features/wiki/inline_wiki_page.dart` | 站内 WebView 页面（`InAppWebView` + PRTS 顶栏清理），按返回回到横屏图谱；仅在 `prts.wiki` 域名下显示「在 Wiki 标签页打开」按钮。 |
| `lib/shared/providers/handoff_provider.dart` & `lib/features/ai/ai_chat_page.dart` | `AskDraftRequest` / `askDraftRequestProvider` / `openAskWithTimelineDraft` 实现年表抽屉「问 AI」切到对话页并预填 `record:timeline/<id>` 草稿，不自动发送、不清空当前会话。 |
| `lib/features/library/portrait_preview.dart` & `portrait_sheet.dart` | 适配横屏高度上限，增加 `beforeNavigate` 回调，点击「查看干员档案 / 前往资料库」前先释放横屏锁定。 |

### 3.3 共享横屏六边形点阵图谱引擎

| 文件 | 职责 |
|---|---|
| `lib/features/library/hex_graph/hex_geometry.dart` | 轴向六边形坐标 `HexCoord`、平面顶顶点图 `HexVertexGraph`、低饱和两档连线色板 `HexLinePalette`、`centerAlignedPort`、`nearestVertexTowards`、禁止沿区块外边贴边爬行的 `findHexEdgePath(..., blockedEdges:)`、横向卡中心出线 `routeHorizontalCardEdge`。 |
| `lib/features/library/hex_graph/hex_graph_painters.dart` | `HexDotPaperBackdrop`（点状网格纸背景）、`MacroCenterLinkedHexPainter`、`CrossEdgeNameplate`、`MicroStrictHexEdgePainter`（含根据最高卡片位置动态排布的阶段标尺 `PhaseHeaderSpec`）、`CompactSquareNodeTile`（含 `isBranchPortal` 前置/后续入口卡）、`BoundaryPortalPlate`。 |
| `lib/features/library/hex_graph/hex_graph_viewport.dart` | `HexGraphCameraController`（含 `leftBiasFraction` 避让右侧 40% 抽屉、线性减速滑行、`extraRightPad` 展开抽屉时的右侧平移边界）与 `HexGraphViewport`（独立 `RepaintBoundary`、视口裁剪、左侧 20px 系统返回手势留白、即时单击切 HUD + 280ms 时间戳双击复位）。 |
| `lib/features/library/hex_graph/hex_graph_chrome.dart` | `CornerHudOverlay`（四角精简 HUD，全部按键 ≥ 48×48 触控区）、`RightInspectorDrawerShell`（右侧约 40% 抽屉，窄屏下限保护防溢出）、`GraphSearchOverlay`。 |

### 3.4 业务页面与双向入口

| 文件 | 职责 |
|---|---|
| `lib/features/library/hex_graph/terra_timeline_layout.dart` | 年表宏观交错年代链（`Δcol = 3`，相邻 3~5 条密铺边零贴边连接，平行世界独立底部分支）与微观事件链（按时间桶防垂直高塔、主链交错 `Δrow` 摆动、零卡片重叠、与阶段标尺零碰撞）。 |
| `lib/features/library/terra_timeline_page.dart` | 泰拉年表主页面：横屏局部覆写 `themeProvider` 为 `AppTheme.ark`，支持曲谱叠加高亮、年代速览条、右侧 40% 抽屉（`NameLinkedText` + `showPortraitPreview` + 混合出处按钮 + 问 AI + 跨年代 `< 1/N >`）、限定筛选模式（`scopedEventIds`）、`PopScope` 逐级返回（搜索 → 抽屉 → 微观 → 宏观 → 退出）、完整竖屏退路列表（含 `NameLinkedText`、限定筛选条与年代同步）。 |
| `lib/features/library/hex_graph/storyline_graph_layout.dart` | 曲谱真实跨线提取 `extractStorylineCrossEdges`（仅来源于真实 `BEFORE`/`AFTER` 节点，零假边）、宏观枢纽+外环+外围独立/离散区块排布、连续曲谱微观交错链（上 `BEFORE` / 下 `AFTER` 入口卡）与离散曲谱无假边点阵网格。 |
| `lib/features/library/story_archives_page.dart` | `StoryArchivesPage`（搜索 + 曲谱/分类入口 + 列表）与 `StoryMovementsPage`（支持 `initialStorylineId` / `focusCollectionId` 直达，默认横屏曲谱图谱 + 右侧故事集抽屉 + `PopScope` 逐级返回 + 竖屏列表退路）。 |
| `lib/features/library/collection_page.dart` | 头部新增「在曲谱中查看」与「年表事件（N 条）」反向入口。 |
| `lib/features/library/operator_page.dart` & `entry_page.dart` & `reading_text.dart` | 头部新增「年表相关事件（N 条）」；`OperatorPage(focusSection:)` 透传至 `ProfileSliver`，自动展开目标章节并对懒加载长档案多帧定位滚动到位。 |

---

## 4. 必须遵守的硬性约束与红线

1. **禁止在本阶段加入「证据板」功能或按钮**：证据板留待图谱风格在真机打磨定型后再单独设计，抽屉底部不得出现证据板按钮。
2. **禁止改动 `gamedataSchemaVersion`**：保持为 `5`，确保旧知识库无需强删重建即可正常运行。
3. **《大地巡旅》版权与展示边界**：保持 `SupplementalMaterialsView` 不可随意全书浏览；`MaterialReaderPage(showFullChapter: true)` 只能从年表引用出处触发，不添加目录、全书搜索或上下章翻页按钮。
4. **设计守卫测试不可违背**（见 `test/guards/`）：
   - 禁止 `CircularProgressIndicator`、`RefreshIndicator`、`BoxShadow`、`elevation > 0`、`Colors.green/red/amber/orange`、原生 Material `Switch` / `SegmentedButton` / `showModalBottomSheet` / `ElevatedButton` / `OutlinedButton` / `FilledButton` / `TextButton`、`AppBar`。
   - 禁止圆角与圆形形状（`BorderRadius.circular`、`BoxShape.circle`、`ClipOval`），全部采用直角/切角工业控件；图标只用 `_sharp` 变体。
   - 禁止弹簧曲线（`easeOutBack` / `elastic` / `bounce`）；字号不得小于 `12`。
5. **协作与沟通规范**：
   - 沟通和文档中**禁止使用任何比喻或类比**。
   - 禁止在代码、文档、提交、PR 中写入助手/模型署名或归属声明。
   - Shell 为 Windows PowerShell 5.1：使用 `;` 分隔命令，不要使用 `&&` / `||`。

---

## 5. 已知局限、延后项与真机排查重点

用户在手机上已经安装了基于 `e900a26` 编译的 `ArkLores-1.1.1-local.apk`，反馈「还有问题」时优先从以下已知薄弱点和真机差异切入：

### 5.1 已知延后项（代码评审记录的 Minor 项）

1. **曲谱微观切竖屏跳转粒度**：`StoryMovementsPage` 当前在微观视图点右上旋屏按钮会切回曲谱总列表，而非直接展示当前曲谱的 `StorylineDetailPage(group: activeGroup)`。
2. **曲谱抽屉「继续阅读」按钮**：`_StorylineCollectionInspector` 当前仅展示「阅读首篇剧情」，尚未读取 `readingProgressProvider` 在已有阅读进度时切换为「继续阅读」并续读上次进度。
3. **泰拉年表曲谱叠加匹配精度**：`TerraTimelinePage` 当前通过故事集名称子串匹配 `source.label`，对于来源只写主线章号（如「第十四章：…」而不含故事集名「慈悲灯塔」）的事件可能漏高亮。
4. **搜索框双边框**：`GraphSearchOverlay` 里的 `TextField` 未显式覆盖 `enabledBorder: InputBorder.none` 与 `focusedBorder: InputBorder.none`，会继承全局 `inputDecorationTheme` 的边框。
5. **未使用的辅助导出**：`lib/features/library/material_pages.dart` 中的 `openTimelineCitedMaterial` 目前未被 `TerraTimelinePage` 调用（年表页通过 `pushSubpageFromGraph` 自行推入 `MaterialReaderPage`）。
6. **旧 5 列知识库的反向入口覆盖范围**：在知识库尚未重新建库（写入 `link_kind`/`link_id`/`link_anchor`）之前，手机上旧库里的 `timelineEventIdsForEntry` 返回空列表（干员页/条目页暂不显示「年表相关事件」），`timelineEventIdsForCollection` 仅能覆盖 `story_id` 已关联的事件；触发一次 VPS/本地重建知识库后会自动补齐。

### 5.2 真机重点排查方向（用户反馈具体现象后按此核对）

1. **真实大数据量下的宏观/微观排版密度与坐标尺度**：
   - 真实 PRTS 泰拉年表包含 14+ 个年代、单年（如 1097 年）超过百条事件；真实曲谱有 14 组。
   - 检查 `terra_timeline_layout.dart` 中单年百条事件在 `Δcol = 5` 横向展开后的画布宽度（`worldSize.width`）、初始相机位置与缩放上下限（`minScale: 0.75`）是否适合单指滑览，以及 `PhaseHeaderSpec` 标尺在长画布中是否容易超出视野或遮挡顶部 HUD。
   - 检查 `storyline_graph_layout.dart` 在真实 14 组曲谱下 `hubSlots` / `outerSlots` 是否有标签（`CrossEdgeNameplate`）互相压盖、或区块与文字重叠。
2. **真实美术包（`StoryArtPack`）加载与裁切效果**：
   - 单元测试中没有真实 `StoryArtPack`，卡片显示 `//` 占位符。真机加载立绘/场景后，检查 `CompactSquareNodeTile` 中 `Transform.scale(scale: 1.75, alignment: Alignment(0, -0.58))` 裁切是否偏位，以及 `timelineEventThumbProvider` 在大量节点同屏时的解码帧率与内存占用。
3. **横竖屏切换与系统手势体感**：
   - 检查进入/退出横屏时是否出现短暂竖屏布局闪帧或 `MediaQuery.sizeOf(context)` 尚未完成旋转时 `_centerMacro` / `_focusMicroNode` 基于旧尺寸计算了相机偏移（**高概率真机问题**：`initState` 的首帧 post-frame callback 可能在系统真正完成横屏旋转之前执行，导致初始相机位置偏移，应在 `LayoutBuilder` 检测到视口宽高变化时自动重新居中/对焦一次）。
   - 检查全面屏挖孔/安全区（`MediaQuery.paddingOf(context)`）在横屏左右两侧对 HUD、边界入口卡与抽屉的避让。
4. **旧库运行时出处解析命中率**：
   - 如果手机当前还是旧 5 列知识库，每次点开年表都会走 `terraTimelineResolverProvider` 运行时回退；检查真实 PRTS 标签格式（如干员密录、集成战略收藏品/月度小队、生息演算节点、《大地巡旅》页码格式）是否仍有未命中或误命中的条目。
5. **触摸命中与误触**：
   - 检查 `HexGraphViewport` 单击空白切换 HUD 与点击卡片/铭牌的手势竞争，以及双指缩放切回宏观（`zoomOutThreshold: 0.78`）是否过于敏感或难触发。

---

## 6. 常用验证与安装命令（Windows PowerShell 5.1）

```powershell
# 静态分析（当前状态：0 issues）
flutter analyze

# 全量守卫 + 年表 + 大地巡旅 + 图书馆测试（当前状态：133 pass / 0 fail）
flutter test test/guards/ test/core/gamedata/terra_timeline_test.dart test/core/library/terra_material_matcher_test.dart test/features/library/

# 仅跑图谱引擎专项测试
flutter test test/features/library/hex_graph/

# 重新渲染 5 张 20:9 生产级组件截图（示例输出到 build\shots）
$env:ARKLORES_SHOT_DIR = 'c:\Users\hhikr\Desktop\ArkLores\build\shots'
flutter test test/features/library/hex_graph/hex_graph_screenshots_test.dart
Remove-Item Env:ARKLORES_SHOT_DIR -ErrorAction SilentlyContinue

# 本地编译正式签名 Release APK 并直接安装到 USB 连接的手机
.\tools\install_local.ps1 -Build
```

---

## 7. 接手建议步骤

1. 先向用户收集真机测试发现的具体问题列表（配截图或复现路径）。
2. 优先排查「5.2 第 3 点：横屏旋转完成前的首帧相机对焦偏移」与「真实 14 组曲谱 / 百条年表事件的真机布局密度与标签碰撞」。
3. 每修一项先补对应单元测试/Widget 测试（覆盖真实数据规模与边界条件），修改后运行 `flutter analyze` 与 `flutter test test/guards/ test/features/library/hex_graph/`，再用 `.\tools\install_local.ps1 -Build` 装机复测。
4. 全部真机问题收尾后，再与用户确认是否将 `feat/hex-timeline-storylines` 合并回主分支，以及是否触发一次知识库重建以启用完整的预解析反向索引。
