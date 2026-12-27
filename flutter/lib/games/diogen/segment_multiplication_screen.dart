import 'package:flutter/material.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import 'boards.dart' show SegmentDigit;
import 'robot_calculator.dart' show sevenSegments;
import 'segment_multiplication.dart';

String _label(String ru, String en) => L.locale == 'ru' ? ru : en;

class SegmentMultiplicationScreen extends StatefulWidget {
  const SegmentMultiplicationScreen({super.key});

  static String get title => _label('Умножение', 'Multiplication');

  static void open(BuildContext context) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const SegmentMultiplicationScreen()),
    );
  }

  @override
  State<SegmentMultiplicationScreen> createState() =>
      _SegmentMultiplicationScreenState();
}

class _SegmentMultiplicationScreenState
    extends State<SegmentMultiplicationScreen> {
  var _stage = 0;
  var _active = (0, 0);
  bool? _checked;

  SegmentMultiplication get _board => SegmentMultiplication.puzzles[_stage];

  List<List<int?>> _blank() => [
    for (final row in _board.clues) List<int?>.filled(row.length, null),
  ];

  late var _digits = _blank();

  void _edit(int? digit) {
    final (row, col) = _active;
    setState(() {
      _digits[row][col] = digit;
      _checked = null;
      if (digit == null) return;
      if (col + 1 < _digits[row].length) {
        _active = (row, col + 1);
      } else if (row + 1 < _digits.length) {
        _active = (row + 1, 0);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final board = _board;
    final check = _checked;
    final theme = Theme.of(context);
    return GameShell(
      title: SegmentMultiplicationScreen.title,
      allowPause: false,
      onBack: () => Navigator.of(context).pop(),
      field: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 8,
            children: [
              for (final (index, stage)
                  in SegmentMultiplication.puzzles.indexed)
                ChoiceChip(
                  key: ValueKey('segment-times-stage-$index'),
                  label: Text(
                    '${stage.clues[0].length}×${stage.clues[1].length}',
                  ),
                  selected: index == _stage,
                  onSelected: (selected) {
                    if (!selected) return;
                    setState(() {
                      _stage = index;
                      _digits = _blank();
                      _active = (0, 0);
                      _checked = null;
                    });
                  },
                ),
            ],
          ),
          Text(
            _label(
              'Восстанови цифры в умножении столбиком. Видимые сегменты должны остаться. Проверь каждое частичное произведение и общий результат.',
              'Restore the digits in the long multiplication. Keep every visible segment and match each partial product and the final result.',
            ),
          ),
          const SizedBox(height: 8),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: 38.0 * board.clues.last.length + 24,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final (row, line) in board.clues.indexed) ...[
                        if (row == 2 || row == board.clues.length - 1)
                          SizedBox(
                            width: 38.0 * board.clues.last.length + 24,
                            child: const Divider(),
                          ),
                        Padding(
                          padding: EdgeInsets.only(
                            right:
                                38.0 *
                                (row >= 2 && row < board.clues.length - 1
                                    ? row - 2
                                    : 0),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (row == 1)
                                const SizedBox(width: 24, child: Text('×')),
                              for (var col = 0; col < line.length; col++)
                                _cell(board, theme, row, col),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          Wrap(
            spacing: 5,
            runSpacing: 4,
            children: [
              for (var digit = 0; digit <= 9; digit++)
                OutlinedButton(
                  key: ValueKey('segment-times-digit-$digit'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    padding: const EdgeInsets.all(7),
                  ),
                  onPressed: () => _edit(digit),
                  child: Text('$digit'),
                ),
              IconButton(
                tooltip: _label('Стереть цифру', 'Clear digit'),
                onPressed: () => _edit(null),
                icon: const Icon(Icons.backspace_outlined),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FilledButton(
            key: const Key('segment-times-check'),
            onPressed:
                _digits.every((row) => row.every((digit) => digit != null))
                ? () => setState(() => _checked = board.solves(_digits))
                : null,
            child: Text(_label('Проверить', 'Check')),
          ),
          if (check != null)
            Semantics(
              liveRegion: true,
              child: Text(
                check
                    ? _label(
                        'Умножение восстановлено',
                        'Multiplication restored',
                      )
                    : _label(
                        'Проверь сегменты и произведения',
                        'Check the segments and products',
                      ),
                key: ValueKey(
                  check ? 'segment-times-solved' : 'segment-times-improve',
                ),
                style: theme.textTheme.titleMedium,
              ),
            ),
        ],
      ),
    );
  }

  Widget _cell(SegmentMultiplication board, ThemeData theme, int row, int col) {
    final digit = _digits[row][col];
    final active = _active == (row, col);
    final clue = board.clues[row][col];
    final matches = digit == null || board.fits(row, col, digit);
    final colors = theme.colorScheme;
    return Semantics(
      selected: active,
      label: _label(
        'Строка ${row + 1}, цифра ${col + 1}',
        'Row ${row + 1}, digit ${col + 1}',
      ),
      child: Material(
        color: active ? colors.primaryContainer : colors.surface,
        shape: RoundedRectangleBorder(
          side: BorderSide(
            color: active ? colors.primary : colors.outlineVariant,
          ),
          borderRadius: BorderRadius.circular(6),
        ),
        child: InkWell(
          key: ValueKey('segment-times-cell-$row-$col'),
          onTap: () => setState(() => _active = (row, col)),
          child: SizedBox(
            width: 38,
            height: 58,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SegmentDigit(
                  digit != null && matches ? sevenSegments[digit] : clue,
                ),
                Text(
                  digit?.toString() ?? '·',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: matches ? colors.onSurface : colors.error,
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
