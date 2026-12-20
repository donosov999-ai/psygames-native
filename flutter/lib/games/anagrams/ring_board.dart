import 'dart:math';

import 'package:flutter/material.dart';

import 'board.dart';
import 'ring.dart';

/// Поле слово-квадрата: рамка 5×5 сверху, банк букв колесом снизу.
///
/// 🔴 УГЛОВЫЕ КЛЕТКИ ОБЩИЕ У ДВУХ СЛОВ, и это правило игры, а не рисунок:
/// поставил букву в одно слово — она встала и во второе. Поэтому клетка знает,
/// каким словам принадлежит, а не какому одному.
class RingBoard extends StatelessWidget {
  const RingBoard({
    super.key,
    required this.ring,
    required this.letters,
    required this.picked,
    required this.solved,
    required this.fieldHeight,
    required this.onPick,
    this.wrong = false,
    this.showDirections = false,
    this.translations = const {},
  });

  final Ring ring;

  /// Банк букв в показанном порядке.
  final List<String> letters;

  /// Индексы букв колеса в черновике.
  final List<int> picked;

  /// Уже отгаданные стороны: 'top' | 'right' | 'bottom' | 'left'.
  final Set<String> solved;

  final double fieldHeight;
  final ValueChanged<int> onPick;
  final bool wrong;
  final bool showDirections;
  final Map<String, String> translations;

  /// Какая буква стоит в клетке рамки, если её сторона уже отгадана.
  String? _letterAt(int r, int c) {
    final last = ring.length - 1;
    if (r == 0 && solved.contains('top')) return ring.tiles('top')[c];
    if (c == last && solved.contains('right')) return ring.tiles('right')[r];
    if (r == last && solved.contains('bottom')) return ring.tiles('bottom')[c];
    if (c == 0 && solved.contains('left')) return ring.tiles('left')[r];
    return null;
  }

  /// Клетка принадлежит рамке: внутренность квадрата в игре не участвует.
  bool _onFrame(int r, int c) =>
      r == 0 || c == 0 || r == ring.length - 1 || c == ring.length - 1;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const draftH = 26.0;
    const gaps = 16.0;
    final cluesH = translations.isEmpty ? 0.0 : 80.0;
    final frameH = (fieldHeight - cluesH) * 0.52;
    final wheelH = fieldHeight - cluesH - frameH - draftH - gaps;

    return LayoutBuilder(
      builder: (context, c) {
        final markers = showDirections ? 24.0 : 0.0;
        final cell = min(
          (frameH - markers * 2) / ring.length,
          (c.maxWidth - markers * 2) / ring.length,
        ).clamp(18.0, 64.0).toDouble();
        final side = letterWheelSide(min(wheelH, c.maxWidth), letters.length);
        return Column(
          children: [
            if (translations.isNotEmpty)
              SizedBox(
                height: cluesH,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: [
                      for (final (index, side) in Ring.sides.indexed)
                        Row(
                          children: [
                            Text('${index + 1}'),
                            Icon(switch (side) {
                              'top' => Icons.arrow_upward,
                              'right' => Icons.arrow_forward,
                              'bottom' => Icons.arrow_downward,
                              _ => Icons.arrow_back,
                            }, size: 16),
                            Expanded(
                              child: Text(
                                translations[ring.words[index]]!,
                                key: ValueKey('ring-translation-$side'),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            SizedBox(
              height: frameH,
              child: Center(
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Padding(
                        padding: EdgeInsets.all(markers),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var r = 0; r < ring.length; r++)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (var col = 0; col < ring.length; col++)
                                    _cell(context, r, col, cell),
                                ],
                              ),
                          ],
                        ),
                      ),
                      if (showDirections) ...[
                        Positioned(
                          top: 0,
                          child: _direction('top', horizontal: true),
                        ),
                        Positioned(right: 0, child: _direction('right')),
                        Positioned(
                          bottom: 0,
                          child: _direction('bottom', horizontal: true),
                        ),
                        Positioned(left: 0, child: _direction('left')),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: draftH,
              child: Text(
                [for (final i in picked) letters[i]].join(),
                key: const ValueKey('ring-draft'),
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2,
                  color: wrong ? scheme.error : scheme.onSurface,
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: wheelH,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: SizedBox(
                  width: side,
                  height: side,
                  child: LetterRing(
                    letters: letters,
                    picked: picked,
                    side: side,
                    onPick: onPick,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _direction(String side, {bool horizontal = false}) {
    final reversed = ring.reversedSides.contains(side);
    return Icon(
      horizontal
          ? (reversed ? Icons.arrow_back : Icons.arrow_forward)
          : (reversed ? Icons.arrow_upward : Icons.arrow_downward),
      key: ValueKey('ring-direction-$side'),
      size: 20,
    );
  }

  Widget _cell(BuildContext context, int r, int c, double size) {
    if (!_onFrame(r, c)) return SizedBox(width: size, height: size);
    final letter = _letterAt(r, c);
    const gap = 1.0; // размер ВМЕСТЕ с отступом, иначе ряд шире рамки
    return AnagramCell(
      key: ValueKey('ring-cell-$r-$c'),
      text: letter?.toUpperCase() ?? '',
      width: size - gap * 2,
      height: size - gap * 2,
      margin: const EdgeInsets.all(gap),
      filled: letter != null,
      fontSize: size * 0.5,
    );
  }
}
