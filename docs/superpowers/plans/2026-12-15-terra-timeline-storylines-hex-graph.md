# 泰拉年表与曲谱统一六边形图谱与知识库链接实施计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 为泰拉年表与所有故事·曲谱建设共享的默认横屏沉浸式六边形图谱引擎，并通过混合双层解析打通年表出处与本地知识库条目及内置《大地巡旅》章节的双向直连。

**Architecture:** 拆分为三层：（1）纯 Dart 确定性出处解析层，同时供 `terra_timeline_importer.dart` 构建期写入可选列与客户端旧库运行时兜底，并独立匹配 `MaterialStore('terra')` 的 96 篇《大地巡旅》文档；（2）共享六边形图谱引擎（`lib/features/library/hex_graph/`），封装平顶正六边形点阵纸、严格沿密铺边且禁贴边的 A* 寻路、矩阵相机与避让动画、四角 HUD、右侧 40% 抽屉及 `ImmersiveGraphScope` 横竖屏守卫；（3）泰拉年表与曲谱的动态布局与双向反向入口。

**Tech Stack:** Flutter 3 / Dart (`CustomPainter`, `Matrix4`, `RouteAware`, `SystemChrome`), Riverpod (`flutter_riverpod`), `sqflite_common` / `sqflite_common_ffi`, `flutter_inappwebview` (轻量内置 Wiki 页), `flutter_test`.

**Spec:** `docs/superpowers/specs/2026-12-15-terra-timeline-storylines-hex-graph-design.md`

## Global Constraints

- 不得修改 `gamedataSchemaVersion`（保持为 `5`）；新增表列均为可选列且读库前通过 `PRAGMA table_info` 兼容旧库。
- 严格通过 `test/guards/design_rules_test.dart`、`test/guards/square_shapes_test.dart`、`test/guards/floating_docks_test.dart`、`test/guards/no_special_case_test.dart`：禁止圆角、圆形、投影、`elevation: [1-9]`、`Colors.green/red/amber/orange`、Material 原生按钮/开关/底弹、`AppBar`、`_rounded`/`_outlined` 图标、弹簧/回弹曲线、`fontSize < 12`。
- 所有动效仅允许 `Motion.snap` / `Motion.mech` / `Motion.ease`，并通过 `Motion.of(context, ...)` 支持系统减少动效；禁止任何无操作常驻循环动画。
- 所有可点击控件热区至少 `48×48`；纯图标按钮必须提供 `tooltip`。
- 横屏图谱页局部覆写 `themeProvider` 为 `AppTheme.ark`（固定冷灰点阵 + 蓝色主链 + `#16181C` 深色抽屉）；竖屏列表退路跟随 App 当前浅色/深色主题。
- 仅在从泰拉年表出处打开《大地巡旅》时展示该被引用的单章正文并自动滚动高亮匹配段落；「补充资料」主标签页不开放《大地巡旅》全文浏览或全书目录。
- 暂不开发证据板，详情抽屉底部不显示证据板按钮。

## Review Focus

- **旧库缺列与未预解析出处**：安装旧版数据库（`terra_timeline_sources` 无 `link_kind`/`link_id`/`link_anchor` 列且仅有标准剧情 `story_id`）时，读库不得报错，运行时兜底必须仍能解析干员档案、模组、密录、集成战略与《大地巡旅》——由 **Task 1** 测试锁定。
- **超大日期桶与纯《大地巡旅》年代**：同一 `time_label`（如 `时间未知`）包含 15+ 条事件或某年代全为非剧情出处时，微观布局必须自动将超出上下各 1 张分支的节点顺延至水平交错主链，节点卡片边界互不重叠且全部连线严格走密铺边——由 **Task 6** 测试锁定。
- **无剧情美术包降级**：本机未安装 `arklores_story_art_zh.db` 时，微观事件卡片正常显示工业占位块，抽屉正文人名下划线与立绘预览安全降级不抛异常——由 **Task 6** 测试锁定。
- **浅色主题进入横屏图谱再切竖屏**：App 全局处于 `EndfieldThemeTokens` 浅色主题时，横屏图谱与深色抽屉保持高对比深色 token，切至竖屏退路后恢复浅色主题——由 **Task 6** 测试锁定。
- **系统减少动效模式**：`MediaQuery(disableAnimations: true)` 下，层级下钻、抽屉开合、HUD 显隐、相机跳转均一步到位且不卡死中间态——由 **Task 5** 与 **Task 8** 测试锁定。

---

## File Structure

