import 'package:flutter/material.dart';

import '../../../shell/aux_action.dart';
import '../../../shell/game_colors.dart';
import '../../../shell/game_play_surface.dart';
import '../../../shell/game_shell.dart';
import '../../../shell/l10n.dart';
import '../../diogen/modal_course.dart';
import '../domino_face.dart';
import 'model.dart';
import '../../diogen/modal_routes.dart';
import '../../diogen/modal_entry.dart';
import '../../spatial_hub/native_lesson.dart';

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
    final colors = GamePlaySurface.boardOf(context);
    final solved = _board.solved;
    final canTurn = _selected != null && !solved;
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
      auxRow: AuxBar(
        children: [
          AuxAction(
            key: const ValueKey('domino-balance-rotate'),
            icon: Icons.rotate_right,
            label: L.t('pentoRotate'),
            active: _vertical && canTurn,
            onPressed: canTurn
                ? () => setState(() {
                    _vertical = !_vertical;
                    _outside = false;
                  })
                : null,
          ),
          AuxAction(
            key: const ValueKey('domino-balance-flip'),
            icon: Icons.swap_horiz,
            label: L.t('diogenUiPuzzlesDominoBalanceSwapEnds'),
            active: _reverse && canTurn,
            onPressed: canTurn
                ? () => setState(() {
                    _reverse = !_reverse;
                    _outside = false;
                  })
                : null,
          ),
        ],
      ),
      onBack: () => Navigator.of(context).pop(),
      field: (context, _) => CenteredGameField.list(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        padding: const EdgeInsets.all(16),
        children: [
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
                                final continuesLeft =
                                    id != null &&
                                    column > 0 &&
                                    owners[cell - 1] == id;
                                final continuesUp =
                                    id != null &&
                                    row > 0 &&
                                    owners[cell - side] == id;
                                final edge = BorderSide(
                                  color: selected
                                      ? colors.selected
                                      : colors.boardLineStrong,
                                  width: selected ? 2 : 1,
                                );
                                return Material(
                                  color: id == null
                                      ? colors.cellAlt
                                      : selected
                                      ? Color.lerp(
                                          colors.cell,
                                          colors.selected,
                                          .27,
                                        )
                                      : id == _board.moved
                                      ? Color.lerp(
                                          colors.cell,
                                          colors.highlight,
                                          .33,
                                        )
                                      : colors.cell,
                                  child: InkWell(
                                    key: ValueKey('domino-balance-cell-$cell'),
                                    onTap: solved ? null : () => _tap(cell),
                                    child: AspectRatio(
                                      aspectRatio: 1,
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          border: id == null
                                              ? Border.all(
                                                  color: colors.boardLine,
                                                )
                                              : Border(
                                                  left: continuesLeft
                                                      ? BorderSide.none
                                                      : edge,
                                                  top: continuesUp
                                                      ? BorderSide.none
                                                      : edge,
                                                  right: continuesRight
                                                      ? BorderSide(
                                                          color:
                                                              colors.boardLine,
                                                        )
                                                      : edge,
                                                  bottom: continuesDown
                                                      ? BorderSide(
                                                          color:
                                                              colors.boardLine,
                                                        )
                                                      : edge,
                                                ),
                                        ),
                                        child: DominoFace(
                                          value: values[cell],
                                          colors: colors,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          _Total(
                            value: totals[row],
                            colors: colors,
                            solved: solved,
                          ),
                        ],
                      ),
                    TableRow(
                      children: [
                        for (var column = 0; column < side; column++)
                          _Total(
                            value: totals[side + column],
                            colors: colors,
                            solved: solved,
                          ),
                        const SizedBox(height: 40),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Text(
              solved
                  ? L.t('diogenUiPuzzlesDominoBalanceAllTotalsAreEqual')
                  : _outside
                  ? L.t('diogenUiPuzzlesDominoBalanceTheDominoExtendsPastThe')
                  : _selected == null
                  ? L.t('diogenUiPuzzlesDominoBalanceSelectADomino')
                  : L.t('diogenUiPuzzlesDominoBalanceSelectTheLeftOrTop'),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _outside ? colors.wrongInk : colors.onCell,
              ),
            ),
          ),
        ],
      ),
    );
    return courseShell(
      context,
      game,
      teaching: DiogenModeTeaching(
        preview: _fitBalance(_DominoBalanceField(board: _board)),
        lesson: dominoBalanceLesson,
      ),
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({
    required this.value,
    required this.colors,
    required this.solved,
  });
  final int value;
  final GameColors colors;
  final bool solved;

  @override
  Widget build(BuildContext context) => Center(
    child: Text(
      '$value',
      style: TextStyle(
        color: solved ? colors.correct : colors.onCell,
        fontSize: 19,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

Widget _fitBalance(Widget field) => FittedBox(
  fit: BoxFit.scaleDown,
  child: SizedBox(width: 320, child: field),
);

NativeSpatialLesson dominoBalanceLesson() {
  final before = DominoBalance();
  final after = DominoBalance()..relocate(4, 6, vertical: true);
  return NativeSpatialLesson([
    (
      explanation: L.t('diogenTeachBalanceChoose'),
      field: (_, _) =>
          _fitBalance(_DominoBalanceField(board: before, selectedId: 4)),
    ),
    (
      explanation: L.t('diogenTeachBalanceCompare'),
      field: (_, _) =>
          _fitBalance(_DominoBalanceField(board: after, selectedId: 4)),
    ),
  ]);
}

class _DominoBalanceField extends StatelessWidget {
  const _DominoBalanceField({required this.board, this.selectedId});
  final DominoBalance board;
  final int? selectedId;

  @override
  Widget build(BuildContext context) {
    final totals = board.lineTotals;
    final owners = board.owners;
    final values = board.visible;
    final colors = GamePlaySurface.boardOf(context);
    const side = DominoBalance.side;
    return Directionality(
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
                          final selected = id != null && id == selectedId;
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
                                ? colors.highlight
                                : id != null && id == board.moved
                                ? colors.cellAlt
                                : colors.cellAlt,
                            child: InkWell(
                              child: Container(
                                height: 48,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  border: Border(
                                    right: BorderSide(
                                      color: continuesRight
                                          ? Colors.transparent
                                          : colors.boardLineStrong,
                                    ),
                                    bottom: BorderSide(
                                      color: continuesDown
                                          ? Colors.transparent
                                          : colors.boardLineStrong,
                                    ),
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(6),
                                  child: DominoFace(
                                    value: values[cell],
                                    colors: colors,
                                  ),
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
    );
  }
}
