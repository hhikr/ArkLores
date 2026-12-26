# Changelog

All notable changes to ArkLores will be documented in this file.

## [1.3.0] - 2026-12-26

预发布版本（Android build 57）。新增**证据板（Evidence Board）**考据工作台：采用 Endfield 2.0 工业终端视觉体系的六角空间画布，支持空间画布 / 大纲 / 时间线三视图联动、离线一致性哨兵与矛盾检测、Manim 风格推演剧场与暂停溯源、全应用六处原文与 AI 双向联动，以及版权安全的 `.arkboard.json` 导入导出与零 Token 导入器。知识库与剧情美术包仍在 `gamedata-channel` 上由服务器自动更新。

### 证据板（Evidence Board）

- **六角空间画布与三视图工作台。** 4 层 `RepaintBoundary` 空间画布，支持视口裁剪、三级语义 LOD、平顶六角轴向磁吸拖拽、簇边界拖拽、边命中检测与矩形触控小地图；同步提供画布 / 大纲 / 时间线三视图、横竖屏自适应布局、多维搜索过滤、两点连线、悬浮操作坞、待布证匣与 Hex Tidy 一键整理。
- **离线考据引擎与一致性哨兵。** 用户数据库平滑升级至 schema v7，支持 50 步撤销/重做、离线时间线/世界线矛盾检测与待核查缺口提示；内置 4 套无剧透新手模板、零 Token 导入器（AI 回答 / 书签）与版权安全 `.arkboard.json` 分享导出。
- **Manim 推演剧场与全站生态联动。** 支持 5 种演播编排原语与 3 种演播模式（手动 / 自动 / 演示），配套步骤胶片条与演播中暂停溯源跳回原文；打通阅读器、书签、年表、AI 问答、资料页与 Wiki 的 6 处一键钉板 / 原文跳转 / 逆向 AI 验证入口，并补齐中英双语本地化（136 组新词条）。

## [1.2.0] - 2026-12-23

正式版本（Android build 55），接替并取代此前发布的 `v1.1.0`（build 49）与 `v1.1.1`（build 50）两个预发布版本（其 Release 与 tag 已撤下）。本版本全面重构了泰拉年表、故事档案与曲谱关系图、多段摘录与书签收藏夹系统，引入故事集正式封面与知识库/剧情美术包 SQLite 行级增量更新，升级默认开启的 App 内智能更新检测与弹窗提示，并优化了立绘匹配与多项全局交互体验。知识库与剧情美术包仍在 `gamedata-channel` 上由服务器自动更新。

### 故事档案与曲谱关系图

- **插曲并入 SideStory 并新增故事档案与曲谱视图。** 资料页不再单独列“插曲”，插曲直接并入 SideStory；新增故事档案与曲谱入口，汇总主线、SideStory 与故事集之间的前后置与阅读顺序关系。
- **横屏沉浸式曲谱关系图。** 每条故事系列独立成行，以六边形集群标识系列、以故事集正式海报头图展示节点，同系列故事以六边形折线路径串联；点选任意故事节点即可高亮其跨系列前置（上方进入）与后续（下方伸出）定向连线，并在侧栏快捷查看前置、进入故事集、阅读首篇剧情、跳转后续或反查关联年表事件。
- **缩放、检索与竖屏适配。** 支持自由缩放平移、搜索定位及横竖屏自由切换，重做竖屏阅读顺序与关联故事展示。

### 泰拉年表六边形图谱

- **分层六边形年代浏览。** 在保留竖屏列表与筛选的同时，新增横屏沉浸式六边形年表：宏观层按年代集群展示整体脉络，点进年代展开按时间顺序排布的子层级事件，优化密集事件排布、连线避让与点击热区，并支持与曲谱联动高亮。
- **缩放指示与方向设置。** 扩大缩放范围，角落显示缩放百分比并可展开滑块拖动；到达缩放极限不再误退出当前层级；支持在设置中分别配置泰拉年表与曲谱的默认显示方向（横屏图谱 / 竖屏列表）。
- **双层来源解析与多端衔接。** 强化年表出处与本地知识库及《大地巡旅》相关章节的匹配定位，支持直跳对应剧情原文、内嵌 Wiki 页面、一键带入 AI 提问，以及从剧情反查关联年表事件。
- **自定义事件配图。** 年表事件默认以文字呈现，支持自行从背景或 CG 中为事件绑定配图（也可在美术全屏查看器中直接设置），并改进事件标识与重定位逻辑，降低 PRTS 修订正文后丢失配图的风险。

### 故事封面与剧情美术

- **故事集正式海报头图。** 内置并建立故事集正式封面索引与来源记录，复用于曲谱节点、书签故事集分类以及剧情美术的背景/CG 分组；书签故事集分类与剧情美术总览中的背景/CG 分类采用一行两列、统一正方形尺寸的故事封面卡片，头图按原比例居中完整显示且不裁切、不放大失真。
- **封面自动同步。** 新增故事封面抓取与构建工具并接入服务器知识库机器人，新活动上线时随知识库同步分发封面，减少客户端单独请求 PRTS。
- **立绘上下文消歧与分组优化。** 阅读器下划线人名优先匹配本篇、本故事集实际使用的立绘并过滤高频误标泛称；重构立绘查询、服装分组、篇数/句数统计与立绘预览卡片，上游抓取切换至 `Arkwaifu` 与 `ArknightsAssets2` 并完善下载断点续传与失败重试。

### 知识库与剧情美术包增量更新

- **SQLite 行级差异补丁。** 服务器发布新版本明日方舟/终末地知识库或标准版/高清版剧情美术包时，自动生成 SQLite 行级增量补丁（`.patch.db.gz`）并写入渠道清单（保留最近 5 个连续补丁，兼容旧版 App）。
- **跨版本连续合并与自动回退。** 本地版本在补丁链内且补丁总大小小于整包的 70% 时，客户端按序下载并校验 SHA-256，在本地副本上事务合并、完成完整性校验后原子替换；更新前直接显示本次增量下载体积，异常时自动回退整包下载。
- **建库服务稳定性提升。** 自动化建库服务超时放宽至 12 小时，以稳定完成全量重打与高清包重建。

### 多段摘录、批注与收藏夹书签系统

- **阅读器多段摘录。** 长按正文进入选取模式（普通点击恢复为阅读器工具栏控制），点击外围段落扩选或拖动上下手柄微调范围，支持边缘自动滚动、连续高亮、重叠与嵌套书签、复制多段原文、选区内直接批注；保存书签后自动退出选取界面，也可点击红色 `×` 或单次边缘返回手势退出（且不占用双击返回退出 App 的次数）。
- **收藏夹与自动归类。** 资料页书签入口移至右上角；全局书签支持全部时间倒序分页浏览、新建/重命名/删除自定义收藏夹（一条书签可加入多个收藏夹，删除收藏夹保留书签本体）、按故事集封面自动归类（隐藏空故事集）、搜索、按游戏筛选、撤销删除以及转存至个人补充资料。
- **跨资料类型覆盖。** 书签现已覆盖主线/活动剧情、干员密录、集成战略等阅读器内容，以及泰拉年表事件、干员档案段落、干员语音、图鉴资料、故事集简介、补充资料、个人资料与终末地相关资料。
- **数据迁移与原文快照保护。** 用户数据库平滑升级并兼容旧版单行书签与批注；每条书签保存独立 ID、完整摘录与上下文，知识库更新后自动尝试重新定位，原文变动或无法定位时保留并展示保存时的原文快照；批注署名自动读取玩家设置的称呼。

### 全局界面与体验优化

- **App 内智能更新检测与弹窗提示。** 与知识库更新一致，发现新版 App 时在 App 内弹窗提示（仅截取 Release 说明首段，不会自动下载），提供“新版本时不提示更新”“稍后”“去更新”操作；“新版本更新提示”取代原“自动检查更新”并默认开启，设置页的更新介绍同样仅截取首段内容。更新检测同时比对版本号与 Android build 号（同版本热修新 build 也能识别并标注 build 号），无 build 标记时支持按安装包 SHA-256 辅助识别；请求附加防缓存头与瞬时故障重试，并在 GitHub API 匿名限流（403/429）时自动降级至公开 Release 页面。
- **Android 双击返回退出。** 在主页按返回键提示“再按一次退出 ArkLores”，两秒内再按退出（Wiki 页优先网页后退，书签选区优先退出选区且不消耗退出次数）。
- **界面与反馈打磨。** 修复资料页四字标签省略问题；全局空状态移除斜线方框；底部短消息缩短停留时间、增加红色关闭按钮并修复带撤销按钮的消息长期驻留问题；优化资料设置分组与中英文界面翻译。
- **README 与文档体系整理。** 精简首页 README、拆分使用指南与下载文档，明确代码采用 PolyForm Noncommercial 1.0.0 许可。

## [1.1.1] - 2026-12-15

预发布版本（Android build 50）。知识库与剧情美术包支持手机端 SQLite 行级增量更新，无需每次重下整包。知识库与剧情美术包仍在 `gamedata-channel` 上，由服务器自动更新。

- **知识库与剧情美术包支持增量更新。** 服务器在每次发布新版本知识库（明日方舟 / 终末地）或剧情美术包（标准版 / 高清版）时，自动生成对应的 SQLite 行级增量补丁（`.patch.db.gz`）并写入渠道文件（保留最近 5 个连续补丁，旧版 App 自动忽略并照常下整包）。
- **多版本连续跳级与安全回退。** 客户端检测到本地已安装版本在补丁链内（且总补丁体积小于整包的 70%）时，自动按序下载补丁并校验 SHA-256，在本地副本上通过事务合并并通过完整性与业务校验后原子替换；若补丁缺失或校验异常，自动无缝回退整包下载，不影响现有数据。
- **增量体积提示。** 剧情美术卡片在有可用补丁时，直接显示本次增量更新的实际下载体积。
- **建库服务超时放宽。** 自动化建库服务 `arklores-kb-bot.service` 的启动超时放宽至 12 小时，以稳定完成跨源全量重打与高清包重建。

## [1.1.0] - 2026-12-08

预发布版本（Android build 49）。插曲并入 SideStory 并新增故事线视图；阅读器支持行级书签与批注，人名下划线按上下文匹配立绘；Android 支持双击返回退出；剧情美术包上游切至 `ArknightsAssets2`。知识库与剧情美术包仍在 `gamedata-channel` 上，由服务器自动更新。

- **插曲并入 SideStory 与故事线视图。** 资料页不再单独列“插曲”，插曲直接并入 SideStory 书架；书架顶部新增“故事线”视图，按故事线分组展示各活动，点进故事线可查看前置与后续连线及阅读顺序。需要带故事线表的新知识库，旧库仍兼容合并展示。
- **阅读器行级书签与批注。** 单点或长按台词会高亮当前行（浅色半透明遮罩）并弹出操作卡，支持加书签、写批注和复制台词；已收藏的行在行号下方显示书签标记，批注直接展示在台词下方，点击即可修改。工具栏新增“本篇书签”，资料页新增全局书签管理（支持搜索、按游戏筛选、撤销删除），并可将书签一键转存为个人补充资料。
- **人名下划线上下文消歧。** 阅读器里点下划线人名时，优先按本篇、本故事集内该名字实际使用的立绘来展示，减少同名或泛称指错人的情况；同时过滤掉未在本篇出场的高频泛化称谓，避免误标下划线。
- **Android 双击返回退出。** 在主页按返回键时先提示“再按一次退出 ArkLores”，两秒内再按退出应用，减少误触退出；在 Wiki 页时仍优先执行网页内返回。
- **剧情美术包上游与建库下载改进。** 剧情美术包图片源切换至 `ArknightsAssets2`，CG 标题与描述直接取自 `ArknightsGameData`；自动化建库与美术包构建脚本支持下载断点续传与失败重试。

## [1.0.0] - 2026-11-14

第一个正式版本。终末地知识库改由服务器自动更新，剧情按任务步骤排得更准；问答停下即中止请求、长答案不再被截断、关键词检索快了一倍多；剧情美术有了高清包；资料页与问答加入泰拉年表。Android build 48（2026-11-15 更新，同名 1.0.0；2026-11-14 的 build 47 没有泰拉年表），只发 Android。知识库与剧情美术包在 `gamedata-channel` 上，由服务器自动更新。