| 文件路径 | 操作 | 单一职责 |
| --- | --- | --- |
| `lib/core/gamedata/terra_timeline.dart` | Modify | 扩展 `TimelineSource`（`linkKind`/`linkId`/`linkAnchor`）、兼容旧库列检查、新增反向查询（按 `collectionId`/`entryId` 查年表事件） |
| `lib/core/gamedata/terra_timeline_source_resolver.dart` | Create | 纯 Dart 确定性出处解析器（构建期预解析与客户端旧库兜底共用）：二级后缀剧情、干员密录、干员档案、模组、悖论模拟、集成战略/生息、活动文本/时装/情报处理室、《大地巡旅》、Wiki/外链 |
| `lib/core/gamedata/build/terra_timeline_importer.dart` | Modify | 保留 `[https://... 标题]` 外部 URL，构建期调用 `TerraTimelineSourceResolver` 写入可选列与反向索引 |
| `lib/core/agent/tools/timeline_tool.dart` | Modify | 输出扩展出处（`entry_id` / `collection_id` / `大地巡旅`）给问答工具 |
| `lib/core/library/terra_material_matcher.dart` | Create | 按章节标题/小节名匹配内置 `MaterialStore('terra')` 文档，并用事件年份/实体/关键词打分定位高亮段落 `[start, end]` |
| `lib/features/library/material_pages.dart` | Modify | `MaterialReaderPage` 增加 `showFullChapter`（仅限年表出处调用）与 `openTimelineCitedMaterial`，不改补充资料页全文限制 |
| `lib/shared/providers/handoff_provider.dart` | Modify | 新增 `AskDraftRequest` 与 `askDraftRequestProvider`（跨标签预填问答输入框） |
| `lib/main.dart` | Modify | 导出并注册全局 `appRouteObserver`（`RouteObserver<ModalRoute<void>>`） |
| `lib/features/ai/ai_chat_page.dart` | Modify | 监听 `askDraftRequestProvider`，将文本预填进 `_controller`（不自动发送），无 API Key 时提示并引导设置 |
| `lib/features/wiki/inline_wiki_page.dart` | Create | 可推入的轻量内置 WebView 页（复用 `WikiSiteAdapter` 主题脚本，带返回/关闭/「在 Wiki 标签页打开」） |
| `lib/features/library/hex_graph/immersive_graph_scope.dart` | Create | `RouteAware` 横竖屏沉浸式守卫（`immersiveSticky`、切子页恢复 `[]`、`didPopNext` 还原图谱方向、保留左侧 `20px` 返回边缘） |
| `lib/features/library/hex_graph/hex_geometry.dart` | Create | 平顶正六边形坐标、`_HexVertexGraph`、禁贴边 `blockedEdges` A* 寻路、中心凸顶点端口选择、统一两档连线色板 |
| `lib/features/library/hex_graph/hex_graph_painters.dart` | Create | 点阵纸底图、宏观正六边形聚类绘制与铭牌、微观 `54×54` 居中肖像卡、跨曲谱入口卡、边界跳转牌与严格密铺边绘制 |
| `lib/features/library/hex_graph/hex_graph_viewport.dart` | Create | 矩阵缩放/拖拽/短距离线性减速、双击复位、缩小回宏观手势、相机动画与抽屉避让左移、视口节点裁剪 |
| `lib/features/library/hex_graph/hex_graph_chrome.dart` | Create | 四角极简 HUD（支持单击空白处收起/唤回）、右侧 40% 详情抽屉外壳、横屏顶部搜索条与命中浮层 |
| `lib/features/library/portrait_preview.dart` | Modify | `showAnchoredCard` 增加横屏可用高度上限适配与可选 `beforeNavigate` 回调 |
| `lib/features/library/portrait_sheet.dart` | Modify | `showPortraitSheet` 增加横屏紧凑高度适配与可选 `beforeNavigate` 回调 |
| `lib/features/library/hex_graph/terra_timeline_layout.dart` | Create | 泰拉年表动态宏观布局（14+ 年代 `Δcol=3` 交错链 + 底部平行世界 + 曲谱叠加）与微观确定性分桶交错布局 |
| `lib/features/library/terra_timeline_page.dart` | Modify | 改造为默认横屏六边形图谱（宏观↔微观下钻、右侧事件抽屉、限定筛选模式跨年代 `< 1/N >`、竖屏列表退路） |
| `lib/features/library/hex_graph/storyline_graph_layout.dart` | Create | 曲谱真实跨线拓扑动态宏观布局（无假边、无分隔虚线）与连续/离散微观布局 |
| `lib/features/library/story_archives_page.dart` | Modify | `StoryMovementsPage` 接入默认横屏曲谱图谱 + 竖屏列表退路 |
| `lib/features/library/storyline_detail_page.dart` | Modify | 支持以指定曲谱微观图谱直开，原竖屏列表作为竖屏退路复用 |
| `lib/core/library/library_provider.dart` | Modify | 新增年表反向引用 Provider 与图谱事件缩略图解析 Provider |
| `lib/features/library/collection_page.dart` | Modify | 顶部增加「在曲谱中查看」与「年表事件（N 条）」反向入口 |
| `lib/features/library/operator_page.dart` | Modify | 支持可选 `focusSection` 定位档案分节，并增加「年表相关事件（N 条）」反向入口 |
| `lib/features/library/entry_page.dart` | Modify | 肉鸽/模组/生息等条目页增加「年表相关事件（N 条）」反向入口 |
| `test/features/library/tactical_hex_demo_spike_test.dart` | Delete | 正式实现与正式截图测试完成后清理临时 spike |

---

### Task 1: 扩展 `terra_timeline` 数据模型与确定性出处解析器（构建期 + 运行时共用）

**Files:**
- Create: `lib/core/gamedata/terra_timeline_source_resolver.dart`
- Modify: `lib/core/gamedata/terra_timeline.dart`
- Modify: `lib/core/gamedata/build/terra_timeline_importer.dart`
- Modify: `lib/core/agent/tools/timeline_tool.dart`
- Test: `test/core/gamedata/terra_timeline_test.dart`

**Interfaces:**
- Consumes: `story_catalog`, `collections`, `entries`, `entry_links` (schema v5 tables)
- Produces:
  - `enum TimelineLinkKind { story, entry, collection, material, wiki, url }`
  - `class ResolvedTimelineLink { const ResolvedTimelineLink({required this.kind, required this.id, this.anchor}); final TimelineLinkKind kind; final String id; final String? anchor; }`
  - `class TimelineSource { const TimelineSource({required this.label, this.target, this.storyId, this.linkKind, this.linkId, this.linkAnchor}); }`
  - `class TerraTimelineSourceResolver { static Future<TerraTimelineSourceResolver> load(DatabaseExecutor db); ResolvedTimelineLink? resolve(String label, String? target); }`
  - `Future<List<String>> timelineEventIdsForCollection(DatabaseExecutor db, String collectionId)`
  - `Future<List<String>> timelineEventIdsForEntry(DatabaseExecutor db, String entryId)`

- [ ] **Step 1: Write failing tests in `test/core/gamedata/terra_timeline_test.dart`**

新增测试组 `TerraTimelineSourceResolver & extended schema`：
1. `_parseSources` 保留 `[https://www.bilibili.com/video/BV1rG411y7W3 追溯泰拉]` 的外部 URL 为 `target`。
2. `TerraTimelineSourceResolver.resolve` 逐一断言以下全部类型唯一精确命中：
   - 二级后缀剧情：`('第十五章：15-17 行动后', '15-17 “她”/END/SP2')` → `kind: story`
   - 干员密录：`('凯尔希：干员密录：长路至此', '凯尔希/干员密录/1')` → `kind: story`
   - 干员档案：`('Mon3tr：档案资料四', 'Mon3tr#干员档案')` → `kind: entry`, `anchor: '档案资料四'`
   - 干员模组：`('阿米娅：模组【DWDB-221E】基础信息', '阿米娅#DWDB-221E')` → `kind: entry`
   - 悖论模拟：`('某干员：悖论模拟', '某干员#悖论模拟')` → `kind: entry`
   - 集成战略结局与收藏品：`('傀影与猩红孤钻：收藏品：高卢长袍 - 背景介绍', '傀影与猩红孤钻/长生者宝盒#180')`、`('岁的界园志异：结局四 - 无中生有', 'RO5-END-4/NBT')` → `kind: entry` 或 `story`
   - 生息演算结局：`('沙中之火：结局3', 'RA-END-3/NBT')` → `kind: entry` 或 `story`
   - 情报处理室：`('骑兵与猎人', '情报处理室#骑兵与猎人')` → `kind: collection`
   - 活动文本/时装：`('愚人号：随身背包：染血的纽扣', '愚人号/审判庭纪要#随身背包')` → `kind: entry`
   - 《大地巡旅》：`('大地巡旅：5.17 大炎纵览', '大地巡旅')` 与 `('大地巡旅：附录 泰拉纪年§历法与记年', '大地巡旅')` → `kind: material`, `id: '5.17 大炎纵览'` / `anchor: '历法与记年'`
   - 外部 URL：`('追溯泰拉', 'https://www.bilibili.com/video/BV1rG411y7W3')` → `kind: url`
   - 未命中本地条目的 PRTS 页：`('ORACLE DATABASE：销钉', 'ORACLE_DATABASE/index/pv4')` → `kind: wiki`
