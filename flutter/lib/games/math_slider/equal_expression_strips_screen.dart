import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../diogen/modal_course.dart';
import 'equal_expression_strips.dart';
import '../diogen/modal_routes.dart';
import '../diogen/modal_entry.dart';
import '../spatial_hub/native_lesson.dart';

String _symbol(String token) =>
    token.replaceAll('-', '−').replaceAll('*', '×').replaceAll('/', '÷');

class EqualExpressionStripsScreen extends StatefulWidget {
  const EqualExpressionStripsScreen({super.key});

  static String get title =>
      L.t('diogenUiMathSliderEqualExpressionStripsScreenEqualResults');

  static void open(BuildContext context) {
    openDiogenMode(context, 'equal_expression_strips');
  }

  @override
  State<EqualExpressionStripsScreen> createState() =>
      _EqualExpressionStripsScreenState();
}

class _EqualExpressionStripsScreenState
    extends State<EqualExpressionStripsScreen>
    with DiogenModalCourse<EqualExpressionStripsScreen> {
  @override
  String get courseId => 'equal_expression_strips';

  @override
  int get courseLevelCount => EqualExpressionStrips.boards.length;

  @override
  bool get courseBoardSolved =>
      _bands.length == EqualExpressionStrips.boards[_stage].maximum &&
      EqualExpressionStrips.boards[_stage].commonResult(
            _bands,
            _replacements,
          ) !=
          null;

  @override
  void resetCourseBoard(int index) {
    _stage = index;
    _replacements.clear();
    _bands.clear();
    _start = null;
    _operator = '+';
  }

  var _stage = 0;
  String? _operator = '+';
  int? _start;
  final _replacements = <int, String>{};
  final _bands = <List<int>>[];

  void _tap(EqualExpressionStrips board, int cell) {
    editCourseBoard(() {
      if (_operator case final sign?) {
        if (sign.isEmpty) {
          _replacements.remove(cell);
        } else {
          _replacements[cell] = sign;
        }
        return;
      }
      if (_start == null) {
        _start = cell;
        return;
      }
      final strip = board.band(_start!, cell);
      _start = null;
      if (strip == null || _bands.any((band) => band.any(strip.contains))) {
        return;
      }
      _bands.add(strip);
    });
  }

  @override
  Widget build(BuildContext context) {
    final board = EqualExpressionStrips.boards[_stage];
    final result = board.commonResult(_bands, _replacements);
    final solved = _bands.length == board.maximum && result != null;
    final theme = Theme.of(context);
    final game = GameShell(
      title: EqualExpressionStripsScreen.title,
      hud: [courseLevelHud],
      levelMap: courseReady && coursePersonal,
      playLevel: courseReady && coursePersonal ? pickCourseLevel : null,
      toolbar: courseResult(context),
      pauseActions: [
        PauseAction(
          label: L.t('restart'),
          icon: Icons.refresh,
          onPressed: restartCourse,
        ),
      ],
      onBack: () => Navigator.of(context).pop(),
      field: (context, _) => CenteredGameField.list(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            children: [
              for (final sign in EqualExpressionStrips.operators)
                ChoiceChip(
                  key: ValueKey('equal-strips-symbol-$sign'),
                  label: Text(_symbol(sign)),
                  selected: _operator == sign,
                  onSelected: (_) => setState(() {
                    _operator = sign;
                    _start = null;
                  }),
                ),
              ChoiceChip(
                label: Text(
                  L.t('diogenUiMathSliderEqualExpressionStripsScreenDigit'),
                ),
                selected: _operator == '',
                onSelected: (_) => setState(() {
                  _operator = '';
                  _start = null;
                }),
              ),
              ChoiceChip(
                key: const Key('equal-strips-select'),
                label: Text(
                  L.t('diogenUiMathSliderEqualExpressionStripsScreenStrip'),
                ),
                selected: _operator == null,
                onSelected: (_) => setState(() {
                  _operator = null;
                  _start = null;
                }),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 390),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: GridView.count(
                  crossAxisCount: board.size,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 3,
                  mainAxisSpacing: 3,
                  children: [
                    for (var cell = 0; cell < board.digits.length; cell++)
                      _cell(cell, board, theme),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text(
              solved
                  ? L.t(
                      'diogenUiMathSliderEqualExpressionStripsScreenMaximumStripsFound',
                    )
                  : result != null || _bands.isEmpty
                  ? '${L.t('diogenUiMathSliderEqualExpressionStripsScreenStrips')} ${_bands.length}/${board.maximum}'
                  : L.t(
                      'diogenUiMathSliderEqualExpressionStripsScreenCheckTheExpressionsAndTheir',
                    ),
              key: ValueKey(
                solved ? 'equal-strips-solved' : 'equal-strips-status',
              ),
              style: theme.textTheme.titleMedium,
            ),
          ),
          if (result != null)
            Text(
              '${L.t('diogenUiMathSliderEqualExpressionStripsScreenCommonResult')}: $result',
            ),
          for (final (index, strip) in _bands.indexed)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(
                '${index + 1}. ${_symbol(board.expression(strip, _replacements))}',
              ),
              trailing: IconButton(
                tooltip: L.t(
                  'diogenUiMathSliderEqualExpressionStripsScreenRemoveStrip',
                ),
                onPressed: () => setState(() => _bands.removeAt(index)),
                icon: const Icon(Icons.close),
              ),
            ),
        ],
      ),
    );
    return courseShell(
      context,
      game,
      teaching: DiogenModeTeaching(
        preview: _fitEqualStrips(
          _EqualStripsField(
            board: board,
            bands: _bands,
            replacements: _replacements,
          ),
        ),
        lesson: equalExpressionStripsLesson,
      ),
    );
  }

  Widget _cell(int index, EqualExpressionStrips board, ThemeData theme) {
    final band = _bands.indexWhere((strip) => strip.contains(index));
    final selected = _start == index;
    final colors = GamePlaySurface.boardOf(context);
    return OutlinedButton(
      key: ValueKey('equal-strips-cell-$index'),
      style: OutlinedButton.styleFrom(
        backgroundColor: selected
            ? colors.selected
            : band >= 0
            ? Color.lerp(
                colors.cell,
                [colors.link, colors.correct, colors.highlight][band % 3],
                .28,
              )!
            : colors.cell,
        foregroundColor: selected ? colors.onStrong : colors.onCell,
        padding: const EdgeInsets.all(3),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
        side: BorderSide(
          color: selected ? colors.selected : colors.boardLine,
          width: selected ? 2 : 1,
        ),
      ),
      onPressed: () => _tap(board, index),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _symbol(_replacements[index] ?? board.digits[index]),
              style: theme.textTheme.titleLarge,
            ),
            if (band >= 0)
              Text('${band + 1}', style: theme.textTheme.labelSmall),
          ],
        ),
      ),
    );
  }
}