- **泰拉年表。**（2026-11-14 补入）明日方舟资料页的第一行是 PRTS Wiki 的《泰拉年表》：按纪元、世纪、年份列出剧情里的事件，可以筛选，出处能对上库里剧情的点一下就进阅读器。问答每次都会先查一次年表，用它定下事件的时期和先后，再去读原文；答案里可以引用年表（标“据泰拉年表”），细节仍以原文为准。年表的时间是 Wiki 编者按剧情推断的，页面上写明了来源与许可（CC BY-NC-SA 4.0）。需要带年表的新知识库。
- **终末地知识库自动更新。** 以前终末地库要开发者在电脑上解包游戏客户端、手动重建发布，一两个月才更新一次；现在服务器每小时查一次 GitHub 上的终末地数据仓库，有新数据就重建、检查并发布，和明日方舟一样在知识库页提示更新。第一份自动建的库（游戏 1.6.4）多了新干员和三个新任务。之后新出的过场动画台词按行号排，新章节不进章节分组，要等开发者重新解包补上。
- **终末地剧情的步骤更准。** 关卡数据改成读解码好的字段，不再按字节规律猜：以前落在“未定位的对话”里的约 180 段有了位置，多数从“按编号推定”变成按触发区域定位。少数几处换了步骤，其中梦境里的一组物件对话被排到了进入梦境之前（已知问题）。
- **剧情美术包有了高清版。** 知识库页的剧情美术卡片分成标准版和高清版，可以分别下载、更新和删除；两个都装了时选一个使用，下载完一个就改用它。高清版的立绘保留原图尺寸，所有图片画质更高（WebP 92），体积更大；场景和 CG 的原图本身不大，主要是少了压缩痕迹。服务器在标准包更新后跟着更新高清包。
- **答案里的 PRTS 出处打开的是那一页、那一节。** 以前快照不在这台设备上时，“在 Wiki 中打开”用页面编号的地址，会先进 PRTS 的验证页；现在用页面标题的地址，并跳到被引段落所在的小节。
- **问答搜 PRTS 时正页排在前面。** 站点的默认搜索常把“某某/spine”之类的子页面排在人物正页之前；现在同名页面排第一，子页面放到后面；站点搜索根本没列出同名页面时，也按标题把它找出来放在第一。
- **在设置里改 Wiki 来源后，Wiki 标签马上换过去。** 以前改了地址要在 Wiki 页点刷新才换站，新增或删掉的来源要重启 App 才出现或消失。
- **Wiki 书签更可靠。** 书签所在站点的标签还没打开过时，点书签以前什么都不发生，现在打开那一页；设置里自己加的站点在书签页显示站点名，不再显示内部编号。
- **补充资料页跟随界面语言。** 补充资料、来源说明与资料原文几页的标题、按钮和提示以前写死成中文，英文界面下也显示中文；现在和其他页面一样跟着界面语言。
- **更容易点中。** 问答输入框的按钮、出处标签、答案下的折叠行、分段选项的触控区都放大到 48 像素高；阅读器的行号不再小于 12 号字。
- **剧情美术包下载可以接着下了。** 以前取消下载或网络断开重试用完之后，已经下好的部分会被删掉，下次从头开始；现在留着，再点下载从断的地方接着下，只有校验不通过的文件才删。
- **进知识库页不再每次检查更新。** 每次读发布信息会让页面卡一下，现在只在启动 App、回到前台和点右上角的检查按钮时读；上次没读到时进页面会自动再读一次。读发布信息也不再让资料页的查询重跑。
- **读发布信息更稳。** 每次绕过路上的缓存（刚发布的包不会再显示“这个版本还没有发布”），最多等 25 秒，失败隔 2 秒再试一次；读不到时卡片写明“没能读到发布信息”并给出重试按钮，不再说成包没发布。
- **问答可以引用官方梗概。** 答案里标“据官方梗概”，出处显示为“官方梗概 · 章名”，点开进那一章；细节、台词和人物的态度仍以原文为准。作答前模型会逐条自查：是原文、人物的说法、梗概还是推断，出处是否真的讲了这件事，有没有矛盾。
- **重写答案时说清原因。** 原来不论什么原因都显示“回答格式出错”，复核时也会出现。现在分三种：出处没有通过核对、没有收到答案、找到了更多原文正在补充。
- **答案状态不再暗示“资料不足”。** “答案有省略”改为“可能有遗漏”，“知识库未覆盖”改为“没有找到原文”；答案末尾说明遗漏时，逐项写明是没查到或没读完（库里可能有），还是查过了、原文没有交代。
- **保存服务设置不再清空打开的对话。** 以前在设置里改了模型服务或向量服务，问答页打开着的对话都会被换成空白（没开“保存 AI 对话记录”的就丢了），正在作答的那一问也会出网络错误。现在设置从下一问起生效，正在答的用原来的设置答完。
- **思考过程窗口的滚动条可以拖动了**，滑块按真实位置显示，思考变长时也跟着变；点滑块以外的地方翻一页。
- **立绘卡片的缩略图默认收起。** 只显示画面里这套服装的一行，点“展开全部缩略图”列出全部。卡片只有一层滚动，从缩略图或上方的大立绘开始滑都是滑动卡片；右侧有可以拖动的滚动条。
- **停下问题时，正在等的模型请求马上断开。** 以前点停止后界面立即停下，但已经发出的请求还在后台跑完，等第一个字的那段时间尤其如此，它的用量可能记到下一问上；现在请求当场中止（提要、复核同样）。
- **恢复的对话保留“提要”“复核”按钮。** 以前从对话记录打开的对话，最后一个答案下没有这两个按钮；现在和刚答完时一样（复核出来的答案不再提供复核）。
- **模型一次写了两份答案时，屏幕跟着显示后一份。** 较弱的模型偶尔写完一份又重写一份，以前流式时先显示第一份、结束后才换成第二份。
- **开着深度思考时答案不再被截断。** 思考和答案共用一次输出的上限，思考写长了，答案会被截断，末尾标“可能不完整”；现在这一轮会把上限放宽到两倍、四倍再写一次（服务商不接受更大的上限时照旧）。长对话压缩上下文时写的纪要同样如此，不再因为被截断而压缩失败。
- **关键词检索快了一倍多。** 以前每次检索要把全部台词扫两遍，现在只扫一遍；装了两个游戏时两个库同时查，不再一个等一个（`grep`、资料检索、按名字取材同样）。
- **资料页去掉了下拉刷新。** 它画的是圆形转圈，和全 App 不用转圈的约定不一致；换库、更新后资料页本来就会自己重查。
- **Markdown 显示换成仍在维护的 `flutter_markdown_plus`**（原来的 `flutter_markdown` 已停止维护，接口相同）。

## [0.21.0] - 2026-11-02

问答省 token，并且不再把人物的话当作定论；资料页新增“剧情美术”总览，阅读器加了目录和人名下划线；书架可以按字数排序。Android build 46。接替 0.21.0（build 44）和 0.20.1（build 45）两个预发布，它们的 Release 已删。知识库与剧情美术包在 `gamedata-channel` 上，由服务器自动更新。

### 问答

- **一问花的 token 少了约四分之三。** 模型现在会把互不依赖的查找和阅读放在同一轮里发出，一章一次读完需要的几段，往返从三十多次降到十几次。开发者真机的一个宽问题：0.20 累计输入约 315 万 token，0.21 两次实测 67–83 万。答案的主干、出处和评价都在，篇幅比以前短一些。
- **一次读一章里的几处。** `read_story` 可以一次读同一章不相邻的几段（最多四段），中间跳过的行注明“未读”。
- **不再重复印已在上文的原文。** 检索、取材和统计的结果里，原文还在对话里的台词行改成一行指路（“仍在上文，第 n 步”）；补充资料的来源说明一问只印一次。
- **不再把人物的话当作定论。** 人物可能不知情、误判或说谎，答案要结合处境、上下文和剧情走向判断；原文没有明说时也要给出判断，并标明这是推断和它的依据。复核会检查这一点，提要、上下文压缩和子助手的笔记都保留这些标记。这部分提示词没有用真实模型测过。
- **提示词修正。** 去掉了过时的说法（“工具结果折叠”）、写错的工具名和一句残缺的句子；复核不再说“逐句的细节已经核对过”（代码只核对出处是否读过）；删掉了系统提示与工具说明之间重复的段落。
- **回答价格。** 设置 → AI 里可以填模型服务的输入、输出价格（每百万 token）和缓存命中的价格（输入价格的百分之几），答案下面的用量行末尾显示这一问的价格（`cost`，单位与填的价格相同）。按现在填的价格计算，不含向量检索的费用。
- **深度思考默认开启。** 一个真实问题里，思考约占输出 token 的四分之一、整问费用的百分之几；仍可以在输入框的回答选项里关掉。
- **答案里同一个名字每处都标下划线**，不再只标第一处。

### 剧情美术

- **资料页的“剧情美术”。** 明日方舟资料页的书架最后多一行“剧情美术”（装了剧情美术包才有），分立绘、背景、CG 三栏。立绘一人一格，按说话人算：同一个人的几套立绘是一格，不同人用同一套立绘各是一格，单字名和屏蔽词里的名字也在。一个搜索框管三栏，可以搜人物、图名和故事集；背景和 CG 也能按故事集、篇名和在那一篇里说过话的人找到；搜到的组自动展开，栏上的数字是找到的张数。背景和 CG 按第一次出现的故事集分组，点开全屏看，并能回到剧情里第一次出现的地方。
- **总览默认收起，防止剧透。** 设置 → 知识库与资料 → 剧情美术可以改成默认展开，只管这个总览。
- **故事集的剧情美术。** 故事集页只留一行入口，不再放预览图；第一次打开时提示一次可能有剧透；美术页全部展开，按故事分组，张数是奇数时第一张整宽，其余两张一排。
- **阅读器的场景与 CG 总是显示。** 场景按原图比例整宽显示，不再截成一条横图；一行上连着换的几张一张接一张往下排。
- **立绘卡片展示全部立绘。** 打开说话人的大卡片就能看到这个人的所有立绘：大图固定在上面，下面每种服装一行缩略图，用得很少的立绘收在一行里。去掉了“这个人还有哪些立绘？”那一页。
- **全屏查看能两指放大。** 从故事集页和剧情美术页打开时只看点开的那一张，不再左右翻；阅读器里打开的仍可以翻页，两指按下时暂停翻页，放大不再被抢走。
- **横屏看大图的上下栏变矮。** 下面只留一行说明和“回到剧情这里”；相册描述在横屏不显示，竖屏照旧。
- **下载剧情美术包时卡片不再抽动。** 每次进度更新都会把说明文字清空一帧，现在不会了。

### 阅读与资料页

- **阅读器的工具按钮。** 右下角的搜索换成和 Wiki 一样的工具按钮，里面有“在本篇中查找”“目录”和“人名下划线”。
- **阅读器的目录。** 列出这个故事集的全部故事，打开时当前这篇在列表中间，点一篇直接换过去。
- **阅读器里的人名下划线。** 台词里的人名默认加下划线（和答案同一个开关、同一份屏蔽词），点开看立绘，长按可以屏蔽。
- **点得到说话人下面的人名。** 说话人的点击范围会盖住下面一行的开头，点那里的人名总是打开说话人。现在落在下划线人名上的点按归这个人名。
- **字数与排序。** 故事集页、书架和干员的密录写字数（只算剧情正文，不算标题、梗概、教程和关卡、徽章等条目），不再写多少个故事；书架上的故事集可以按时间或字数排序。
- **搜索总是搜正文。** 以前名字有结果时明日方舟的正文没有搜，却写“正文里没有找到”（终末地的库搜过了，两边的结果合在一起时搞错了）；现在名字和正文一起列出，不用再点一次。

### 知识库与其他

- **进 App 就检查知识库。** 每次打开 App、从后台回来都看一次渠道文件，有新的知识库或剧情美术包立刻弹窗，可以直接去知识库页；不会自动下载。同一批文件在一次运行里只问一次。
- **明日方舟知识库与剧情美术包自动更新。** 服务器每小时检查上游，有新内容就增量更新、补向量并发布到 `gamedata-channel`。
- **开发者重写了中文文案**（设置、导览、知识库、问答、更新页等 58 处），英文跟着改。
- **新用户导览去掉“怎么用”这一页**（纯文字的操作说明）；下载知识库连不上时不再显示手动下载的提示（手动放 `.download.gz` 的办法仍然可用）。

## [0.20.0] - 2026-10-27

**重大更新：剧情美术。** 明日方舟知识库记下了每一句台词显示的立绘，以及每篇剧情在哪里换场景、出 CG、出特写；另有一个可下载的剧情美术包（约 396 MB）放全部立绘差分、场景背景、CG 与特写。阅读器在剧情里排出场景与 CG，特写按剧本的位置叠在画面上，所有图都能全屏看；问答答案里的人名可以点开立绘。同时问答不再有步数限制，长对话会自动压缩上下文，界面铺到系统栏下面。Android build 43。

### 剧情美术

- **剧情美术包。** 设置 → 知识库 → 明日方舟页的卡片改为“剧情美术”：一个包装下立绘（10,207 张差分）、场景背景（1,028 张）、CG（1,488 张）与特写，约 396 MB，可以更新、取消、删除。需要知识库带立绘数据（这一版的知识库已带）。图片来自 Arkwaifu（CC BY-NC 4.0），版权归鹰角网络。
- **场景。** 阅读器在换场景的地方插一行“场景 03”和一条背景横图，点开全屏看；黑幕、纯色底不算场景，同一行上连着换的几张合成一组。
- **CG。** 一段 CG（出现到撤下）排成一块带框的面板：顶上“CG 02 / 05”、大图、相册标题与描述，段内的台词排在面板里；竖长图先显示上半截，点开看全部。长段按需排版，不卡。
- **特写叠在画面上。** 剧本里的特写（`cgitem`）按它在 1280×720 舞台上的位置、大小、透明度和层次叠到场景或 CG 上，和游戏里看到的一样；特写变化时出一张同编号的新画面。
- **进度面板里的当前画面。** 点阅读器的标题板打开进度面板，多一行当前场景或 CG 的缩略图，拖滑块时跟着换，点开全屏。
- **全屏查看。** 深色底，双指放大，左右滑看这篇的全部画面；底部是标题、描述和“回到剧情这里”。立绘大卡片和小卡片上的立绘也能点开全屏，翻页时大卡片的选中跟着变。
- **资料页的剧情美术。** 故事集页在剧情列表下面列出这个故事集的 CG 与场景数和六张预览，“全部剧情美术”按剧情分组列出全部 CG 或场景（同一张图只算一次）；在资料页点开画面，可以直接回到剧情的那一行。

### 剧情立绘

- **CG 期间不显示立绘。** 按剧本的 `Image` 显示与撤下命令识别遮挡，修正 CG 期间沿用上一位人物立绘的问题；立绘索引升至版本 2。
- **别人的台词不再记在上一个人的立绘上。** 剧本的两种立绘写法（`Character` 与 `charslot`）改的是同一个舞台，之前当成两套位置，换上来的人说话时仍记成原来的人；通讯横条（`CharacterCutin`）里的人说话时记横条里的人。立绘索引升至版本 3。
- **立绘数据库。** 建库时按剧本的立绘命令算出每一句台词显示哪张立绘（约 88% 有说话人的台词能确定），以及每个立绘被谁用过、每个名字用过哪些立绘。数据在明日方舟知识库里（几张新的可选表，旧版 App 装新库不受影响）。
- **立绘图片在剧情美术包里。** 差分按底图加表情补丁存放；终末地的剧情没有立绘和美术数据，知识库页的卡片上写明。
- **阅读器：点说话人。** 明日方舟剧情里能点的说话人名字换成标题字（深色主题蓝字，浅色主题墨字垫一条黄色块），“？？？”也能点。点名字先在旁边弹出一张竖长的小卡片：**这一句**的立绘、名字、句数和“更多”；卡片从名字那里展开，在名字上方时往上开；第一下点卡片外面只关卡片。
- **立绘大卡片。** “更多”打开大卡片：大图下面一排缩略图，可以左右滑着看这套立绘的全部差分；“还有谁使用了这个立绘？”“这个人还有哪些立绘？”两个列表通向剧情，点一篇直接停在这个人用这张立绘的第一句；换差分时旧图留到新图出来，不再闪一下空底；立绘对应干员时可以打开干员资料。
- **立绘列表打开立绘卡片。** “某人的立绘”列表里点一个立绘，打开这个立绘的大卡片（不写名字，因为这张立绘不一定是这个人的），从那里看“谁在用这个立绘”，或这个人用它的剧情。
- **问答：答案里的人名可以点。** 答案里有立绘的说话人名字保持正文颜色、加一条强调色下划线（同一个名字只标第一次），点开同样的小卡片，显示这个人最常用的立绘。凡是在剧情里配着立绘说过话的名字都标（约 5,000 个），只有单字名、没有文字的标签（“？？？”）和几个人合说的标签不标；只引用终末地剧情的答案不标。
- **下划线开关与屏蔽词。** 问答顶栏有一个下划线按钮，随时打开、关上人名下划线；设置“AI 服务”里有同样的开关和“回答里不标干员名”（默认关）。长按一个带下划线的名字，旁边出现“屏蔽这个名字？”的小卡片，确认后所有答案里这个名字立即不再标；设置里的“下划线屏蔽词”可以手动添加或删除。
- **答案逐段放出。** 流式作答时，写完的段落才显示，一行一行擦开，人名下划线在放出时已经标好；写得快时加速，答完后剩下的段落快速放完。减少动态效果时直接显示。