3. 旧库兼容测试（Review Focus #1）：建一张仅含 `(event_id, sort, label, target, story_id)` 五列的旧 `terra_timeline_sources` 表，调用 `loadTerraTimeline(db)` 不报错，且用 `TerraTimelineSourceResolver.load(db)` 运行时补齐未预解析出处。
4. 反向查询测试：`timelineEventIdsForCollection(db, collectionId)` 与 `timelineEventIdsForEntry(db, entryId)` 返回关联事件 ID 列表并去重保序。

- [ ] **Step 2: Run tests to verify failure**

Run: `flutter test test/core/gamedata/terra_timeline_test.dart`
Expected: FAIL（`TerraTimelineSourceResolver`、`linkKind` 等未定义）。

- [ ] **Step 3: Implement `TerraTimelineSourceResolver` in `lib/core/gamedata/terra_timeline_source_resolver.dart`**

实现内存索引加载（仅执行 4 条轻量 `SELECT`：`story_catalog`、`collections`、`entries`、`entry_links`）与按规格 §8.2 顺序执行的纯函数 `resolve(String label, String? target)`：
- 名称规范化辅助函数：去除首尾空白、`【】《》“”""''`、全半角冒号前缀（如 `收藏品：`、`干员密录：`、`模组`）与尾部 ` - 背景介绍`/` - 描述`/`基础信息` 修饰。
- 严格唯一命中原则：任一候选集合 `hits.length == 1` 才返回绑定，多候选时不猜测并降级到下一规则（最终落至 `wiki`）。

- [ ] **Step 4: Update `terra_timeline.dart`, `terra_timeline_importer.dart`, and `timeline_tool.dart`**

- `lib/core/gamedata/terra_timeline.dart`：
  - `terraTimelineSourcesDdl` 增加 `link_kind TEXT`, `link_id TEXT`, `link_anchor TEXT` 及 `idx_terra_timeline_sources_link` 索引 DDL。
  - `loadTerraTimeline` 通过 `PRAGMA table_info(terra_timeline_sources)` 判断新列是否存在，旧库自动置空不报错。
  - 新增 `timelineEventIdsForCollection`（匹配 `story_catalog.collection_id = ?` 或 `(link_kind = 'collection' AND link_id = ?)` 或 `entries.collection_id = ?`）与 `timelineEventIdsForEntry`（匹配 `link_kind = 'entry' AND link_id = ?`）。
- `lib/core/gamedata/build/terra_timeline_importer.dart`：
  - `_parseSources` 检测到 `[https?://\S+\s+[^\]]+]` 且无 `[[...]]` 内部链接时，保留该 URL 作为 `ParsedTimelineSource.target`。
  - `writeTerraTimeline` 加载 `TerraTimelineSourceResolver`，同步写入 `story_id`（`kind == story` 时）与 `link_kind`/`link_id`/`link_anchor`；若表已存在但缺新列（旧库原地重导），先重建表或 `ALTER TABLE`。
- `lib/core/agent/tools/timeline_tool.dart` & `timelineEventText`：为非剧情但已解析 `linkKind`/`linkId` 的出处附注 `（entry:<id>）` / `（collection:<id>）` / `（大地巡旅）`。

- [ ] **Step 5: Run tests to verify pass**

Run: `flutter test test/core/gamedata/terra_timeline_test.dart test/guards/`
Expected: PASS（全部用例通过）。

- [ ] **Step 6: Commit**

```powershell
git add lib/core/gamedata/terra_timeline.dart lib/core/gamedata/terra_timeline_source_resolver.dart lib/core/gamedata/build/terra_timeline_importer.dart lib/core/agent/tools/timeline_tool.dart test/core/gamedata/terra_timeline_test.dart
git commit -m "feat(timeline): add deterministic dual-layer knowledge base source resolver"
```

---

### Task 2: 《大地巡旅》内置文档匹配器与单章引用高亮阅读入口

**Files:**
- Create: `lib/core/library/terra_material_matcher.dart`
- Modify: `lib/features/library/material_pages.dart`
- Test: `test/core/library/terra_material_matcher_test.dart`
- Test: `test/features/library/material_reader_timeline_test.dart`

**Interfaces:**
- Consumes: `MaterialDocument`, `MaterialBlock` (`lib/core/materials/material_document.dart`), `TimelineEvent`, `TimelineSource`
- Produces:
  - `class TerraMaterialMatch { const TerraMaterialMatch({required this.docId, required this.startBlock, required this.endBlock}); final String docId; final int startBlock; final int endBlock; }`
  - `TerraMaterialMatch? matchTerraMaterial(List<MaterialDocument> terraDocs, {required String sourceLabel, String? anchor, required String eventContent, int? eventYear})`
  - `void openTimelineCitedMaterial(BuildContext context, String pageId, int start, int end)`
  - `MaterialReaderPage({super.key, required this.pageId, this.start = 0, this.end, this.showFullChapter = false})`

- [ ] **Step 1: Write failing tests**

1. `test/core/library/terra_material_matcher_test.dart`：
   - 构造贴近 `terra.json.gz` 结构的 `MaterialDocument` 夹具（含 `大炎纵览`、`维多利亚`（含二级小节 `维多利亚 / 塔拉`）、`泰拉纪年`（含 `泰拉纪年 / 历法与记年`）、`乌萨斯`（同名种族篇与国家篇：国家篇 blocks 更多））。
   - 断言：
     - `sourceLabel: '大地巡旅：5.17 大炎纵览'` 命中 `大炎纵览` 文档，并在含事件年份/关键词的段落输出连续 `[start, end]`（长度 1–3）。
     - `sourceLabel: '大地巡旅：5.1.1 塔拉：寻找明天，遇见昨天'` 通过 block `heading` 命中 `维多利亚` 下的 `塔拉` 小节区间。
     - `sourceLabel: '大地巡旅：附录 泰拉纪年§历法与记年'` 命中 `泰拉纪年` 并限定在 `历法与记年` 小节。
     - `5.3 乌萨斯`（章节号 `5.*` 属于国家与地区）优先命中 `blocks.length` 更大的国家篇而非 9 段的种族短篇。
     - 无法命中任何章节时返回 `null`。
2. `test/features/library/material_reader_timeline_test.dart`：
   - 断言 `MaterialReaderPage(pageId: 'terra/x', start: 2, end: 3)` 默认（`showFullChapter: false`）仍仅渲染 P3–P4 与 `materialsCitedOnly` 提示（不破坏原有问答版权行为）；
   - 断言 `MaterialReaderPage(pageId: 'terra/x', start: 2, end: 3, showFullChapter: true)` 渲染整章内容、高亮 P3–P4 左侧 trace 线、且无任何上下章导航或全书目录按钮。

- [ ] **Step 2: Run tests to verify failure**

