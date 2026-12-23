import 'package:arklores/core/gamedata/terra_timeline.dart';
import 'package:arklores/core/llm/llm_client.dart';
import 'package:arklores/features/ai/ai_chat_page.dart';
import 'package:arklores/features/library/hex_graph/immersive_graph_scope.dart';
import 'package:arklores/main.dart' show appRouteObserver;
import 'package:arklores/shared/l10n/generated/app_localizations.dart';
import 'package:arklores/shared/providers/handoff_provider.dart';
import 'package:arklores/shared/providers/settings_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final calls = <(String method, Object? args)>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemChrome.setPreferredOrientations' ||
          call.method == 'SystemChrome.setEnabledSystemUIMode') {
        calls.add((call.method, call.arguments));
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  testWidgets('ImmersiveGraphScope locks landscape, restores on push, and re-applies on pop',
      (tester) async {
    var landscape = true;
    late StateSetter setHostState;
    late BuildContext graphCtx;

    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [appRouteObserver],
        home: StatefulBuilder(
          builder: (context, setState) {
            setHostState = setState;
            return ImmersiveGraphScope(
              landscape: landscape,
              child: Builder(
                builder: (inner) {
                  graphCtx = inner;
                  return const Scaffold(body: Text('graph'));
                },
              ),
            );
          },
        ),
      ),
    );
    await tester.pump();

    expect(
      calls.where((c) => c.$1 == 'SystemChrome.setPreferredOrientations').last.$2,
      ['DeviceOrientation.landscapeLeft', 'DeviceOrientation.landscapeRight'],
    );
    expect(
      calls.where((c) => c.$1 == 'SystemChrome.setEnabledSystemUIMode').last.$2,
      'SystemUiMode.immersiveSticky',
    );

    // Push a subpage -> unlocked [] + edgeToEdge
    calls.clear();
    Navigator.of(graphCtx).push(
      MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('sub'))),
    );
    await tester.pumpAndSettle();

    expect(
      calls.where((c) => c.$1 == 'SystemChrome.setPreferredOrientations').last.$2,
      isEmpty,
    );
    expect(
      calls.where((c) => c.$1 == 'SystemChrome.setEnabledSystemUIMode').last.$2,
      'SystemUiMode.edgeToEdge',
    );

    // Pop subpage -> restores landscape + immersiveSticky
    calls.clear();
    Navigator.of(graphCtx).pop();
    await tester.pumpAndSettle();

    expect(
      calls.where((c) => c.$1 == 'SystemChrome.setPreferredOrientations').last.$2,
      ['DeviceOrientation.landscapeLeft', 'DeviceOrientation.landscapeRight'],
    );
    expect(
      calls.where((c) => c.$1 == 'SystemChrome.setEnabledSystemUIMode').last.$2,
      'SystemUiMode.immersiveSticky',
    );

    // Toggle to portrait fallback -> request portrait even when auto-rotate is on
    calls.clear();
    setHostState(() => landscape = false);
    await tester.pump();
    expect(
      calls.where((c) => c.$1 == 'SystemChrome.setPreferredOrientations').last.$2,
      ['DeviceOrientation.portraitUp'],
    );

    // Dispose restores unlocked [] + edgeToEdge
    calls.clear();
    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    await tester.pump();
    expect(
      calls.where((c) => c.$1 == 'SystemChrome.setPreferredOrientations').last.$2,
      isEmpty,
    );
  });

  testWidgets(
      'popping stacked ImmersiveGraphScope keeps underlying graph locked to landscape',
      (tester) async {
    late BuildContext graphACtx;
    late BuildContext graphBCtx;

    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [appRouteObserver],
        home: ImmersiveGraphScope(
          landscape: true,
          child: Builder(
            builder: (ctx) {
              graphACtx = ctx;
              return const Scaffold(body: Text('graph-a'));
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Push Graph B directly on top of Graph A
    Navigator.of(graphACtx).push(
      MaterialPageRoute<void>(
        builder: (_) => ImmersiveGraphScope(
          landscape: true,
          child: Builder(
            builder: (ctx) {
              graphBCtx = ctx;
              return const Scaffold(body: Text('graph-b'));
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Pop Graph B back to Graph A -> dispose of B must NOT clobber A's landscape lock
    calls.clear();
    Navigator.of(graphBCtx).pop();
    await tester.pumpAndSettle();

    expect(
      calls.where((c) => c.$1 == 'SystemChrome.setPreferredOrientations').last.$2,
      ['DeviceOrientation.landscapeLeft', 'DeviceOrientation.landscapeRight'],
    );
    expect(
      calls.where((c) => c.$1 == 'SystemChrome.setEnabledSystemUIMode').last.$2,
      'SystemUiMode.immersiveSticky',
    );
  });

  testWidgets('askDraftRequestProvider prefills AiChatPage composer without auto-sending',
      (tester) async {
    late WidgetRef capturedRef;
    const validConfig = LLMConfig(
      chatApiKey: 'sk-test',
      chatBaseUrl: 'https://example.com/v1',
      chatModel: 'test-model',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          initialApiConfigProvider.overrideWithValue(validConfig),
        ],
        child: MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Consumer(
            builder: (context, ref, _) {
              capturedRef = ref;
              return const AiChatPage();
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    const event = TimelineEvent(
      id: 'timeline/abc123',
      sort: 1,
      era: '结晶纪元',
      heading: '1097 年',
      timeLabel: '11 月 6 日',
      content: '霜星在龙门外围废墟离世。',
    );
    openAskWithTimelineDraft(tester.element(find.byType(AiChatPage)), capturedRef, event);
    await tester.pumpAndSettle();

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller?.text, contains('record:timeline/abc123'));
    expect(field.controller?.text, contains('霜星在龙门外围废墟离世'));
    expect(capturedRef.read(askDraftRequestProvider), isNull);
  });
}