### 问答

- **不再有步数限制。** 以前一问最多 30 步，到了就被迫作答；现在一直查到作答为止，停止按钮照旧。
- **上下文用量与提醒。** 输入框上方显示这个对话现在的上下文大小（最后一次调用发出的加上它的回复）；超过提醒值时变成提示块并弹一次窗，可以开新对话接着问。提醒值和自动压缩的位置都可以在设置里改（默认 1M、80%）。答案下的用量行写成 `ctx … / N calls: in …, out …`：in、out 是这一问所有调用的合计，所以会比 ctx 大。
- **补充资料算作出处。** 答案引用的补充资料段落计入“出处 N”，也出现在答案下的出处树里（“补充资料 N 篇”），点开看引用的段落。
- **《大地巡旅》只通过引用看。** 补充资料页里《大地巡旅》这一行不再能点开全文（“来源说明”照旧能改）；从答案的引用打开时只显示被引用的段落。
- **自动压缩上下文。** 对话接近压缩线时，由模型把要点整理成纪要，代码按“读过的原文”把要保留的原文放回去，继续作答；纪要和保留了哪些原文在工作过程里能点开看。旧的“超过 8 万字就折叠工具结果”删掉了，追问能直接看到上一问读过的原文。
- **不重复读取。** 原文还在上下文里时，同样的读取和同样的调用不再执行，工作过程里标“已在上文”；第一批查找重新同时开始。
- **对话完整保存。** 关掉 App 再打开以前的对话，接着问和没关过一样。
- **默认保存对话记录。** 新装的 App 里“保存 AI 对话记录”默认打开；以前自己关掉过的保持关闭。
- **新的输入框。** 平时只有一行（选项、草稿、发送），点一下变成两行并弹出键盘；按钮之间的空白也能点；回车一律换行，只用发送按钮发；可以展开到半屏、全屏。

### 界面

- **App 内更新。** 帮助与引导中的版本信息改为“更新”，可检查正式版本、断点下载安装包并校验后打开 Android 安装器；自动检查默认关闭，启用后每天最多在启动时检查一次，只提示、不自动下载。
- **透明的状态栏和导航栏。** App 铺到屏幕边上，系统栏的图标深浅跟着 App 的主题；Wiki 和问答往下读、栏收起时，内容透到状态栏下面。修掉了深色主题下状态栏一条浅色的问题。
- **点空白处唤回栏。** Wiki 和问答的栏让开之后，点正文或空白处（不是按钮、链接）栏就回来，再点一次让开；滑动不算。
- **Wiki 站点的顶栏跟着 App 的栏走。** 栏让开后，PRTS 和 Warfarin 自己的顶栏贴到状态栏下面，不再停在屏幕中间。
- **阅读器的按钮浮在屏幕下方。** 返回、标题、查找、回到引用是几块分开浮在正文上的小板，单手够得着；标题板写着读到第几行，下沿是进度线。往下读时它们让开，往回拖或点一下正文就回来，再点一下让开。
- **阅读器的查找。** 查找面板只有内容那么高，不再在键盘上方空出一大块。
- **正文透到状态栏下。** 阅读器的正文铺满整屏，滚动时从状态栏下透出来；条目、干员、补充资料原文、我的资料这些长文页，往下读时顶栏让开，点一下正文唤回。
- **搜索词标出来。** 搜索结果、列表筛选和剧情内查找里，命中的词垫强调色。
- **开屏。** ARKLORES 下面用终末地文字再写一遍，一个字形一个字形落定；去掉了文字下面误出现的黄色双线。
- **新用户导览。** 加了“剧情立绘”（可在导览里直接下载剧情美术包）和“怎么用”（栏的让开与唤回、阅读器、立绘、出处）两步。
- **切到 Wiki 不再卡。** 网页等底栏色块滑完再恢复绘制。
- **思考过程。** 左边的线从标题字的上方一点开始，不再从很高的地方起。
- **阅读进度。** 点底部的标题板打开或关上进度面板，面板从按钮上方往上展开，滑块挨着拇指；大号方块滑块，拖或点轨道跳转，松手面板还在，跳到的那一行放在正文顶上。拖动时滑块跟手，不再被拉回、来回抽动。
- **误开的剧情不进最近阅读。** 打开剧情后阅读位置没离开打开时的那一行就退出，不记入最近阅读，已有的记录也不被顶到最前、不改位置（设置“资料设置”里的“读到第一行不计入历史记录”，默认开）。
- **底部标签栏。** 换标签时黄色（深色主题蓝色）块滑到新的一格。
- **点开列表行。** 左边的线在新页面盖过来之前先伸满，不再伸到一半就缩回去。
- **Wiki 滚动更顺。** 栏让开、回来时不再扫描整个网页，往回翻页不再卡顿抽动。
- **滚动时不再误触。** 在列表行、工作过程的步骤上开始滑动，行不再右移、闪出按下的样子；快点一下照样有反馈。
- **展开与收起。** 官方梗概、档案分段、工作过程的每一步、思考过程等展开时，左边那条线随内容一起伸长，展开期间一直在，收起时一起收回；展开的步骤上方不再跳动；很长的输出分段显示，展开时线和内容一起伸出来，不再卡住或直接跳出。
- **更紧凑的按钮。** 全 App 的按钮画得更小（触控区不变）；问答的“回到底部”按钮和上下文读数不再盖住文字。
- **补充资料页重新排版。** 去掉重复的大标题和成排的大按钮；每条资料一行，点开阅读，右边开关选它参与问答，下面一排小的操作；个人资料正文用阅读字体；打开引用的资料段落不再被顶栏盖住。
- **问答输入框。** 展开到半屏、全屏时文字不再画到框外，全屏也不盖住顶栏。
- **设置。** 上下文提醒值与压缩位置是一排选项，换选项时黑色选中块滑过去。

### 知识库

- 明日方舟知识库补上立绘表与剧情美术事件表（同一份游戏数据 `17759cc`，剧情、资料、向量不变；旧版 App 装新库不受影响）；剧情美术包与知识库放在同一个 `gamedata-channel` Release。

## [0.19.1] - 2026-10-25

小版本：阅读与小屏体验。Android build 42。知识库不变（`gamedata-channel` Release）。

- **阅读器拖动进度。** 长按阅读页顶部的标题，标题下展开一条大的进度条，显示行号、百分比、所在步骤和那一行的文字；按住左右拖，文字跟着跳过去，松手停在那里。
- **Wiki 与问答让出屏幕。** 往下读时顶栏收起、底栏滑出屏幕，问答的输入框和 Wiki 的工具按钮跟着下移，小屏手机能看到更多内容；往回拖一点、回到页面顶部、换标签、Wiki 打开新页面或问答发新问题时，栏回来。键盘升起时不收。
- **换页。** 毛玻璃只留在资料页（资料页里打开的集合、条目、阅读器、阅读历史）；其他页面（设置、知识库、问答里打开的出处等）整页从右推入，立即显示。
- 发布：知识库只放在 `gamedata-channel` Release 上原地更新，App 的 Release 只放 APK 与 `.sha256`。

## [0.19.0] - 2026-10-25

**Quality of Life 更新**：不加新的资料或玩法，专门打磨日常使用的手感——整个 App 更跟手，问答可以同时开几个对话，设置分类，开屏与字体换新，以及问答检索与出处的工程修正。Android build 41。两个游戏知识库沿用 v0.17.0 的发布资产。

### 问答

- **几个对话同时答。** 一个问题正在作答时，可以新建对话再问，或打开以前的对话；正在作答的对话在后台继续，切回来时已经答到哪里就是哪里。每个对话分别统计用量。
- **对话栏。** 左上角的按钮打开侧边的对话栏：“作答中”一组列出正在答的对话和各自进行到哪一步，“最近”一组是最近的对话，“查看全部”进入完整的对话记录。别的对话正在答时，按钮上有数字提示。正在答的对话不能删除。
- 第一次作答的对话也会出现在对话记录里；回答选项面板的展开改为短促的推入动画。
- **检索范围与出处（工程修正）。** 限定故事集的检索在排名前就按故事集过滤；“已读”只登记实际列出的行；结构标题（步骤、任务）和段首梗概不能再作为剧情出处。离线回归通过；真实模型的概念题、时间顺序题仍会出现理解错误，这一版没有解决答案质量（`docs/KNOWN_ISSUES.md`）。

### 流畅度与动效

- 可点的东西手指一落下就显示按下，至少停留一会儿再松开；滚动时不会误亮。标签、筛选块、开关、页码、出处标签、工作过程的行都有按下的样子。
- 换页：新页面像一块毛玻璃从右推入，盖满屏幕后才在后面构建页面，再对焦出来；返回时整页向右滑出。第一帧排版再慢也不会卡在半路。
- 问答流式输出时只重绘正在写的那条消息；键盘升起时输入框连续跟着键盘走；折叠展开改为短促的推入。
- Wiki 页面的深浅跟随 App 主题；Wiki 的网页视图换成更顺的显示方式。
- 在 ColorOS 等会冻结后台应用的系统上，问答和知识库下载在后台不再被冻住；新用户导览里有一步说明并引导关闭电池优化。

### 外观

- **开屏。** 进入 App 时，ARKLORES 几个字从左到右推出，再淡出到首页；深色主题下开屏不再闪白（Android 12 及以上，第一次打开后生效）。减少动态效果时不播放。
- **设置分类。** 设置首页只有五个大类（外观、用户资料、AI 服务、知识与资料库、帮助），每类一页。
- **字体。** 中文换成内置的思源黑体（每台手机一样，大标题用最粗的字重）；阅读字体的选项用各自的字体显示。装饰性的英文小字用《终末地》风格的原创文字（只作装饰，旁边总有中文）。内置中文字体只保留 App 和两个知识库用到的字，也不再打包 Wiki 用不到的网页字体，安装包从 55 MB 降到 32 MB。
- **启动图标。** 只有一个自适应图标，底色是纸色；去掉了浅色/深色图标的设置。
- 资料库首页的统计卡用可读的中英文；资料页列表的名字用粗体标题。

### 其它

- 删掉没有用的代码、依赖、翻译文字和旧脚本；测试更快、补了多对话的单元测试。

## [0.18.0] - 2026-10-23

补充资料参与统一问答。Android build 40，两个游戏知识库沿用 v0.17.0 的发布资产。

- 资料页增加预置《大地巡旅》完整正文与语义向量，默认参与问答；个人笔记支持逐篇选择、导入 Markdown／文本、自动建立与增量更新向量。
- 游戏库、补充资料和 Wiki 共用问答工具链，支持统一搜索、查词、取材及跨来源相似段落查找。补充资料可以分页读取并引用具体版本和段落。
- 资料页可自定义内容种类和来源说明，区分书内叙述、认识范围和已确认的批注身份。无法确认的类别或作者不自动猜定。
- 资料选择从下一问生效；编辑或删除个人资料后，旧答案仍可查看已引用版本。没有匹配向量时显示待更新或降级状态。
- 删除“就此提问”及前 1500 字符草稿交接，参考资料统一在资料页选择。Ask、设置和 Wiki 页面不增加范围控件。

## [0.17.1] - 2026-10-23

Fixes after looking at 0.17.0 on a phone. Android build 39. Both knowledge bases are the same files as in v0.16.0 and v0.17.0 (the app still downloads them from the v0.17.0 release).

- **Opening a page looks like opening a page.** The new page now slides in whole from the right, with a thin line on its leading edge, while the page below moves a little to the left and dims; going back runs the same move the other way. The slanted shutter of 0.17.0 read as a diagonal refresh of the same screen.
- **The wiki's site tabs are as wide as their names.** Every top tab used to stretch to its full maximum width, so on the Wiki tab the first site took half the bar and the second was cut off next to the bookmarks button. Tabs on the wiki are also a little smaller.
- **A wiki site's address stays what it is.** Until the wiki sites had been edited once, the settings showed each site at the last page visited in its tab (and saving the dialog kept that page as the site's address). The built-in sites now show their own addresses; a site saved with a visited page as its address can be put back with "重置" on the Wiki sources page.
- **Stages are in order, and challenge mode is told apart.** An event's or chapter's stage list was sorted by stage name, with each stage's challenge-mode copy (突袭) indistinguishable next to it. Stages now come in the order of their codes (`X-2` before `X-10`, the numbered stages before `EX`, `ST`, `TR`), every challenge-mode stage after the normal ones and marked "突袭" in the list and on its page.
- Without an embedding service the Ask screen now says the answers will be markedly worse (it said "may").

## [0.17.0] - 2026-10-22

A new look for the whole app, and a pass over every screen for things that were hard to see, hard to hit or behaved unlike the platform. The design and its rules are in `docs/DESIGN.md`. Android build 38. Both knowledge bases are the same files as in v0.16.0.

### Look