Run: `flutter test test/core/library/terra_material_matcher_test.dart test/features/library/material_reader_timeline_test.dart`
Expected: FAIL。

- [ ] **Step 3: Implement `matchTerraMaterial` in `lib/core/library/terra_material_matcher.dart`**

实现规则：
1. 从 `sourceLabel` 去除 `大地巡旅：` 与开头章节编号（正则 `^(?:附录\s*|\d+(?:\.\d+)*\s*)`），按 `§` 拆分章名与小节名；保留主章节号首位（`4` 偏向种族短篇，`5` 偏向国家长篇，用于解决 `乌萨斯` / `阿戈尔` 同名篇消歧）。
2. 先按规范化 `doc.title` 精确匹配；未命中则扫描所有文档的 `block.heading` 定位子节所在文档及子节起止行。
3. 在限定块范围内，按事件年份（权重 +4）、事件正文中 2–4 字中文实词与专名（每次命中 +2）对每段打分，选取得分最高的连续 1–3 段作为 `[startBlock, endBlock]`；全为 0 分时回退至限定范围首段。

- [ ] **Step 4: Update `lib/features/library/material_pages.dart`**

- `MaterialReaderPage` 增加 `final bool showFullChapter;`（默认 `false`）。
- 第 366 行条件改为 `if (_included(d) && !showFullChapter)`，使 `showFullChapter: true` 复用已有的 `CustomScrollView(center: center, ...)` 自动滚动定位并高亮 `start..end`；不添加任何上下章切换或全书目录。
- 导出 `openTimelineCitedMaterial(BuildContext context, String pageId, int start, int end)`。

- [ ] **Step 5: Run tests to verify pass**

Run: `flutter test test/core/library/terra_material_matcher_test.dart test/features/library/material_reader_timeline_test.dart test/guards/`
Expected: PASS。

- [ ] **Step 6: Commit**

```powershell
git add lib/core/library/terra_material_matcher.dart lib/features/library/material_pages.dart test/core/library/terra_material_matcher_test.dart test/features/library/material_reader_timeline_test.dart
git commit -m "feat(timeline): match bundled Terra Lore chapters and support citation-scrolled chapter view"
```

---

### Task 3: 跨标签「问 AI」预填、轻量内置 Wiki 页与 `ImmersiveGraphScope` 方向守卫

**Files:**
- Modify: `lib/shared/providers/handoff_provider.dart`
- Modify: `lib/main.dart`
- Modify: `lib/features/ai/ai_chat_page.dart`
- Create: `lib/features/wiki/inline_wiki_page.dart`
- Create: `lib/features/library/hex_graph/immersive_graph_scope.dart`
- Test: `test/features/library/hex_graph/immersive_graph_scope_test.dart`

**Interfaces:**
- Consumes: `mainTabRequestProvider`, `wikiOpenRequestProvider`, `WikiSiteAdapter`, `apiConfigProvider`
- Produces:
  - `final RouteObserver<ModalRoute<void>> appRouteObserver = RouteObserver<ModalRoute<void>>();` (`lib/main.dart`)
  - `class AskDraftRequest { const AskDraftRequest(this.text); final String text; }`
  - `final askDraftRequestProvider = StateProvider<AskDraftRequest?>((ref) => null);`
  - `void openAskWithTimelineDraft(BuildContext context, WidgetRef ref, TimelineEvent event)`
  - `class InlineWikiPage extends ConsumerStatefulWidget { const InlineWikiPage({super.key, required this.url, required this.title}); }`
  - `void openInlineWiki(BuildContext context, {required Uri url, required String title})`
  - `class ImmersiveGraphScope extends StatefulWidget { const ImmersiveGraphScope({super.key, required this.landscape, required this.child, this.onOrientationChanged}); }`
  - `Future<T?> pushSubpageFromGraph<T>(BuildContext context, Route<T> route)`（推入子页前先执行 `SystemChrome.setPreferredOrientations([])` 与 `SystemUiMode.edgeToEdge`，子页返回由 `RouteAware.didPopNext` 自动恢复）

- [ ] **Step 1: Write failing tests in `test/features/library/hex_graph/immersive_graph_scope_test.dart`**

使用 `TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, ...)` 捕获所有 `SystemChrome.setPreferredOrientations` 与 `SystemChrome.setEnabledSystemUIMode` 调用：
1. 进入 `ImmersiveGraphScope(landscape: true)` 时，发出 `[DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]` 与 `immersiveSticky`。
2. 推入一个新路由时（`didPushNext`），恢复 `[]`（未锁定）与 `edgeToEdge`。
3. 新路由 `pop` 返回时（`didPopNext`），重新恢复 `[landscapeLeft, landscapeRight]` 与 `immersiveSticky`；若用户已切换 `landscape: false`，返回时保持 `[]` 与 `edgeToEdge`。
4. `ImmersiveGraphScope` 退出（`dispose`）时恢复 `[]` 与 `edgeToEdge`。
5. `AskDraftRequest` 测试：验证 `askDraftRequestProvider` 写入后被 `AiChatPage` 消费并填入输入框且不清空原有消息、不自动发送。

- [ ] **Step 2: Run test to verify failure**

Run: `flutter test test/features/library/hex_graph/immersive_graph_scope_test.dart`
Expected: FAIL。

- [ ] **Step 3: Implement `appRouteObserver`, `askDraftRequestProvider`, and `AiChatPage` listener**

- `lib/main.dart`：定义全局 `appRouteObserver` 并传入 `MaterialApp(navigatorObservers: [appRouteObserver])`。
- `lib/shared/providers/handoff_provider.dart`：新增 `AskDraftRequest` 与 `askDraftRequestProvider`。
- `lib/features/ai/ai_chat_page.dart`：在 `build` 中 `ref.listen<AskDraftRequest?>(askDraftRequestProvider, ...)`，收到非空请求后清除 provider、把 `request.text` 写入输入框 `_controller` 并将光标置末（不自动调用发送）；若 `apiConfig` 未配置有效 Key，弹 `showToast` 提示并提供跳转 `/api-settings` 入口。

- [ ] **Step 4: Implement `InlineWikiPage` and `ImmersiveGraphScope`**

- `lib/features/wiki/inline_wiki_page.dart`：使用 `PageScaffold` + `InAppWebView`，通过 `WikiSiteAdapter.documentStartThemeScript` / `applyThemeScript` 同步浅/深色主题；顶栏提供 `open_in_new_sharp` 图标按钮（「在 Wiki 标签页打开」，有 `tooltip`）用于可选切入主 Wiki 标签页；按返回键先处理 WebView 后退，否则 `Navigator.pop` 回到图谱。
- `lib/features/library/hex_graph/immersive_graph_scope.dart`：订阅 `appRouteObserver`，实现 `initState` / `didUpdateWidget` / `didPushNext` / `didPopNext` / `dispose` 的完整方向与系统栏状态机。

