import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/gamedata/terra_timeline.dart';
import '../widgets/ef_widgets.dart';
import 'settings_provider.dart';

/// A main tab another page wants shown (0 wiki, 1 AI, 2 library, 3
/// settings); the shell switches to it and clears this.
final mainTabRequestProvider = StateProvider<int?>((ref) => null);

/// 0.13: a page another page wants opened in the Wiki tab (an answer's
/// wiki citation): [siteId] is the wiki source to use (`prts`, `endfield`,
/// or a source added in Settings); a site not among the tabs falls back to
/// the tab of the URL's host, then the first. The Wiki page loads it and
/// clears this.
class WikiOpenRequest {
  const WikiOpenRequest(this.siteId, this.url);
  final String siteId;
  final Uri url;
}

final wikiOpenRequestProvider = StateProvider<WikiOpenRequest?>((ref) => null);

/// Draft text another page wants prefilled into the Ask composer (without
/// auto-sending); [AiChatPage] writes it into the input box and clears this.
class AskDraftRequest {
  const AskDraftRequest(this.text);
  final String text;
}

final askDraftRequestProvider = StateProvider<AskDraftRequest?>((ref) => null);

/// Restores default orientation/bars and switches to the Ask tab with a
/// prefilled draft referencing [event] (`record:timeline/<id>`). Does not
/// auto-send; when no LLM API key is configured, shows a toast and guides
/// the user to `/api-settings`.
void openAskWithTimelineDraft(
  BuildContext context,
  WidgetRef ref,
  TimelineEvent event,
) {
  SystemChrome.setPreferredOrientations(const []);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  if (!ref.read(apiConfigProvider).isValid) {
    showToast(context, '请先在 API 设置中配置模型密钥');
    Navigator.of(context).pushNamed('/api-settings');
    return;
  }

  final snippet = event.content.replaceAll('\n', ' ').trim();
  final shortText = snippet.length > 90 ? '${snippet.substring(0, 90)}…' : snippet;
  final draft = '关于泰拉年表事件【${event.where}】（record:${event.id}）：$shortText\n请帮我梳理：';

  ref.read(askDraftRequestProvider.notifier).state = AskDraftRequest(draft);
  ref.read(mainTabRequestProvider.notifier).state = 1;
  Navigator.of(context).popUntil((route) => route.isFirst);
}

/// Active Evidence Board return target recorded when the user launches reverse
/// AI verification from a board, enabling 1-tap paste-back from `ChatBubble`.
class EvidenceReturnTarget {
  const EvidenceReturnTarget({
    required this.boardId,
    required this.boardTitle,
    this.sourceNodeId,
    this.sourceEdgeId,
  });

  final String boardId;
  final String boardTitle;
  final String? sourceNodeId;
  final String? sourceEdgeId;
}

/// Non-null while an AI verification round-trip initiated from an Evidence
/// Board is awaiting paste-back.
final evidenceReturnTargetProvider =
    StateProvider<EvidenceReturnTarget?>((ref) => null);

/// Restores orientation/bars, records [evidenceReturnTargetProvider], prefills
/// the Ask composer with [prompt], and switches to the Ask tab (`index 1`).
/// Does not auto-send; when no API key is configured, guides to `/api-settings`.
void openAskWithEvidenceDraft(
  BuildContext context,
  WidgetRef ref, {
  required String boardId,
  required String boardTitle,
  required String prompt,
  String? sourceNodeId,
  String? sourceEdgeId,
}) {
  SystemChrome.setPreferredOrientations(const []);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  if (!ref.read(apiConfigProvider).isValid) {
    showToast(context, '请先在 API 设置中配置模型密钥');
    Navigator.of(context).pushNamed('/api-settings');
    return;
  }

  ref.read(evidenceReturnTargetProvider.notifier).state = EvidenceReturnTarget(
    boardId: boardId,
    boardTitle: boardTitle,
    sourceNodeId: sourceNodeId,
    sourceEdgeId: sourceEdgeId,
  );
  ref.read(askDraftRequestProvider.notifier).state = AskDraftRequest(prompt);
  ref.read(mainTabRequestProvider.notifier).state = 1;
  Navigator.of(context).popUntil((route) => route.isFirst);
}
