import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import 'number_groups.dart';

String _label(String ru, String en) => L.locale == 'ru' ? ru : en;

class NumberGroupsScreen extends StatefulWidget {
  const NumberGroupsScreen({super.key, required this.layout});

  final GroupLayout layout;

  static String title(GroupLayout layout) => switch (layout) {
    GroupLayout.hexagons => _label('Числа вокруг', 'Numbers around'),
    GroupLayout.polygons => _label('Пазлограмма', 'Puzzlegram'),
  };

  static void open(BuildContext context, GroupLayout layout) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => NumberGroupsScreen(layout: layout)),
    );
  }

  @override
  State<NumberGroupsScreen> createState() => _NumberGroupsScreenState();
}

class _NumberGroupsScreenState extends State<NumberGroupsScreen> {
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
    return GameShell(
      title: NumberGroupsScreen.title(widget.layout),
      allowPause: false,
      onBack: () => Navigator.of(context).pop(),
      field: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 8,
            children: [
              for (
                var stage = 0;
                stage < NumberGroups.stages(widget.layout).length;
                stage++
              )
                ChoiceChip(
                  key: ValueKey('groups-stage-$stage'),
                  label: Text('${_label('Поле', 'Board')} ${stage + 1}'),
                  selected: stage == _stage,
                  onSelected: (selected) {
                    if (!selected) return;
                    setState(() {
                      _stage = stage;
                      _values = _initialValues;
                      _selected = null;
                    });
                  },
                ),
            ],
          ),
          Text(
            hex
                ? _label(
                    'Заполни белые соты цифрами 1–9. Шесть соседей каждой серой соты должны быть разными и давать указанную сумму.',
                    'Fill the white cells with digits from 1 to 9. The six neighbors of each gray cell must be distinct and add up to its clue.',
                  )
                : _label(
                    'Впиши цифры 1–9 в вершины. В каждом многоугольнике цифры должны быть разными и давать сумму в центре.',
                    'Fill the vertices with digits from 1 to 9. Within each polygon the digits must be distinct and add up to the central clue.',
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
                              label: _label(
                                'Сумма ${board.groups[index].target}',
                                'Sum ${board.groups[index].target}',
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
          Wrap(
            spacing: 5,
            runSpacing: 4,
            children: [
              for (var digit = 1; digit <= 9; digit++)
                OutlinedButton(
                  key: ValueKey('groups-digit-$digit'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(44, 44),
                    padding: const EdgeInsets.all(7),
                  ),
                  onPressed: _selected == null
                      ? null
                      : () => setState(() => _values[_selected!] = digit),
                  child: Text('$digit'),
                ),
              IconButton(
                tooltip: _label('Стереть цифру', 'Clear digit'),
                onPressed: _selected == null || _values[_selected!] == null
                    ? null
                    : () => setState(() => _values[_selected!] = null),
                icon: const Icon(Icons.backspace_outlined),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text(
              solved
                  ? _label('Все суммы сошлись', 'All sums match')
                  : '${_label('Верные суммы', 'Matching sums')} ${matches.where((match) => match).length}/${matches.length}',
              key: ValueKey(solved ? 'groups-solved' : 'groups-matches'),
            ),
          ),
        ],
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