- [ ] **Step 5: Run tests to verify pass**

Run: `flutter test test/features/library/hex_graph/immersive_graph_scope_test.dart test/guards/`
Expected: PASS。

- [ ] **Step 6: Commit**

```powershell
git add lib/main.dart lib/shared/providers/handoff_provider.dart lib/features/ai/ai_chat_page.dart lib/features/wiki/inline_wiki_page.dart lib/features/library/hex_graph/immersive_graph_scope.dart test/features/library/hex_graph/immersive_graph_scope_test.dart
git commit -m "feat(hex-graph): add immersive orientation scope, inline wiki page, and ask draft handoff"
```

---

### Task 4: 共享六边形密铺几何、禁贴边 A* 寻路与矢量/卡片绘制层

**Files:**
- Create: `lib/features/library/hex_graph/hex_geometry.dart`
- Create: `lib/features/library/hex_graph/hex_graph_painters.dart`
- Test: `test/features/library/hex_graph/hex_geometry_test.dart`

**Interfaces:**
- Consumes: `AppThemeTokens`, `sairaStyle`, `PressHold` (`lib/shared/widgets/press_feedback.dart`)
- Produces:
  - `class HexCoord { const HexCoord(this.q, this.r); factory HexCoord.offset(int col, int row); }`
  - `Offset hexCenter(HexCoord h, double radius, Offset origin)`
  - `List<Offset> hexVertices(Offset center, double radius)`
  - `abstract final class HexLinePalette { static const normal = Color(0xBA323944); static const active = Color(0xE80C7EA8); static const muted = Color(0x964A5260); }`
  - `class HexVertexGraph { HexVertexGraph({required this.radius, required this.origin, required Size bounds}); String centerAlignedPort(List<HexCoord> cells, Offset clusterCenter, Offset toward, Set<String> blockedEdges); List<Offset> findHexEdgePath(String startKey, String goalKey, {Set<String> hardBlockedVerts, Set<String> blockedEdges, Set<String> softAvoidVerts}); Set<String> allClusterEdgesOf(List<HexCoord> cells); Set<String> interiorVerticesOf(List<HexCoord> cells); Set<String> allVerticesOf(List<HexCoord> cells); }`
  - `class HexMacroGraphData { const HexMacroGraphData({required this.clusters, required this.edges, required this.worldSize, required this.radius, required this.origin}); }`
  - `class HexMicroGraphData { const HexMicroGraphData({required this.nodes, required this.edges, required this.phases, required this.worldSize, required this.radius, required this.origin}); }`
  - `HexDotPaperBackdrop`, `MacroClusterSpec`, `MacroEdgeSpec`, `MacroCenterLinkedHexPainter`, `CrossEdgeNameplate`, `MicroNodeSpec`, `MicroEdgeSpec`, `MicroStrictHexEdgePainter`, `CompactSquareNodeTile`, `BoundaryPortalPlate`, `PhaseHeaderSpec`

- [ ] **Step 1: Write failing geometric invariant tests in `test/features/library/hex_graph/hex_geometry_test.dart`**

断言所有核心几何不变量（与 v8 验收一致）：
1. 任意 `findHexEdgePath` 返回的相邻两点向量长度均等于 `radius`（容差 `0.5px`），且角度严格为 `0° / ±60° / ±120° / 180°`（绝无非密铺角度直线）。
2. 两宏观区块满足 `Δcol = 3` 且纵向差半行时（如 `[HexCoord.offset(4, 0), HexCoord.offset(5, -1), HexCoord.offset(5, 0), HexCoord.offset(6, 0)]` 到 `[HexCoord.offset(9, 0)]`）：
   - 选出的端口分别为右尖端 `0°` 与左尖端 `180°`；
   - 寻路结果的**任何一条边均不出现在 `allClusterEdgesOf`**（零贴边绕行）；
   - 路径长度恰为 3 段（`0° → +60° → 0°`）。
3. 微观卡片放置于 `hexCenter(HexCoord.offset(col, row), r, origin)` 且 `r >= 18` 时，横向出线首段 `(cx + r, cy) → (cx + 2r, cy)` 水平穿过 `54×54` 肖像右边界 `(cx + 27, cy)`，纵坐标差为 `0.0`（100% 垂直居中进出线）。

- [ ] **Step 2: Run test to verify failure**

Run: `flutter test test/features/library/hex_graph/hex_geometry_test.dart`
Expected: FAIL。

- [ ] **Step 3: Implement `hex_geometry.dart` and `hex_graph_painters.dart`**

按 v8 验证通过的数学实现沉淀为干净的生产代码（去除任何演示文案，卡片点击接入 `PressHold` 与至少 `48×48` 热区，颜色/字体/无圆角/无投影严格满足 `test/guards/`）：
- `hex_geometry.dart`：实现 `HexCoord`、`HexVertexGraph`、禁贴边 A* 寻路、`HexLinePalette` 及折线箭头/虚线绘制辅助函数。
- `hex_graph_painters.dart`：
  - `HexDotPaperBackdrop`（冷灰渐变 + 六边形顶点微点，无网格线）；
  - `MacroCenterLinkedHexPainter` 与 `CrossEdgeNameplate`（支持 `dimmed` 透明态以配合曲谱叠加/搜索高亮）；
  - `MicroStrictHexEdgePainter` 与 `CompactSquareNodeTile`（`54×54` 肖像/CG + 细边框 + 左上小标 + 单行底条，支持选中态 `120ms` `Motion.ease` 过渡，无多行文字与小六边形框）及 `BoundaryPortalPlate`。

- [ ] **Step 4: Run tests to verify pass**

Run: `flutter test test/features/library/hex_graph/hex_geometry_test.dart test/guards/`
Expected: PASS。

- [ ] **Step 5: Commit**

```powershell
git add lib/features/library/hex_graph/hex_geometry.dart lib/features/library/hex_graph/hex_graph_painters.dart test/features/library/hex_graph/hex_geometry_test.dart
git commit -m "feat(hex-graph): add shared hex tessellation geometry, edge router, and painters"
```

---

### Task 5: 交互相机、视口裁剪、动效层、四角 HUD、右侧 40% 抽屉与横屏立绘适配

**Files:**
- Create: `lib/features/library/hex_graph/hex_graph_viewport.dart`
- Create: `lib/features/library/hex_graph/hex_graph_chrome.dart`
- Modify: `lib/features/library/portrait_preview.dart`
- Modify: `lib/features/library/portrait_sheet.dart`
- Test: `test/features/library/hex_graph/hex_graph_viewport_test.dart`

