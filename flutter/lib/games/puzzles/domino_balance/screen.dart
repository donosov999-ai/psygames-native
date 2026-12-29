import 'package:flutter/material.dart';

import '../../../shell/game_shell.dart';
import '../../../shell/l10n.dart';
import '../../diogen/modal_course.dart';
import 'model.dart';
import '../../diogen/modal_routes.dart';

class DominoBalanceScreen extends StatefulWidget {
  const DominoBalanceScreen({super.key});

  static String get title => L.t('diogenUiPuzzlesDominoBalanceDominoBalance');

  static void open(BuildContext context) {
    openDiogenMode(context, 'domino_balance');
  }

  @override
  State<DominoBalanceScreen> createState() => _DominoBalanceScreenState();
}

class _DominoBalanceScreenState extends State<DominoBalanceScreen>
    with DiogenModalCourse<DominoBalanceScreen> {
  @override
  String get courseId => 'domino_balance';

  @override
  int get courseLevelCount => 2;

  @override
  bool get courseBoardSolved => _board.solved;

  @override
  void resetCourseBoard(int index) {
    _transpose = index != 0;
    _board = DominoBalance(transpose: _transpose);
    _selected = null;
    _vertical = _reverse = _outside = false;
  }

  var _board = DominoBalance();
  var _transpose = false;
  int? _selected;
  var _vertical = false;
  var _reverse = false;
  var _outside = false;

  void _tap(int cell) {
    if (_board.solved) return;
    if (_selected == null) {
      final index = _board.moved ?? _board.owners[cell];
      if (index == null) return;
      final domino = _board.original(index);
      setState(() {
        _selected = index;
        _vertical = domino.end - domino.start == DominoBalance.side;
        _reverse = false;
        _outside = false;
      });
      return;
    }
    editCourseBoard(() {
      _outside = !_board.relocate(
        _selected!,
        cell,
        vertical: _vertical,
        reverse: _reverse,
      );
      if (!_outside) _selected = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final totals = _board.lineTotals;
    final owners = _board.owners;
    final values = _board.visible;
    final colors = Theme.of(context).colorScheme;
    const side = DominoBalance.side;
    final game = GameShell(
      hud: [courseLevelHud],
      title: DominoBalanceScreen.title,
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
        crossAxisAlignment: CrossAxisAlignment.stretch,
        padding: const EdgeInsets.all(16),
        children: [
          Text(L.t('diogenUiPuzzlesDominoBalanceMoveOneDominoSoAll')),
          Text(
            _selected == null
                ? (L.t('diogenUiPuzzlesDominoBalanceSelectADomino'))
                : (L.t('diogenUiPuzzlesDominoBalanceSelectTheLeftOrTop')),
          ),
          if (_outside)
            Text(L.t('diogenUiPuzzlesDominoBalanceTheDominoExtendsPastThe')),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Table(
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  children: [
                    for (var row = 0; row < side; row++)
                      TableRow(
                        children: [
                          for (var column = 0; column < side; column++)
                            Builder(
                              builder: (context) {
                                final cell = row * side + column;
                                final id = owners[cell];
                                final selected = id != null && id == _selected;
                                final continuesRight =
                                    id != null &&
                                    column < side - 1 &&
                                    owners[cell + 1] == id;
                                final continuesDown =
                                    id != null &&
                                    row < side - 1 &&
                                    owners[cell + side] == id;
                                return Material(
                                  color: selected
                                      ? colors.primaryContainer
                                      : id != null && id == _board.moved
                                      ? colors.tertiaryContainer
                                      : colors.surfaceContainerHighest,
                                  child: InkWell(
                                    onTap: () => _tap(cell),
                                    child: Container(
                                      height: 48,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        border: Border(
                                          right: BorderSide(
                                            color: continuesRight
                                                ? Colors.transparent
                                                : colors.outline,
                                          ),
                                          bottom: BorderSide(
                                            color: continuesDown
                                                ? Colors.transparent
                                                : colors.outline,
                                          ),
                                        ),
                                      ),
                                      child: Text(
                                        values[cell]?.toString() ?? '·',
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          Center(child: Text('${totals[row]}')),
                        ],
                      ),
                    TableRow(
                      children: [
                        for (var column = 0; column < side; column++)
                          Center(child: Text('${totals[side + column]}')),
                        const SizedBox(height: 40),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton(
                onPressed: _selected == null
                    ? null
                    : () => setState(() => _vertical = !_vertical),
                child: Text(
                  _vertical
                      ? (L.t('diogenUiPuzzlesDominoBalanceVertical'))
                      : (L.t('diogenUiPuzzlesDominoBalanceHorizontal')),
                ),
              ),
              OutlinedButton(
                onPressed: _selected == null
                    ? null
                    : () => setState(() => _reverse = !_reverse),
                child: Text(L.t('diogenUiPuzzlesDominoBalanceSwapEnds')),
              ),
            ],
          ),
          if (_board.solved)
            Text(L.t('diogenUiPuzzlesDominoBalanceAllTotalsAreEqual')),
        ],
      ),
    );
    return courseShell(context, game);
  }
}
