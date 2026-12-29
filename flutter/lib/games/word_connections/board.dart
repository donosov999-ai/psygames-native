import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/l10n.dart';
import 'model.dart';

/// An answer space and letter tray shared by all pairs, not a menu per digit.
class WordConnectionsBoard extends StatelessWidget {
  const WordConnectionsBoard({
    super.key,
    required this.puzzle,
    required this.letters,
    required this.selected,
    required this.direction,
    required this.onSelect,
    required this.onLetter,
    this.preview = false,
  });

  final WordConnectionsPuzzle puzzle;
  final Map<int, String> letters;
  final int? selected;
  final TextDirection direction;
  final ValueChanged<int>? onSelect;
  final ValueChanged<String>? onLetter;
  final bool preview;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    final text = Theme.of(context).textTheme;
    final options = [...puzzle.symbols]..sort();
    final total = puzzle.symbols.length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _panel(
          colors,
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                (puzzle.roots.toList()..sort()).join('  ·  '),
                textAlign: TextAlign.center,
                style: text.titleMedium?.copyWith(
                  color: colors.onCell,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              for (final (index, root)
                  in (preview
                          ? puzzle.roots.reversed.take(2)
                          : puzzle.roots.reversed)
                      .indexed) ...[
                if (index > 0) const SizedBox(height: 8),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.cell,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 5,
                    ),
                    child: Directionality(
                      textDirection: direction,
                      child: Row(
                        children: [
                          Expanded(
                            child: _sequence(
                              context,
                              colors,
                              ValueKey('connections-pair-$index-source'),
                              puzzle.code(root),
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            Icons.arrow_forward,
                            size: 17,
                            color: colors.link,
                          ),
                          const SizedBox(width: 2),
                          Expanded(
                            child: _sequence(
                              context,
                              colors,
                              ValueKey('connections-pair-$index-result'),
                              puzzle.code(puzzle.plural(root)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (!preview) ...[
          const SizedBox(height: 12),
          _panel(
            colors,
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        L.t('sdkRule_cipher'),
                        style: text.titleMedium?.copyWith(
                          color: colors.onCell,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      '${letters.length}/$total',
                      style: text.labelLarge?.copyWith(
                        color: colors.notesInk,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 9),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (var code = 1; code <= total; code++)
                      _tile(
                        context,
                        colors,
                        code,
                        key: ValueKey('connections-code-$code'),
                        minimum: const Size(44, 55),
                        showLetter: true,
                      ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Divider(height: 1, color: colors.boardLine),
                ),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 5,
                  runSpacing: 5,
                  children: [
                    for (final option in options)
                      if (!puzzle.clues.containsValue(option))
                        OutlinedButton(
                          key: ValueKey('connections-letter-$option'),
                          onPressed: selected == null || onLetter == null
                              ? null
                              : () => onLetter!(option),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(44, 44),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 5,
                            ),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            backgroundColor: colors.cell,
                            foregroundColor: colors.onCell,
                            side: BorderSide(color: colors.boardLine),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: Text(
                            option,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _sequence(
    BuildContext context,
    GameColors colors,
    Key key,
    List<int> codes,
  ) => Wrap(
    key: key,
    alignment: WrapAlignment.center,
    spacing: 2,
    runSpacing: 2,
    children: [
      for (final code in codes)
        _tile(
          context,
          colors,
          code,
          minimum: const Size(27, 44),
          showLetter: false,
        ),
    ],
  );

  Widget _tile(
    BuildContext context,
    GameColors colors,
    int code, {
    Key? key,
    required Size minimum,
    required bool showLetter,
  }) {
    final active = code == selected;
    final fixed = puzzle.clues.containsKey(code);
    final letter = letters[code];
    final foreground = active ? colors.onStrong : colors.onCell;
    final press = fixed || onSelect == null ? null : () => onSelect!(code);
    return Semantics(
      key: key,
      selected: active,
      label: letter == null ? '$code · ?' : '$code · $letter',
      excludeSemantics: true,
      button: press != null,
      onTap: press,
      child: TextButton(
        onPressed: press,
        style: TextButton.styleFrom(
          minimumSize: minimum,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          backgroundColor: active
              ? colors.selected
              : fixed
              ? colors.cellAlt
              : colors.cell,
          disabledBackgroundColor: fixed ? colors.cellAlt : colors.cell,
          foregroundColor: foreground,
          disabledForegroundColor: colors.onCell,
          side: BorderSide(color: active ? colors.selected : colors.boardLine),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('$code', style: const TextStyle(fontWeight: FontWeight.w800)),
            if (showLetter || letter != null)
              Text(
                letter ?? '·',
                style: TextStyle(
                  color: active
                      ? colors.onStrong
                      : fixed
                      ? colors.notesInk
                      : colors.inkPlaced,
                  fontWeight: FontWeight.w700,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _panel(GameColors colors, Widget child) => DecoratedBox(
    decoration: BoxDecoration(
      color: colors.cellAlt,
      border: Border.all(color: colors.boardLine),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Padding(padding: const EdgeInsets.all(10), child: child),
  );
}