**Interfaces:**
- Consumes: `Motion` (`lib/shared/theme/motion.dart`), `HexDotPaperBackdrop`, `showAnchoredCard`, `showPortraitSheet`
- Produces:
  - `class HexGraphCameraController extends ChangeNotifier { Matrix4 get matrix; double get scale; Rect visibleWorldRect(Size viewport); void jumpTo(Offset worldCenter, Size viewport, {double? scale}); void animateTo(Offset worldCenter, Size viewport, {required TickerProvider vsync, required Duration duration, double? scale, double leftBiasFraction = 0.5}); void resetDefault(...); }`
  - `class HexGraphViewport extends StatefulWidget`（封装拖拽、双指缩放、短距离线性减速、双击复位、捏合缩小触发 `onZoomOutToMacro`、单击空白处 `onTapBlank`、最左 `20px` 边缘透传系统返回、独立 `RepaintBoundary` 图层与可见区裁剪回调）
  - `class CornerHudOverlay extends StatelessWidget`（支持 `hidden` 沿贴靠边缘 `200ms` 滑出/滑回，所有按钮 `48×48` 热区 + `tooltip`）
  - `class RightInspectorDrawerShell extends StatelessWidget`（宽 `min(368, width * 0.42)`、`2px` 左 trace 边、`280ms snap` / `240ms mech` 滑入滑出）
  - `class GraphSearchOverlay extends StatefulWidget`（顶部紧凑输入框 + 左侧浮层命中列表）
  - `showPortraitPreview(..., VoidCallback? beforeNavigate)` & `showAnchoredCard` 横屏高度上限（不超过可用高度 `78%`）

- [ ] **Step 1: Write failing tests in `test/features/library/hex_graph/hex_graph_viewport_test.dart`**

1. 单击画布空白处触发 `onTapBlank` 并隐藏 `CornerHudOverlay`，再次单击恢复显示。
2. 展开 `RightInspectorDrawerShell` 且选中节点位于视口右侧 40% 内时，`animateTo(..., leftBiasFraction: 0.30)` 将节点中心平移至左侧 60% 区域中央。
3. 视口裁剪测试：提供 150 个世界坐标节点，仅视口外扩 `1.5×` 卡片尺寸内的节点被构建（验证实际构建数量远小于 150）。
4. 减少动效模式测试（Review Focus #5）：`MediaQuery(disableAnimations: true)` 下，调用 `animateTo` 与切换 HUD / 抽屉开关在单帧内直接到位，无残留动画状态。

- [ ] **Step 2: Run test to verify failure**

Run: `flutter test test/features/library/hex_graph/hex_graph_viewport_test.dart`
Expected: FAIL。

- [ ] **Step 3: Implement `hex_graph_viewport.dart` and `hex_graph_chrome.dart`**

- `hex_graph_viewport.dart`：
  - 使用 `GestureDetector`（`onScaleStart`/`Update`/`End`、`onDoubleTap`、`onTapUp`）驱动 `HexGraphCameraController`，松手速度通过短距离线性减速 `AnimationController`（`240ms`, `Motion.snap`，无弹簧）滑停；
  - 缩放边界可配置（宏观 `0.65–1.8`、微观 `0.75–1.6`）；在微观模式下连续缩小低于 `0.78` 松手触发 `onZoomOutToMacro`；
  - 坐标起点 `x < 20` 的触摸不拦截，留给系统边缘返回；
  - 点阵底图与矢量连线各用 `RepaintBoundary` 隔离重绘。
- `hex_graph_chrome.dart`：
  - `CornerHudOverlay` 使用 `AnimatedSlide` + `IgnorePointer` 实现单击空白处 `200ms` 收起/唤回；
  - `RightInspectorDrawerShell` 右缘滑入 `280ms` (`Motion.snap`) / 滑出 `240ms` (`Motion.mech`)，内含安全区 `MediaQuery.paddingOf(context).right` 避让；
  - `GraphSearchOverlay` 紧凑横屏搜索栏与左侧结果浮板。

- [ ] **Step 4: Adapt `portrait_preview.dart` and `portrait_sheet.dart` for landscape height**

- `showAnchoredCard`：限制弹窗高度 `math.min(height, screen.height - safeTop - safeBottom - 24)`，防止横屏 `~390px` 高度下溢出。
- `showPortraitPreview` / `showPortraitSheet`：增加可选 `VoidCallback? beforeNavigate`，在跳转 `EntryPage` / `OperatorPage` / `PortraitStoriesPage` 前调用（供图谱页提前解除横屏锁定）；`PortraitSheet` 在 `landscape` 下调整立绘区高度比例保证列表区可滚动。

- [ ] **Step 5: Run tests to verify pass**

Run: `flutter test test/features/library/hex_graph/hex_graph_viewport_test.dart test/guards/`
Expected: PASS。

- [ ] **Step 6: Commit**

```powershell
git add lib/features/library/hex_graph/hex_graph_viewport.dart lib/features/library/hex_graph/hex_graph_chrome.dart lib/features/library/portrait_preview.dart lib/features/library/portrait_sheet.dart test/features/library/hex_graph/hex_graph_viewport_test.dart
git commit -m "feat(hex-graph): add interactive viewport, camera avoidance, HUD chrome, and landscape portrait preview"
```

---

### Task 6: 泰拉年表动态布局与 `TerraTimelinePage` 横屏图谱改造（含限定筛选模式与竖屏退路）

**Files:**
- Create: `lib/features/library/hex_graph/terra_timeline_layout.dart`
- Modify: `lib/core/library/library_provider.dart`（新增缩略图缓存 Provider 与反向年表 Provider）
- Modify: `lib/features/library/terra_timeline_page.dart`
- Test: `test/features/library/hex_graph/terra_timeline_layout_test.dart`
- Test: `test/features/library/terra_timeline_graph_test.dart`

**Interfaces:**
- Consumes: `TerraTimeline`, `TerraTimelineSourceResolver`, `matchTerraMaterial`, `HexVertexGraph`, `HexGraphViewport`, `ImmersiveGraphScope`, `CornerHudOverlay`, `RightInspectorDrawerShell`, `openTimelineCitedMaterial`, `openInlineWiki`, `openAskWithTimelineDraft`, `highlightNamesProvider`, `showPortraitPreview`
- Produces:
  - `HexMacroGraphData buildTimelineMacroLayout(TerraTimeline timeline, {Set<String>? highlightedGroups})`
  - `HexMicroGraphData buildTimelineMicroLayout(String groupKey, List<TimelineEvent> groupEvents, {Map<String, String> artKeys = const {}})`
  - `class TerraTimelinePage extends ConsumerStatefulWidget { const TerraTimelinePage({super.key, this.focusEventId, this.scopedEventIds, this.scopeLabel}); }`

- [ ] **Step 1: Write failing tests**

