// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get navWiki => 'Wiki';

  @override
  String get navAI => 'AI';

  @override
  String get navMaterials => '资料';

  @override
  String get navSettings => '设置';

  @override
  String get settingsTitle => '设置';

  @override
  String get settingsTheme => '主题';

  @override
  String get settingsLanguage => '语言';

  @override
  String get settingsThemeArk => '夜间模式';

  @override
  String get settingsThemeEndfield => '日间模式';

  @override
  String get settingsThemeArkShort => '夜间';

  @override
  String get settingsThemeEndfieldShort => '日间';

  @override
  String get localeEnglishShort => 'EN';

  @override
  String get localeChineseShort => '中文';

  @override
  String get settingsProfile => '资料设置';

  @override
  String get settingsProfileSectionCode => 'PROFILE';

  @override
  String get profileNicknameLabel => '称呼';

  @override
  String get profileNicknameHelp =>
      '决定剧情文本里所显示的博士的名字，如Dr.xxx。若留空，则默认为博士，即Dr.博士';

  @override
  String get profileNicknameDefault => '博士';

  @override
  String get settingsAiServices => 'AI 服务';

  @override
  String get settingsAiSectionCode => 'AI SERVICE';

  @override
  String get settingsApiSettings => 'API 设置';

  @override
  String get settingsApiSettingsDesc => '配置对话服务提供商';

  @override
  String get settingsProfileSectionsOpen => '默认展开档案';

  @override
  String get settingsProfileSectionsOpenDesc =>
      '决定打开干员等资料页时，档案的各片段是默认收起还是默认展开。';

  @override
  String get settingsSkipUnreadOpens => '点击行为不计入历史记录';

  @override
  String get settingsSkipUnreadOpensDesc =>
      '打开剧情后没有往下读、阅读位置停在打开时的那一行就离开，不记入最近阅读';

  @override
  String get settingsSessionLogs => '保存 AI 对话记录';

  @override
  String get settingsSessionLogsDesc =>
      '完整记录每次 AI 对话到手机存储的 chat_sessions 目录，用于「对话记录」查看与恢复。关闭此选项将不会记录 AI 对话的历史记录。';

  @override
  String get settingsKnowledgeBase => '知识库管理';

  @override
  String get settingsKnowledgeSectionCode => 'KNOWLEDGE BASE';

  @override
  String get settingsKnowledgeBaseDesc => '管理 GameData 知识库';

  @override
  String get apiSettingsTitle => 'API 设置';

  @override
  String get apiSettingsChatSection => '对话 API';

  @override
  String get apiSettingsChatDesc => '用于 AI 剧情问答。';

  @override
  String get apiSettingsEmbeddingSection => '向量 API（可选）';

  @override
  String get apiSettingsEmbeddingDesc =>
      '用于剧情调查的语义原文召回。模型产生的向量需与已安装知识库的向量一致（qwen3.7-text-embedding）。不填 Key 时只用关键词检索，问答的质量会大幅降低。';

  @override
  String get apiSettingsLabelBaseUrl => 'URL';

  @override
  String get apiSettingsLabelApiKey => 'API KEY';

  @override
  String get apiSettingsLabelModel => 'MODEL';

  @override
  String get apiSettingsSave => '保存配置';

  @override
  String get apiSettingsSaved => '已保存';

  @override
  String get kbTitle => '知识库';

  @override
  String get kbUpdate => '更新';

  @override
  String get kbUpToDate => '已是最新';

  @override
  String get kbRedownload => '重新下载';

  @override
  String get kbRedownloadTitle => '重新下载知识库？';

  @override
  String get kbRedownloadBody =>
      '当前已是最新版本。重新下载会重建数据库（需约 1 GB 空闲空间），若无异常情况，一般没有必要。';

  @override
  String get kbRedownloadConfirm => '重新下载';

  @override
  String get kbCancel => '取消';

  @override
  String get materialsCancel => '取消';

  @override
  String get bookmarksTitle => '书签';

  @override
  String bookmarksLoadFailed(Object error) {
    return '加载书签失败：$error';
  }

  @override
  String get bookmarksEmpty => '还没有书签';

  @override
  String get bookmarksEmptyDesc => '保存你想稍后回看的 Wiki 页面。';

  @override
  String get onboardingNotNow => '以后再说';

  @override
  String get onboardingWelcomeTitle => '欢迎使用 ArkLores';

  @override
  String get onboardingWelcomeDesc =>
      '专为明日方舟与终末地剧情爱好者打造的 AI 增强阅读与考据工具。\n\n• 浏览 PRTS 与终末地 Wiki\n• AI 辅助剧情考据, 答案附原文出处\n• 阅读剧情与游戏资料\n• 使用游戏内数据构建RAG知识库，确保信源可靠';

  @override
  String get onboardingGetStarted => '开始使用';

  @override
  String get onboardingApiTitle => '配置问答AI API';

  @override
  String get onboardingApiDesc =>
      'ArkLores 没有服务器，查阅资料和wiki等工作都在用户手机完成，模型推理由ai服务商完成；为了使用模型推理，需要配置api';

  @override
  String get onboardingSaveContinue => '保存并继续';

  @override
  String get onboardingConfigureLater => '稍后配置';

  @override
  String get onboardingNext => '下一步';

  @override
  String get onboardingSkipGuide => '跳过导览';

  @override
  String get onboardingAppearanceTitle => '外观';

  @override
  String get onboardingAppearanceDesc => '设置主题和阅读字体';

  @override
  String get onboardingProfileDesc => '该怎么称呼您，博士？决定剧情资料页中博士的名字。';

  @override
  String get onboardingEmbeddingDesc =>
      '向量服务用于RAG知识库构建，服务于高质量的ai问答和资料页的模糊检索。可以不填，但问答质量会显著下降。';

  @override
  String get onboardingKbTitle => '知识库';

  @override
  String get onboardingKbDesc => '服务于资料页的剧情阅读和 AI 问答。';

  @override
  String get onboardingWikiTitle => 'Wiki 站点';

  @override
  String get onboardingWikiDesc => 'Wiki 页显示这些站点，问答也会从这里查资料。可以改地址，或者加别的站点。';

  @override
  String get onboardingPortraitsDesc => '包括人物立绘、剧情CG和对话背景。';

  @override
  String get onboardingBackgroundTitle => '权限请求';

  @override
  String get onboardingDoneTitle => '准备就绪！';

  @override
  String get onboardingDoneDesc => '所有设定都可以在“设置”页修改。你可以在“帮助与引导”界面重新使用本次新用户导览。';

  @override
  String get onboardingStartExploring => '开始探索';

  @override
  String get backgroundAccessTitle => '让问答在后台继续';

  @override
  String get backgroundAccessBody =>
      'ArkLores 没有自己的服务器：调用模型、查知识库、整理答案都在这台手机上进行，一次问答至少需要几分钟。切到别的 App 后，有些系统（比如 ColorOS）几秒内就会冻结后台的 App，连接随之中断，问答就会停止。\n\n允许 ArkLores 不受电池优化限制后，它会在问答、下载知识库这类工作进行时始终保持后台运行（通知栏会显示）。';

  @override
  String get backgroundAccessAllow => '去允许';

  @override
  String get backgroundAccessNotifications => '通知';

  @override
  String get backgroundAccessNotificationsDesc => '后台工作时在通知栏显示进度。';

  @override
  String get backgroundAccessBattery => '不受电池优化限制';

  @override
  String get backgroundAccessBatteryDesc => '切到别的 App 时，问答和下载不会被系统冻结。';

  @override
  String get backgroundAccessGranted => '已允许';

  @override
  String get backgroundAccessGrant => '允许';

  @override
  String get settingsVersion => '版本';

  @override
  String get settingsKnowledgeCategory => '知识库与资料';

  @override
  String get settingsHelpGuide => '帮助与引导';

  @override
  String get settingsHelpSectionCode => 'HELP & GUIDE';

  @override
  String settingsVersionLabel(String version) {
    return 'ARKLORES / $version';
  }

  @override
  String get settingsShowOnboarding => '新用户导览';

  @override
  String get settingsShowOnboardingDesc => '重新进行首次启动的导览与配置';

  @override
  String updateVersionBuild(String version, int build) {
    return '$version（build $build）';
  }

  @override
  String get updateAutoCheck => '新版本更新提示';

  @override
  String get updateAutoCheckDesc =>
      '有新版本时在 App 内弹窗提示（每天最多检查一次，不会自动下载）；关闭后新版本时不提示更新';

  @override
  String get updateCheck => '检查更新';

  @override
  String get updateChecking => '正在检查……';

  @override
  String get updateUpToDate => '已是最新版本。';

  @override
  String updateAvailable(String version) {
    return '新版本 $version';
  }

  @override
  String updateAvailableSize(String size) {
    return '安装包 $size。';
  }

  @override
  String get updateDownloadInstall => '下载并安装';

  @override
  String updateDownloading(String received, String total) {
    return '正在下载 $received / $total';
  }

  @override
  String get updateVerifying => '正在校验安装包……';

  @override
  String get updateCancel => '取消';

  @override
  String get updateNeedsPermission => '安装更新要先允许 ArkLores 安装应用。';

  @override
  String get updateAllow => '去允许';

  @override
  String get updateReady => '已打开安装界面。';

  @override
  String get updateInstall => '安装';

  @override
  String get updateRetry => '重试';

  @override
  String get updateErrorCheck => '读取更新信息失败。请检查网络后重试。';

  @override
  String get updateErrorDownload => '下载未完成，请重试';

  @override
  String get updateErrorChecksum => '安装包内容错误，已删除。请重新下载。';

  @override
  String get updateErrorInstall => '没能打开安装界面。';

  @override
  String get updateUnsupported => '只有 Android 版可以在 App 中更新。';

  @override
  String updateFound(String version) {
    return '有新版本 $version';
  }

  @override
  String get updateFoundOpen => '查看';

  @override
  String get updateFoundTitle => '发现新版本';

  @override
  String updateFoundBody(String version) {
    return '有新版本 $version 可以下载，不会自动下载。';
  }

  @override
  String get updateFoundMute => '新版本时不提示更新';

  @override
  String get updateNotification => '下载更新';

  @override
  String get aiTabAsk => 'AI 问答';

  @override
  String get aiAskSource => '检索知识库中的资料，“Wiki 资料”打开时同时可能会查阅 Wiki。';

  @override
  String get aiAskEmpty =>
      '问你想问的任何问题。请根据ai提供的证据，自行判断其合理性；ai的答案依赖于知识库，倾向于寻找剧情的合理性而不擅长批判性思考，请仔细甄别。';

  @override
  String get aiInputExpand => '展开';

  @override
  String get aiInputCollapse => '收起';

  @override
  String get aiInputFullscreen => '全屏';

  @override
  String get aiInputExitFullscreen => '退出全屏';

  @override
  String get aiAskInputPlaceholder => '随便问些什么……';

  @override
  String get aiAskSuggestionAmiya => '介绍整合运动的沿革';

  @override
  String get aiAskSuggestionVerify => '银灰是谢拉格的公开领袖吗';

  @override
  String get aiAskSuggestionInvestigate => '海嗣是如何诞生的';

  @override
  String get aiAskError => '回答失败，请重试。';

  @override
  String get aiAskCanceled => '已取消本次回答。';

  @override
  String get aiAnswerStatusAnswered => '已作答';

  @override
  String get aiAnswerStatusPartial => '可能有遗漏';

  @override
  String get aiAnswerStatusNotCovered => '没有找到原文';

  @override
  String get aiInvestigationConfidence => '置信度';

  @override
  String aiCitationLine(int line) {
    return '第 $line 行';
  }

  @override
  String aiCitationLines(int start, int end) {
    return '第 $start–$end 行';
  }

  @override
  String aiAnswerDetails(int count) {
    return '详细经过 / $count 条';
  }

  @override
  String aiEvidenceSummary(int count, int stories) {
    return '证据 $count 处 / 来自 $stories 个故事';
  }

  @override
  String aiChapterCount(int count) {
    return '$count 处';
  }

  @override
  String get aiCitedRecord => '资料';

  @override
  String aiCitedRecords(int count) {
    return '其他资料 $count 条';
  }

  @override
  String get aiCitedLinesUnavailable => '原文暂不可用（知识库未安装或已更新）';

  @override
  String get aiStoryReaderTitle => '原文';

  @override
  String aiCitationSources(int count) {
    return '出处 $count';
  }

  @override
  String get aiStoryReaderJumpBack => '回到引用处';

  @override
  String get aiStoryReaderEnd => '本章完';

  @override
  String get libraryTabMine => '补充资料';

  @override
  String get librarySearchTitle => '搜索';

  @override
  String get librarySearchHint => '搜索章节、条目、关卡代号';

  @override
  String get libraryContinue => '继续阅读';

  @override
  String get libraryShelves => '书架';

  @override
  String get libraryViewAll => '全部';

  @override
  String get shelfMain => '主线';

  @override
  String get shelfActivity => '其他活动';

  @override
  String get shelfSideStory => 'SideStory';

  @override
  String get shelfMiniStory => '故事集';

  @override
  String get shelfMemory => '干员';

  @override
  String get shelfRoguelike => '集成战略';

  @override
  String get shelfSandbox => '生息演算';

  @override
  String get shelfCodex => '图鉴';

  @override
  String get shelfOther => '其他';

  @override
  String get libraryOperatorRecords => '干员密录';

  @override
  String get libraryOperatorProfile => '干员档案';

  @override
  String get libraryAllEntries => '全部';

  @override
  String libraryCountCollections(int n) {
    return '$n 项';
  }

  @override
  String libraryCountStories(int n) {
    return '$n 个故事';
  }

  @override
  String libraryCountEntries(int n) {
    return '$n 条';
  }

  @override
  String get libraryNotInstalledDesc =>
      '到 设置 → 知识库 进行下载或构建后，这里会出现可以阅读的剧情和资料。如果没有知识库或者知识库版本十分落后，构建耗时会很长。';

  @override
  String get libraryOldSchemaTitle => '知识库需要更新';

  @override
  String get libraryOldSchemaDesc => '知识库是清朝老库，请更新！';

  @override
  String get libraryEmpty => '这里还没有内容';

  @override
  String get libraryStories => '剧情';

  @override
  String get libraryOtherSections => '相关资料';

  @override
  String get libraryParts => '解锁的故事';

  @override
  String get libraryFilterHint => '在列表中筛选';

  @override
  String get libraryFinished => '已读完';

  @override
  String get storyReaderBattleDialogue => '关卡内对话';

  @override
  String libraryReadTimes(int count) {
    return '读过 $count 次';
  }

  @override
  String get libraryRelated => '关联';

  @override
  String get libraryNoText => '没有文字内容';

  @override
  String get libraryNoResults => '没有找到相关内容';

  @override
  String get librarySearchCollections => '故事集与主题';

  @override
  String get librarySearchEntries => '条目';

  @override
  String get storyReaderNext => '下一章';

  @override
  String get storyReaderPrevious => '上一章';

  @override
  String storyReaderResumed(int line) {
    return '继续阅读 / 第 $line 行';
  }

  @override
  String get storyReaderSynopsis => '官方梗概';

  @override
  String get materialsNew => '新建';

  @override
  String get materialsTitleHint => '标题（可留空）';

  @override
  String get materialsBodyHint => '正文';

  @override
  String get materialsSave => '保存';

  @override
  String get materialsDelete => '删除';

  @override
  String get materialsEdit => '编辑';

  @override
  String get materialsDeleteConfirm => '删除这份资料？';

  @override
  String materialsChars(int n) {
    return '$n 字';
  }

  @override
  String get materialsDiscard => '放弃未保存的修改？';

  @override
  String get materialsDiscardAction => '放弃';

  @override
  String get materialsSaveFailed => '暂时无法完成保存，请重试。';

  @override
  String get materialsIntro => '选择问答可以参考的资料，与游戏原文和 Wiki 一起检索。';

  @override
  String get materialsImportFile => '导入文件';

  @override
  String get materialsPaste => '粘贴文字';

  @override
  String get materialsImportEmpty => '文件内容为空，请选择包含正文的文件。';

  @override
  String get materialsImportUnreadable => '无法读取文件，请选择 UTF-8 编码的 Markdown 或文本。';

  @override
  String get materialsPasteEmpty => '剪贴板没有可导入的文字。';

  @override
  String get materialsRetry => '重试';

  @override
  String get materialsIncluded => '预置资料';

  @override
  String get materialsPersonal => '个人资料';

  @override
  String get materialsPersonalEmpty => '保存笔记或导入文本后，可选择参与问答。';

  @override
  String get materialsNewMaterial => '新建资料';

  @override
  String get materialsIndexNotice =>
      '个人资料开启后，正文会发送给已配置的向量服务建立索引。修改已启用资料会自动更新；选择从下一问生效。';

  @override
  String get materialsStateReady => '已就绪';

  @override
  String get materialsStateIndexing => '索引中';

  @override
  String get materialsStateFailed => '索引失败';

  @override
  String get materialsStatePending => '待更新';

  @override
  String get materialsPolicy => '来源说明';

  @override
  String get materialsRetryIndex => '重试索引';

  @override
  String get materialsCancelIndex => '取消索引';

  @override
  String get materialsUntitled => '未命名资料';

  @override
  String get materialsUsed => '参与问答';

  @override
  String get materialsUnused => '不参与问答';

  @override
  String materialsUseSwitch(String title) {
    return '$title参与问答';
  }

  @override
  String get materialsReaderTitle => '资料原文';

  @override
  String get materialsReaderFailed => '暂时无法读取资料原文。';

  @override
  String get materialsReaderMissing => '找不到对应版本的资料原文。';

  @override
  String get materialsCitedOnly => '这份资料只显示问答引用的段落。';

  @override
  String get materialsPolicyPresetFailed => '预设说明暂时无法读取。';

  @override
  String get materialsPolicyHint => '这些说明用于解释资料，不会自动证明正文正确，也不会替代相关性检索。';

  @override
  String get materialsPolicyKind => '内容种类';

  @override
  String get materialsPolicyText => '来源、作者认知、适用范围与局限';

  @override
  String get materialsPolicyRestore => '恢复预设说明';

  @override
  String get readingHistoryTitle => '最近阅读';

  @override
  String get readingHistoryEmpty => '还没有阅读记录。';

  @override
  String readingHistoryPage(Object page, Object pages) {
    return '第 $page / $pages 页';
  }

  @override
  String get readingHistoryClear => '清空';

  @override
  String get readingHistoryJumpTitle => '跳到第几页';

  @override
  String readingHistoryJumpHint(int pages) {
    return '1 – $pages';
  }

  @override
  String get readingHistoryJumpGo => '跳转';

  @override
  String get readingHistoryClearConfirm => '清空全部阅读记录？';

  @override
  String get readingHistoryRemove => '删除这条记录';

  @override
  String readingHistoryLine(int line) {
    return '第 $line 行';
  }

  @override
  String get aiStoryReaderMoved => '原文有变动，已定位到大致位置';

  @override
  String get aiMoreActions => '更多';

  @override
  String get aiThinkingProcess => '思考过程';

  @override
  String get aiDeepThinking => '深度思考';

  @override
  String get aiScrollToBottom => '回到底部';

  @override
  String get aiInvestigationCoverage => '已读范围';

  @override
  String get aiInvestigationRead => '精读';

  @override
  String get aiInvestigationMapped => '画像';

  @override
  String get aiInvestigationSkipped => '未读';

  @override
  String get aiVerdictSupported => '支持';

  @override
  String get aiVerdictRefuted => '反驳';

  @override
  String get aiVerdictUncertain => '存疑';

  @override
  String get aiVerdictUnavailable => '无法确认';

  @override
  String aiVerdictSemantics(String verdict) {
    return '事实核查结论：$verdict';
  }

  @override
  String get aiThinking => '正在思考…';

  @override
  String get aiReasoning => '正在推理…';

  @override
  String get aiProcessing => '正在处理…';

  @override
  String get aiReasoningComplete => '推理完成';

  @override
  String aiUsingTool(String tool) {
    return '正在使用工具：$tool';
  }

  @override
  String aiWorkSummary(int calls, int reads) {
    return '查阅 $calls 次 / 读了 $reads 篇原文';
  }

  @override
  String aiWorkHits(int hits, int stories) {
    return '$hits 处 / $stories 篇';
  }

  @override
  String aiWorkRows(int count) {
    return '$count 条';
  }

  @override
  String aiWorkLines(int start, int end) {
    return '第 $start–$end 行';
  }

  @override
  String get aiWorkNone => '没有结果';

  @override
  String get aiWorkFailed => '出错';

  @override
  String get aiWorkPlanned => '拟定';

  @override
  String get aiWorkInContext => '已在上文';

  @override
  String get aiWorkNotRun => '未执行';

  @override
  String get aiWorkWikiDown => 'Wiki 超时';

  @override
  String aiWorkChars(int count) {
    return '$count 字';
  }

  @override
  String aiWorkRecord(String text) {
    return '记录：$text';
  }

  @override
  String aiWorkHelper(int number) {
    return '助手 $number';
  }

  @override
  String aiWorkStories(int count) {
    return '$count 篇';
  }

  @override
  String aiWorkGathered(int given, int located) {
    return '给了 $given 篇（定位到 $located 篇）';
  }

  @override
  String aiStepsStatus(String status, int count) {
    return '$status（$count 步）';
  }

  @override
  String get aiRetry => '重试';

  @override
  String get aiCancel => '取消';

  @override
  String get aiSend => '发送';

  @override
  String get aiSettingsRequired => '请先在设置中配置对话 API 密钥以使用 AI 功能。';

  @override
  String get aiSettingsGoTo => '去设置';

  @override
  String get aiClearHistory => '清空对话';

  @override
  String get aiClearHistoryConfirm => '确定要清空当前的对话历史吗？';

  @override
  String get aiClearConfirmBtn => '清空';

  @override
  String get aiConversations => '对话';

  @override
  String get aiConversationsAnswering => '作答中';

  @override
  String aiConversationsAnsweringCount(int count) {
    return '$count 个对话正在作答';
  }

  @override
  String get aiConversationsRecent => '最近';

  @override
  String get aiConversationsAll => '查看全部';

  @override
  String get aiConversationsNone => '还没有对话。提问后会出现在这里。';

  @override
  String get aiNewConversation => '新建对话';

  @override
  String get aiHistoryTitle => '对话记录';

  @override
  String get aiHistoryEmpty => '暂无对话记录。';

  @override
  String get aiHistoryCurrent => '当前对话';

  @override
  String get aiHistoryDelete => '删除';

  @override
  String get aiHistoryDeleteConfirm => '删除这条对话记录？此操作不可撤销。';

  @override
  String get aiHistoryCorrupt => '损坏的会话文件';

  @override
  String aiHistoryTurns(int count) {
    return '$count 轮对话';
  }

  @override
  String get settingsWikiSources => 'Wiki 来源';

  @override
  String get settingsWikiSourcesDesc => '修改内置 Wiki URL，添加自定义 Wiki 入口';

  @override
  String get wikiSourcesAddTitle => '添加 Wiki';

  @override
  String get wikiSourcesEditTitle => '编辑 Wiki';

  @override
  String get wikiSourcesNameLabel => '名称';

  @override
  String get wikiSourcesIconUrlLabel => '图标 URL（可选）';

  @override
  String get wikiSourcesEndfieldPreset => '终末地 Wiki 预设';

  @override
  String get wikiSourcesReset => '重置';

  @override
  String get wikiSourcesEdit => '编辑';

  @override
  String get wikiSourcesDelete => '删除';

  @override
  String get wikiSourcesCancel => '取消';

  @override
  String get wikiSourcesSave => '保存';

  @override
  String get wikiSourcesNameRequired => '请输入 Wiki 名称';

  @override
  String get wikiSourcesUrlRequired => '请输入有效 URL';

  @override
  String get kbArknightsTitle => '明日方舟知识库';

  @override
  String kbCountLines(String count) {
    return '剧情 $count 行';
  }

  @override
  String kbCountRecords(String count) {
    return '资料 $count 条';
  }

  @override
  String kbDataVersion(String commit) {
    return '数据版本 $commit';
  }

  @override
  String get kbLocalBuild => '本机更新';

  @override
  String get kbLocalBuildNote => '这份知识库在本机用游戏数据更新过，比本机的上一个官方版本库新。';

  @override
  String get kbBackToOfficial => '换回官方版本';

  @override
  String get kbBackToOfficialTitle => '换回官方知识库？';

  @override
  String get kbBackToOfficialBody => '会重新下载随 App 发布的官方知识库，替换本机更新过的这一份。';

  @override
  String get kbEndfieldSourceNote => '由于没有成熟且稳定更新的终末地解包库，终末地知识库由开发者不定期更新';

  @override
  String kbStatusError(String error) {
    return 'GameData 状态读取失败：$error';
  }

  @override
  String get kbInstalled => 'GameData 主知识库已安装';

  @override
  String get kbNoAssetUrl => '当前构建未配置 GameData release asset URL';

  @override
  String get kbErrorInvalidUrl => '无法解析下载地址。真机测试请确认手机能访问该 GitHub / 局域网 URL。';

  @override
  String kbConnecting(int attempt) {
    return '正在连接服务器…（第 $attempt 次尝试）';
  }

  @override
  String get kbVerifying => '正在校验文件…';

  @override
  String get kbInstalling => '正在解压并安装，约需一两分钟，请不要退出…';

  @override
  String get kbCancelDownload => '取消';

  @override
  String get kbErrorTimeout => '连接超时。请检查网络后重试，已下载的部分会保留。';

  @override
  String get kbErrorNetwork =>
      '网络连接中断（网络不稳定或暂时无法访问 GitHub）。已自动重试多次；已下载的部分会保留，稍后点“更新”会从断点继续。';

  @override
  String get kbErrorNotFound => '服务器上没有找到知识库文件，请稍后再试。';

  @override
  String get kbErrorChecksum => 'GameData DB 校验失败，文件可能损坏。';

  @override
  String kbDownloadFailed(String error) {
    return '下载 GameData 主知识库失败：$error';
  }

  @override
  String get kbNotInstalled => '未安装';

  @override
  String get kbDevAssetHint => '下载官方发布的知识库（压缩包下载后会解压，请预留约 1 GB 空闲空间）。';

  @override
  String get kbUpdateAvailable => '有新版官方知识库，点“更新”下载（请预留约 1 GB 空闲空间）。';

  @override
  String get kbOriginOfficial => '官方发布';

  @override
  String get kbOriginLocal => '本机更新';

  @override
  String kbUpdateNewerData(String commit) {
    return '官方知识库的数据版本（$commit）比本机更新的这份新，点“更新”下载（请预留约 1 GB 空闲空间）。';
  }

  @override
  String get kbUpdateSameData =>
      '官方知识库已有同一数据版本，点“更新”换成官方的那份（向量齐全；请预留约 1 GB 空闲空间）。';

  @override
  String get kbBuildOfficialHasIt => '官方知识库已经是这个提交，请用上面的“更新”。';

  @override
  String get kbDownloading => '下载中';

  @override
  String get kbDownload => '下载';

  @override
  String get kbBuildSectionTitle => '用游戏数据更新';

  @override
  String get kbBuildSectionDesc =>
      'github上的知识库每小时自动检测更新，可能落后于游戏。这里从 Kengxxiao/ArknightsGameData 拉取最新的解包数据，在设备上把知识库更新到游戏的最新内容。需要网络。';

  @override
  String get kbBuildFullConfirm =>
      '这次只能完整重建：要下载约 170 MB、耗时较长，需要 1.5–2 GB 空闲空间；而且新库不带向量，现有的向量会丢失，要用自己的向量服务重新生成（有费用）。';

  @override
  String get kbBuildFullConfirmButton => '仍然完整重建';

  @override
  String get kbBuildLatestCommit => '最新提交';

  @override
  String get kbBuildInstalledCommit => '已装提交';

  @override
  String get kbBuildCheckUpdates => '检查更新';

  @override
  String get kbBuildFromSource => '拉取并更新';

  @override
  String get kbBuildCancel => '取消';

  @override
  String get kbBuildChecking => '正在检查上游提交…';

  @override
  String get kbBuildDownloadingZip => '正在下载源包（首次，较大）…';

  @override
  String get kbBuildDownloadingChanges => '正在下载增量变更文件…';

  @override
  String get kbBuildExtracting => '正在解压并筛选源数据…';

  @override
  String get kbBuildSwapping => '正在替换知识库…';

  @override
  String get kbBuildStageStart => '准备构建';

  @override
  String get kbBuildStageCopy => '复制旧库';

  @override
  String get kbBuildStageIncremental => '应用增量变更';

  @override
  String get kbBuildStageProfiles => '导入角色档案';

  @override
  String get kbBuildStageVoices => '导入语音';

  @override
  String get kbBuildStageStructured => '导入结构化表';

  @override
  String get kbBuildStageStories => '导入剧情';

  @override
  String get kbBuildStageCompact => '清理不再使用的数据…';

  @override
  String get kbBuildIncrementalDone => '增量更新完成，知识库已替换。';

  @override
  String get kbBuildFullDone => '全量构建完成，知识库已替换。';

  @override
  String get kbBuildError => '构建失败';

  @override
  String get kbBuildTokenTitle => 'GitHub Token（可选）';

  @override
  String get kbBuildTokenDesc =>
      '填写 GitHub Personal Access Token（ghp_… 或 github_pat_…）可极大提高访问仓库的次数，如果不填写，知识库可能无法构建成功';

  @override
  String get kbBuildTokenPlaceholder => '粘贴 GitHub Token';

  @override
  String get kbBuildTokenSave => '保存';

  @override
  String get kbBuildTokenSaved => 'GitHub Token 已保存。';

  @override
  String get kbBuildTokenCleared => 'GitHub Token 已清除。';

  @override
  String get kbBuildTokenSetHint => '已设置 GitHub Token（配额 5000/小时）';

  @override
  String get wikiLoadFailed => 'Wiki 页面加载失败';

  @override
  String get wikiRetry => '重试';

  @override
  String get wikiErrorDns => '无法解析 Wiki 域名。请确认网络、DNS 或代理已对 ArkLores 生效后重试。';

  @override
  String get wikiErrorTimeout => '连接超时。';

  @override
  String get wikiErrorOffline => '设备当前没有可用网络连接。';

  @override
  String kbBuildChangeSummary(int stories, int tables, int levels) {
    return '上游有更新：剧情文件 $stories 个、数据表 $tables 个、关卡文件 $levels 个。';
  }

  @override
  String get kbBuildNoChanges => '上游没有与知识库相关的新变化，不需要更新。';

  @override
  String get kbBuildTooManyChanges =>
      '上游变化太多，无法逐个增量应用；点“构建”将改为完整重建（需要下载约 170 MB，耗时较长）。';

  @override
  String get kbBuildDownloadingContext => '正在下载更新所需的数据表…';

  @override
  String get kbBuildReportTitle => '本次更新的内容';

  @override
  String kbBuildReportStories(int added, int changed, int removed) {
    return '剧情文件：新增 $added 个，修改 $changed 个，删除 $removed 个';
  }

  @override
  String kbBuildReportEntries(String text) {
    return '条目变化：$text';
  }

  @override
  String kbBuildReportNew(String names) {
    return '新增集合：$names';
  }

  @override
  String kbBuildReportVectors(int count) {
    return '有 $count 条向量因所在剧情变化而失效，可在上面的“语义检索”里补上。';
  }

  @override
  String get kbVectorTitle => '语义检索（向量）';

  @override
  String kbVectorSummary(int stories, int records) {
    return '剧情向量 $stories 条 / 资料向量 $records 条';
  }

  @override
  String get kbVectorComplete => '完整';

  @override
  String get kbVectorDesc =>
      '向量让检索能按意思匹配剧情和资料（档案、语音、各种描述），而不只是字面相同。没有向量也能用，只是这部分内容只做关键词检索。向量只用来定位，答案的证据仍然是原文。';

  @override
  String kbVectorRecordStatus(int vectors) {
    return '资料向量 $vectors 条';
  }

  @override
  String kbVectorPendingRecords(int chunks) {
    return '其中资料（档案、语音、描述等）$chunks 块';
  }

  @override
  String kbVectorRunningRecords(int done, int total) {
    return '正在生成资料向量：$done / $total 块';
  }

  @override
  String kbVectorStatus(int vectors, int stories) {
    return '已有 $vectors 条向量，覆盖 $stories 个故事';
  }

  @override
  String get kbVectorNone => '还没有向量';

  @override
  String kbVectorPending(int stories, int chunks, String tokens) {
    return '待生成：$stories 个故事，约 $chunks 块，约 $tokens 万 token';
  }

  @override
  String kbVectorCost(String yuan) {
    return '按百炼价格估算约 ¥$yuan（只是估算，以服务商账单为准；其他服务商价格不同，请按 token 数换算）';
  }

  @override
  String get kbVectorUpToDate => '所有故事和资料都有向量，不需要更新。';

  @override
  String get kbVectorFirstBuild => '这会为全部故事生成向量，费用和时间都比增量更新多得多。';

  @override
  String kbVectorConfigure(String model, int dims) {
    return '生成向量需要先配置向量服务：设置 → API 设置 → 向量（默认百炼 $model，维度 $dims，需要该服务的 API Key）。';
  }

  @override
  String kbVectorMismatch(String have, String want) {
    return '已有向量来自 $have，当前配置是 $want。两者不能混用，请把向量设置改回 $have。';
  }

  @override
  String get kbVectorStart => '生成向量';

  @override
  String get kbVectorRefresh => '重新计算';

  @override
  String kbVectorRunning(int done, int total, int chunks) {
    return '正在生成向量：$done / $total 个故事（$chunks 块）';
  }

  @override
  String kbVectorDone(int chunks, int tokens) {
    return '已生成 $chunks 块向量，服务商记录用了 $tokens token。';
  }

  @override
  String get kbVectorCancel => '停止';

  @override
  String get kbVectorConfirmTitle => '为全部故事生成向量？';

  @override
  String kbVectorConfirmBody(int stories, int chunks, String tokens) {
    return '预计 $stories 个故事、约 $chunks 块，约 $tokens 万 token。会产生向量服务的费用，可以随时停止，已完成的故事会保留。';
  }

  @override
  String get kbVectorConfirm => '开始';

  @override
  String get lineKindSubtitle => '字幕';

  @override
  String get lineKindDocument => '文档';

  @override
  String get lineKindChoice => '选项';

  @override
  String get lineKindTitle => '标题';

  @override
  String get lineKindTutorial => '教程';

  @override
  String get aiAnswerOptions => '回答选项';

  @override
  String get aiAnswerReview => '复核';

  @override
  String get aiAnswerReviewHint => '另一个模型以读者身份对这份回答提出疑问，回原文核实后在下面重新作答（多几次调用）';

  @override
  String get aiReviewRequest => '复核上面的回答';

  @override
  String get aiAnswerDigest => '提要';

  @override
  String get aiAnswerDigestHint => '在这份回答上方加几段提要，详细经过折叠在下面（多一次调用）';

  @override
  String get aiAnswerWiki => 'Wiki 资料';

  @override
  String get aiAnswerWikiShort => '联网查 PRTS / Warfarin，出处会写明';

  @override
  String get aiAnswerDelegate => '子助手';

  @override
  String get aiAnswerDelegateShort => '问题很宽时并行检索，花费明显增加';

  @override
  String get aiDeepThinkingShort => '写答案前先思考，更慢、更费 token';

  @override
  String get aiNoVectorWarning => '没有配置向量服务：只用关键词检索，问答质量会显著下降。可在设置里配置向量服务。';

  @override
  String get aiCitedWiki => 'Wiki';

  @override
  String aiCitedWikiPages(int count) {
    return 'Wiki 资料 $count 页';
  }

  @override
  String get aiCitedMaterial => '补充资料';

  @override
  String aiCitedMaterials(int count) {
    return '补充资料 $count 篇';
  }

  @override
  String get aiNameLinks => '人名下划线';

  @override
  String get aiBlockNameQuestion => '屏蔽这个名字？';

  @override
  String get aiBlockNameDesc => '回答里不再加下划线，可在设置里取消。';

  @override
  String get aiBlockNameConfirm => '屏蔽';

  @override
  String get aiBlockNameCancel => '取消';

  @override
  String aiCitationParagraph(int n) {
    return '第 $n 段';
  }

  @override
  String aiCitationParagraphs(int start, int end) {
    return '第 $start–$end 段';
  }

  @override
  String get aiWikiOpen => '在 Wiki 中打开';

  @override
  String aiWikiVersion(String site, String date) {
    return '$site / $date 读取的版本';
  }

  @override
  String get aiWikiSecondary => 'Wiki 是社区编写的二手资料；与游戏原文不一致时以原文为准。';

  @override
  String get aiWikiPageUnavailable =>
      '这个页面版本没有保存在本机（可能是在别的设备上问的），可以在 Wiki 中打开当前版本。';

  @override
  String aiWorkWikiPages(int count) {
    return '$count 个页面';
  }

  @override
  String aiWorkParagraphs(int start, int end) {
    return '第 $start–$end 段';
  }

  @override
  String librarySearchIn(String name) {
    return '在「$name」中';
  }

  @override
  String get librarySearchEverywhere => '搜索全部资料';

  @override
  String librarySearchNoNameMatch(String query) {
    return '没有名字含「$query」的条目，下面是相近的名字和正文里的结果';
  }

  @override
  String get librarySearchSimilar => '相近的名字';

  @override
  String get librarySearchMentions => '正文提到';

  @override
  String get librarySearchNoMentions => '正文里没有找到';

  @override
  String libraryWordCount(String n) {
    return '$n字';
  }

  @override
  String get librarySortTime => '时间';

  @override
  String get librarySortWords => '字数';

  @override
  String get librarySortStoryline => '故事线';

  @override
  String get storylineOther => '其他故事';

  @override
  String get storylinePrequel => '前置';

  @override
  String get storylineSequel => '后续';

  @override
  String get storylineContinuousHint => '按时间先后串联阅读';

  @override
  String get storylineDiscreteHint => '相对独立的主题故事';

  @override
  String get storyArchivesTitle => '故事档案';

  @override
  String get storyArchivesMovement => '曲谱';

  @override
  String storyArchivesMovementDesc(int n) {
    return '$n 条故事线 · 串联主线、SideStory 与故事集';
  }

  @override
  String get storyArchivesCategories => '分类';

  @override
  String get storyArchivesCategoriesDesc => '主题曲 · SideStory · 故事集';

  @override
  String get storyArchivesAllTitle => '全部故事';

  @override
  String get collectionArtSpoilerTitle => '可能有剧透';

  @override
  String get collectionArtSpoilerBody => '这里的图片来自剧情，可能提前透露还没读到的内容。';

  @override
  String get collectionArtSpoilerGo => '继续查看';

  @override
  String portraitSet(int n) {
    return '立绘组 $n';
  }

  @override
  String portraitTotalLines(int n) {
    return '共 $n 句';
  }

  @override
  String portraitUsage(int stories, int lines) {
    return '$stories 篇剧情 · $lines 句台词';
  }

  @override
  String portraitOutfit(int n) {
    return '服装 $n';
  }

  @override
  String get portraitThumbsExpand => '展开全部缩略图';

  @override
  String get portraitThumbsCollapse => '收起缩略图';

  @override
  String get storyReaderContents => '目录';

  @override
  String get librarySearchSemantic => '按意思找剧情';

  @override
  String get librarySearchSemanticTitle => '意思相近的剧情';

  @override
  String get librarySearchSemanticNeedsService =>
      '配置向量服务后可以按意思找剧情（设置 → API 设置 → 向量）';

  @override
  String get librarySearchSemanticNoVectors => '当前知识库没有剧情向量（可以在知识库页生成）';

  @override
  String get librarySearchSemanticOtherModel => '知识库的向量不是用当前配置的向量模型生成的';

  @override
  String get librarySearchSemanticFailed => '向量服务请求失败';

  @override
  String librarySearchMatchCount(int n) {
    return '$n 处';
  }

  @override
  String librarySearchFurther(String query) {
    return '搜索「$query」（含相近名字与正文）';
  }

  @override
  String get storyReaderFindHint => '在本篇中查找';

  @override
  String get storyReaderFindEmpty => '输入人名或词语，这里会列出本篇中含有它的台词，点一句跳过去。';

  @override
  String get gameArknights => '明日方舟';

  @override
  String get gameEndfield => '终末地';

  @override
  String get launchTagline => '剧情阅读与问答';

  @override
  String libraryGameMissing(String game) {
    return '$game知识库未安装';
  }

  @override
  String get kbEndfieldTitle => '终末地知识库';

  @override
  String get libraryFigureStories => '剧情';

  @override
  String get libraryFigureCollections => '故事集';

  @override
  String get libraryFigureEntries => '图鉴条目';

  @override
  String get libraryOpenKnowledgeBase => '前往知识库';

  @override
  String get wikiTools => '页面工具';

  @override
  String get wikiToolsClose => '收起页面工具';

  @override
  String get wikiZoomOut => '缩小文字';

  @override
  String get wikiZoomIn => '放大文字';

  @override
  String get wikiRefresh => '刷新页面';

  @override
  String get wikiDarkPage => '页面深色';

  @override
  String get wikiBookmarkAdd => '加入书签';

  @override
  String get wikiBookmarkRemove => '移除书签';

  @override
  String get bookmarksRemoved => '已移除书签';

  @override
  String get commonUndo => '撤销';

  @override
  String get bookmarksDelete => '移除';

  @override
  String get bookmarksOtherSite => '已删除的站点';

  @override
  String get graphDefaultMode => '图谱默认显示方式';

  @override
  String get graphLandscape => '横屏图谱';

  @override
  String get graphPortrait => '竖屏列表';

  @override
  String get settingsAppearance => '外观';

  @override
  String get settingsThemeSystemShort => '跟随系统';

  @override
  String get settingsThemeSystem => '随手机的深浅模式切换';

  @override
  String get settingsReadingFont => '阅读字体';

  @override
  String get settingsReadingFontDesc => '剧情、档案和回答正文用的字体';

  @override
  String get settingsReadingFontSans => '黑体';

  @override
  String get settingsReadingFontKai => '霞鹜文楷';

  @override
  String get apiSettingsShowKey => '显示密钥';

  @override
  String get apiSettingsHideKey => '隐藏密钥';

  @override
  String get wikiSourcesResetConfirm => '站点恢复为内置的列表，自己添加的站点会被删除。';

  @override
  String get aiConfigRequiredTitle => '先配置对话服务';

  @override
  String get aiAskTry => '可以这样问';

  @override
  String get settingsContextWarnTokens => '上下文提醒值';

  @override
  String get settingsContextWarnTokensDesc => '一个对话的上下文超过这个值时提醒。';

  @override
  String get settingsCompactPercent => '自动压缩位置';

  @override
  String get settingsCompactPercentDesc => '上下文到提醒值的这个比例时，较早的内容自动压缩成纪要。';

  @override
  String get settingsTokenPrices => '回答价格';

  @override
  String get settingsTokenPricesDesc => '填入模型服务的价格，每个回答下面会显示这一问花了多少钱。';

  @override
  String get settingsTokenPricesUnset => '未设置';

  @override
  String get tokenPricesIntro =>
      '价格按你的模型服务的价目表填写，单位是每百万 token；货币单位不限，回答下面的价格用同一个单位。不填就不显示价格。价格按现在填的计算，改了以后，旧回答的价格也会跟着变。向量检索的费用太少，不算在内。';

  @override
  String get tokenPricesInput => '输入价格（每百万 token）';

  @override
  String get tokenPricesOutput => '输出价格（每百万 token）';

  @override
  String get tokenPricesCached => '缓存命中价格（输入价格的 %）';

  @override
  String get tokenPricesCachedHint =>
      '填 20 表示缓存命中的输入按输入价格的 20% 计。不填按 100%，也就是缓存输入不打折。';

  @override
  String get tokenPricesInvalid => '请填一个不小于 0 的数';

  @override
  String get tokenPricesCachedInvalid => '请填 0 到 100 之间的数';

  @override
  String get tokenPricesSaved => '已保存';

  @override
  String get settingsSkipOperatorNames => '回答里不标干员名';

  @override
  String get settingsSkipOperatorNamesDesc =>
      '打开后，回答里的干员名字不加下划线、不能点开立绘；其他人物照旧。';

  @override
  String get settingsNameLinks => '人名下划线';

  @override
  String get settingsNameLinksDesc =>
      '回答和剧情对话里，有立绘的人物名字加下划线，点开看立绘。问答页顶栏和阅读器的工具里也有这个开关。';

  @override
  String get settingsBlockedNames => '下划线屏蔽词';

  @override
  String get settingsBlockedNamesDesc => '这些名字不加下划线。在回答里长按带下划线的名字也能加进来。';

  @override
  String settingsBlockedNamesCount(int count) {
    return '$count 个';
  }

  @override
  String get blockedNamesHint => '要屏蔽的名字';

  @override
  String get blockedNamesAdd => '添加';

  @override
  String get blockedNamesEmpty => '还没有屏蔽词。在上面输入名字，或在回答里长按带下划线的名字。';

  @override
  String blockedNamesRemove(String name) {
    return '取消屏蔽 $name';
  }

  @override
  String get blockedNamesDuplicate => '这个名字已经在屏蔽词里了。';

  @override
  String aiContextMeter(String n, String limit) {
    return '上下文 $n / $limit';
  }

  @override
  String aiContextNotice(String n, String limit) {
    return '这个对话的上下文已超过提醒值（$n / $limit）。上下文越长，每一步越贵，模型也越容易漏看前面的内容。可以开一个新对话接着问。';
  }

  @override
  String get aiContextWarningTitle => '上下文超过提醒值';

  @override
  String aiContextWarningBody(String n, String limit) {
    return '这个对话的上下文已有 $n（提醒值 $limit）。上下文越长，每一步越贵，模型也越容易漏看前面的内容。可以开一个新对话接着问。';
  }

  @override
  String get aiContextNewChat => '开新对话';

  @override
  String get aiContextStop => '停止作答';

  @override
  String get aiContextDismiss => '知道了';

  @override
  String aiWorkCompaction(String from, String to, int count) {
    return '压缩上下文 / 约 $from → $to / 保留 $count 段';
  }

  @override
  String get storyArtPackMissing => '没有安装剧情美术包。';

  @override
  String get portraitNotInPack => '剧情美术包里没有这一张。';

  @override
  String get portraitBlank => '这一句的立绘是空的。';

  @override
  String get storyArtPackTitle => '剧情美术';

  @override
  String get storyArtPackOldIndex => '装的知识库还没有立绘数据，更新知识库后可以下载剧情美术包。';

  @override
  String storyArtPackDescription(String size) {
    return '下载大小：$size';
  }

  @override
  String storyArtPackInstalled(int count, int scenes, int cgs, String size) {
    return '立绘 $count / 场景 $scenes / CG $cgs / $size';
  }

  @override
  String storyArtPackUpdateAvailable(String size) {
    return '有新的剧情美术包（$size）。';
  }

  @override
  String storyArtPackIncrementalUpdate(String size) {
    return '有新的剧情美术包（增量更新 $size）。';
  }

  @override
  String get storyArtVariantStandard => '标准版';

  @override
  String get storyArtVariantHd => '高清版';

  @override
  String get storyArtVariantStandardSpec => '立绘缩到高 800 像素，画质适中，体积小。';

  @override
  String get storyArtVariantHdSpec =>
      '立绘保留原图尺寸，所有图片画质更高，体积更大。场景与 CG 的原图本身不大，主要是少了压缩痕迹。';

  @override
  String get storyArtVariantUnreleased => '这个版本还没有发布。';

  @override
  String get storyArtChannelUnreachable => '没能读到发布信息，可能是网络连不上 GitHub。';

  @override
  String get storyArtRetry => '重试';

  @override
  String get kbCheckChannel => '检查知识库更新';

  @override
  String get storyArtVariantDownload => '下载';

  @override
  String get storyArtInUse => '使用中';

  @override
  String get storyArtUseThis => '改用这个';

  @override
  String get storyArtPackDownload => '下载剧情美术包';

  @override
  String get storyArtPackUpdate => '更新';

  @override
  String get storyArtPackDelete => '删除';

  @override
  String get storyArtPackCancel => '取消';

  @override
  String get storyArtCredit => '图片：Arkwaifu（CC BY-NC 4.0）/ 鹰角网络';

  @override
  String get storyArtPackEndfield => '终末地的剧情没有美术数据。';

  @override
  String get storyArtPackDeleteConfirm => '删除已下载的剧情美术包？之后可以重新下载。';

  @override
  String get storyArtPackError => '剧情美术包操作失败，请重试。';

  @override
  String storyArtPackProgress(String received, String total, String percent) {
    return '$received / $total（$percent%）';
  }

  @override
  String get portraitEyebrow => 'PORTRAIT';

  @override
  String portraitLines(int n) {
    return '$n 句';
  }

  @override
  String portraitStories(int n) {
    return '$n 篇';
  }

  @override
  String portraitSprites(int n) {
    return '差分 $n 张';
  }

  @override
  String portraitFaceBody(int face, int body) {
    return '表情 $face / 服装 $body';
  }

  @override
  String get portraitGroupSpeakers => '还有谁使用了这个立绘？';

  @override
  String portraitStoriesWith(String name) {
    return '“$name”用这个立绘的剧情';
  }

  @override
  String get portraitOperator => '干员资料';

  @override
  String get portraitNoSprite => '这一句没有显示立绘。';

  @override
  String portraitTapSpeaker(String name) {
    return '查看“$name”的立绘';
  }

  @override
  String get portraitGroupPageTitle => '立绘的说话人';

  @override
  String portraitPassingPortraits(int n) {
    return '另有 $n 个立绘出现很少';
  }

  @override
  String get portraitPassingHint => '出现次数过少，可能是画外音';

  @override
  String portraitPassingSpeakers(int n) {
    return '另有 $n 人出现很少，主要立绘在别处';
  }

  @override
  String portraitSpeakerCount(int n) {
    return '$n 个说话人';
  }

  @override
  String get portraitMore => '更多';

  @override
  String portraitStoryTitle(String name) {
    return '$name 的剧情';
  }

  @override
  String get portraitNoStories => '没有找到剧情。';

  @override
  String get storyArtDescription => '剧情里的立绘、场景背景、CG 与特写图。';

  @override
  String get storyArtClose => '关闭';

  @override
  String get storyArtJump => '回到剧情这里';

  @override
  String get storyArtScene => '场景';

  @override
  String get storyArtTall => '竖长图，点开看全部';

  @override
  String get storyArtNoScene => '还没有出现场景';

  @override
  String get storyArtMissing => '图片不在美术包中。';

  @override
  String storyArtSceneSemantic(int number, int total) {
    return '场景 $number，共 $total';
  }

  @override
  String storyArtCgSemantic(int number, int total, String title) {
    return 'CG $number，共 $total，$title';
  }

  @override
  String get portraitFullscreen => '全屏查看立绘';

  @override
  String get portraitTitle => '立绘';

  @override
  String get collectionArtTitle => '剧情美术';

  @override
  String get terraTimelineTitle => '泰拉年表';

  @override
  String terraTimelineCount(int count) {
    return '$count 件事';
  }

  @override
  String get terraTimelineNote =>
      '来自 PRTS Wiki《泰拉年表》（CC BY-NC-SA 4.0）。时间是 Wiki 编者按剧情推断的，可能有偏差；细节以剧情原文为准。';

  @override
  String get terraTimelineParallel => '平行世界';

  @override
  String get terraTimelineFilterHint => '筛选事件或出处';

  @override
  String get settingsStoryArt => '剧情美术';

  @override
  String get settingsStoryArtFolded => '默认收起';

  @override
  String get settingsStoryArtOpen => '默认展开';

  @override
  String get settingsStoryArtFoldedDesc =>
      '资料页的剧情美术总览按组收起，点开查看，避免先看到剧透。故事集里的美术页和阅读器总是显示。';

  @override
  String get settingsStoryArtOpenDesc => '资料页的剧情美术总览全部展开。故事集里的美术页和阅读器总是显示。';

  @override
  String get settingsStoryArtNeedsPack => '需要剧情美术包';

  @override
  String get artGalleryPortraits => '立绘';

  @override
  String get artGalleryBackgrounds => '背景';

  @override
  String get artGallerySearch => '搜索人物、图名或故事集';

  @override
  String get artGallerySearchClear => '清除搜索';

  @override
  String get kbUpdateFoundTitle => '知识库有更新';

  @override
  String get kbUpdateFoundBody => '有新的内容可以下载：';

  @override
  String get kbUpdateFoundArknights => '明日方舟知识库';

  @override
  String get kbUpdateFoundEndfield => '终末地知识库';

  @override
  String kbUpdateFoundArt(String size) {
    return '剧情美术包（$size）';
  }

  @override
  String get kbUpdateFoundLater => '稍后';

  @override
  String get kbUpdateFoundOpen => '去更新';

  @override
  String get artGalleryEmpty => '没有符合条件的图片';

  @override
  String artGalleryCounts(int portraits, int backgrounds, int cgs) {
    return '立绘 $portraits 套 · 背景 $backgrounds · CG $cgs';
  }

  @override
  String get appBackAgainToExit => '再按一次退出 ArkLores';

  @override
  String get portraitScopeStory => '本篇立绘';

  @override
  String get portraitScopeCollection => '本故事集立绘';

  @override
  String portraitScopeCount(int count) {
    return '本故事集 $count 套';
  }

  @override
  String bookmarkAuthor(String name) {
    return '$name 批注';
  }

  @override
  String get excerptEmpty => '长按正文即可添加书签';

  @override
  String get bookmarksStoryEmpty => '本篇还没有书签。长按任意一行台词即可添加。';

  @override
  String get bookmarksInStory => '本篇书签';

  @override
  String bookmarksInStoryCount(int count) {
    return '本篇书签（$count）';
  }

  @override
  String get bookmarkAdd => '添加书签';

  @override
  String get bookmarkRemove => '移除书签';

  @override
  String get bookmarkAdded => '已添加书签';

  @override
  String get bookmarkRemoved => '已移除书签';

  @override
  String get bookmarkUndo => '撤销';

  @override
  String get bookmarkAddNote => '写批注';

  @override
  String get bookmarkEditNote => '编辑批注';

  @override
  String get bookmarkNoteHint => '记下想法或考据线索（可留空）';

  @override
  String get bookmarkNoteSaved => '批注已保存';

  @override
  String get bookmarkCopyLine => '复制此行';

  @override
  String get bookmarkCopied => '已复制';

  @override
  String get bookmarkFolders => '收藏夹';

  @override
  String get bookmarkNewFolder => '新建收藏夹';

  @override
  String get bookmarkFolderName => '收藏夹名称';

  @override
  String get bookmarkRenameFolder => '重命名收藏夹';

  @override
  String get bookmarkNoFolderNeeded => '不选收藏夹也会保存在「全部」';

  @override
  String get bookmarkSourceChanged => '原文已变动，以下为保存时的摘录';

  @override
  String get bookmarkDeleteFolder => '删除收藏夹';

  @override
  String get bookmarkDeleteFolderConfirm => '删除此收藏夹？其中的书签仍会保留。';

  @override
  String get bookmarkVoices => '语音';

  @override
  String get bookmarkOtherStories => '其他故事';

  @override
  String get bookmarkOther => '其他资料';

  @override
  String get bookmarkLoadMore => '加载更多';

  @override
  String get bookmarkSearchHint => '搜索书签内容、批注或篇名';

  @override
  String get bookmarkClearAll => '清空';

  @override
  String bookmarkClearConfirm(int count) {
    return '清空全部 $count 条书签？';
  }

  @override
  String get bookmarkExportMaterial => '转存为我的资料';

  @override
  String get bookmarkExported => '已保存到我的资料';

  @override
  String bookmarkCount(int count) {
    return '$count 条书签';
  }

  @override
  String get evidenceBoardsTitle => '证据板';

  @override
  String get evidenceBoardsSubtitle => '六边形空间推演台、原文溯源与分步动画演示';

  @override
  String get evidenceBoardsSearchHint => '搜索证据板标题或说明';

  @override
  String get evidenceBoardsEmpty => '还没有证据板。可从通用模板、书签或 AI 问答一键生成。';

  @override
  String get evidenceBoardCreate => '新建证据板';

  @override
  String get evidenceBoardImport => '导入 .arkboard.json';

  @override
  String get evidenceBoardTemplates => '通用结构模板';

  @override
  String get evidenceBoardMetricBoards => '证据板';

  @override
  String get evidenceBoardMetricNodes => '节点';

  @override
  String get evidenceBoardMetricConflicts => '冲突';

  @override
  String get evidenceBoardMetricUnplaced => '待布证';

  @override
  String evidenceBoardNodeCount(int count) {
    return '$count 节点';
  }

  @override
  String evidenceBoardEdgeCount(int count) {
    return '$count 连线';
  }

  @override
  String evidenceBoardConflictCount(int count) {
    return '$count 冲突';
  }

  @override
  String evidenceBoardUnplacedCount(int count) {
    return '$count 待布';
  }

  @override
  String get evidenceBoardRename => '重命名';

  @override
  String get evidenceBoardDuplicate => '复制副本';

  @override
  String get evidenceBoardExport => '导出 / 分享';

  @override
  String get evidenceBoardDelete => '删除';

  @override
  String evidenceBoardDeleteConfirm(String title) {
    return '永久删除证据板「$title」及其全部节点与连线？';
  }

  @override
  String evidenceBoardImported(String title) {
    return '已导入证据板「$title」';
  }

  @override
  String evidenceBoardImportFailed(String reason) {
    return '导入失败：$reason';
  }

  @override
  String get evidenceBoardLoading => '加载证据板';

  @override
  String get evidenceBoardLoadFailed => '加载失败';

  @override
  String get evidenceViewCanvas => '画布';

  @override
  String get evidenceViewOutline => '大纲';

  @override
  String get evidenceViewTimeline => '年表';

  @override
  String get evidenceAddNode => '新建节点';

  @override
  String get evidenceUnplacedTray => '待布证匣';

  @override
  String get evidenceUndo => '撤销';

  @override
  String get evidenceRedo => '重做';

  @override
  String get evidenceUndone => '已撤销上一步操作';

  @override
  String get evidenceRedone => '已重做操作';

  @override
  String get evidenceFilter => '搜索与筛选';

  @override
  String get evidenceTidy => '整理网格';

  @override
  String get evidencePlay => '推演播放';

  @override
  String get evidenceRotate => '横竖屏切换';

  @override
  String get evidenceSearchHint => '搜索标题、引文、说话人或出处';

  @override
  String get evidenceLink => '连线';

  @override
  String get evidenceLinkBanner => '连线模式：点击目标节点，或点空白格新建并连线';

  @override
  String get evidenceLinkCreated => '已建立关系连线';

  @override
  String get evidenceLinkReverse => '反转方向';

  @override
  String get evidenceLinkConfirm => '确认连线';

  @override
  String get evidenceSpotlight => '聚光链路';

  @override
  String get evidenceSpotlightActive => '聚光模式 · 仅高亮关联因果链';

  @override
  String get evidenceSpotlightExit => '退出聚光';

  @override
  String get evidenceMultiSelect => '框选多选';

  @override
  String evidenceSelectedCount(int count) {
    return '已选 $count';
  }

  @override
  String get evidenceClearSelection => '取消选中';

  @override
  String get evidenceOpenSource => '回原文';

  @override
  String get evidenceAskAi => '问 AI';

  @override
  String get evidenceEdit => '编辑';

  @override
  String get evidenceInspect => '详情';

  @override
  String get evidenceMore => '更多';

  @override
  String get evidenceCancel => '取消';

  @override
  String get evidenceSave => '保存';

  @override
  String get evidenceConfirm => '确认';

  @override
  String get evidenceBack => '返回';

  @override
  String get evidenceKindQuote => '引文';

  @override
  String get evidenceKindCharacter => '人物';

  @override
  String get evidenceKindCg => 'CG / 场景';

  @override
  String get evidenceKindTimeline => '年表';

  @override
  String get evidenceKindHypothesis => '假说';

  @override
  String get evidenceKindConclusion => '结论';

  @override
  String get evidenceEdgeSupports => '佐证';

  @override
  String get evidenceEdgeTimeline => '时序';

  @override
  String get evidenceEdgeContradicts => '冲突';

  @override
  String get evidenceEdgeIdentity => '同一人';

  @override
  String get evidenceEdgeHypothesis => '待证';

  @override
  String get evidenceVerdictUnverified => '待核实';

  @override
  String get evidenceVerdictVerified => '成立';

  @override
  String get evidenceVerdictDisputed => '存疑';

  @override
  String get evidenceVerdictRefuted => '已证伪';

  @override
  String get evidenceActionAppear => '渐现';

  @override
  String get evidenceActionFocus => '聚焦';

  @override
  String get evidenceActionReveal => '揭晓';

  @override
  String get evidenceActionRefute => '证伪';

  @override
  String get evidenceActionOverview => '总览';

  @override
  String get evidenceFlowTopo => '因果拓扑';

  @override
  String get evidenceFlowTimeline => '泰拉编年';

  @override
  String get evidenceFlowCreated => '录入先后';

  @override
  String get evidenceTidyCausal => '因果流排布';

  @override
  String get evidenceTidyChrono => '泰拉编年列';

  @override
  String get evidenceTidyCluster => '专题簇岛';

  @override
  String get evidenceSaveToMaterials => '保存到“我的资料”';

  @override
  String get evidenceSavedToMaterials => '已保存结构化大纲到“我的资料”';

  @override
  String get evidencePlaybackManual => '手动步进';

  @override
  String get evidencePlaybackAuto => '自动播放';

  @override
  String get evidencePlaybackClean => '纯净录屏';

  @override
  String get evidencePlaybackPrev => '上一幕';

  @override
  String get evidencePlaybackNext => '下一幕';

  @override
  String get evidencePlaybackPause => '暂停';

  @override
  String get evidencePlaybackResume => '播放';

  @override
  String get evidencePlaybackExit => '退出推演';

  @override
  String get evidencePlaybackFilmstrip => '分镜条';

  @override
  String get evidencePlaybackResetAuto => '重置自动编排';

  @override
  String get evidencePlaybackAddStep => '新增分镜';

  @override
  String get evidencePlaybackEditStep => '编辑分镜';

  @override
  String get evidencePlaybackDeleteStep => '删除分镜';

  @override
  String get evidencePlaybackMoveUp => '前移';

  @override
  String get evidencePlaybackMoveDown => '后移';

  @override
  String get evidencePlaybackCleanHint => '轻触中央暂停 · 双击或返回退出';

  @override
  String get evidencePlaybackPausedInspect => '已暂停 · 点击卡片查看原文出处';

  @override
  String get evidencePlaybackJumpSource => '跳回原文';

  @override
  String get evidencePlaybackNoSteps => '请先在画布放置至少一个节点后再开始推演';

  @override
  String get evidencePlaybackDurationMs => '停留时长（毫秒，0 为自动）';

  @override
  String get evidencePlaybackCaption => '分镜解说字幕';

  @override
  String get evidencePlaybackTargetNodes => '关联节点';

  @override
  String get evidencePlaybackSpeed => '播放倍速';

  @override
  String evidenceEntrySummary(int boards, int nodes) {
    return '$boards 块证据板 · $nodes 个节点';
  }

  @override
  String get evidenceEntryEmpty => '在六边形画布上串联原文、年表与推论';

  @override
  String get evidenceEntryOpen => '进入';

  @override
  String get evidencePinToBoard => '钉到证据板';

  @override
  String evidencePinnedToBoard(String title) {
    return '已收入「$title」待布证匣';
  }

  @override
  String get evidencePinPickBoard => '钉到证据板';

  @override
  String get evidencePinNewBoard => '新建证据板并收入';

  @override
  String get evidencePinGoToBoard => '前往证据板';

  @override
  String get evidenceGenerateFromBookmarks => '生成证据板';

  @override
  String evidenceGeneratedFromBookmarks(int count) {
    return '已由 $count 条书签生成证据板';
  }

  @override
  String get evidenceAddToBoard => '加入证据板';

  @override
  String get evidenceConvertToBoard => '转为证据板';

  @override
  String get evidenceConvertToBoardHint => '零 Token 将此回答与出处转为可播放的证据板';

  @override
  String get evidencePasteBackToBoard => '回贴到原证据板';

  @override
  String get evidencePasteBackToBoardHint => '将查证结果与新出处追加回原证据板';

  @override
  String evidencePastedBack(int count, String title) {
    return '已向「$title」回贴 $count 条查证线索';
  }

  @override
  String evidenceCitedOnBoard(int count) {
    return '已被 $count 块证据板引用';
  }

  @override
  String get evidenceSourceUnavailable => '该节点暂未绑定可跳转的原文出处';

  @override
  String evidenceAiReturnBanner(String title) {
    return '正在为证据板「$title」查证';
  }

  @override
  String get evidenceTemplateBlankTitle => '空白考据板';

  @override
  String get evidenceTemplateBlankDesc => '从零开始自由采证与排布六边形网格。';

  @override
  String get evidenceTemplateCorroborationTitle => '多源互证骨架';

  @override
  String get evidenceTemplateCorroborationDesc =>
      '3 条待填原文证据汇聚指向 1 条核心推论，适合交叉核验。';

  @override
  String get evidenceTemplateTimelineTitle => '时间线冲突排查';

  @override
  String get evidenceTemplateTimelineDesc => '对比主线脉络与待核查支线的先后顺序，快速定位时序矛盾。';

  @override
  String get evidenceTemplateIdentityTitle => '人物与档案比对';

  @override
  String get evidenceTemplateIdentityDesc => '对照两份档案线索与关联引文，验证待证实假说。';
}