Widget _fitEqualStrips(Widget field) => FittedBox(
  fit: BoxFit.scaleDown,
  child: SizedBox(width: 280, child: field),
);

NativeSpatialLesson equalExpressionStripsLesson() {
  final board = EqualExpressionStrips.boards.first;
  return NativeSpatialLesson([
    (
      explanation: L.t('diogenTeachEqualFirst'),
      field: (_, _) => _fitEqualStrips(
        _EqualStripsField(
          board: board,
          bands: const [
            [0, 1, 2],
          ],
          replacements: const {1: '+'},
        ),
      ),
    ),
    (
      explanation: L.t('diogenTeachEqualSecond'),
      field: (_, _) => _fitEqualStrips(
        _EqualStripsField(
          board: board,
          bands: const [
            [0, 1, 2],
            [3, 4, 5],
          ],
          replacements: const {1: '+', 4: '-'},
        ),
      ),
    ),
  ]);
}

class _EqualStripsField extends StatelessWidget {
  const _EqualStripsField({
    required this.board,
    required this.bands,
    required this.replacements,
  });
  final EqualExpressionStrips board;
  final List<List<int>> bands;
  final Map<int, String> replacements;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = GamePlaySurface.boardOf(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 390),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: GridView.count(
            crossAxisCount: board.size,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 3,
            mainAxisSpacing: 3,
            children: [
              for (var cell = 0; cell < board.digits.length; cell++)
                _cell(cell, theme, colors),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cell(int index, ThemeData theme, GameColors colors) {
    final band = bands.indexWhere((strip) => strip.contains(index));
    final symbol = _symbol(replacements[index] ?? board.digits[index]);
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: band >= 0 ? colors.highlight : colors.cell,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(symbol, style: theme.textTheme.titleLarge),
    );
  }
}