1. `test/features/library/hex_graph/terra_timeline_layout_test.dart`：
   - 宏观测试：传入 14 个年代 + 平行世界事件，断言所有非平行年代满足 `Δcol = 3` 间隔、平行世界仅计入底部 `parallel` 区块而不重复计入正常年代计数、任意相邻年代寻路均零贴边绕行。
   - 微观大桶测试（Review Focus #2）：构造含 18 条 `时间未知` 事件 + 2 条 `parallel = 1` 事件 + 5 条纯《大地巡旅》事件的年代，断言：
     - 每个主链锚点上下分支数均 `<= 1` 上 + `<= 1` 下；
     - 超过 3 条的大桶事件自动顺延至水平交错主链；
     - 所有生成卡片的矩形包围盒两两不相交；
     - 所有水平主链节点均落在真实 `hexCenter` 且纵向交错落差 `>= 40px`。
2. `test/features/library/terra_timeline_graph_test.dart`：
   - 无美术包降级测试（Review Focus #3）：`storyArtPackProvider` 返回空/不可用时，进入微观视图与展开抽屉正常渲染无异常。
   - 浅色主题覆写测试（Review Focus #4）：App 在 `AppTheme.endfield` 下进入 `TerraTimelinePage`，横屏图谱抽屉读取到的 `themeProvider` 为深色 `ArkThemeTokens`；点击旋屏按钮切换竖屏退路后恢复浅色 `EndfieldThemeTokens`。
   - 限定筛选模式测试：传入 `scopedEventIds`（跨两个年代共 3 条），打开后自动定位首条事件并展开抽屉，顶部显示筛选条，点击抽屉 `>` 可跨年代切到第 2、3 条。

- [ ] **Step 2: Run tests to verify failure**

Run: `flutter test test/features/library/hex_graph/terra_timeline_layout_test.dart test/features/library/terra_timeline_graph_test.dart`
Expected: FAIL。

- [ ] **Step 3: Implement `terra_timeline_layout.dart` and thumbnail/reverse providers**

- `buildTimelineMacroLayout`：按年代实际顺序动态排布（交替偶/奇列、`Δcol = 3` 通道、区块格数按事件数分档：`<50` 1 格、`50–99` 3–4 格、`>=100` 4–6 格，保持左右居中凸尖端），底部放置 `平行世界` 虚线区块；自动计算总画布 `worldSize`。
- `buildTimelineMicroLayout`：按规格 §5.5 确定性分桶与交错规则排布任意年代事件，顶部自动生成月份/阶段 `PhaseHeaderSpec` 标尺。
- `lib/core/library/library_provider.dart`：
  - 新增 `timelineEventArtProvider`（按优先级本地查 `story_art_pack` CG/场景 → 正文首位命中角色 `portrait_bases` → `null`，纯本地无网络）；
  - 新增 `timelineEventsForCollectionProvider(collectionId)` 与 `timelineEventsForEntryProvider(entryId)`。

- [ ] **Step 4: Rewrite `lib/features/library/terra_timeline_page.dart`**

- 外层包裹 `ImmersiveGraphScope(landscape: _landscapeMode)`；横屏模式下用 `ProviderScope(overrides: [themeProvider.overrideWith((_) => ThemeNotifier.of(AppTheme.ark))])` 固定冷灰+蓝+深色抽屉视觉；
- 实现宏观 ↔ 微观缩放淡入过渡（`200ms` + `280ms` `Motion.snap` / 返回 `240ms` `Motion.mech`）、左下「曲谱叠加」选择器、底部快速年代条、左右边界切年代牌、右上搜索浮层、右侧 40% 事件抽屉：
  - 正文复用 `highlightNamesProvider` + `showPortraitPreview(beforeNavigate: ...)`；
  - 出处列表优先使用预解析 `linkKind`/`linkId`，缺失时按需用 `TerraTimelineSourceResolver` 运行时补全；按类型分派至 `openStory` / `OperatorPage` / `EntryPage` / `CollectionPage` / `openTimelineCitedMaterial` / `openInlineWiki` / 外部链接（推入子页均经 `pushSubpageFromGraph`）；
  - 底部提供「问 AI」（调用 `openAskWithTimelineDraft`）与 `< current/total >`（限定筛选模式下支持跨年代跳切）；不显示证据板按钮；
- 保留原竖屏筛选列表作为 `_landscapeMode == false` 时的竖屏退路，但同样接入升级后的全量出处直连与人名点击。

- [ ] **Step 5: Run tests to verify pass**

Run: `flutter test test/features/library/hex_graph/terra_timeline_layout_test.dart test/features/library/terra_timeline_graph_test.dart test/guards/`
Expected: PASS。

- [ ] **Step 6: Commit**

```powershell
git add lib/features/library/hex_graph/terra_timeline_layout.dart lib/core/library/library_provider.dart lib/features/library/terra_timeline_page.dart test/features/library/hex_graph/terra_timeline_layout_test.dart test/features/library/terra_timeline_graph_test.dart
git commit -m "feat(timeline): redesign TerraTimelinePage with landscape hex graph and full source linking"
```

---

### Task 7: 曲谱真实拓扑动态布局与 `StoryMovementsPage` / `StorylineDetailPage` 横屏图谱改造

**Files:**
- Create: `lib/features/library/hex_graph/storyline_graph_layout.dart`
- Modify: `lib/features/library/story_archives_page.dart`
- Modify: `lib/features/library/storyline_detail_page.dart`
- Test: `test/features/library/hex_graph/storyline_graph_layout_test.dart`
- Test: `test/features/library/storyline_view_test.dart`

**Interfaces:**
- Consumes: `StorylineGroup`, `StorylineNode` (`lib/core/library/library_queries.dart`), `HexVertexGraph`, `HexGraphViewport`, `ImmersiveGraphScope`, `CornerHudOverlay`, `RightInspectorDrawerShell`
- Produces:
  - `class StorylineCrossEdge { const StorylineCrossEdge({required this.fromId, required this.toId, required this.weight, required this.bidirectional}); }`
  - `List<StorylineCrossEdge> extractStorylineCrossEdges(List<StorylineGroup> groups)`
  - `HexMacroGraphData buildStorylineMacroLayout(List<StorylineGroup> groups)`
  - `HexMicroGraphData buildStorylineMicroLayout(StorylineGroup group, {Map<String, String> artKeys = const {}})`
  - `StoryMovementsPage({super.key, this.initialStorylineId, this.focusCollectionId})`

- [ ] **Step 1: Write failing tests**

1. `test/features/library/hex_graph/storyline_graph_layout_test.dart`：
   - 构造与真实数据库一致的 14 组 `StorylineGroup`（含 `为了明日`、`方舟`、`燎原`、`薪火重燃`、`摘取未来`、`山雪银铁`、`岁岁今朝`、`霓虹之下`、`夏日律动`、`泰拉奇谈`）：
     - `extractStorylineCrossEdges` 仅输出真实跨线引用，独立线（`岁岁今朝`、`霓虹之下`）与离散合集（`夏日律动`、`泰拉奇谈`）零假边；
     - `buildStorylineMacroLayout` 所有区块互不重叠、所有连线严格走密铺边且零贴边绕行；
     - `buildStorylineMicroLayout` 对 `CONTINUE` 曲谱生成交错主链（`Δrow = ±2`）+ 上方 `BEFORE` / 下方 `AFTER` 入口卡，所有卡片包围盒互不重叠；对 `DISCRETE` 曲谱输出无虚假主链连线的紧凑网格。
