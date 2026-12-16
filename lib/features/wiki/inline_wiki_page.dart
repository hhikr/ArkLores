import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/providers/handoff_provider.dart';
import '../../shared/providers/theme_provider.dart';
import '../../shared/widgets/ef_widgets.dart';
import '../../shared/widgets/page_frame.dart';
import '../../shared/widgets/smooth_page_route.dart';
import 'wiki_site_adapter.dart';

/// Opens a PRTS or wiki URL inside a lightweight pushable WebView route so
/// pressing Back returns directly to the calling landscape hex graph node
/// without discarding the route stack.
Future<void> openInlineWiki(
  BuildContext context, {
  required Uri url,
  required String title,
}) =>
    Navigator.of(context).push(
      smoothPageRoute<void>(
        builder: (_) => InlineWikiPage(url: url, title: title),
      ),
    );

class InlineWikiPage extends ConsumerStatefulWidget {
  const InlineWikiPage({
    super.key,
    required this.url,
    required this.title,
  });

  final Uri url;
  final String title;

  @override
  ConsumerState<InlineWikiPage> createState() => _InlineWikiPageState();
}

class _InlineWikiPageState extends ConsumerState<InlineWikiPage> {
  InAppWebViewController? _controller;
  double _progress = 0;

  Future<bool> _handleBack() async {
    final c = _controller;
    if (c != null && await c.canGoBack()) {
      await c.goBack();
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeProvider);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _handleBack()) return;
        if (context.mounted) Navigator.of(context).pop();
      },
      child: PageScaffold(
        title: widget.title,
        actions: [
          if (widget.url.host.contains('prts.wiki'))
            SquareIconButton(
              icon: Icons.open_in_new_sharp,
              tooltip: '在 Wiki 标签页打开',
              onPressed: () {
                ref.read(wikiOpenRequestProvider.notifier).state =
                    WikiOpenRequest('prts', widget.url);
                ref.read(mainTabRequestProvider.notifier).state = 0;
                Navigator.of(context).popUntil((route) => route.isFirst);
              },
            ),
        ],
        body: Column(
          children: [
            if (_progress > 0 && _progress < 1)
              SegmentProgress(value: _progress),
            Expanded(
              child: InAppWebView(
                initialUrlRequest: URLRequest(url: WebUri.uri(widget.url)),
                initialSettings: InAppWebViewSettings(
                  useHybridComposition: true,
                  javaScriptEnabled: true,
                ),
                initialUserScripts: UnmodifiableListView([
                  UserScript(
                    source: WikiSiteAdapter.documentStartThemeScript(
                      dark: theme.isDark,
                    ),
                    injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
                  ),
                ]),
                onWebViewCreated: (c) => _controller = c,
                onProgressChanged: (_, p) {
                  if (mounted) setState(() => _progress = p / 100.0);
                },
                onLoadStop: (c, _) async {
                  await c.evaluateJavascript(
                    source: WikiSiteAdapter.applyThemeScript(dark: theme.isDark),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
