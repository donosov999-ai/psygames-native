import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_rules.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/ui_kit/aurora_button.dart';
import '../diogen/board_completion.dart';
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';
import 'triangular_cuts.dart';
import 'cut_palette.dart';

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
  String get _title =>
      L.t(_arithmetic ? 'spatialArithmeticCuts' : 'spatialSimilarCuts');
  String get _ruleKey =>
      _arithmetic ? 'spatialArithmeticCutsRules' : 'spatialSimilarCutsRules';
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
  bool _settled = false;
  late final _completion = DiogenBoardCompletion(
    widget.state,
    _ladder,
    playVictorySound: true,
  );
  TriangleCutBoard get _board => _boards[_index!];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _completion.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    await _ladder.load();
    if (mounted) _start(_ladder.level - 1);
  }

  void _start(int index) {
    LessonUsed.reset();
    _completion.reset();
    setState(() {
      _index = index;
      _direction = 0;
      _preview = null;
      _history.clear();
      _cuts = {};
      _won = false;
      _settled = false;
    });
  }

  Future<void> _place(int position) async {
    if (_won) return;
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
      _won = triangularCutsSolved(widget.mode, _board, _cuts);
    });
    if (!_won) {
      _completion.editAccepted();
      return;
    }
    await _completion.saveInlineWin(stars: 3);
    if (mounted) setState(() => _settled = true);
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _index != null,
    rule: L.t(_ruleKey),
    prepare: (level) => _start(level - 1),
    nativeLesson: () => triangleCutLesson(widget.mode),
    game: _game(context),
  );

  GameShell _game(BuildContext context) {
    final index = _index;
    return GameShell(
      title: _title,
      onRules: () => showGameRules(context, title: _title, ruleKey: _ruleKey),
      levelMap: SpatialCourse.personal,
      playLevel: SpatialCourse.personal
          ? (n) => SpatialCourse.play(
              context,
              _ladder,
              n,
              (level) => _start(level - 1),
            )
          : null,
      toolbar: _settled
          ? _completion.inlineResult(
              context,
              playNext: () => _start(_ladder.level - 1),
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
        final colors = GamePlaySurface.boardOf(context);
        return LayoutBuilder(
          builder: (context, constraints) {
            final unit = math.max(
              0.0,
              math.min(
                (constraints.maxWidth - 12) / (board.width + board.height / 2),
                (height - 215) / (board.height * .866),
              ),
            );
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(L.t(_ruleKey), textAlign: TextAlign.center),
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
                        for (final (dir, angle) in [
                          0.0,
                          math.pi / 3,
                          -math.pi / 3,
                        ].indexed)
                          ChoiceChip(
                            key: ValueKey('tri-cut-axis-$dir'),
                            label: Transform.rotate(
                              angle: angle,
                              child: Icon(
                                Icons.horizontal_rule,
                                size: 22,
                                color: colors.onCell,
                                semanticLabel:
                                    '${(angle * 180 / math.pi).round()}°',
                              ),
                            ),
                            backgroundColor: colors.cell,
                            selectedColor: colors.cellAlt,
                            checkmarkColor: colors.selected,
                            side: BorderSide(
                              color: _direction == dir
                                  ? colors.selected
                                  : colors.boardLine,
                            ),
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
                            labelStyle: TextStyle(color: colors.onCell),
                            backgroundColor: colors.cell,
                            selectedColor: colors.cellAlt,
                            checkmarkColor: colors.highlight,
                            side: BorderSide(
                              color: _preview == pos
                                  ? colors.selected
                                  : colors.boardLine,
                              width: _preview == pos ? 2 : 1,
                            ),
                            selected: _cuts.contains((_direction, pos)),
                            onSelected: _won
                                ? null
                                : (_) => setState(() => _preview = pos),
                          ),
                      ],
                    ),
                    if (!_won)
                      SizedBox(
                        width: 216,
                        child: AuroraButton(
                          key: const ValueKey('tri-cut-apply'),
                          icon:
                              _preview != null &&
                                  _cuts.contains((_direction, _preview!))
                              ? Icons.remove_circle_outline
                              : Icons.content_cut,
                          primary: _preview != null,
                          compact: true,
                          wrapLabel: true,
                          onTap: _preview == null
                              ? null
                              : () => _place(_preview!),
                          label:
                              _preview != null &&
                                  _cuts.contains((_direction, _preview!))
                              ? L.t('spatialRemoveCut')
                              : L.t('spatialApplyCut'),
                        ),
                      ),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 6,
                      children: [
                        Text(L.t('spatialCutAreas')),
                        for (final area in areas)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: Text(
                              '$area',
                              style: TextStyle(
                                color: colors.onCell,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                    Text('${L.t('level')} ${index + 1}/${_boards.length}'),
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
                        }),
                ),
                AuxAction(
                  inPause: true,
                  icon: Icons.refresh,
                  label: L.t('restart'),
                  onPressed: _won && !_settled ? null : () => _start(index),
                ),
              ],
            ),
    );
  }
}

NativeSpatialLesson triangleCutLesson(TriangleCutMode mode) {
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
        GamePlaySurface.boardOf(context),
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
  final GameColors theme;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / (board.width + board.height / 2);
    Offset point(LatticePoint p) =>
        Offset((p.$1 + p.$2 / 2) * unit, p.$2 * .866 * unit);
    final surface = Paint();
    final grid = Paint()
      ..color = theme.boardLine
      ..strokeWidth = .9;
    final heavy = Paint()
      ..color = theme.highlight
      ..strokeWidth = 3.2;
    final boundary = Paint()
      ..color = theme.boardLineStrong
      ..strokeWidth = 1.8;
    final faint = Paint()
      ..color = theme.selected
      ..strokeWidth = 2.6;
    for (final (i, part) in parts.indexed) {
      surface.color = cutRegionFill(theme, i);
      for (final cell in part) {
        final points = triangleVertices(board, cell).map(point).toList();
        canvas.drawPath(Path()..addPolygon(points, true), surface);
      }
    }
    final edges = <(LatticePoint, LatticePoint), int>{};
    for (final cell in board.cells) {
      for (final (a, b) in triangleEdges(board, cell)) {
        final key = a.$1 < b.$1 || (a.$1 == b.$1 && a.$2 <= b.$2)
            ? (a, b)
            : (b, a);
        edges.update(key, (n) => n + 1, ifAbsent: () => 1);
      }
    }
    final solidCuts = <(Offset, Offset)>[];
    final previews = <(Offset, Offset)>[];
    for (final MapEntry(key: (a, b), value: count) in edges.entries) {
      bool along(StraightCut cut) =>
          latticeAxis(cut.$1, a) == cut.$2 && latticeAxis(cut.$1, b) == cut.$2;
      final (from, to) = (point(a), point(b));
      canvas.drawLine(from, to, count == 1 ? boundary : grid);
      if (count != 1 && cuts.any(along)) solidCuts.add((from, to));
      if (count != 1 && preview != null && along(preview!)) {
        previews.add((from, to));
      }
    }
    for (final (a, b) in solidCuts) {
      canvas.drawLine(a, b, heavy);
    }
    for (final (a, b) in previews) {
      for (var start = 0.0; start < 1; start += .25) {
        canvas.drawLine(
          Offset.lerp(a, b, start)!,
          Offset.lerp(a, b, start + .16)!,
          faint,
        );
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