2. 更新 `test/features/library/storyline_view_test.dart`：覆盖横屏曲谱图谱宏观进入、下钻曲谱微观、点击卡片展开右侧故事集抽屉、点击旋屏切换竖屏退路列表。

- [ ] **Step 2: Run tests to verify failure**

Run: `flutter test test/features/library/hex_graph/storyline_graph_layout_test.dart test/features/library/storyline_view_test.dart`
Expected: FAIL。

- [ ] **Step 3: Implement `storyline_graph_layout.dart`**

- `extractStorylineCrossEdges`：建立 `collectionId → primaryStorylineId` 映射；扫描每组曲谱的 `BEFORE`/`AFTER` 节点统计跨组引用方向与权重，双向引用合并为 `bidirectional: true`。
- `buildStorylineMacroLayout`：按度数找出核心枢纽（最多跨线者居中），按广度优先分层向外环排布相连曲谱并留出足够密铺通道，将零跨线独立连续线与离散合集自然排布至右侧外围区域（不画分隔虚线）；新增新曲谱时按坐标占格表自动找空位不重叠。
- `buildStorylineMicroLayout`：`CONTINUE` 曲谱按 `sort_order` 以 `Δcol = 6, Δrow = ±2` 交错排布主集，每集前置放上方、后续放下方，按占格表微调防重叠；`DISCRETE` 曲谱以多行等距点阵卡片排布、无主链连线。

- [ ] **Step 4: Update `StoryMovementsPage` and `StorylineDetailPage`**

- `StoryMovementsPage` 外层包裹 `ImmersiveGraphScope(landscape: _landscapeMode)`，横屏图谱局部覆写 `themeProvider` 为 `AppTheme.ark`（固定冷灰 + 蓝 + 深色抽屉），支持 `initialStorylineId` / `focusCollectionId` 直接下钻定位；点击曲谱区块下钻至微观曲谱视图，点击故事集卡片展开右侧 40% 详情抽屉（展示上线月份、字数、篇数、关联年表事件数按钮、「进入故事集」主按钮与「阅读首篇/继续阅读」按钮）；点击跨曲谱前置/后续入口卡支持直跳所属曲谱或打开该故事集；
- 右上旋屏按钮一键切至原竖屏曲谱列表 / `StorylineDetailPage` 列表视图。

- [ ] **Step 5: Run tests to verify pass**

Run: `flutter test test/features/library/hex_graph/storyline_graph_layout_test.dart test/features/library/storyline_view_test.dart test/guards/`
Expected: PASS。

- [ ] **Step 6: Commit**

```powershell
git add lib/features/library/hex_graph/storyline_graph_layout.dart lib/features/library/story_archives_page.dart lib/features/library/storyline_detail_page.dart test/features/library/hex_graph/storyline_graph_layout_test.dart test/features/library/storyline_view_test.dart
git commit -m "feat(storylines): unify StoryMovementsPage onto shared landscape hex graph engine"
```

---

### Task 8: 反向入口串联（故事集/干员/条目页）、清理临时 Spike 与全量视觉/守卫回归

**Files:**
- Modify: `lib/features/library/collection_page.dart`
- Modify: `lib/features/library/operator_page.dart`
- Modify: `lib/features/library/entry_page.dart`
- Delete: `test/features/library/tactical_hex_demo_spike_test.dart`
- Create: `test/features/library/hex_graph/hex_graph_screenshots_test.dart`

**Interfaces:**
- Consumes: `timelineEventsForCollectionProvider`, `timelineEventsForEntryProvider`, `allStorylinesProvider`, `TerraTimelinePage(focusEventId:, scopedEventIds:, scopeLabel:)`, `StoryMovementsPage(initialStorylineId:, focusCollectionId:)`
- Produces:
  - `OperatorPage({super.key, required this.entryId, this.focusSection})`
  - `CollectionPage` 顶部双向入口（「在曲谱中查看」、「年表事件（N 条）」）
  - `OperatorPage` / `EntryPage` 信息区反向入口（「年表相关事件（N 条）」）

- [ ] **Step 1: Write failing tests for reverse entry points and landscape screenshot suite**

在 `test/features/library/hex_graph/hex_graph_screenshots_test.dart` 中覆盖：
1. `CollectionPage` 存在曲谱归属和年表关联时渲染「在曲谱中查看」与「年表事件（N 条）」，点击分别进入 `StoryMovementsPage` 与限定筛选模式的 `TerraTimelinePage`。
2. `OperatorPage(entryId: ..., focusSection: '档案资料四')` 与 `EntryPage` 存在年表关联时渲染「年表相关事件（N 条）」。
3. 使用真实 `TerraTimelinePage` 与 `StoryMovementsPage` 生产组件（加载真实字体），在 `915×412`（20:9 横屏）下渲染并输出 5 张验收截图（年表宏观、年表微观、年表抽屉展开、曲谱宏观、曲谱微观），同时测试 `disableAnimations: true` 无异常。

- [ ] **Step 2: Run test to verify failure**

Run: `flutter test test/features/library/hex_graph/hex_graph_screenshots_test.dart`
Expected: FAIL。

- [ ] **Step 3: Wire reverse links in `collection_page.dart`, `operator_page.dart`, and `entry_page.dart` + delete spike**

- `collection_page.dart`：读取 `allStorylinesProvider` 与 `timelineEventsForCollectionProvider(collectionId)`，命中时在头部操作区展示 `AppButton`（small/quiet）入口。
- `operator_page.dart`：新增可选 `focusSection` 参数（首次构建后匹配对应 `EntryTextBlock` 标题滚动到位），读取 `timelineEventsForEntryProvider(e.id)` 命中时展示反向入口。
- `entry_page.dart`：读取 `timelineEventsForEntryProvider(e.id)` 命中时在信息区展示反向入口。
- 删除临时设计 spike `test/features/library/tactical_hex_demo_spike_test.dart`。

- [ ] **Step 4: Run full verification suite & inspect rendered production screenshots**

Run:
```powershell
flutter analyze
flutter test test/guards/ test/core/gamedata/terra_timeline_test.dart test/core/library/terra_material_matcher_test.dart test/features/library/
```
Expected: `flutter analyze` 零 error/warning，全部测试与守卫测试通过；人工查看生成的 5 张生产组件截图确认无视觉回归。

- [ ] **Step 5: Commit**

```powershell
git add lib/features/library/collection_page.dart lib/features/library/operator_page.dart lib/features/library/entry_page.dart test/features/library/hex_graph/hex_graph_screenshots_test.dart
git rm test/features/library/tactical_hex_demo_spike_test.dart
git commit -m "feat(library): add reverse timeline and storyline links and production hex graph tests"
```
