import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/l10n/l10n.dart';
import '../../shared/providers/settings_provider.dart';
import '../../shared/providers/theme_provider.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/widgets/ef_widgets.dart';
import '../../shared/widgets/page_frame.dart';

/// Profile settings: how the stories address the reader (saved as it is
/// typed) and what goes into the reading history.
class ProfileSettingsPage extends ConsumerStatefulWidget {
  const ProfileSettingsPage({super.key});

  @override
  ConsumerState<ProfileSettingsPage> createState() =>
      _ProfileSettingsPageState();
}

class _ProfileSettingsPageState extends ConsumerState<ProfileSettingsPage> {
  late final TextEditingController _nickname =
      TextEditingController(text: ref.read(nicknameProvider));

  @override
  void dispose() {
    _nickname.dispose();
    super.dispose();
  }

  void _save(String value) {
    ref.read(nicknameProvider.notifier).state = value.trim();
    ref.read(settingsServiceProvider).saveNickname(value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeProvider);
    final skipUnread = ref.watch(skipUnreadOpensProvider);
    return PageScaffold(
      title: context.t.settingsProfile,
      scrollUnder: true,
      body: ListView(
        padding: pagePadding(context, const EdgeInsets.fromLTRB(16, 4, 16, 32)),
        children: [
          SectionTitle(title: context.t.profileNicknameLabel, code: 'name'),
          TextField(
            key: const ValueKey('profile-nickname'),
            controller: _nickname,
            onChanged: _save,
            textInputAction: TextInputAction.done,
            style: theme.text(16),
            decoration: InputDecoration(
              labelText: context.t.profileNicknameLabel,
              hintText: context.t.profileNicknameDefault,
              helperText: context.t.profileNicknameHelp,
              helperMaxLines: 4,
            ),
          ),
          const SizedBox(height: 24),
          SectionTitle(title: context.t.readingHistoryTitle, code: 'history'),
          ActionRow(
            key: const ValueKey('settings-skip-unread-opens'),
            icon: Icons.history_toggle_off_sharp,
            label: context.t.settingsSkipUnreadOpens,
            description: context.t.settingsSkipUnreadOpensDesc,
            onTap: () => _setSkipUnread(!skipUnread),
            trailing: SquareSwitch(
              value: skipUnread,
              semanticLabel: context.t.settingsSkipUnreadOpens,
              onChanged: _setSkipUnread,
            ),
          ),
          const SizedBox(height: 24),
          SectionTitle(title: context.t.graphDefaultMode, code: 'graph'),
          for (final page in GraphPage.values)
            Padding(
              key: ValueKey('settings-graph-${page.name}'),
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  Expanded(
                    flex: 1,
                    child: Text(
                      page == GraphPage.timeline
                          ? context.t.terraTimelineTitle
                          : context.t.storyArchivesMovement,
                      style: theme.ui(15, weight: 600),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: _modeControl(page),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _modeControl(GraphPage page) {
    final provider = graphLandscapeProvider(page);
    final landscape = ref.watch(provider);
    void select(bool value) {
      if (ref.read(provider) == value) return;
      ref.read(provider.notifier).state = value;
      ref.read(settingsServiceProvider).saveGraphLandscape(page, value);
    }

    return LayoutBuilder(
      builder: (context, bounds) => GestureDetector(
        onHorizontalDragEnd: (details) {
          final left = details.localPosition.dx < bounds.maxWidth / 2;
          select(Directionality.of(context) == TextDirection.ltr ? left : !left);
        },
        child: SegmentedChoice<bool>(
          options: [
            (true, context.t.graphLandscape),
            (false, context.t.graphPortrait),
          ],
          value: landscape,
          onChanged: select,
        ),
      ),
    );
  }

  /// A story opened and left where it opened: kept out of the history (on).
  Future<void> _setSkipUnread(bool value) async {
    ref.read(skipUnreadOpensProvider.notifier).state = value;
    await ref.read(settingsServiceProvider).saveSkipUnreadOpens(value);
  }
}