- **Paper and ink, one accent per theme.** The light theme keeps its signal yellow, the dark theme its Arknights blue; everything else is new: off-white paper (near-black in the dark theme), ink text, hairlines between parts instead of shadowed cards. The accent marks only where you are, what you can act on and what needs a look, and only as a fill; red is kept for deleting.
- **A cut corner means "you can press this".** Buttons, tags, chips and tappable panels have their bottom-right corner cut; containers that cannot be pressed are plain rectangles.
- **Saira for the interface** (bundled, SIL OFL): wide upper-case English labels over bold Chinese headings (`// SHELVES` / 书架), dates, counts and numbers in a wide face. A three-colour strip opens each main screen and sits under the title of a story, a collection or an entry.
- **Top bars and a tab bar instead of floating pills.** Each main tab has a solid top bar (its tabs or its name, one action); a pushed page has a back button, its title and its actions in one bar. The bottom tab bar spans the screen; the current tab is an accent block with its name in English and Chinese.
- **The library's first page** shows what the game's knowledge base holds in three numbers (stories, collections, codex entries); shelves are numbered rows, groups in long lists say how many they hold.
- **Motion is short and mechanical**: pages come in behind a slanted shutter, presses wipe the accent in, panels and sheets slide without bouncing. Nothing loops for show, and with the system's "reduce motion" on, nothing moves.
- **Work in progress is a bar of cells**, not a spinner.

### Interaction fixes

