import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/providers/theme_provider.dart';
import '../../shared/theme/app_theme.dart';
import '../../shared/theme/cut_border.dart';
import '../../shared/widgets/ef_widgets.dart';
import 'story_cover.dart';

class StoryCoverRow extends StatelessWidget {
  const StoryCoverRow({super.key, required this.children});
  final List<StoryCoverTile> children;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: children.first),
          const SizedBox(width: 8),
          Expanded(
            child: children.length == 2 ? children.last : const SizedBox(),
          ),
        ],
      );
}

class StoryCoverTile extends ConsumerWidget {
  const StoryCoverTile({
    super.key,
    required this.collectionId,
    required this.title,
    required this.count,
    required this.onTap,
    this.expanded,
  });
  final String collectionId;
  final String title;
  final int count;
  final VoidCallback onTap;
  final bool? expanded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(themeProvider);
    final image =
        collectionId.isEmpty ? null : storyCoverById(ref, collectionId, title);
    final active = expanded == true;
    return Semantics(
      button: true,
      expanded: expanded,
      child: PressRow(
        onTap: onTap,
        shift: false,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: ShapeDecoration(
            color: theme.cardSurface,
            shape: CutBorder.br(
              10,
              side: BorderSide(
                color: active ? theme.trace : theme.cardBorder,
                width: active ? 2 : 1,
              ),
            ),
          ),
          child: Stack(
            children: [
              if (image != null) ...[
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 68),
                  child: Image(
                    image: image,
                    width: double.infinity,
                    fit: BoxFit.fitWidth,
                    errorBuilder: (_, __, ___) => const SizedBox(
                      height: 112,
                      width: double.infinity,
                      child: ColoredBox(color: Colors.black54),
                    ),
                  ),
                ),
                const Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Color(0xcc000000)],
                        stops: [0.55, 1.0],
                      ),
                    ),
                  ),
                ),
              ] else
                const SizedBox(height: 112, width: double.infinity),
              PositionedDirectional(
                top: 6,
                end: 6,
                child: ColoredBox(
                  color: theme.bgPrimary,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('$count', style: theme.field()),
                        Icon(
                          expanded == null
                              ? Icons.chevron_right_sharp
                              : active
                                  ? Icons.expand_less_sharp
                                  : Icons.expand_more_sharp,
                          size: 18,
                          color: theme.textPrimary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 10,
                right: 10,
                bottom: 8,
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.heading(15).copyWith(
                        color:
                            image == null ? theme.textPrimary : Colors.white,
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
