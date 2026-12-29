import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../diogen/modal_course.dart';
import 'optic_glasses.dart';
import '../diogen/modal_routes.dart';
import '../diogen/modal_entry.dart';
import '../spatial_hub/native_lesson.dart';

class OpticGlassesScreen extends StatefulWidget {
  const OpticGlassesScreen({super.key});

  static String get title =>
      L.t('diogenUiMathSliderOpticGlassesScreenOpticalGlasses');

  static void open(BuildContext context) {
    openDiogenMode(context, 'optic_glasses');
  }

  @override
  State<OpticGlassesScreen> createState() => _OpticGlassesScreenState();
}

class _OpticGlassesScreenState extends State<OpticGlassesScreen>
    with DiogenModalCourse<OpticGlassesScreen> {
  @override
  String get courseId => 'optic_glasses';

  @override
  int get courseLevelCount => OpticGlasses.boards.length;

  @override
  bool get courseBoardSolved => _board.solves(_labels, _pairs);

  @override
  void resetCourseBoard(int index) {
    _stage = index;
    _labels = _initialLabels;
    _pairs = {..._board.fixedPairs};
    _links = false;
    _selected = _activeRay = null;
  }

  var _stage = 0;
  var _links = false;
  int? _selected;
  int? _activeRay;

  OpticGlasses get _board => OpticGlasses.boards[_stage];
  late var _labels = _initialLabels;
  late var _pairs = {..._board.fixedPairs};

  List<String?> get _initialLabels => [
    for (var cell = 0; cell < _board.cells.length; cell++)
      _board.fixedLabels[cell],
  ];

  void _select(int cell) {
    editCourseBoard(() {
      if (!_links) {
        _selected = _board.fixedLabels.containsKey(cell) ? null : cell;
        return;
      }
      if (_selected == null) {
        _selected = cell;
        return;
      }
      final previous = _selected!;
      _selected = null;
      if (!_board.adjacent(previous, cell)) return;
      final pair = OpticGlasses.pair(previous, cell);
      if (_board.fixedPairs.contains(pair)) return;
      if (_pairs.remove(pair)) return;
      if (_pairs.any(
        (edge) =>
            edge.$1 == cell ||
            edge.$2 == cell ||
            edge.$1 == previous ||
            edge.$2 == previous,
      )) {
        return;
      }
      _pairs.add(pair);
    });
  }

  @override
  Widget build(BuildContext context) {
    final board = _board;
    final ray = _activeRay == null ? null : board.rays[_activeRay!];
    final rayValue = ray == null ? null : board.rayValue(ray, _labels);
    final solved = board.solves(_labels, _pairs);
    final theme = Theme.of(context);
    final game = GameShell(
      title: OpticGlassesScreen.title,
      hud: [courseLevelHud],
      onBack: () => Navigator.of(context).pop(),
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
      field: (context, availableHeight) => CenteredGameField.list(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        padding: const EdgeInsets.all(16),
        children: [
          if (board.power > 0)
            Text(
              '±${board.power}',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: Text(
                  L.t('diogenUiMathSliderOpticGlassesScreenStickers'),
                ),
                selected: !_links,
                onSelected: (_) => setState(() {
                  _links = false;
                  _selected = null;
                }),
              ),
              ChoiceChip(
                key: const Key('optics-connect'),
                label: Text(L.t('diogenUiMathSliderOpticGlassesScreenConnect')),
                selected: _links,
                onSelected: (_) => setState(() {
                  _links = true;
                  _selected = null;
                }),
              ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final radius = board.radius;
              final step = math.min(
                ((availableHeight - 222) / (radius * math.sqrt(3) + 1)).clamp(
                  36.0,
                  58.0,
                ),
                constraints.maxWidth / (radius * 2 + 1),
              );
              final height = step * (radius * math.sqrt(3) + 1);
              final positions = [
                for (final (q, r) in board.cells)
                  Offset(
                    (q + r / 2 + radius + .5) * step,
                    (r * math.sqrt(3) / 2 + radius * math.sqrt(3) / 2 + .5) *
                        step,
                  ),
              ];
              return Align(
                child: SizedBox(
                  width: step * (radius * 2 + 1),
                  height: height,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: _OpticLinks(
                            positions: positions,
                            pairs: _pairs.toSet(),
                            fixed: board.fixedPairs,
                            ray: ray,
                            colors: GamePlaySurface.boardOf(context),
                          ),
                        ),
                      ),
                      for (final (index, point) in positions.indexed)
                        Positioned(
                          left: point.dx - step * .46,
                          top: point.dy - step * .46,
                          width: step * .92,
                          height: step * .92,
                          child: _lens(
                            GamePlaySurface.boardOf(context),
                            index,
                            ray,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
          if (!_links)
            Wrap(
              spacing: 5,
              runSpacing: 4,
              children: [
                for (final token in [
                  '+',
                  '-',
                  for (var n = 1; n <= board.power; n++) '$n',
                  OpticGlasses.dark,
                ])
                  OutlinedButton(
                    key: ValueKey('optics-label-$token'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      padding: const EdgeInsets.all(6),
                    ),
                    onPressed: _selected == null
                        ? null
                        : () => editCourseBoard(
                            () => _labels[_selected!] = token,
                          ),
                    child: Text(
                      token == OpticGlasses.dark
                          ? L.t('theme_dark')
                          : token.replaceAll('-', '−'),
                    ),
                  ),
                IconButton(
                  tooltip: L.t(
                    'diogenUiMathSliderOpticGlassesScreenClearSticker',
                  ),
                  onPressed: _selected == null || _labels[_selected!] == null
                      ? null
                      : () => editCourseBoard(() => _labels[_selected!] = null),
                  icon: const Icon(Icons.backspace_outlined),
                ),
              ],
            ),
          Text(L.t('diogenUiMathSliderOpticGlassesScreenSelectAClueToSee')),
          Wrap(
            spacing: 5,
            children: [
              for (final (index, clue) in board.rays.indexed)
                ChoiceChip(
                  key: ValueKey('optics-ray-$index'),
                  label: Text('${_arrow(board, clue)} ${clue.total}'),
                  selected: _activeRay == index,
                  onSelected: (selected) =>
                      setState(() => _activeRay = selected ? index : null),
                ),
            ],
          ),
          if (ray != null)
            Text(
              '${L.t('diogenUiMathSliderOpticGlassesScreenExpression')} ${ray.cells.map((cell) => _labels[cell] ?? '·').where((v) => v != OpticGlasses.dark).join()}'
              '${rayValue == null ? '' : ' = $rayValue'}',
            ),
          if (solved)
            Semantics(
              liveRegion: true,
              child: Text(
                L.t('diogenUiMathSliderOpticGlassesScreenAllGlassesMatched'),
                key: const Key('optics-solved'),
                style: theme.textTheme.titleMedium,
              ),
            ),
        ],
      ),
    );
    return courseShell(
      context,
      game,
      rule: L.f('diogenUiMathSliderOpticGlassesScreenJoinAdjacentLensesASign', {
        'v0': '${board.power}',
      }),
      teaching: DiogenModeTeaching(
        preview: _fitOptics(
          _OpticField(board: board, pairs: _pairs, labels: _labels),
        ),
        lesson: opticGlassesLesson,
      ),
    );
  }

  String _arrow(OpticGlasses board, OpticRay ray) {
    final (q, r) = board.cells[ray.cells.first];
    final (endQ, endR) = board.cells[ray.cells.last];
    final right = 2 * (endQ - q) + endR - r > 0;
    if (endR == r) return right ? '→' : '←';
    return endR > r ? (right ? '↘' : '↙') : (right ? '↗' : '↖');
  }

  Widget _lens(GameColors colors, int index, OpticRay? ray) => _opticLens(
    colors,
    _board,
    index,
    _labels[index],
    _selected,
    ray,
    onTap: () => _select(index),
  );
}

Widget _opticLens(
  GameColors colors,
  OpticGlasses board,
  int index,
  String? token,
  int? active,
  OpticRay? ray, {
  VoidCallback? onTap,
}) {
  final dark = token == OpticGlasses.dark;
  final selected = active == index;
  final highlighted = ray?.cells.contains(index) ?? false;
  final fixed = board.fixedLabels.containsKey(index);
  final start = ray?.cells.first == index;
  final rim = selected
      ? colors.selected
      : highlighted
      ? colors.reward
      : colors.link;
  final lens = dark
      ? Color.lerp(colors.onCell, colors.inkPlaced, .36)!
      : Color.lerp(
          colors.cell,
          highlighted ? colors.reward : colors.link,
          highlighted ? .40 : .29,
        )!;
  final lensInk = dark ? colors.cell : colors.onCell;
  return Semantics(
    button: onTap != null,
    selected: selected,
    label: dark ? L.t('diogenUiMathSliderOpticGlassesScreenDarkLens') : null,
    child: Material(
      shape: CircleBorder(
        side: BorderSide(color: rim, width: start || selected ? 2.8 : 1.4),
      ),
      color: lens,
      child: InkWell(
        key: ValueKey('optics-cell-$index'),
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                center: const Alignment(-.50, -.50),
                colors: [
                  Color.lerp(lens, lensInk, dark ? .31 : 0)!,
                  lens,
                  Color.lerp(lens, colors.link, .24)!,
                ],
              ),
              border: Border.all(color: colors.cell.withValues(alpha: .55)),
            ),
            child: Center(
              child: dark
                  ? Icon(Icons.block_outlined, size: 17, color: lensInk)
                  : Text(
                      token?.replaceAll('-', '−') ?? '·',
                      style: TextStyle(
                        color: lensInk,
                        fontSize: 18,
                        fontWeight: fixed ? FontWeight.w900 : FontWeight.w700,
                      ),
                    ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _OpticLinks extends CustomPainter {
  const _OpticLinks({
    required this.positions,
    required this.pairs,
    required this.fixed,
    required this.ray,
    required this.colors,
  });

  final List<Offset> positions;
  final Set<LensPair> pairs;
  final Set<LensPair> fixed;
  final OpticRay? ray;
  final GameColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    if (ray case final active?) {
      final first = positions[active.cells.first];
      final last = positions[active.cells.last];
      canvas.drawLine(
        first,
        last,
        Paint()
          ..color = colors.reward.withValues(alpha: .35)
          ..strokeWidth = 9,
      );
      canvas.drawLine(
        first,
        last,
        Paint()
          ..color = colors.reward
          ..strokeWidth = 3,
      );
    }
    for (final (a, b) in pairs) {
      final frame = fixed.contains((a, b)) ? colors.onCell : colors.link;
      canvas.drawLine(
        positions[a],
        positions[b],
        Paint()
          ..color = frame
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawLine(
        positions[a] - const Offset(0, 1),
        positions[b] - const Offset(0, 1),
        Paint()
          ..color = colors.cell.withValues(alpha: .72)
          ..strokeWidth = 1.4,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _OpticLinks oldDelegate) =>
      oldDelegate.ray != ray ||
      oldDelegate.pairs != pairs ||
      oldDelegate.positions != positions ||
      oldDelegate.colors != colors;
}

Widget _fitOptics(Widget field) => FittedBox(
  fit: BoxFit.scaleDown,
  child: SizedBox(width: 340, child: field),
);

NativeSpatialLesson opticGlassesLesson() {
  final board = OpticGlasses.boards.first;
  final ray = board.rays.first;
  final before = List<String?>.generate(
    board.cells.length,
    (i) => board.fixedLabels[i],
  );
  final after = [...before]..[1] = '-';
  return NativeSpatialLesson([
    (
      explanation: L.t('diogenTeachOpticRay'),
      field: (_, _) => _fitOptics(
        _OpticField(
          board: board,
          pairs: board.fixedPairs,
          labels: before,
          active: 1,
          ray: ray,
        ),
      ),
    ),
    (
      explanation: L.t('diogenTeachOpticSubtract'),
      field: (_, _) => _fitOptics(
        _OpticField(
          board: board,
          pairs: board.fixedPairs,
          labels: after,
          active: 1,
          ray: ray,
        ),
      ),
    ),
  ]);
}

class _OpticField extends StatelessWidget {
  const _OpticField({
    required this.board,
    required this.pairs,
    required this.labels,
    this.active,
    this.ray,
  });
  final OpticGlasses board;
  final Set<LensPair> pairs;
  final List<String?> labels;
  final int? active;
  final OpticRay? ray;
  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final radius = board.radius;
        final step = math.min(58.0, constraints.maxWidth / (radius * 2 + 1));
        final height = step * (radius * math.sqrt(3) + 1);
        final positions = [
          for (final (q, r) in board.cells)
            Offset(
              (q + r / 2 + radius + .5) * step,
              (r * math.sqrt(3) / 2 + radius * math.sqrt(3) / 2 + .5) * step,
            ),
        ];
        return Align(
          child: SizedBox(
            width: step * (radius * 2 + 1),
            height: height,
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _OpticLinks(
                      positions: positions,
                      pairs: pairs,
                      fixed: board.fixedPairs,
                      ray: ray,
                      colors: colors,
                    ),
                  ),
                ),
                for (final (index, point) in positions.indexed)
                  Positioned(
                    left: point.dx - step * .46,
                    top: point.dy - step * .46,
                    width: step * .92,
                    height: step * .92,
                    child: _opticLens(
                      colors,
                      board,
                      index,
                      labels[index],
                      active,
                      ray,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