- Every tappable thing is at least 48 × 48 to the finger (page numbers, row buttons, the question box's buttons, chips under answers, fold heads); every icon-only button has a name that is shown on long press and read by screen readers.
- No interface text below 12 pt; secondary text and control borders have enough contrast in both themes.
- **Theme can follow the system** (new installs do); **the reading font is a setting** (sans by default, LXGW WenKai as before on request).
- Errors are said where they happen: an API key in the wrong format under that key's field, a failed download in the card, never in red.
- Deleting asks first (a conversation, the reading history, a material, a wiki site, resetting the wiki sites); a removed bookmark can be undone; bookmarks and history rows have a visible delete button besides the swipe.
- API keys are hidden by default, with a button to show them.
- The wiki's page tools say what each one does; swiping in from the left edge goes back and from the right edge goes forward (it was the other way round).
- In onboarding, Back returns to the step before; the main button of each step is at the bottom; the top row no longer overflows on narrow screens.
- A missing knowledge base in the library offers a way to the knowledge-base page.
- Fact-check verdicts no longer rely on green and red: held is an ink frame, not held an accent block, each with its word and icon.

## [0.16.0] - 2026-10-22

Endfield missions read in the order they are played: each conversation under the mission step where the game plays it. Also the lines said in cutscenes and each conversation's own summary. Android build 37. The Arknights knowledge base is the same file as in v0.15.0 and v0.15.1.

### Knowledge base (Endfield)

- **Missions are laid out along their steps.** A mission's dialogue, cutscenes, radio, calls, talk around the player and messages used to come kind by kind, each kind by its number, so a mission read as "all the dialogue, then all the radio". The build now decodes the client's level data (level scripts, the levels' mission data, NPCs, trigger areas, mission areas) and puts each conversation in the step that plays it, in the order it plays there. Every step that has something to read is headed by its goal; a mission played inside a step is headed by its name. Conversations no data places are gathered at the end under "未定位的对话", folded in the reader. 294 missions are laid out this way. The rules were found by reading one operator's missions conversation by conversation; the other missions follow the same rules but have not been read through (see `docs/ENDFIELD_STORY_ORDER.md` and `docs/KNOWN_ISSUES.md`). Places, enemies and topics, which have no steps, read kind by kind as before.
- **Step headings are not story text.** They are not embedded, no search finds them (Ask's searches, the library's search, find in the reader), and Ask's tools show them as `[步骤]`, `[任务]`, `[未定位]` headings.
- **Cutscene lines.** What is said in cutscenes (videos and in-engine scenes) is in the knowledge base: 81 cutscenes in 44 missions, read as "过场动画" parts after the mission's dialogue. The game keeps these lines with no speaker. A version of a cutscene whose lines another version already has is left out. The main-story mission "未熄火种", which has only cutscenes, is now in the library.
- **Each conversation opens with its own summary.** The game's summary of a conversation comes right after its heading, folded like the synopsis; the synopsis of the whole mission is no longer shown on top when the parts have summaries. Ask sees these lines as `[梗概]`, a locating hint, not story text.
- **Older apps keep the knowledge base they shipped with.** The channel file now asks for build 37: an older reader would show the step headings as narration.

### Library and reader

- **Step headings in the reader**: a bar and the step's goal; a mission played inside a step has a larger heading. Under a new step, the first part names its kind again.
- **"未定位的对话" opens on a tap.** It shows how many conversations it holds and stays folded until tapped; a cited, searched or resumed line inside it opens it.

## [0.15.1] - 2026-10-21

The Endfield knowledge base from the 2026-10-18 game client, and fixes from the device review of its library pages. Android build 36. The Arknights knowledge base is the same file as in v0.15.0.

### Knowledge base (Endfield)

- **Content of the 2026-10-18 client**: chapter two, process VIII "离渊" (five missions); the operator 祀 with her missions, Baker topics and Dijiang interactions; new side, exploration and event missions in Wuling; two investigations. Story lines 49,121 → 53,088, archive and profile texts 3,251 → 3,611; nothing was dropped. Vectors were carried over line by line and only the new text was embedded. The new client's asset format needs a newer AnimeStudio build (see `docs/GAMEDATA_BUILD_PIPELINE.md` §9.1).
- **Weapons show their English name** instead of `{id: …, text: }`: the field is a localized text like the others, and was printed raw.
- **Each investigation holds its final report.** The reports were listed together under a category of their own, "调查报告"; that category is gone, and each report is in its investigation's list, after the investigation.
- **Texts read in the world find their mission** when the mission is named inside the text's id (`text_collection_<mission>_1`) or by the id of the popup that shows it. Four such texts were loose in the codex as "档案"; they are now in their missions.
- **A mission whose lines a defined mission plays is not "未实装".** A mission without a definition of its own was taken to be gone from the game, but some are played by hidden steps (`<mission>d<n>`) that the definitions name; one such mission ("蚀像寻遗") was on the 未实装 shelf. The rest of that shelf are old versions and cut missions whose lines no mission plays.

### Library

- **An investigation's documents and report open their own pages.** They were listed as stories, so tapping one opened the reader on a document id ("原文暂不可用"). Their heading is "包含" rather than "解锁的故事".

## [0.15.0] - 2026-10-20

The first part of a rework of how Ask finds the story text, operator pages that open without stalling, and both knowledge bases rebuilt (same game data as v0.14.0). Android build 35.
The Ask changes help on questions about named people and places; questions about a general idea that the story only touches in passing are still often answered from too little, and the order of events across the main story and events can still come out wrong (see `docs/KNOWN_ISSUES.md`).

### Questions and answers

- **The first turn brings the story lines around the question's names.** Besides the first searches, the call that plans them now names what the question is about (people, places, groups, events), and code gathers the lines where those names speak or appear, two lines either side. Scenes where several names meet come first, each collection gives a few stories before any gives more, and the stories are in the order players could read them. In an offline test over 65 past questions with hand-marked lines, the first step now shows 74% of the lines an answer needs instead of 37%. The model can gather again for other names with the new `gather` tool.
- **"Not found" is checked before it is said.** When an answer says something was not found or the story does not tell, it names who or what that is about, and code looks for those names once more in the stories it had not read. If it finds them, the answer is written again with that text; if not, the work log notes that it was checked.
- **A citation written with the file name only is kept** when exactly one story read for the question has that name; it was dropped as unread before. The work log shows how far the names reached: how many stories they appear in, and how many were given.
- **A follow-up starts from the lines the last answer cited.** Earlier tool results are folded to a pointer before a follow-up, so the model knew which lines it had read but not what they said. Now the cited passages, with a little around them, are read again before the follow-up's first turn.
- **A planning call that takes too long is stopped, not left running.** It used to be abandoned after 25 seconds while the request (and its retries after "too many requests") went on beside the answer's first call; a provider that allows one request at a time then refused that call.

### Knowledge base

- **Both knowledge bases are rebuilt with the current build code**, from the same game data as v0.14.0 (vectors carried over, nothing re-embedded). The Arknights catalog records when each story opened in the game's story review, the only time the main story has, so the main story is ordered among the events when material is gathered for an answer. Endfield operator files have ids under `ef/` like everything else in that knowledge base. First published on 2026-10-20 as the knowledge-base release `gamedata-20261020` (v0.14.5 finds them through the channel file), and attached to this release as well.

### Library and reader

- **Operator pages open without stalling.** A profile was built and laid out in one piece, every archive part and every voice line at once, so with parts unfolded the page hung on opening. It is now a lazy list: only the paragraphs and voice lines on screen are built.
- **Voice lines are in the game's order**, one part per voice set. They were sorted by record ids, which are content hashes, and an operator's dialect, foreign-language and skin voice sets were mixed into one list. Now the operator's own set comes first ("语音记录"), then a dialect or language set ("语音记录·中文-方言"), then each skin's ("语音记录·<skin>"), each in the game's order.
- **Voice lines read as a list**: each title over its line with a hairline between, as the wikis' voice tables have them, instead of a box per line and numbered titles split under a heading.

## [0.14.5] - 2026-10-17

Fixes from the 2026-10-17 device review, and the knowledge-base channel. The knowledge bases are still the ones of v0.14.0.

### Library and reader

- **Arknights operators show their voice lines again.** An operator's page read only its profile file and stopped there, so the 18,000 voice lines kept beside it never appeared. They now follow the file as one more part, "语音记录".
- **Endfield voice lines are readable.** The part showed as one grey box: when the first line's title ended in a number (行动准备1), the check for numbered titles looked at a line before the first one and failed, and a release build paints a failed part grey.
- **A setting for how operator files open**: every part unfolded (as before) or every part folded, under Settings → Knowledge base. Story synopses still start folded.
- **Opening a synopsis no longer pushes the title up the screen** when the story was opened at a cited, searched or resumed line.
- **The reader shows how far in you are**: a line along the title fills as you read, with the line number and the total beside the buttons.

### Ask

- **A cited record opens its library page**, as a cited story opens the reader: an operator's file reads in its folding parts instead of showing raw `## ` headings in a sheet. The quotes in the evidence list are rendered the same way.

### Knowledge base

- **A knowledge base uploaded after the app was built is found.** The knowledge-base page reads a small channel file from the `gamedata-channel` release when it opens and offers a newer official knowledge base there, if this app can install it; without the file it uses the one the app was built with, as before.
- **The official knowledge base is ordered against one updated on the phone by the dates of their game-data commits**, which an update now records, not by when the update ran by the phone's clock.

### Wiki

- **PRTS dark mode is the site's own.** The app no longer restyles PRTS pages with its own colours; it switches the night theme the site already has.
- **Reader mode and "send to AI" are gone.** Long texts read in the library, and Ask searches and reads the wikis itself.

### Development

- The Endfield build writes operator-file ids under `ef/` like every other Endfield id (takes effect with the next Endfield knowledge base); CI runs on pushes to `main` only (the `dev` branch is gone). `tools/write_gamedata_channel.dart` writes the channel file from `tools/release_gamedata.env`.

## [0.14.0] - 2026-10-11

Ask, reworked after ten real conversations on v0.13.0 (three failed, four cancelled, 1.5–24 minutes and up to 1.5 million input tokens a question; one tool call in six went wrong). The one agent, its tools and the citation checks stay; what changed is around them.

### A knowledge base less than half the size

- **Game data up to 8 October 2026** in the Arknights knowledge base of this release (53 stories more than v0.13.0's, with their vectors), and a vector for every record of both games. The new files install only on v0.14.0 and later: update the app first, then tap "update" on the knowledge-base page.
- **The tables nothing reads are gone.** The knowledge base still carried the raw material of earlier ways of searching: every text cut into chunks a second time with a full-text index, a full-text index over story lines that cannot match a Chinese word inside a sentence, a table of where each name occurs in each story, rare two-character words, a "profile" per story, and the story text once more as records. No part of the app read them, and in forty recorded conversations the model never queried them. The Arknights knowledge base goes from 679 MB to 299 MB uncompressed (the download from 210 MB to 119 MB, by the two releases' manifests), Endfield from 62 MB to 31 MB, with the same stories, records and vectors.
- **Updating from the game data no longer goes through every story.** The update used to scan all 3,600 stories again for names and rewrite a profile for each ("scanning character appearances", "writing chapter profiles"); those steps are gone. A knowledge base installed from an older file loses the unused tables the first time it is updated ("removing data no longer used").
- **Cancelling an update really stops it.** A cancelled download went on in the background, and an update started again right away ran beside it; the two deleted each other's files and the update failed with "Missing required GameData file". Copies of the database that failed updates left in the temp folder (one whole copy each) are removed when the next one starts.
- **After an update there is nothing left to pull**: the "pull and update" button is off and the counts of the earlier check are gone, until a check finds something new or another knowledge base is installed.
- **An error on the update card goes away** when the next check or update starts. A failed check (the GitHub limit, for one) stayed on the card through a later successful update, until the app was restarted.

### Answers that do not break

- **The knowledge base no longer drops out mid-question.** Opening the knowledge-base page (or the story-vector card) opened the same file with SQLite's shared connection and closed it, which closed Ask's connection too: every later search and read failed with `database_closed` until the app was restarted. Each opener now has its own connection, and Ask's reopens if it is ever closed.
- **Calls made together stay apart.** Some relays number two calls of the same tool alike; they were merged into one call whose arguments were two JSON objects back to back.
- **A gate before every tool call**: calls glued together are split; arguments are checked against the tool's parameters; a call that cannot run is not run and never kept in the conversation as written (malformed arguments in the history made one provider reject the whole question). The model is told what came, what is missing and what a correct call looks like; once a later call goes through, the refused turn is left out of the requests.
- **One empty reply no longer changes the rest of the question**: it is asked again the same way first, then another way for that turn only.
- **Waiting is visible**: while the provider has sent nothing, the status says for how long; failed and empty calls appear in the recorded timeline. **Cancel stops at once** and records what the question cost so far.
- A wrong SQL column comes back with the table's real columns.

### Searching everything at once

- **`search`** replaces `find`: one call looks at the story text of both games — by meaning when an embedding service is set up, and by the names the question mentions — and at the wikis, with the results grouped by source (Arknights, Endfield, Wiki). The lines it prints count as read and can be cited.
- `search` also looks at the texts outside the stories — archives, operator files, voice lines, enemy and item texts — and lists the best few with a citable reference.
- **The first searches are written by a small call of its own** and run before the model's first turn, so it starts from candidate passages instead of spending turns finding where a name occurs. The call sees the question, the search tool's own description and, for a follow-up, the question before it with the gist of its answer; it writes up to three searches and one word for the wikis. Code used to search with the question as typed and with words it cut out of it — on a phone these were fragments of clauses, a follow-up's words were the earlier question's, and two words glued together found no wiki page.
- **Both games are searched for every question**; the prompt no longer asks the model to decide the game first. Corpus counts list each game under its own heading with its totals.
- **The wikis are a search source like the knowledge base**, no longer a last resort; answers still say which points come from a wiki.
- Without an embedding service, search matches the text literally and the Ask page warns that answers may be less accurate. The question is then not searched by code before the first turn: the model chooses the words (it knows how the stories name things), and each search says how many lines every word matched, so a word the text never uses is replaced. The keywords of a search are the words its query separates; code no longer cuts words out of a sentence.
- `search` also lists operator files (race, records, archives), the file of what the question names first.
- A follow-up's searches are written knowing the question before it, so "what about her?" finds what the conversation is about.
- A question about one game no longer brings a third of its search result from the other: a game whose passages are clearly further and hold fewer of the query's words is listed as one line with its counts. Records are ranked with common words weighing less.
- A record cited as `record:record:<id>` is read as `record:<id>`.
- Answers are written in the language of the question (a model thinking in English wrote whole answers in English); when one reply holds several versions of the answer (a weaker model's notes quoting the format, partial drafts, then the answer), the last complete one is used.

### Cheaper and faster

- Tool results are half as long, old tool results are folded much earlier (what they showed stays citable), and a follow-up no longer carries the previous question's tool output.
- A few citations of lines that were not read are removed by code instead of sending the whole answer back; the answer is rewritten only for more, or for what code cannot fix.
- A cited range of which only some lines were shown is cut to those lines instead of being dropped (search lists some lines of a passage; a sound citation over them was lost, and its paragraph was left without a source).
- An answer written in prose without a single citation is asked again once (it was shown whole under "not covered").
- **An answer that is sent back disappears**: it does not stay in the conversation and is not shown; why it was sent back is one line of the work timeline. Quoted dialogue is no longer sent back — the rewrite only stripped the quotation marks; the prompt asks not to copy dialogue at length.
- What counts as read is one ledger for every tool: a line or a record counts only with its text; a record of which search showed an excerpt is marked so; a folded tool result says which lines it held and that their text must be read again before use.
- Reorganising a long answer sends only its entries, not the whole conversation.
- The reader's review and sub-agents are off by default; sub-agents are limited to two per question and their steps are shown.

### The question box and what comes after an answer

- **One options button, and the keyboard stays.** The options open as a small panel above the question box instead of a menu over it: nothing in it takes the focus, so the keyboard no longer drops and the text being typed stays in view. It holds the wikis, the sub-agents and "深度思考" — the last only when the model service has a known switch for thinking (elsewhere the button changed nothing).
- **"提要" and "复核" are asked for under an answer** instead of being part of every question. A long answer offers 提要: a few summary paragraphs are written above it, the answer itself folded below. The last answer offers 复核: another model reads it as a reader; with no question it says so, otherwise the agent checks the questions in the text and answers again below, the first answer left as it was. Both are there for answers given since the app was opened.

### Knowledge bases: one page per game

- **Each game has its own knowledge-base page** (明日方舟 / 终末地 in the top bar), with the same parts in the same order: the official knowledge base, its vectors, and how it is kept up to date. The note on what the AI uses as evidence is gone (it predated the wikis and the second game); the four number tiles are replaced by one line in the reader's words.
- **Vectors for either game.** The vector card looked only at the Arknights file; each page now has its own. With nothing missing it is two lines; it opens into the cost and the run when vectors are missing.
- **A knowledge base updated on the device is no longer offered the older official one as an "update"** (one tap replaced the newer data); the page says it was updated here and offers going back to the official one as its own, confirmed choice.
- **Newer game data first; for the same game data, the official knowledge base.** The app now knows which game-data commit its official knowledge base was made from. One updated on the device is offered the official one when that is of the same commit (it has every vector) or of a commit made after the update ran, and not otherwise; when the latest game data is exactly the official one's, "pull and update" steps aside for "update". The card says where the installed knowledge base came from (official release / updated on this device) next to its data version.
- **A complete rebuild asks first when it would lose vectors**: it starts a new database without them. The GitHub token is folded away. The hint for a download that cannot connect names the right file for each game.

### The work timeline shows what was done

- **Each step is the call itself**: its number, the tool, the arguments as the model wrote them, how much came back, and marks for a planned first search, a repeated call, nothing found, a failure, a call not run and a wiki that did not answer. Tapping a step shows the whole arguments and the whole result in a box that scrolls (it was a sentence about the step and the first sixteen lines).
- What code did to an answer — sent it back, cut a citation to the lines read, dropped one — is a line of the timeline too.

### Where a word occurs, and what a tool does when it finds nothing

- **`search` and `grep` say in which story collections each word occurs**, and `search` gives a passage from every collection it lists that its best stories did not cover: told only where to look, the model answered from the first story it read about half the time. On one question about a character's whole story, all five collections were covered in 4 runs of 4 (1 of 4 before), for two to three times the input.
- **The tables are a manual, not part of every prompt.** Table and column names, how entries are linked and how the library pages are laid out moved out of the system prompt (about 40% shorter) into a `guide` tool, attached to a question's first `sql` result.
- **Looking for what is not there stops.** A tool that found nothing six times in one question is not run again, turns in which nothing was found leave the conversation after one reply, and the calls already tried stay listed in brief. A question the knowledge base could not answer went from 31 calls to 13.
- **Stages of events that were run again are back.** When an event has a re-run, the game keeps the original's stages under the re-run's zone, and the build deleted them with the re-run: 41 side stories had no stages and no enemies linked (1,843 stages before, 3,241 now).
- **A quotation mark no longer cuts an answer short.** A model that wrote quotations in plain quotes inside the answer's JSON had every paragraph cut at its first one (one answer kept a fifth of its text and still showed as complete).
- `grep` given both story files and their collection searches the files (it searched the whole collection); a listing cut at its limit says where the hits not listed are. `wiki_search` with several words that no page holds together searches them one by one. The same word is asked of a wiki once per question, and a search waits 8 seconds for the wikis instead of 12. An answer written as prose with its citations in brackets is read like any other.

### For developers

- The prompts are put together per role (`loreRolePrompt`: answer, helper, planner, reviewer, stager) from sections that each say one thing once; the session record keeps why an answer was sent back and which citations code cut or dropped; a search reports where its time went (embedding, each game's vector and keyword scans, records, wikis).
- `test/fixtures/history_questions_eval.json`: the 37 questions players asked in 52 exported conversations; cases with the same `session` are turns of one conversation in `ask_pipeline_live_test.dart`.
- `tools/release_gamedata.env` also names the commit the Arknights asset was made from and that commit's date (`GAMEDATA_DB_COMMIT`, `GAMEDATA_DB_COMMIT_DATE`); change them with the URL and the SHA.
- `tools/phone_ask.dart` asks a question in the app on a phone connected by USB and shows in the terminal, as it runs, what the app shows (steps, thinking, status, answer, cost); it needs a local build with the bridge (`install_local.ps1 -Build -Bridge`), which release builds do not have. A question of `/review` or `/digest` presses that button under the last answer.

## [0.13.0] - 2026-10-09

The stable release of the 0.13 line (wiki search and evidence for Ask), Android build 32; it installs over v0.10.0 and later. The knowledge bases are unchanged — the same files as before (Arknights `695caa3e…`, the v0.11.0 asset; Endfield `592d64a8…`, the v0.12.0 asset), now also attached to this release, which the app downloads them from; an installed knowledge base is not downloaded again. The releases before v0.10.0 were removed (their tags remain).

### Answers can look things up on the wikis

- The Ask agent can search and read the games' wikis — PRTS for Arknights, Warfarin Wiki for Endfield — with two new tools (`wiki_search`, `wiki_read`). A page is read as numbered paragraphs under its section headings; stat tables are left out.
- Wiki paragraphs are a third kind of source, checked like story lines: only paragraphs the agent was shown can be cited, and sentences copied from a page inside quotation marks are sent back for retelling. The prompt treats the wikis as a secondary source: facts the game text has are cited from the game text; where the two differ the game text wins, and points only a wiki supports say so.
- Every version of a page the agent read is kept on the device, so a citation shows the paragraphs as they were read, also offline or after the page was edited.
- In the answer: wiki rows in each point's sources and in the source list, a sheet with the cited paragraphs (and the ones around them) that opens the page in the Wiki tab; wiki searches and reads in the work timeline.
- "Wiki 资料" in the answer options turns it off (on by default); without it the agent works as in 0.12. A wiki that cannot be reached is reported in the timeline and the answer goes on from the knowledge base.
- Docs: `docs/WIKI_EVIDENCE.md`. Also: documentation brought in line with v0.12.0 (build pipeline, cloud guide, test guards); the unmaintained iOS guide (last updated for v0.9.0) removed.

## [0.12.0] - 2026-10-09

The stable release of the 0.12 line (Arknights: Endfield), Android build 31. The pre-releases that came before it (v0.12.0 build 29, v0.12.1 build 30) are withdrawn; what they brought is part of this release (the last two sections). The Endfield knowledge base is an asset of this release (the Arknights one is still the v0.11.0 asset).

### Library: one page per game; square shapes and straight motion

- **Each game has its own library page**: the top bar reads 明日方舟 / 终末地 / 我的资料; a game's page has its shelves, its last-read story to continue and its recent reads. A missing knowledge base is explained on its game's page. The pages are chosen with the tabs only — a sideways drag no longer changes the page.
- **Square, like the games**: the floating bars, tabs, the bottom navigation, buttons, fields, dialogs, sheets, tags, the question box and the answer cards have square corners (cards keep their cut corners); the icons are Material's sharp set; the wiki reader styles drop their rounded corners. A chosen tab is marked by a bar that wipes in along its edge, and each floating plate carries a short corner mark.
- **Motion without bounce**: a pressed surface sinks and settles back without overshoot; a new page slides in a short way from the right while it fades in (the page below shifts a little left) instead of growing from 94 %; switching library pages fades and slides in from the side the tab lies on.
- A guard test keeps rounded shapes, the rounded icon set and springy curves out of `lib/`.

### Library: long text that reads well; fewer menus; Endfield named as the game names it

- **Long text in the reading font**: archive documents, profiles, descriptions, mission descriptions and synopses use the story reader's font (LXGW WenKai Screen) with room between paragraphs; `【标签】` fields and lists of facts are set off from their values.
- **Profiles in parts that fold**: an operator's profile (both games) is a set of sections — 干员情报, 基础档案, each 档案资料 … — each folding, all open. **Voice lines** are a list of quotes, numbered lines of one kind (信赖对话 1–5, 交谈 1–5) under one heading.
- **The official synopsis at the top of a story is folded** (both games): it tells the whole story, as the game does when a story is skipped. An Endfield mission's own description heads its story instead.
- **No page that holds a single row**: a mission that is one story opens it; an archive category opens its list; an investigation opens itself; a short list of one kind sits in place on its collection's page; a long grouped list (regions, item kinds) is one list with group headings and chips that pick a group in place, instead of a menu of groups first.
- **Endfield operators**: their page lists their 角色纪事 (the operator's missions, under the game's chapter of them), Baker 话题 and the Dijiang (帝江号: what they say when you talk to them, give them a gift, send them to rest or work — gathered per operator, formerly scattered as unnamed side missions); the profile parts are named as the game names them (干员情报, 语音记录).
- **Endfield's archive is the game's 情报档案库**: 中枢档案, 见闻辑录, 音像存档 (recordings, missing before) and 情报采集 (事件调查 with the reports they unlock); documents are placed in 四号谷地 or 武陵 by the mission or investigation their ids name, so far fewer fall under 其他.
- **Endfield missions as the game's mission panel has them**: the main story shelf is laid out by chapter and process (第一章 · 进程Ⅰ · 碎裂大地 …) in the game's order, from the panel's own chapter data; an operator's missions are its 角色纪事 under their chapter (篇章Ⅰ · 离群之狼); hidden steps and same-named follow-ups are read in their mission, hidden steps with a name of their own are missions on their mission's shelf (no more main-story pieces in 委派任务); missions that share a name on a shelf are told apart by stage (·一阶段, ·二阶段), as fz.wiki does.
- **Missions the game does not have** (conversations left in the client without a mission: an older version of an operator's story, cut missions) are on their own shelf, 未实装任务, named from the game's text table; the few named nowhere say so (无名任务（id）) instead of a made-up number.
- **Operators**: each expertise and hobby carries the operator's own line about it; three operators' Baker topics, lost to the side missions because their ids spell the operator differently, are back on their pages; a place's Baker topics are read with the place.

### Endfield stories read like the game's missions

- **A mission is one text**: its dialogue, radio, remote calls, talk around the player and messages in one page instead of a list of numbered "对话 3 / 通讯 2" pieces; each conversation opens with a rule naming its kind (named where the kind changes), the kinds one after another, each in the game's numbering.
- **Conversations in the order the game plays them**: each conversation's lines follow its dialog tree — the player's choices sit where they are offered, and a choice with different replies reads option by option before the story goes on.
- **The mission shelves read like the game's mission panel**: each mission with its description, grouped by the region it is played in.
- The assistant reads a whole mission at once and is told which order the text can and cannot vouch for.

### Endfield knowledge base and two-game answers

- **A second knowledge base for Arknights: Endfield**: operators' archives, voice lines and profile tags (faction, race, expertise, hobbies); the in-game archive (documents, papers, records, investigations) and the notes read in the world; enemy (with where they are found), weapon and item descriptions; dungeons with their enemies; characters' mails; and the conversations — dialogue with the player's choices, radio, remote calls, ambient talk and messages — grouped by mission in the game's order, missions shelved as in the game's mission panel (main, discovery, side, activity, commissions), each operator's missions and message topics on their page. Built on a computer from the game client (`tools/unpack_endfield.ps1`) and downloaded separately, with story vectors (search by meaning works in both games).
- **The library shows each game's shelves**; search covers both.
- **Answers look in the right game**: the assistant is told which library a question belongs to, searches both when it cannot tell, and marks steps and sources from Endfield.

## [0.11.0] - 2026-10-08

Stable release of the 0.11 line; it replaces the pre-releases v0.11.0-pre.1–pre.4, which were withdrawn. The knowledge base
is new (schema 5) and must be downloaded again: `arklores_gamedata_zh.db.gz` 209,900,351 B, SHA-256
`695caa3e0e598ce92e7d588973bb6c00b3d6345171003c9532df16babf3eb0ec` (uncompressed 679,129,088 B, SHA-256
`cc83c432ea6b29b690ead7d364f6c829311a170d8410d272db1fadfc98f374a9`; upstream `a550f5e`; 54,846 story vectors).
`ArkLores-0.11.0.apk` 56,012,464 B, SHA-256 `06ba13d5f811665c0160582714c56b745062150576726efc2ef03e3467d26caa`, built by
GitHub Actions from `2d83bb4` and signed with the project key; it installs over v0.10.0.

### Interface

- **Floating docks.** No page has an app bar any more: a round back button, a title pill and an actions pill float over the
  content (`FloatingScaffold`); top bars with something on each side split into two pills; the bottom navigation is a short
  centred pill that hides with the keyboard; the Ask composer floats. The Wiki page runs full screen under its docks, with
  matching padding injected into the page.
- **Taps answer.** Cards, rows, chips and buttons scale down on press and spring back, with a light haptic; ripples are
  visible on both themes; page transitions show both pages (the new one fades and grows in, the covered one recedes).
- **The work behind an answer is a timeline** ("搜索「X」 · n 处", "阅读《章名》 · 第 a–b 行" …) instead of raw
  Thought/Action/Observation text; tap a step for its raw output. The header reads "已作答 · 查阅 n 次 · 读了 m 篇原文".
- The Ask page has no top bar: history, reading history, new chat and the menu float at the top right. Touching the
  conversation takes the focus, so coming back from an evidence page no longer brings the keyboard up.
- Review and digest steps of an answer can be switched off (tune button in the composer).
- Search on every library page (names, near names, text), "find in this story" in the reader, "find stories by meaning"
  (vectors) on demand.

### Removed

- **Role-play** and everything only it used (its text ReAct loop, `search_local_lore`, the entity search of the store).

### Fixed

- Letters, poems and notes in the scripts wrote their line breaks as a literal `\n`; the reader and the history showed
  "\n\n…". They are real line breaks now (1,853 story lines, 428 records); old history snippets are cleaned when read.
  Operator profile text is cleaned of markup like other table text.
- Answers with providers other than GLM (Gemini, relays, GPT-5 / o-series): array content, reasoning fields, streams without
  `data:`, tool calls without `index`, empty turns retried another way, a clear message when the Base URL returns a web page.

### Knowledge base (schema 5)

- **More of the story is in the database.** The story parser now reads every text line of the game scripts: scene captions,
  letters and notes shown in scenes, the options of player choices, other dialogue spellings and the tutorial scripts.
  The old parser skipped about 4% of the lines (most of them in the main story and operator records) and 885 files.
  Each line has a `kind`, and readers show non-dialogue lines with a label (`[字幕]`, `[文档]`, `[选项]` …).
- **Entries, owners and bindings.** Every official item (story, operator, enemy, stage, item, skin, medal, roguelike relic /
  event / ending, activity news and letters, archive documents …) is an entry owned by a story set, activity, main chapter,
  operator record set, roguelike topic or sandbox. Enemies are bound to the stages they appear in, so "the enemies of one
  story set / one roguelike topic" is a single query.
- **New text**: activity archives, news, letters and event narration, roguelike relic flavor text, scenes and endings,
  handbook stages, world-view texts, mails. Gameplay text (skills, rules, effects, how to obtain) is not imported.
- Story vectors of the previous knowledge base are carried over to the new one; only the new lines are embedded.
- **Small entries point at what they are about.** Medals and activity items name their activity, chapter or record set
  (from ids, stage drops and what the activity's own tables mention); re-run texts count with the activity they re-run;
  traps and summons list the stages that place them and the operator that summons them; operator tokens belong to their
  operator; skins and the skin series that released them point at each other; items listed several times (the same coin
  once per banner) are one entry. Names in angle brackets in stage descriptions and scripts are no longer dropped, and
  a few names the app had made up were replaced by the wiki's (标志物, 表情套组, 奖章, 首页场景).
- **Updates and complete builds in the app give the same result as the desktop build.** Checked by building a knowledge
  base from an upstream commit eleven weeks old, updating it to the latest one and comparing it entry by entry with a
  complete build of the latest. Fixed along the way: an update that missed every table and story file when one upstream
  commit touched hundreds of unrelated files (the changed files are now read from the two commits' file trees),
  a download of files under `[uc]info` that failed with HTTP 404, owners of items, medals and stages that stayed as they
  were when only an activity or zone table changed, and a complete in-app build that left out the level files (so no
  enemy, trap or summon bindings). Changed files are downloaded six at a time.
- **Re-importing a table starts from a clean slate.** A table read again (an update, a rule change) first removes what its
  last import wrote, so an updated knowledge base, a re-derived one and a complete build now end with the same entries,
  texts and bindings (checked on the real data).
- **Versions of one operator are linked.** An alternate version points at the original (`same_person`, from the game's own
  groups) and the operator page lists them. The question-answering agent is told that release time is not story time, that
  later material can overturn earlier material, and to read the archives of each version before treating them as one person.
- **Names the app does not know yet.** A new shelf kind shows as "其他", a new entry type by the family it belongs to
  (集成战略资料, 生息演算资料, 档案资料), a new relation as "相关"; nothing is dropped or shown as a raw id where a name exists.
- **The question-answering agent reads a description of the library pages** (shelves, entry types, what each is for)
  before it queries (`docs/LIBRARY_AGENT_GUIDE.md`).

### Incremental updates

- **The knowledge base page updates incrementally.** "Check for updates" shows what changed upstream (story files, data tables,
  level files). "Build" downloads only the changed files and the few data tables it needs, instead of the whole 850 MB
  repository, and then shows what the update changed: story files added/changed/removed, entries per type, new activities.
- **Story vectors are updated separately and show their cost.** After an update the page lists how many stories lack vectors, the
  estimated chunks and tokens, an estimated price at the default (Bailian) vector service, and how to configure the vector service
  (Settings → API settings → Vectors). Vectors from a different model are never mixed in. Everything works without vectors; those
  stories just get keyword search.
- Developers get the same update from the command line: `tools/update_gamedata.dart`.

### Knowledge base download

- **The download shows where it is and can be cancelled.** A download that waits for the server now says "connecting, attempt n"
  (each attempt is a fresh connection, up to six), then the progress, "checking the file" and "unzipping and installing"; a
  *Cancel* button ends a wait without losing the partial file. From the second attempt the page explains how to install by hand
  when the network cannot reach the server: put the downloaded `.gz` into the app folder as `arklores_gamedata_zh.db.download.gz`
  and tap Download; it is checked against the expected SHA-256 and installed. A failed start no longer leaves a stray `.key` file.

### Library

- **The Materials tab is now a library.** *Read*: continue the story you were reading, browse the shelves — main story,
  events, operators, Integrated Strategies, Sandbox and the codex (enemies, items, medals …) —
  open a story set to see its chapters with the official synopsis and your progress, and the other texts that belong to it
  (stages, enemies, relics, events …). An entry shows its text and what it is bound to (an enemy shows the stages it appears
  in; tap to go there). Search finds story sets, entries and stage codes.
- **The reader remembers where you are.** Opening a story from the library, or from an answer's evidence, records the line you
  are at and how far you read; *Continue reading* and *Recently read* return to that line (found again by its text if the story
  changed), with a progress bar and a check mark when finished. Chapters end with *previous / next chapter*. Captions, documents
  and choices are labelled.
- **Real names instead of file ids.** Training, guide, tutorial, Integrated Strategies and Sandbox stories used to be listed
  under their raw file names (`training_…_01_a`, `endbook_rogue_…`). They now carry their real names: training and level
  stories are named after the stage they belong to (and are bound to it), ending-book pages and month chats take the names
  the game gives them, and what only has a kind is numbered (`指引 3`). Re-runs are no longer a shelf of their own — their
  stages belong to the event they re-run. *(Needs the new knowledge base.)*
- **One page per operator.** The *Operators* shelf lists operators; an operator's page holds the profile (first, rendered
  as formatted text), the record sets (密录), modules, skins and paradox simulation stages (悖论模拟). They no longer appear
  as separate lists in the codex. The `RCX7`-style marks are the game's own operator numbers and are shown as *编号 RCX7*.
- **Summons and devices are in the codex.** Deployable devices and summons used to be listed as operators; they are now
  *装置* and *召唤物* in the codex. *(Needs the new knowledge base.)*
- **No more game codes in lists.** The reading history, the continue card, the reader title and the evidence chains show a
  story's real name (also for entries saved earlier); stage lists are grouped by chapter name, game enums (`TRADE`,
  `copper_buff`, item kinds) are named, ids of paradox simulations, activity kinds and unnamed folders are gone, and
  rule stand-ins of Integrated Strategies are no longer listed.
- **Integrated Strategies topics read as one page.** A topic opens with its introduction text; below it the *endings* (each
  with its sentence, then the pages of its ending book, then the ending's own story) and the *month squads* (月度小队: month,
  name, one-liner, protagonist — a link to the operator — and the three short stories). The
  separate story list and "related texts" headings are gone; what is left (areas, stages, collectibles, events …) are plain
  rows. Stages that exist in a normal and a raid form are marked *· 普通* / *· 突袭*. Tips that were only play advice and the
  rule stand-in items are no longer listed; tips that explain a term are kept under the term.
- **Events are sorted by kind; re-runs are gone.** Events are shelved as SideStory, story collections (故事集), interludes
  (插曲) and other events (check-ins and battle modes, which carry little story); re-runs are no longer listed (they add
  nothing the original does not). Skin texts no longer repeat a paragraph.
- **A better reader.** Stories are set in LXGW WenKai Screen with a little more room between paragraphs than between the lines of
  one; narration is italic only between spoken lines (a month squad's story is plain); `{@nickname}` shows the form of address
  set in Settings → Profile (the knowledge base is not changed); the reading percentage follows the first line on screen like
  "continue reading"; stories remember how many times they were read through (a read counts when it began at the start and the end stayed in view for a few seconds; looking something up from a citation does not), shown as a check with ×N; the reading history is paged (page boxes above and below the list, first/last, jump to a page; no limit on its length, read a page at a time). Older Integrated Strategies topics without an ending book
  get the same ending page as the others.
- **Each collectible is listed once.** The game lists the same collectible several times (old and new table, variant and
  upgrade copies that differ only in effect text); they are now one entry per topic (one topic went from 3,502 to 539).
- **Event options fold, layer by layer.** An event's options are a nested, collapsible list: each option opens to the text
  that follows choosing it and to the options that come after, one layer inside the other (repeated rounds are listed once).
  The tables do not say which scene offers which choice, so the layers are read from the order the choices are listed in.
  The notes (注释) are one folding row on the topic page instead of a section of their own.
- **Events read as what happens.** An Integrated Strategies event has the event's own text and its options, each with what is
  said after choosing it (variants with the same words are one). Roguelike
  stages list their enemies like all other stages (they had lost them), the topic page puts zones … medals under one heading
  "相关资料", and the notes (注释, formerly background terms) come first, before the opening story. The tables link neither
  events nor bonuses to zones, so a zone page lists its stages only.
- **Events carry their options; zones are listed once.** In Integrated Strategies an event (a scene and its follow-ups, found
  by their shared id stem) is one entry that ends with the options it offers and where each leads — the separate options list
  is gone. Zones the game lists once per layer slot (identical text) are one zone (a topic had 337 "zones", now 8); a zone's page
  lists its stages (from the level numbers: `level_<topic>_<zone>-<n>`). The tables link neither events nor bonuses to zones, so
  those are not shown. The "集成战略" in front of every list name is gone (收藏品, 事件, 区域, 关卡 …).
- **Long lists are menus.** Integrated Strategies collections list their stories under folding headings (ending, squad …),
  put endings and squads before the long lists, and open collectibles, events and choices as a menu of kinds first.
- **My texts.** Keep your own notes and excerpts: new, paste from the clipboard, edit, delete. They live in the app's own file and
  never enter the knowledge base. *Ask about it* puts a text in the question box so you can finish the question and send it.

### Battle dialogue and sandbox ("生息演算")

- **Dialogue played inside a battle is no longer a story of its own.** Tutorials, training and in-battle conversations (the stories a level file plays) are
  read at the end of the story of their stage, or on the stage's page when it has none, and are left out of the lists and counts.
- **Tutorial scripts read whole.** A command spread over several lines used to leave its animation settings behind as lines of "narration"
  (about 1,500 lines in over 300 tutorial and training scripts); they are now read as one command with its text.
- **Sandbox modes follow the game's own structure**: acts (main and side) with their summaries and stories, events with their options, stages (places, enemies),
  items grouped by the names the table gives, dialogues named after the part of the plot they belong to. The first sandbox mode sits on the sandbox shelf.

### Reading history

- **Recently read.** Stories opened from an answer's evidence are remembered (book icon in the Ask tab's top bar): the chapter, the
  line you were at and the start of that line. Tapping an entry reopens the story at that line; if the story's text changed after
  a knowledge base update, the line is found again by its text, or the page says it shows the approximate place. Swipe to remove an
  entry, or clear the list.
- **Your own data lives in its own file** (`userdata/arklores_user.db`), separate from the knowledge base: updating, replacing or
  deleting the knowledge base never touches it. It upgrades itself when the app adds new kinds of data.

## [0.10.0] - 2026-10-04

First stable release of the 0.10 line. It replaces the eight pre-releases v0.10.0–v0.10.7, which were
withdrawn; their entries below are kept as the development history of this release. The knowledge
base asset (schema 4, built from the same data as the old v0.10.1) is attached to this release.

- Story QA is one tool agent (`LoreAgentLoop`) over the local GameData database, with line-level citations,
  an evidence chain under every answer, a reader-view review step and staged summaries.
- Default model is Zhipu `glm-5.3-flash`; long operations (answers, role-play, knowledge-base download/build)
  survive leaving the app through an Android foreground service.
- No answer modes; an expandable question box (collapsed it is two rows: text and toolbar); compact grouped
  sources; a usage line (`in … · out … · cache …% · … calls · …`) under each answer.
- The `story_lines` index fixes slow chapter reads.

## 0.10.0 iteration 7 (2026-10-04; pre-release, withdrawn)

App-only update; the knowledge base is the v0.10.1 asset (unchanged, no new download).

### Changed

- **No more answer modes.** The 自动 / 概括 / 查证 / 回答 picker, the question router (one extra
  model call before every auto-mode question) and the three wrapper agents are gone: every
  question runs the one story agent with one prompt, and the model lays the answer out to fit
  the question. A claim check still shows its verdict chip (the model starts the answer with a
  verdict when asked to check a claim; the code still downgrades a verdict that has no cited,
  actually-read text). Saved sessions with the old mode fields still open.
- **The question box** is wider and grows with the text up to four lines; a button opens it to
  half of the screen and from there to the full screen (animated, rounded). The draft and the
  keyboard stay put while it changes size; sending collapses it. Enter sends when the box is
  closed up and writes a new line when it is open. The send button is a small round button with
  less margin.
- **Sources under an answer are compact and grouped.** One story collection gets one header; its
  chapters are indented under it, and the line chips of a chapter sit on the chapter's row
  (about half the height of before).
- **Cost under every answer**: a small grey line with input tokens (and the share served from the
  provider's cache), output tokens, number of model calls and the time, e.g. `in 382k · out 12k · cache 87% · 14 calls · 4m22s`. Also saved in the session file together with a
  per-call timeline (when each call and each tool run started and how long it took).

### Fixed

- **Reading a chapter was slow.** The knowledge base has no index on `story_lines(story_id,
  line_index)`, so every `read_story`, every context line of a `grep` and every citation check
  scanned all ~410,000 lines (~0.45 s each; one answer did dozens, 19 s in one citation check).
  The app now creates the index the first time it opens an older knowledge base (about a second,
  +20 MB) and new builds include it. No re-download.

### Measured (live, glm-5.3-flash)

- The key accepts at least 5 requests at once (no 429), so the parallel sub-agents are not
  throttled. A tool-using call has a floor of 4.5–6 s even for a 25-token reply; writing the
  answer (draft, rewrite after the review, reorganised version) is ~55% of a run.

## 0.10.0 iteration 6 (2026-10-04; pre-release, withdrawn)

App-only update; the knowledge base is the v0.10.1 asset (unchanged, no new download).

### Fixed

- **Evidence chains were missing** with GLM: the model wrote each citation flat
  (`"cite": ["<story>.txt", 97, 127]`) instead of as a list of lists, the app dropped them, and
  the answer ended up with no sources and the status "knowledge base not covered". The prompt now
  shows the exact nested shape, and the app reads the flat shape, `L97` / `"97-127"` line values,
  a story id without `.txt`, and a reversed range. An answer whose citations still cannot be read
  is sent back once with the correct shape, and the model's own answer is kept in the nested form
  (a rewrite or follow-up no longer copies the odd shape).
- Long operations are no longer cut when the app goes to the background: an Ask answer, a
  role-play reply, the knowledge-base download and the in-app build run under an Android
  foreground service (a small ongoing notification, a wake lock; Android 13+ asks for the
  notification permission once). A turn cut by a dropped connection is asked again (twice).
- The knowledge-base page offered "更新" and a full re-download even when the installed
  knowledge base was current. It now shows "已是最新" (greyed), with a confirmed "重新下载" for the
  rare case; the download is skipped when nothing is new. Rebuilding in the app drops the
  official-asset marker.
- Format tolerance elsewhere: `coverage` words (partial/incomplete = gaps), unknown fact-check
  verdict words, the stage `from` as "1-3", the plain-text tool protocol (`json` fence,
  `parameters`/`args`), an empty `{}` tool call, and a sub-agent's gaps and unchecked citations
  are reported to the main agent. A failed reviewer call is now written to the session log.
- Prompt and tool descriptions state the formats the code needs: the nested `cite`, one range
  per backtick for sub-agents, `read_story` has no `end`, a fact-check's `verdict` position.

## 0.10.0 iteration 5 (2026-10-04; pre-release, withdrawn)

App-only update; the knowledge base is the v0.10.1 asset (unchanged, no new download).

### Changed

- New installs default to Zhipu GLM-5.3-Flash (`glm-5.3-flash`,
  `https://api.z.ai/api/paas/v4`) instead of DeepSeek; saved settings are kept.
- Zhipu GLM (api.z.ai / open.bigmodel.cn, or a `glm*` model behind another endpoint) is a
  known provider. GLM-5.3-Flash cannot switch thinking off, so the effort is set with
  `reasoning_effort`: `low` by default (an 80-word answer: ~20 s → ~4 s), `high` with
  "深度思考". `tool_choice` is not sent (Zhipu accepts only `auto`); tool calls are streamed
  with `tool_stream`.
- The story reader: the text starts at the page gutter with small line numbers on the right,
  a speaker's name is shown once per run of lines, the cited lines are one rounded highlight,
  and a header shows the collection, chapter and cited range, with a button back to them.
- The sources under each point of an answer are a folded pill ("出处 N" and the story
  collections) that opens a card with the chapters and line chips, instead of an always-open
  list behind a grey bar.

### Fixed

- A request the provider rejects only for its reasoning fields (including a bare "invalid
  parameter") is sent once more without them, and later requests leave them out; a rejected
  `stream_options` is dropped before falling back to a non-streamed answer. Before, a GLM run
  could spend over 20 minutes in retries.
- A rate-limited request (HTTP 429) is retried up to three times, honouring `Retry-After`
  (otherwise 2 / 5 / 10 s); parallel sub-agents can exceed a provider's concurrency limit.
- A tool name repeated in every streamed chunk is no longer joined into one long name.

## 0.10.0 iteration 4 (2026-10-03; pre-release, withdrawn)

App-only update; the knowledge base is the v0.10.1 asset (unchanged, no new download).

### Changed

- Story answers get a reader's review: a second model call reads the question and the answer
  (without the source text) and asks up to three questions about the whole story — whether a
  later reveal changes what the answer tells as fact, whether other stories add or correct it,
  whether the question was answered. The agent checks them in the text and rewrites; once per
  question, and a failed review lets the answer through.
- Long answers are reorganised into a few paragraphs, one per stage, each followed by all the
  citations of the points it covers (merged by code, none lost). The detailed answer is folded
  below as "详细经过 · N 条", also while it streams.
- The prompt no longer names plot devices; a question about one story collection still looks at
  the corpus-wide distribution first.

### Fixed

- After an answer was sent back (citation check or review), a reply that only described the
  process could be taken as the answer and end as "not covered"; it is now asked for once more,
  and otherwise the earlier answer is kept.

## 0.10.0 iteration 3 (2026-10-03; pre-release, withdrawn)

App-only update; the knowledge base is the v0.10.1 asset (unchanged, no new download).

### Changed

- The Ask list no longer follows a streaming answer: thinking, steps and answer grow below
  while the view stays where the reader put it (before, each update jumped to the end and
  cut off the reader's drag). Only a new question scrolls to the end once; a ↓ button
  appears whenever the end is out of view.
- The thinking is a scrollable window of fixed height holding the whole text (not the last
  800 characters); it does not follow new thinking and stays after the answer is complete,
  so nothing above the answer changes height while it is read.
- While an answer streams, every finished point already shows its evidence chain; only the
  point being written waits. Chain labels are looked up per story, so they no longer change
  when the answer completes.
- Readability on the light (Endfield) theme: the signal yellow is kept for fills and thick
  lines; accent text, icons and thin borders use a deep amber of the same hue (new theme
  tokens `accentText` / `onAccent`, contrast ≥ 4.5 checked by a test) — status line,
  evidence chips, mode button, send icon, tab label. Other pages can follow the same rule.
- The mode picker is a rounded panel that slides up from the mode button instead of a popup
  menu; it takes no focus, so the keyboard stays up.

### Notes

- Answer quality issues from the same device test (no short top-level answer for broad
  questions; a story's framing, such as events later revealed to be a dream, is not stated
  up front or checked against other stories) are recorded with candidate fixes in
  `docs/KNOWN_LIMITATIONS_AND_DEBT.md` §5.9 and left for a later round.

## 0.10.0 iteration 2 (2026-10-03; pre-release, withdrawn)

App-only update; the knowledge base is the v0.10.1 asset (unchanged, no new download).

### Changed

- Answers are written for the reader, not about the knowledge base: no table names, file names,
  ids or "库中 …" in the text, events retold in the agent's own words instead of quoted dialogue,
  and a misspelled name noted once as "X（你写的是 Y）". The prompt states rules only — no
  concrete story, chapter or character (a test guards this). Gaps are one closing sentence in
  chapter names instead of a list of what was read.
- The agent writes its final answer as JSON — entries of text plus citation tuples
  (`["<story_id>", start, end]` / `["record", id]`) — which the app turns into the answer as it
  streams, so every citation lands under the point it supports. Quoted text that copies the
  cited lines is sent back once to be retold (shared with the citation check). On two test
  questions the quoted share of the text fell from 15% / 10.6% to 0.5% / 1.4%.
- Each paragraph or list item is followed by its evidence chain (`故事集 → 章 → 第 a–b 行`)
  instead of citations inside the sentence. Tapping a line range opens the whole chapter,
  scrolled to those lines, which flash twice and stay highlighted; a cited record opens in a
  sheet. The collapsed evidence summary under the answer opens the chapter the same way.
- A short opening paragraph about the search itself ("让我确认……grep 显示……") is dropped like
  the other process lead-ins.

## 0.10.0 iteration 1 (2026-10-03; pre-release, withdrawn)

Everything since v0.10.0 is one iteration of the story Q&A agent and ships as 0.10.1 (a v0.11.0
pre-release published on 2026-10-02 was withdrawn; its work is included here). Knowledge base:
same story text and vectors as v0.10.0 plus the optional `story_catalog` table
(`arklores_gamedata_zh.db.gz` 184,850,215 B, SHA-256
`f5f14283a42f9b678a598354e74033c2393da64e4e1b4bc470303f279c9aed53`). The APK installs over
v0.10.0 (same signing key); download the new knowledge base in the app to get story names.

### Changed

- New story agent for every Ask question (investigate, summarize, verify — the mode only changes
  the answer format): one model works the knowledge base with general tools in one append-only
  conversation — read-only SQL over the whole database, corpus-wide or scoped grep with context,
  whole-chapter reads, ranked keyword/vector search, collection outlines and near names. For
  questions that span many chapters it can hand parts of the reading to sub-agents that run in
  parallel. It replaces the step-by-step planner pipeline of v0.10.0 (planner, note extractor,
  separate answer writer). On the test question "塔露拉在切尔诺伯格事件之后做了哪些事情？" it read
  all four key chapters with 11 model calls in 35 s; the planner needed ~37 calls and 97 s and
  most of its input could not be served from the provider's prompt cache.
- Follow-up questions continue the previous answer's conversation, so text already read is
  still there.
- Misspelled names (e.g. 切尔诺贝利, 缪因) are searched under the knowledge base's spelling;
  the answer says "库中写作 …". Zero-hit searches list near names (pinyin-aware string
  similarity only — who a name refers to is settled from the lines read).
- Citations are checked by code against the lines and records the tools actually showed; an
  answer citing anything else is sent back once. Answers start with a code-decided
  `[STORY_ANSWER: status=answered|partial|not_covered]` line; fact-check verdicts need cited,
  checked lines. No question-type special cases (a test guards against new ones).
- Answers stream token by token; the status line shows what the agent is doing
  ("第 3 轮 · 阅读 …"); the list follows the answer only while it is at the bottom (↓ button
  otherwise). Roleplay replies stream too.
- "深度思考" switch next to the mode chip: the agent thinks at low effort for the next
  questions. By default nothing runs with hidden reasoning (deepseek otherwise thinks at high
  effort; it cost ~5× the output tokens and invited guesses beyond the text).
- Evidence: sources show as "巴别塔 BB-7 行动前《…》 第 N 行"; cited lines fold into
  "证据 N 处 · 来自 M 个故事" and open as collection → chapter → line chips; tapping a chip shows
  the original lines from the knowledge base. Non-story records (profiles, voice lines, item
  texts) are cited as "资料 n" and open the same way.
- Ask page: one top bar (Ask / Roleplay switch, history, new conversation, a menu with retry /
  clear); the mode picker is a chip in the input row; no avatars.
- Knowledge base: optional `story_catalog` (collection name, level code, chapter name,
  行动前/后, order, official synopsis, release time) built from `story_review_table.json` and the
  `[uc]info` synopses; `tools/build_story_catalog.dart` adds it to an existing DB in place. The
  download streams to disk, resumes after a dropped connection, and runs app-wide (one download
  at a time). The knowledge-base page offers an update when the installed asset differs from the
  one this APK points to.
- Providers without function calling fall back to a plain-text tool protocol.

### Fixed

- Roleplay replies longer than 120 characters showed only their last part.
- Non-streamed responses without a `charset` were decoded as latin1.
- `HandshakeException: Connection terminated during handshake` during the knowledge-base
  download (now retried and resumed).

## 0.10.0 iteration 0 (2026-10-02; pre-release, withdrawn)

Covers development rounds R0–R12 since v0.9.0. Architecture: `docs/AI_ARCHITECTURE.md`.

### Added

- GameData schema 3/4: deterministic story coverage layer (entity appearance runs over
  speaker + content, chapter profiles, rare terms, line-level story FTS), speaker entities
  for NPCs with dialogue; schema 4 skips upstream `[uc]info/` stub trees.
- Story tools for the Agent: `search_story_coverage`, `get_story_map`, `read_story_lines`,
  `search_story_lines`, `collect_suspect_evidence`.
- In-app knowledge base build from the source repository (first download or incremental
  compare), in a background isolate, validated and atomically swapped.
- Ask entry with auto / summarize / verify / investigate modes; story investigation mode.
- Persistent chat sessions (`chat_sessions/` JSON) with history page, resume and delete;
  optional AI session log toggle.
- Optional story vector recall: `story_chunk_vectors` table (51,264 chunks, 512-dim int8),
  configurable embedding API in Settings (default Bailian `qwen3.7-text-embedding`).
  Without a key, or when the model does not match the DB, search falls back to keywords.
- Opt-in live test that drives the app's own Ask pipeline (`test/live/ask_pipeline_live_test.dart`)
  and records token usage per question.

### Changed

- Investigation runs on PlannerLoop (planner / executor / extractor / writer). R12: evidence
  notes with code-copied quotes, the writer reads the original lines, every line citation is
  checked against what was actually read, duplicate searches are not re-run, and stalls end
  in an answer built from what was read instead of a state dump.
- Mechanical roles (planner, extractor, disambiguator) run with reasoning disabled; the writer
  keeps reasoning. Output tokens per investigation dropped about 88% at equal answer quality.
- Shared DB connection for all tools; the store reopens after the DB file is replaced.
- Removed the death/murder keyword features and the `find_detail_echoes` tool.

### Verification

- Offline suite on Windows: 231 passed, 5 skipped (opt-in live / POSIX-only); `flutter analyze`
  has one known deprecation info.
- Fixed GameData retrieval QA passed on the release DB; installer validator accepts it.
- Live (deepseek flash, vectors on): "who" question 23 steps / 82 s / 11 valid citations;
  "how" question 8 steps / 31 s, read the gold chapter; fictional-entity negative answered
  "not covered".

### Release Assets

- `arklores_gamedata_zh.db.gz`: 184507479 bytes, schema 4 with optional vectors, SHA-256
  `aa1c3650e37f1ec53281dc5c35e7e909da82ad752c05b2cb64b80ea3717ff968`
  (uncompressed 622948352 bytes, SHA-256
  `6c331cda39f2756762e0b0ea927a58b0baaf559bc2080c2303b52d915a721c50`).
- `gamedata_manifest.json`: 1348 bytes, SHA-256
  `0e78c79c7fc0735eab926913bb4a283608cfeba770383e4dad6e8d8d696aecb4`.
- `ArkLores-0.10.0.apk`: 40349995 bytes, SHA-256
  `bc501b1962c6debc2de8788ce21e7cd0d0bd44c52d2f6498cb1281fe14e0f45a`; ARM 32/64-bit, built by
  GitHub Actions (`.github/workflows/android-release.yml`) from `2353d95` and signed with the
  new project release key (certificate SHA-256
  `b1b09ebfd22659b4b246ea87d67ff340a277e8031c14577caa5715519923e364`).
- Android build toolchain raised to Flutter 3.47's minimums: Gradle 8.14.3, AGP 8.11.1,
  Kotlin 2.2.20, Java 17.

### Upgrade note

- Earlier APKs were signed with a developer machine's debug key. Android refuses to install an
  APK signed with a different key over an existing install, so **uninstall the old app once
  before installing v0.10.0** (local chats and the downloaded knowledge base are removed).
  Later versions signed with the same project key upgrade in place.

### CI

- `.github/workflows/ci.yml` runs `flutter analyze` and `flutter test` on pull requests and on
  pushes to `dev`/`main`.

## [0.9.0] - 2026-07-15

### Added

- Added shared industrial UI primitives for angular surfaces, section markers, responsive page headers, and layered perspective grid backdrops across app routes.
- Added narrow-screen and enlarged-text Widget coverage for the redesigned bilingual settings page.

### Changed

- Rebuilt the Night theme around neutral tactical black/gray and `#0BA0D0` wayfinding, and the Day theme around soft white/gray surfaces with `#F8D439` emphasis.
- Redesigned settings and bottom navigation with a shared information architecture, equal centered card widths, responsive section labels, and higher-contrast light-theme icons.
- Expanded the application-wide Material theme for consistent app bars, inputs, buttons, tabs, progress states, and feedback surfaces.
- Released app version `0.9.0+9`.

### Verification

- Verified the full offline test suite (61 passed; 3 opt-in external Chat tests skipped),
  `flutter analyze`, finalized GameData retrieval QA, release-mode APK build, and APK signing.
- Published `v0.9.0` to GitHub after merging the completed `dev` line into `main`.

### Release Assets

- `ArkLores-0.9.0.apk`: 27167887 bytes, SHA-256
  `a261919380865efa1ed22f11f4eba09558adfeee1095ce4068d5a2cb8c5b686c`.
- `arklores_gamedata_zh.db.gz`: 115092521 bytes, schema 2, SHA-256
  `8870945a23e399b00736fff77883db8b1e4bd8eec866d9395aa0841ff01aabd5`.
- `gamedata_manifest.json`: 984 bytes, SHA-256
  `e8d45acb2d3cc5ff3a33a386f77de7caefda9193d07b106c9fc6d8bf1e4cc90d`.
- `gamedata_build_report.json`: 690 bytes, SHA-256
  `7116dc394db92173682e2560e0ea11ea115434816b227340f6869cdb908cb3db`.
- The APK is release-mode but signed with the Android Debug certificate, not a store production certificate.

## [0.8.0] - 2026-07-15

### Added

- Added structured expandable GameData evidence cards for Summary and Fact-check, including title, section, content type, source path, raw ID, retrieval type, ranking reason, trust note, excerpt, and a neutral coverage label.
- Added Summary cancellation, stale-response protection, retry, and localized empty/error/canceled states to match Fact-check behavior.

### Changed

- Unified Summary and Fact-check source bars and send/stop interactions.
- Localized Agent loading and reasoning status text and improved evidence metadata wrapping for narrow screens and large text.
- Bumped the app version to `0.8.0+8` and built the release APK with the v0.8.0 GameData asset URL and SHA256.
- Audited tracked documentation for current version, architecture, verification ownership, local links, and deferred scope;
  corrected the GameData build/finalization example to match the current helper CLI.

### Verification

- Verified focused evidence parser and Widget tests, `test/agent_test.dart`, the full offline test suite
  (58 passed; 3 opt-in external Chat tests skipped), and `flutter analyze` on 2026-07-15.

### Known Limitations

- Android real-device screenshots, TalkBack navigation, landscape layouts, and extreme text scaling remain deferred.
- Evidence source navigation is not implemented because GameData `source_path` values are release-asset provenance paths, not app-openable documents.
- The GitHub APK is release-mode but signed with the Android Debug certificate, not a store production certificate.

## [0.7.0] - 2026-07-15

### Added

- Added explicit Wiki reading-context handoff from WebView to Summary and Fact-check.
- Added transfer of selected Wiki text, page title, URL, and site label as user context.
- Added bilingual UI strings for the Wiki-to-AI handoff sheet and toolbar action.

### Changed

- Updated Summary and Fact-check prompts so Wiki reading context must be independently verified with `search_local_lore`.
- Kept Wiki text and URLs visually and semantically separate from GameData evidence; no Wiki embedding, vector indexing, Book indexing, hidden indexing path, or GameData DB writes were introduced.
- Bumped the app version to `0.7.0+7` and built the release APK with the v0.7.0 GameData asset URL and SHA256.

### Verification

- Verified `test/agent_test.dart`, `test/fact_check_widget_test.dart`, `flutter analyze`,
  full GameData retrieval QA, setup release dry-run, release-mode APK build, and APK v1/v2 signature verification on 2026-07-15.

### Known Limitations

- Android real-device validation for WebView selection, the handoff bottom sheet, return-to-browse flow, TalkBack, and large text remains deferred.
- Real external Chat QA and a finalized-DB Wiki-context retrieval matrix remain deferred.
- The GitHub APK remains a release-mode debug-certificate acceptance build, not a store-signed production package.

## [0.6.0] - 2026-07-15

### Added

- Added GameData-resolved role-play with entity disambiguation and character-bound lore retrieval.
- Added multi-turn local role-play sessions with continue, restart, cancel, retry, and JSON session persistence.
- Added roleplay UI states that show the canonical character, stable entity id, GameData range, and generated-dialogue disclaimer.
- Added English and Chinese roleplay UI strings.

### Changed

- Kept roleplay on the GameData-only `search_local_lore` path; Wiki, Book, and user scene text remain context only.
- Hardened debug Agent logging in Flutter test environments where `path_provider` plugins are unavailable.

### Verification

- Verified `test/agent_test.dart`, `test/fact_check_widget_test.dart`,
  `ARKLORES_RUN_LIVE_CHAT=true test/live_fact_check_test.dart`, full GameData retrieval QA,
  schema smoke build, setup release dry-run, and `flutter analyze` on 2026-07-15.

### Known Limitations

- Android real-device validation for local save restore, bilingual UI, TalkBack, cancellation, and long-session performance remains deferred.
- Roleplay UI still needs real screenshots/device-rendering review beyond automated Widget coverage.
- Broader multi-character roleplay retrieval matrices and low-coverage quantification remain deferred.

## [0.5.0] - 2026-07-15

### Added

- Added a GameData-only Fact-Check Agent with claim decomposition, directed support/counter-evidence searches, and conversation-aware follow-ups.
- Added supported, refuted, uncertain, and cannot-confirm verdict states with expandable GameData evidence.
- Added verdict enforcement that prevents supported/refuted results without retrieved GameData records.
- Added fact-check cancellation, retry, empty/error handling, localized UI strings, and narrow-screen text-scale coverage.
- Added Fact-check session labels and validated-verdict output to the shared debug Agent log.
- Added schema v2 story scopes and scoped evidence retrieval for entity-and-relationship fact checks.

### Changed

- Updated shared Agent trust instructions so Wiki and user text are context only, never active GameData evidence.
- Hardened ReAct action parsing and source guards, and prevented unrelated GameData results from authorizing definitive verdicts.
- Added opt-in live Chat QA, evidence proximity ranking, and Fact-check retrieval enforcement for provider format and truncation variance.
- Replaced network-dependent Warfarin crawler output tests with deterministic offline parser and formatter contracts.
- Updated Android setup automation for API 36, data-preserving installs, verified GameData URLs, localhost adb reverse, and explicit debug-key release warnings.
- Added an Android setup option to serve an existing local GameData `.db.gz` with gzip/SHA256 validation, without rebuilding the database.

### Migration

- GameData schema v1 assets are incompatible with v0.5.0. Install the v0.5.0 schema v2 asset;
  the App validates the downloaded DB before replacing an existing valid installation.
- Existing App settings and conversations are preserved by normal update installs. Explicit uninstall/clean
  install still removes App data.

### Known Limitations

- The full external Chat matrix and Android accessibility/large-text/device coverage remain incomplete; see
  `docs/RETRIEVAL_QA.md`.
- Wiki and user text remain browsing/context only and are not official GameData evidence.

## [0.4.5] - 2026-07-15

### Changed

- Switched v0.4.5 architecture to Chinese GameData release assets as the primary knowledge source.
- Reduced AI provider settings to Chat API only.
- Reworked local lore search around structured GameData tables, aliases, LIKE, and FTS.
- Paused user-imported materials indexing until the low-trust Book source path is redesigned.
- Added GameData DB install validation before replacing the installed knowledge base.
- Added structured retrieval QA tooling for fixed full-DB smoke queries and alias candidate checks.
- Improved Chinese intent normalization for voice, archive, operator record, module, enemy profile, and roguelike queries.
- Added GameData asset finalization metadata for compressed/uncompressed SHA-256 and byte sizes.
- Fixed `tools/setup.sh` parameter mode so remote GameData URL builds do not report stale temporary HTTP service state.

### Removed

- Removed the old Wiki seed RAG runtime path from the app.
- Removed built-in model assets, seed assets, and old seed builder scripts.
- Removed local user-material indexing implementation tied to the old DB.
- Removed old citation-card lookup tied to the old chunk store.

## [0.3.0] - 2026-07-14

Superseded by the v0.4.5 GameData-first architecture.

## [0.2.0] - 2026-07-12

- Added dual-site Wiki WebView, bookmark management, theme refinements, and one-click setup script.

## [0.1.0] - 2026-07-12

- Initialized Flutter project, theme system, bottom navigation, placeholder pages, and Android build setup.

## Historical Release Metadata

Detailed task snapshots remain available in Git history. Durable asset records are consolidated here:

| Version | APK SHA-256 | GameData DB.gz SHA-256 | Notes |
| --- | --- | --- | --- |
| v0.4.5 | `a81d3c4ef849ca09319d8516226cbeaa1ea63d75b7654a299fa64acdc9c07977` | `cfd3bfaeeefdf7477ae0c9342cab61ab4feb3367bb11b820ba8075c35dc70675` | GameData-first/schema 1 transition |
| v0.5.0 | `58f4b42a5ac239af0a0e5d2f33a2dae786ea80ab87fb138395bd317d42e72b37` | `c96599a7291751ada06f8d9b52b90fe0193615beb8eac39488bb49bd03694b10` | schema 2 scoped evidence |
| v0.6.0 | `a6d5dcc55b775fa08dc0609ca5e6dd91f672ca44bc906abaf3005c029d898e91` | `8870945a23e399b00736fff77883db8b1e4bd8eec866d9395aa0841ff01aabd5` | Role-play; debug-certificate APK |
| v0.7.0 | `a656154d5cf0495fd70f12332b45da8ec29e2b7b9356e85bcb0e962c7ed96496` | `8870945a23e399b00736fff77883db8b1e4bd8eec866d9395aa0841ff01aabd5` | Wiki context handoff |
| v0.8.0 | `f246e55b53690f3139a29d82d4f8c2d1abfecb59068bf5d204b67785f752c5e3` | `8870945a23e399b00736fff77883db8b1e4bd8eec866d9395aa0841ff01aabd5` | Evidence UX; debug-certificate APK |
| v0.9.0 | `a261919380865efa1ed22f11f4eba09558adfeee1095ce4068d5a2cb8c5b686c` | `8870945a23e399b00736fff77883db8b1e4bd8eec866d9395aa0841ff01aabd5` | Visual system; debug-certificate APK |
