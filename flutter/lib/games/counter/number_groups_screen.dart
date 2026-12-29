import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../sudoku/keypad.dart';
import '../diogen/modal_course.dart';
import 'number_groups.dart';
import '../diogen/modal_routes.dart';
import '../diogen/modal_entry.dart';
import '../spatial_hub/native_lesson.dart';

class NumberGroupsScreen extends StatefulWidget {
  const NumberGroupsScreen({super.key, required this.layout});

  final GroupLayout layout;

  static String title(GroupLayout layout) => switch (layout) {
    GroupLayout.hexagons => L.t(
      'diogenUiCounterNumberGroupsScreenNumbersAround',
    ),
    GroupLayout.polygons => L.t('diogenUiCounterNumberGroupsScreenPuzzlegram'),
  };

  static void open(BuildContext context, GroupLayout layout) {
    openDiogenMode(
      context,
      layout == GroupLayout.hexagons
          ? 'number_groups_hex'
          : 'number_groups_polygons',
    );
  }

  @override
  State<NumberGroupsScreen> createState() => _NumberGroupsScreenState();
}

class _NumberGroupsScreenState extends State<NumberGroupsScreen>
    with DiogenModalCourse<NumberGroupsScreen> {
  @override
  String get courseId => widget.layout == GroupLayout.hexagons
      ? 'number_groups_hex'
      : 'number_groups_polygons';

  @override
  int get courseLevelCount => NumberGroups.stages(widget.layout).length;

  @override
  bool get courseBoardSolved => _board.solves(_values);

  @override
  void resetCourseBoard(int index) {
    _stage = index;
    _values = _initialValues;
    _selected = null;
  }

  var _stage = 0;
  late var _values = _initialValues;
  int? _selected;

  NumberGroups get _board => NumberGroups.stages(widget.layout)[_stage];
  List<int?> get _initialValues => [
    for (var cell = 0; cell < _board.cells.length; cell++) _board.givens[cell],
  ];

  @override
  Widget build(BuildContext context) {
    final hex = widget.layout == GroupLayout.hexagons;
    final board = _board;
    final theme = Theme.of(context);
    final matches = [for (final group in board.groups) group.matches(_values)];
    final solved = board.solves(_values);
    final game = GameShell(
      hud: [courseLevelHud],
      title: NumberGroupsScreen.title(widget.layout),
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
          Text(
            hex
                ? L.t('diogenUiCounterNumberGroupsScreenFillTheWhiteCellsWith')
                : L.t(
                    'diogenUiCounterNumberGroupsScreenFillTheVerticesWithDigits',
                  ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final allPoints = [
                ...board.cells,
                for (final group in board.groups) ?group.center,
              ];
              final minX = allPoints.map((p) => p.x).reduce(math.min);
              final minY = allPoints.map((p) => p.y).reduce(math.min);
              final dx = allPoints.map((p) => p.x).reduce(math.max) - minX;
              final dy = allPoints.map((p) => p.y).reduce(math.max) - minY;
              final step = math.min(
                88.0,
                (constraints.maxWidth - 12) / (dx + 1.1),
              );
              final margin = step * 0.55;
              final width = dx * step + margin * 2;
              final height = dy * step + margin * 2;
              Offset place(BoardPoint point) => Offset(
                (point.x - minX) * step + margin,
                (point.y - minY) * step + margin,
              );
              final centers = board.cells.map(place).toList();
              final cluePoints = [
                for (final group in board.groups)
                  if (group.center case final center?)
                    place(center)
                  else
                    group.cells.fold(
                          Offset.zero,
                          (sum, index) => sum + centers[index],
                        ) /
                        group.cells.length.toDouble(),
              ];
              final tapSize = hex ? step * 0.92 : 48.0;
              return Align(
                child: SizedBox(
                  width: width,
                  height: height,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _GroupsPainter(
                            hex: hex,
                            centers: centers,
                            groups: board.groups,
                            clues: cluePoints,
                            step: step,
                            theme: theme.colorScheme,
                            matches: matches,
                            selected: _selected,
                          ),
                        ),
                      ),
                      for (final (index, center) in cluePoints.indexed)
                        _position(
                          center,
                          math.min(42, step * 0.80),
                          Center(
                            child: Semantics(
                              label: L.f(
                                'diogenUiCounterNumberGroupsScreenSum',
                                {'v0': '${board.groups[index].target}'},
                              ),
                              child: Text(
                                '${board.groups[index].target}',
                                style: theme.textTheme.labelLarge?.copyWith(
                                  fontWeight: matches[index]
                                      ? FontWeight.bold
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        ),
                      for (final (index, center) in centers.indexed)
                        _position(
                          center,
                          tapSize,
                          _cell(index, board, hex, theme),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          SudokuKeys(
            n: 9,
            enabled: _selected != null && !solved,
            digitKey: sudokuDigitKeys('groups'),
            onDigit: (d) => editCourseBoard(() => _values[_selected!] = d),
            onErase: () => editCourseBoard(() => _values[_selected!] = null),
            onPaint: (_) {},
          ),
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text(
              solved
                  ? L.t('diogenUiCounterNumberGroupsScreenAllSumsMatch')
                  : '${L.t('diogenUiCounterNumberGroupsScreenMatchingSums')} ${matches.where((match) => match).length}/${matches.length}',
              key: ValueKey(solved ? 'groups-solved' : 'groups-matches'),
            ),
          ),
        ],
      ),
    );
    return courseShell(
      context,
      game,
      teaching: DiogenModeTeaching(
        preview: _numberGroupsPreview(
          board,
          hex,
          List.unmodifiable(_values),
          _selected,
        ),
        lesson: () => numberGroupsLesson(widget.layout),
      ),
    );
  }

  Widget _position(Offset center, double size, Widget child) => Positioned(
    left: center.dx - size / 2,
    top: center.dy - size / 2,
    width: size,
    height: size,
    child: child,
  );

  Widget _cell(int index, NumberGroups board, bool hex, ThemeData theme) {
    final given = board.givens.containsKey(index);
    final selected = _selected == index;
    final colors = theme.colorScheme;
    return Semantics(
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey('groups-cell-$index'),
          customBorder: const CircleBorder(),
          onTap: given ? null : () => setState(() => _selected = index),
          child: Center(
            child: Container(
              alignment: Alignment.center,
              width: hex ? null : 42,
              height: hex ? null : 42,
              decoration: hex
                  ? null
                  : BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected
                          ? colors.primaryContainer
                          : colors.surfaceContainerHigh,
                      border: Border.all(
                        color: selected
                            ? colors.primary
                            : colors.outlineVariant,
                        width: selected ? 2 : 1,
                      ),
                    ),
              child: Text(
                _values[index]?.toString() ?? '·',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: given ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GroupsPainter extends CustomPainter {
  const _GroupsPainter({
    required this.hex,
    required this.centers,
    required this.groups,
    required this.clues,
    required this.step,
    required this.theme,
    required this.matches,
    required this.selected,
  });

  final bool hex;
  final List<Offset> centers;
  final List<NumberGroup> groups;
  final List<Offset> clues;
  final double step;
  final ColorScheme theme;
  final List<bool> matches;
  final int? selected;

  @override
  void paint(Canvas canvas, Size size) {
    if (hex) {
      for (final (index, center) in centers.indexed) {
        _paintHex(
          canvas,
          center,
          index == selected
              ? theme.primaryContainer
              : theme.surfaceContainerLow,
          index == selected ? theme.primary : theme.outlineVariant,
          index == selected ? 2 : 1,
        );
      }
      for (final (index, center) in clues.indexed) {
        _paintHex(
          canvas,
          center,
          theme.surfaceContainerHighest,
          matches[index] ? theme.primary : theme.outline,
          matches[index] ? 2 : 1,
        );
      }
      return;
    }
    for (final (index, group) in groups.indexed) {
      final path = Path()
        ..addPolygon([for (final cell in group.cells) centers[cell]], true);
      canvas.drawPath(
        path,
        Paint()
          ..color = matches[index]
              ? theme.primaryContainer
              : theme.surfaceContainerLow,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = theme.outline
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
  }

  void _paintHex(
    Canvas canvas,
    Offset center,
    Color fill,
    Color outline,
    double width,
  ) {
    final radius = step / math.sqrt(3) - 0.8;
    final vertices = [
      for (var edge = 0; edge < 6; edge++)
        center + Offset.fromDirection((30 + 60 * edge) * math.pi / 180, radius),
    ];
    final path = Path()..addPolygon(vertices, true);
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()
        ..color = outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = width,
    );
  }

  @override
  bool shouldRepaint(covariant _GroupsPainter oldDelegate) =>
      oldDelegate.selected != selected ||
      oldDelegate.matches != matches ||
      oldDelegate.groups != groups ||
      oldDelegate.step != step ||
      oldDelegate.theme != theme;
}

NativeSpatialLesson numberGroupsLesson(GroupLayout layout) {
  final hex = layout == GroupLayout.hexagons;
  final board = NumberGroups.stages(layout).first;
  final groupIndex = hex ? 1 : 0;
  final cell = hex ? 5 : 4;
  final digit = hex ? 2 : 6;
  final before = [
    for (var index = 0; index < board.cells.length; index++)
      !hex && index == 1 ? 5 : board.givens[index],
  ];
  final after = List<int?>.unmodifiable([...before]..[cell] = digit);
  final goal = board.groups[groupIndex].target;
  final sum = board.groups[groupIndex].cells.fold<int>(
    0,
    (total, index) => total + (before[index] ?? 0),
  );
  final args = {'goal': '$goal', 'sum': '$sum', 'digit': '$digit'};
  return NativeSpatialLesson([
    (
      explanation: L.f('diogenTeachGroupRead', args),
      field: (_, _) => _numberGroupsPreview(
        board,
        hex,
        List.unmodifiable(before),
        cell,
        groupIndex,
      ),
    ),
    (
      explanation: L.f('diogenTeachGroupFill', args),
      field: (_, _) =>
          _numberGroupsPreview(board, hex, after, cell, groupIndex),
    ),
  ]);
}

Widget _numberGroupsPreview(
  NumberGroups board,
  bool hex,
  List<int?> values,
  int? selected, [
  int? group,
]) => Center(
  child: FittedBox(
    fit: BoxFit.scaleDown,
    child: SizedBox(
      width: 300,
      child: _NumberGroupsField(
        board: board,
        hex: hex,
        values: values,
        selected: selected,
        focusedGroup: group,
      ),
    ),
  ),
);

class _NumberGroupsField extends StatelessWidget {
  const _NumberGroupsField({
    required this.board,
    required this.hex,
    required this.values,
    this.selected,
    this.focusedGroup,
  });

  final NumberGroups board;
  final bool hex;
  final List<int?> values;
  final int? selected;
  final int? focusedGroup;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = GamePlaySurface.boardOf(context);
    final matches = [for (final group in board.groups) group.matches(values)];
    return LayoutBuilder(
      builder: (context, constraints) {
        final allPoints = [
          ...board.cells,
          for (final group in board.groups) ?group.center,
        ];
        final minX = allPoints.map((p) => p.x).reduce(math.min);
        final minY = allPoints.map((p) => p.y).reduce(math.min);
        final dx = allPoints.map((p) => p.x).reduce(math.max) - minX;
        final dy = allPoints.map((p) => p.y).reduce(math.max) - minY;
        final step = math.min(88.0, (constraints.maxWidth - 12) / (dx + 1.1));
        final margin = step * 0.55;
        final width = dx * step + margin * 2;
        final height = dy * step + margin * 2;
        Offset place(BoardPoint point) => Offset(
          (point.x - minX) * step + margin,
          (point.y - minY) * step + margin,
        );
        final centers = board.cells.map(place).toList();
        final cluePoints = [
          for (final group in board.groups)
            if (group.center case final center?)
              place(center)
            else
              group.cells.fold(
                    Offset.zero,
                    (sum, index) => sum + centers[index],
                  ) /
                  group.cells.length.toDouble(),
        ];
        final tapSize = hex ? step * 0.92 : 48.0;
        return Align(
          child: SizedBox(
            width: width,
            height: height,
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _TeachingGroupsPainter(
                      hex: hex,
                      centers: centers,
                      groups: board.groups,
                      clues: cluePoints,
                      step: step,
                      theme: colors,
                      matches: matches,
                      selected: selected,
                      focusedGroup: focusedGroup,
                    ),
                  ),
                ),
                for (final (index, center) in cluePoints.indexed)
                  _position(
                    center,
                    math.min(42, step * 0.80),
                    Center(
                      child: Semantics(
                        label: L.f('diogenUiCounterNumberGroupsScreenSum', {
                          'v0': '${board.groups[index].target}',
                        }),
                        child: Text(
                          '${board.groups[index].target}',
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: matches[index]
                                ? FontWeight.bold
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),
                for (final (index, center) in centers.indexed)
                  _position(center, tapSize, _cell(index, theme, colors)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _position(Offset center, double size, Widget child) => Positioned(
    left: center.dx - size / 2,
    top: center.dy - size / 2,
    width: size,
    height: size,
    child: child,
  );

  Widget _cell(int index, ThemeData theme, GameColors colors) {
    final given = board.givens.containsKey(index);
    final selected = this.selected == index;
    return Semantics(
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey('groups-cell-$index'),
          customBorder: const CircleBorder(),
          child: Center(
            child: Container(
              alignment: Alignment.center,
              width: hex ? null : 42,
              height: hex ? null : 42,
              decoration: hex
                  ? null
                  : BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected ? colors.highlight : colors.cellAlt,
                      border: Border.all(
                        color: selected ? colors.selected : colors.boardLine,
                        width: selected ? 2 : 1,
                      ),
                    ),
              child: Text(
                values[index]?.toString() ?? '·',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: given ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TeachingGroupsPainter extends CustomPainter {
  const _TeachingGroupsPainter({
    required this.hex,
    required this.centers,
    required this.groups,
    required this.clues,
    required this.step,
    required this.theme,
    required this.matches,
    required this.selected,
    this.focusedGroup,
  });

  final bool hex;
  final List<Offset> centers;
  final List<NumberGroup> groups;
  final List<Offset> clues;
  final double step;
  final GameColors theme;
  final List<bool> matches;
  final int? selected;
  final int? focusedGroup;

  @override
  void paint(Canvas canvas, Size size) {
    if (hex) {
      for (final (index, center) in centers.indexed) {
        _paintHex(
          canvas,
          center,
          index == selected
              ? theme.highlight
              : (focusedGroup != null &&
                    groups[focusedGroup!].cells.contains(index))
              ? theme.cellAlt
              : theme.cell,
          index == selected ? theme.selected : theme.boardLine,
          index == selected ? 2 : 1,
        );
      }
      for (final (index, center) in clues.indexed) {
        _paintHex(
          canvas,
          center,
          theme.cellAlt,
          matches[index]
              ? theme.selected
              : (focusedGroup == index ? theme.link : theme.boardLineStrong),
          matches[index] ? 2 : 1,
        );
      }
      return;
    }
    for (final (index, group) in groups.indexed) {
      final path = Path()
        ..addPolygon([for (final cell in group.cells) centers[cell]], true);
      canvas.drawPath(
        path,
        Paint()
          ..color = matches[index]
              ? theme.highlight
              : focusedGroup == index
              ? theme.cellAlt
              : theme.cell,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = theme.boardLineStrong
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
  }

  void _paintHex(
    Canvas canvas,
    Offset center,
    Color fill,
    Color outline,
    double width,
  ) {
    final radius = step / math.sqrt(3) - 0.8;
    final vertices = [
      for (var edge = 0; edge < 6; edge++)
        center + Offset.fromDirection((30 + 60 * edge) * math.pi / 180, radius),
    ];
    final path = Path()..addPolygon(vertices, true);
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()
        ..color = outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = width,
    );
  }

  @override
  bool shouldRepaint(covariant _TeachingGroupsPainter oldDelegate) =>
      oldDelegate.selected != selected ||
      oldDelegate.focusedGroup != focusedGroup ||
      oldDelegate.matches != matches ||
      oldDelegate.groups != groups ||
      oldDelegate.step != step ||
      oldDelegate.theme != theme;
}
