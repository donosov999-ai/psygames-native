import 'package:flutter/material.dart';

import 'aurora_glass.dart';
import 'game_colors.dart';
import 'l10n.dart';

/// In-game panels share the surface and action of the Aurora pause screen.
class GamePanelDialog extends StatelessWidget {
  const GamePanelDialog({
    super.key,
    required this.title,
    required this.content,
    this.icon,
    this.aurora = false,
  });

  final String title;
  final Widget content;
  final IconData? icon;
  final bool aurora;

  @override
  Widget build(BuildContext context) {
    void close() => Navigator.of(context).pop();
    if (!aurora) {
      return AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: content),
        actions: [FilledButton(onPressed: close, child: Text(L.t('close')))],
      );
    }

    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final palette = ChromePalette.of(dark);
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 410),
        child: DecoratedBox(
          key: const Key('aurora-game-panel'),
          decoration: AuroraGlass.panel(dark, radius: 22, textured: false),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (icon case final glyph?) ...[
                      Icon(glyph, size: 22, color: palette.text),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: Text(
                        title,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: palette.text,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: SingleChildScrollView(
                    child: DefaultTextStyle.merge(
                      style: TextStyle(color: palette.text),
                      child: content,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                DecoratedBox(
                  decoration: AuroraGlass.primary(dark, radius: 14),
                  child: FilledButton(
                    onPressed: close,
                    style: FilledButton.styleFrom(
                      foregroundColor: palette.onPrimary,
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(L.t('close')),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
