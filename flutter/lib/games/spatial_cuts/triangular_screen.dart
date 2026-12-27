import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';
import 'triangular_cuts.dart';

const arithmeticCutsRoute = '/games/spatial-triangle-cuts';
const similarCutsRoute = '/games/spatial-similar-cuts';
const arithmeticCutsLevelKey = 'spatial_triangle_cuts';
const similarCutsLevelKey = 'spatial_similar_cuts';

class TriangleCutScreen extends StatefulWidget {
  const TriangleCutScreen({super.key, required this.state, required this.mode});
  final SharedState state;
  final TriangleCutMode mode;

  @override
  State<TriangleCutScreen> createState() => _TriangleCutScreenState();
}

class _TriangleCutScreenState extends State<TriangleCutScreen> {
  bool get _arithmetic => widget.mode == TriangleCutMode.areas;
  List<TriangleCutBoard> get _boards =>
      _arithmetic ? arithmeticTriangleBoards : similarTriangleBoards;
  late final _ladder = LevelLadder(
    gameId: _arithmetic ? arithmeticCutsLevelKey : similarCutsLevelKey,
    store: SharedLevelStore(widget.state),
    maxLevel: _boards.length,
  );
  final _history = <Set<StraightCut>>[];
  Set<StraightCut> _cuts = {};
  int? _index;
  int _direction = 0;
  int? _preview;
  bool _won = false;
  bool _wrong = false;
  bool _settled = false;
  TriangleCutBoard get _board => _boards[_index!];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await _ladder.load();
    if (mounted) _start(_ladder.level - 1);
  }

  void _start(int index) {
    LessonUsed.reset();
    _ladder.startIndependentAttempt();
    setState(() {
      _index = index;
      _direction = 0;
      _preview = null;
      _history.clear();
      _cuts = {};
      _won = false;
      _wrong = false;
      _settled = false;
    });
  }

  void _place(int position) {
    setState(() {
      _history.add(_cuts);
      final selected = (_direction, position);
      final next = {..._cuts};
      if (!next.remove(selected)) {
        if (_arithmetic) next.removeWhere((cut) => cut.$1 == _direction);
        next.add(selected);
      }
      _cuts = next;
      _preview = null;
      _wrong = false;
    });
  }

  Future<void> _check() async {
    if (_won) return;
    setState(() {
      _won = triangularCutsSolved(widget.mode, _board, _cuts);
      _wrong = !_won;
    });
    if (!_won) return;
    await _ladder.win(stars: 3);
    if (mounted) setState(() => _settled = true);
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _index != null,
    rule: _arithmetic
        ? L.t('spatialArithmeticCutsRules')
        : L.t('spatialSimilarCutsRules'),
    prepare: (level) => _start(level - 1),
    nativeLesson: () => _triangleLesson(widget.mode),
    game: _game(context),
  );

  GameShell _game(BuildContext context) {
    final index = _index;
    return GameShell(
      title: _arithmetic
          ? L.t('spatialArithmeticCuts')
          : L.t('spatialSimilarCuts'),
      levelMap: SpatialCourse.personal,
      playLevel: SpatialCourse.personal
          ? (n) => SpatialCourse.play(
              context,
              _ladder,
              n,
              (level) => _start(level - 1),
            )
          : null,
      field: (context, height) {
        if (index == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final board = _board;
        final positions = [
          for (final (dir, pos) in triangleCutOptions(board))
            if (dir == _direction) pos,
        ]..sort();
        final parts = triangleCutRegions(board, _cuts);
        final areas = parts.map((p) => p.length).toList()..sort();
        return LayoutBuilder(
          builder: (context, constraints) {
            final unit = math.max(
              0.0,
              math.min(
                (constraints.maxWidth - 12) / (board.width + board.height / 2),
                (height - 225) / (board.height * .866),
              ),
            );
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _arithmetic
                          ? L.t('spatialArithmeticCutsRules')
                          : L.t('spatialSimilarCutsRules'),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    _TriangleField(
                      unit: unit,
                      board: board,
                      parts: parts,
                      cuts: _cuts,
                      preview: _preview == null
                          ? null
                          : (_direction, _preview!),
                    ),
                    Wrap(
                      spacing: 6,
                      alignment: WrapAlignment.center,
                      children: [
                        for (final (dir, label) in ['—', '╲', '╱'].indexed)
                          ChoiceChip(
                            key: ValueKey('tri-cut-axis-$dir'),
                            label: Text(label),
                            selected: _direction == dir,
                            onSelected: _won
                                ? null
                                : (_) => setState(() {
                                    _direction = dir;
                                    _preview = null;
                                  }),
                          ),
                      ],
                    ),
                    Wrap(
                      spacing: 3,
                      alignment: WrapAlignment.center,
                      children: [
                        for (final pos in positions)
                          FilterChip(
                            key: ValueKey('tri-cut-pos-$pos'),
                            label: Text('$pos'),
                            selected:
                                _cuts.contains((_direction, pos)) ||
                                _preview == pos,
                            onSelected: _won
                                ? null
                                : (_) => setState(() => _preview = pos),
                          ),
                      ],
                    ),
                    if (_preview != null && !_won)
                      OutlinedButton(
                        key: const ValueKey('tri-cut-apply'),
                        onPressed: () => _place(_preview!),
                        child: Text(
                          _cuts.contains((_direction, _preview!))
                              ? L.t('spatialRemoveCut')
                              : L.t('spatialApplyCut'),
                        ),
                      ),
                    Text('${L.t('spatialCutAreas')} ${areas.join(' · ')}'),
                    Text('${L.t('level')} ${index + 1}/${_boards.length}'),
                    if (_wrong) Text(L.t('spatialCutCheckFailed')),
                    if (!_won)
                      FilledButton(
                        key: const ValueKey('tri-cut-check'),
                        onPressed: _check,
                        child: Text(L.t('spatialPuzzleCheck')),
                      ),
                    if (_settled)
                      TextButton(
                        onPressed: () => _start(
                          index == _boards.length - 1 ? index : index + 1,
                        ),
                        child: Text(
                          L.t(
                            index == _boards.length - 1 ? 'retry' : 'nextLabel',
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
      auxRow: index == null
          ? null
          : AuxBar(
              children: [
                AuxAction(
                  icon: Icons.undo,
                  label: L.t('btn_undo'),
                  onPressed: _won || _history.isEmpty
                      ? null
                      : () => setState(() {
                          _cuts = _history.removeLast();
                          _preview = null;
                          _wrong = false;
                        }),
                ),
                AuxAction(
                  icon: Icons.refresh,
                  label: L.t('restart'),
                  onPressed: _won && !_settled ? null : () => _start(index),
                ),
              ],
            ),
    );
  }
}

NativeSpatialLesson _triangleLesson(TriangleCutMode mode) {
  const arithmetic = (
    width: 3,
    height: 2,
    cells: {0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11},
  );
  const similar = (width: 2, height: 2, cells: {0, 1, 2, 3, 4});
  final board = mode == TriangleCutMode.areas ? arithmetic : similar;
  SpatialLessonFrame frame(
    String label,
    Set<StraightCut> cuts, {
    StraightCut? preview,
  }) {
    final regions = triangleCutRegions(board, cuts);
    final areas = regions.map((r) => r.length).toList()..sort();
    return (
      explanation: label,
      field: (_, side) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _TriangleField(
              unit: math.min(
                (side - 16) / (board.width + board.height / 2),
                (side - 64) / (board.height * .866),
              ),
              board: board,
              parts: regions,
              cuts: cuts,
              preview: preview,
            ),
            const SizedBox(height: 12),
            Text('${L.t('spatialCutAreas')} ${areas.join(' · ')}'),
          ],
        ),
      ),
    );
  }

  return NativeSpatialLesson(switch (mode) {
    TriangleCutMode.areas => [
      frame(L.t('spatialTriangleLessonEqual'), {(0, 1)}),
      frame(L.t('spatialTriangleLessonDiagonal'), {(2, 2)}),
    ],
    TriangleCutMode.similar => [
      frame(L.t('spatialSimilarLessonPreview'), {}, preview: (2, 2)),
      frame(L.t('spatialSimilarLessonCompare'), {(2, 2)}),
    ],
  });
}

class _TriangleField extends StatelessWidget {
  const _TriangleField({
    required this.unit,
    required this.board,
    required this.parts,
    required this.cuts,
    this.preview,
  });

  final double unit;
  final TriangleCutBoard board;
  final List<Set<int>> parts;
  final Set<StraightCut> cuts;
  final StraightCut? preview;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: unit * (board.width + board.height / 2),
    height: unit * board.height * .866,
    child: CustomPaint(
      painter: _TriangleMesh(
        board,
        parts,
        cuts,
        preview,
        Theme.of(context).colorScheme,
      ),
    ),
  );
}

class _TriangleMesh extends CustomPainter {
  const _TriangleMesh(
    this.board,
    this.parts,
    this.cuts,
    this.preview,
    this.theme,
  );
  final TriangleCutBoard board;
  final List<Set<int>> parts;
  final Set<StraightCut> cuts;
  final StraightCut? preview;
  final ColorScheme theme;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / (board.width + board.height / 2);
    Offset point(LatticePoint p) =>
        Offset((p.$1 + p.$2 / 2) * unit, p.$2 * .866 * unit);
    final colors = [
      theme.primaryContainer,
      theme.secondaryContainer,
      theme.tertiaryContainer,
      theme.errorContainer,
    ];
    final surface = Paint();
    final grid = Paint()
      ..color = theme.outline
      ..strokeWidth = .8;
    final heavy = Paint()
      ..color = theme.onSurface
      ..strokeWidth = 2.5;
    final faint = Paint()
      ..color = theme.tertiary
      ..strokeWidth = 3;
    for (final (i, part) in parts.indexed) {
      surface.color = colors[i % colors.length];
      for (final cell in part) {
        final points = triangleVertices(board, cell).map(point).toList();
        canvas.drawPath(Path()..addPolygon(points, true), surface);
      }
    }
    for (final cell in board.cells) {
      for (final (a, b) in triangleEdges(board, cell)) {
        bool along(StraightCut cut) =>
            latticeAxis(cut.$1, a) == cut.$2 &&
            latticeAxis(cut.$1, b) == cut.$2;
        final paint = preview != null && along(preview!)
            ? faint
            : cuts.any(along)
            ? heavy
            : grid;
        canvas.drawLine(point(a), point(b), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_TriangleMesh old) =>
      old.board != board ||
      old.parts != parts ||
      old.cuts != cuts ||
      old.preview != preview ||
      old.theme != theme;
}
