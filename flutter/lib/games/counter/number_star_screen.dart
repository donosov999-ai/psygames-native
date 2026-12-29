import 'package:flutter/material.dart';

import '../../shell/game_play_surface.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../sudoku/keypad.dart';
import '../diogen/modal_course.dart';
import 'number_star.dart';
import '../diogen/modal_routes.dart';
import '../diogen/modal_entry.dart';
import '../spatial_hub/native_lesson.dart';

class NumberStarScreen extends StatefulWidget {
  const NumberStarScreen({super.key});

  static String get title => L.t('diogenUiCounterNumberStarScreenNumberStar');

  static void open(BuildContext context) {
    openDiogenMode(context, 'number_star');
  }

  @override
  State<NumberStarScreen> createState() => _NumberStarScreenState();
}

class _NumberStarScreenState extends State<NumberStarScreen>
    with DiogenModalCourse<NumberStarScreen> {
  @override
  String get courseId => 'number_star';

  @override
  int get courseLevelCount => NumberStar.boardCount;

  @override
  bool get courseBoardSolved => _board.solved;

  @override
  void resetCourseBoard(int index) {
    _index = index;
    _reset();
  }

  var _index = 0;
  late var _board = NumberStar.board(_index);
  int? _selected;
  int? _pending;
  int? _wrongCell;
  int? _inspectedLine;

  void _reset() {
    _board = NumberStar.board(_index);
    _selected = null;
    _pending = null;
    _wrongCell = null;
    _inspectedLine = null;
  }

  bool _canPut(int cell, int number) =>
      number >= 1 &&
      number <= NumberStar.cellCount &&
      (!_board.isUsed(number) || _board.valueAt(cell) == number);

  bool _wouldSolve(int cell, int number) {
    if (!_canPut(cell, number)) return false;
    return NumberStar.lines.indexed.every((line) {
      var sum = 0;
      for (final i in line.$2) {
        final value = i == cell ? number : _board.valueAt(i);
        if (value == null) return false;
        sum += value;
      }
      return sum == _board.targets[line.$1];
    });
  }

  void _commitNumber(int cell, int? number) {
    if (number != null && !_canPut(cell, number)) {
      setState(() {
        _pending = null;
        _wrongCell = cell;
      });
      return;
    }
    editCourseBoard(() {
      _pending = null;
      _wrongCell = null;
      _board.put(cell, number);
    });
  }

  void _selectNumberCell(int cell) {
    if (_selected case final previous?) {
      if (_pending case final draft?) _commitNumber(previous, draft);
    }
    if (!_board.solved && !_board.given.containsKey(cell)) {
      setState(() => _selected = cell);
    }
  }

  void _typeDigit(int digit) {
    final cell = _selected;
    if (cell == null) return;
    if (_pending case final prefix?) {
      _commitNumber(cell, prefix * 10 + digit);
      return;
    }
    if (digit == 1 &&
        !_wouldSolve(cell, 1) &&
        [10, 11, 12].any((number) => _canPut(cell, number))) {
      setState(() {
        _pending = 1;
        _wrongCell = null;
      });
    } else {
      _commitNumber(cell, digit);
    }
  }

  static const _position = [
    (2, 0, false),
    (0, 1, true),
    (1, 1, false),
    (2, 1, true),
    (3, 1, false),
    (4, 1, true),
    (0, 2, false),
    (1, 2, true),
    (2, 2, false),
    (3, 2, true),
    (4, 2, false),
    (2, 3, true),
  ];

  Widget _renderStar(BuildContext context, double width) {
    const left = 50.0;
    final step = (width - left - 6) / 6;
    final height = step * 1.7320508076;
    final colors = GamePlaySurface.boardOf(context);
    final textTheme = Theme.of(context).textTheme;
    final inspected = _inspectedLine;
    final solved = _board.solved;

    return Directionality(
      textDirection: TextDirection.ltr,
      child: SizedBox(
        width: width,
        height: 4 * height + 52,
        child: Stack(
          children: [
            for (final (index, (x, y, down)) in _position.indexed)
              Positioned(
                left: left + x * step,
                top: y * height,
                width: 2 * step,
                height: height,
                child: Builder(
                  builder: (context) {
                    final value = _selected == index && _pending != null
                        ? _pending
                        : _board.valueAt(index);
                    final fixed = _board.given.containsKey(index);
                    final highlighted =
                        inspected != null &&
                        NumberStar.lines[inspected].contains(index);
                    final selected = _selected == index;
                    return ClipPath(
                      clipper: _Triangle(down),
                      child: Semantics(
                        label: L.f('diogenUiCounterNumberStarScreenCell', {
                          'v0': '${index + 1}',
                        }),
                        selected: selected,
                        readOnly: fixed,
                        child: Material(
                          color: _wrongCell == index
                              ? colors.wrongFill
                              : selected
                              ? Color.lerp(colors.cell, colors.selected, .38)
                              : highlighted
                              ? Color.lerp(colors.cell, colors.highlight, .40)
                              : fixed
                              ? colors.cellAlt
                              : colors.cell,
                          child: InkWell(
                            key: ValueKey('number-star-cell-$index'),
                            onTap: solved || fixed
                                ? null
                                : () => _selectNumberCell(index),
                            child: CustomPaint(
                              foregroundPainter: _TriangleBorder(
                                _Triangle(down),
                                selected
                                    ? colors.selected
                                    : colors.boardLineStrong,
                                selected ? 3 : 1,
                              ),
                              child: Align(
                                alignment: Alignment(0, down ? -0.33 : 0.33),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    value?.toString() ?? '·',
                                    style: textTheme.titleMedium?.copyWith(
                                      color: colors.onCell,
                                      fontWeight: fixed
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            for (final (index, (x, top, arrow)) in [
              (0.0, height * 1.5 - 22, '→'),
              (0.0, height * 2.5 - 22, '→'),
              (left, 3 * height + 4, '↗'),
              (left + 1.55 * step, 4 * height + 4, '↗'),
              (left + 4.45 * step - 48, 4 * height + 4, '↖'),
              (width - 48, 3 * height + 4, '↖'),
            ].indexed)
              Positioned(
                left: x,
                top: top,
                width: 48,
                height: 44,
                child: Semantics(
                  selected: inspected == index,
                  label: L.f('diogenUiCounterNumberStarScreenLineTotal', {
                    'v0': '${index + 1}',
                    'v1': '${_board.targets[index]}',
                  }),
                  child: Tooltip(
                    message: L.t(
                      'diogenUiCounterNumberStarScreenHighlightLine',
                    ),
                    child: TextButton(
                      key: ValueKey('number-star-line-$index'),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        foregroundColor: colors.onCell,
                        backgroundColor: inspected == index
                            ? Color.lerp(colors.cell, colors.highlight, .35)
                            : _board.lineCorrect(index)
                            ? Color.lerp(colors.cell, colors.correct, .35)
                            : _board.lineTotal(index) != null
                            ? colors.wrongFill
                            : null,
                      ),
                      onPressed: () => setState(() {
                        _inspectedLine = inspected == index ? null : index;
                      }),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('$arrow ${_board.targets[index]}'),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    final inspected = _inspectedLine;
    final solved = _board.solved;
    final inspectedValues = inspected == null
        ? null
        : [
            for (final cell in NumberStar.lines[inspected])
              _board.valueAt(cell)?.toString() ?? '·',
          ].join(' + ');
    final textTheme = Theme.of(context).textTheme;
    final game = GameShell(
      hud: [courseLevelHud],
      title: NumberStarScreen.title,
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
        padding: const EdgeInsets.all(12),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 370),
              child: LayoutBuilder(
                builder: (context, constraints) =>
                    _renderStar(context, constraints.maxWidth),
              ),
            ),
          ),
          if (inspected != null)
            Text(
              '$inspectedValues = ${_board.targets[inspected]}',
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.center,
            ),
          if (!solved)
            SudokuKeys(
              values: sudokuDecimalDigits,
              digitKey: sudokuDigitKeys('number-star'),
              enabled: selected != null,
              onDigit: _typeDigit,
              onErase: () {
                if (_pending != null) {
                  setState(() => _pending = null);
                } else if (selected != null) {
                  _commitNumber(selected, null);
                }
              },
              onPaint: (_) {},
            ),
          if (solved)
            Semantics(
              liveRegion: true,
              child: Text(
                L.t('diogenUiCounterNumberStarScreenAllTotalsAreCorrect'),
                key: const Key('number-star-solved'),
                style: textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
    return courseShell(
      context,
      game,
      teaching: DiogenModeTeaching(
        preview: _starPreview(_board),
        lesson: numberStarLesson,
      ),
    );
  }
}

class _Triangle extends CustomClipper<Path> {
  const _Triangle(this.down);

  final bool down;

  @override
  Path getClip(Size size) {
    final base = down ? 0.0 : size.height;
    final apex = down ? size.height : 0.0;
    return Path()
      ..moveTo(0, base)
      ..lineTo(size.width / 2, apex)
      ..lineTo(size.width, base)
      ..close();
  }

  @override
  bool shouldReclip(_Triangle oldClipper) => down != oldClipper.down;
}

class _TriangleBorder extends CustomPainter {
  const _TriangleBorder(this.clip, this.color, this.width);

  final _Triangle clip;
  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      clip.getClip(size),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width,
    );
  }

  @override
  bool shouldRepaint(_TriangleBorder oldDelegate) =>
      clip.down != oldDelegate.clip.down ||
      color != oldDelegate.color ||
      width != oldDelegate.width;
}

Widget _starPreview(NumberStar board, {int? selected, int? inspected}) =>
    Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: 310,
          child: Builder(
            builder: (context) => _renderStar(
              context,
              310,
              board: board,
              selected: selected,
              inspected: inspected,
            ),
          ),
        ),
      ),
    );

NativeSpatialLesson numberStarLesson() {
  final before = NumberStar.board(0)..put(4, 1);
  final after = NumberStar.board(0)
    ..put(4, 1)
    ..put(5, 7);
  const args = {'goal': '21', 'sum': '14', 'digit': '7'};
  return NativeSpatialLesson([
    (
      explanation: L.f('diogenTeachGroupRead', args),
      field: (_, _) => _starPreview(before, selected: 5, inspected: 0),
    ),
    (
      explanation: L.f('diogenTeachGroupFill', args),
      field: (_, _) => _starPreview(after, selected: 5, inspected: 0),
    ),
  ]);
}

const _starPosition = [
  (2, 0, false),
  (0, 1, true),
  (1, 1, false),
  (2, 1, true),
  (3, 1, false),
  (4, 1, true),
  (0, 2, false),
  (1, 2, true),
  (2, 2, false),
  (3, 2, true),
  (4, 2, false),
  (2, 3, true),
];

Widget _renderStar(
  BuildContext context,
  double width, {
  required NumberStar board,
  int? selected,
  int? pending,
  int? inspected,
  int? wrongCell,
  ValueChanged<int>? onCell,
  ValueChanged<int>? onLine,
}) {
  const left = 50.0;
  final step = (width - left - 6) / 6;
  final height = step * 1.7320508076;
  final colors = GamePlaySurface.boardOf(context);
  final textTheme = Theme.of(context).textTheme;
  final solved = board.solved;

  return Directionality(
    textDirection: TextDirection.ltr,
    child: SizedBox(
      width: width,
      height: 4 * height + 52,
      child: Stack(
        children: [
          for (final (index, (x, y, down)) in _starPosition.indexed)
            Positioned(
              left: left + x * step,
              top: y * height,
              width: 2 * step,
              height: height,
              child: Builder(
                builder: (context) {
                  final value = selected == index && pending != null
                      ? pending
                      : board.valueAt(index);
                  final fixed = board.given.containsKey(index);
                  final highlighted =
                      inspected != null &&
                      NumberStar.lines[inspected].contains(index);
                  final isSelected = selected == index;
                  return ClipPath(
                    clipper: _TeachingTriangle(down),
                    child: Semantics(
                      label: L.f('diogenUiCounterNumberStarScreenCell', {
                        'v0': '${index + 1}',
                      }),
                      selected: isSelected,
                      readOnly: fixed,
                      child: Material(
                        color: wrongCell == index
                            ? colors.wrongFill
                            : isSelected
                            ? colors.highlight
                            : highlighted
                            ? colors.cellAlt
                            : fixed
                            ? colors.cellAlt
                            : colors.cell,
                        child: InkWell(
                          key: ValueKey('number-star-cell-$index'),
                          onTap: solved || fixed || onCell == null
                              ? null
                              : () => onCell(index),
                          child: CustomPaint(
                            foregroundPainter: _TeachingTriangleBorder(
                              _TeachingTriangle(down),
                              isSelected
                                  ? colors.selected
                                  : colors.boardLineStrong,
                              isSelected ? 3 : 1,
                            ),
                            child: Align(
                              alignment: Alignment(0, down ? -0.33 : 0.33),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  value?.toString() ?? '·',
                                  style: textTheme.titleMedium?.copyWith(
                                    fontWeight: fixed
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          for (final (index, (x, top, arrow)) in [
            (0.0, height * 1.5 - 22, '→'),
            (0.0, height * 2.5 - 22, '→'),
            (left, 3 * height + 4, '↗'),
            (left + 1.55 * step, 4 * height + 4, '↗'),
            (left + 4.45 * step - 48, 4 * height + 4, '↖'),
            (width - 48, 3 * height + 4, '↖'),
          ].indexed)
            Positioned(
              left: x,
              top: top,
              width: 48,
              height: 44,
              child: Semantics(
                selected: inspected == index,
                label: L.f('diogenUiCounterNumberStarScreenLineTotal', {
                  'v0': '${index + 1}',
                  'v1': '${board.targets[index]}',
                }),
                child: onLine == null
                    ? DecoratedBox(
                        decoration: BoxDecoration(
                          color: inspected == index ? colors.cellAlt : null,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Center(
                          child: Text('$arrow ${board.targets[index]}'),
                        ),
                      )
                    : Tooltip(
                        message: L.t(
                          'diogenUiCounterNumberStarScreenHighlightLine',
                        ),
                        child: TextButton(
                          key: ValueKey('number-star-line-$index'),
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            foregroundColor: colors.onCell,
                            backgroundColor: inspected == index
                                ? colors.cellAlt
                                : board.lineCorrect(index)
                                ? colors.highlight
                                : board.lineTotal(index) != null
                                ? colors.wrongFill
                                : null,
                          ),
                          onPressed: () => onLine(index),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('$arrow ${board.targets[index]}'),
                          ),
                        ),
                      ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _TeachingTriangle extends CustomClipper<Path> {
  const _TeachingTriangle(this.down);

  final bool down;

  @override
  Path getClip(Size size) {
    final base = down ? 0.0 : size.height;
    final apex = down ? size.height : 0.0;
    return Path()
      ..moveTo(0, base)
      ..lineTo(size.width / 2, apex)
      ..lineTo(size.width, base)
      ..close();
  }

  @override
  bool shouldReclip(_TeachingTriangle oldClipper) => down != oldClipper.down;
}

class _TeachingTriangleBorder extends CustomPainter {
  const _TeachingTriangleBorder(this.clip, this.color, this.width);

  final _TeachingTriangle clip;
  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      clip.getClip(size),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width,
    );
  }

  @override
  bool shouldRepaint(_TeachingTriangleBorder oldDelegate) =>
      clip.down != oldDelegate.clip.down ||
      color != oldDelegate.color ||
      width != oldDelegate.width;
}
