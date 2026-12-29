import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_rules.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../diogen/board_completion.dart';
import '../spatial_hub/course.dart';
import '../spatial_hub/hex_playfield.dart';
import '../spatial_hub/native_lesson.dart';

const hexArrowsRoute = '/games/spatial-hex-arrows';
const hexArrowsLevelKey = 'spatial_hex_arrows';

typedef HexArrowBoard = ({int width, int height, int minimum, String start});

const hexArrowBoards = <HexArrowBoard>[
  (width: 3, height: 3, minimum: 1, start: '544444445'),
  (width: 4, height: 3, minimum: 1, start: '554454445445'),
  (width: 4, height: 3, minimum: 2, start: '544044303305'),
  (width: 4, height: 3, minimum: 3, start: '555425040015'),
  (width: 4, height: 3, minimum: 4, start: '555405531425'),
  (width: 4, height: 4, minimum: 1, start: '5555554454445445'),
  (width: 4, height: 4, minimum: 2, start: '5555544044303305'),
  (width: 4, height: 4, minimum: 3, start: '5555544132103205'),
  (width: 4, height: 4, minimum: 4, start: '5555555425043015'),
  (width: 4, height: 4, minimum: 5, start: '5555555555312405'),
];

const _directions = [(1, 0), (0, 1), (-1, 1), (-1, 0), (0, -1), (1, -1)];

List<int>? arrowRing(HexArrowBoard board, int pivot) {
  if (pivot < 0 || pivot >= board.width * board.height) return null;
  final x = pivot % board.width;
  final y = pivot ~/ board.width;
  final ring = <int>[];
  for (final (dx, dy) in _directions) {
    final nx = x + dx, ny = y + dy;
    if (nx < 0 || ny < 0 || nx >= board.width || ny >= board.height) {
      return null;
    }
    ring.add(ny * board.width + nx);
  }
  return ring;
}

String? rotateHexArrows(
  HexArrowBoard board,
  String arrows,
  int pivot,
  int turns,
) {
  final ring = arrowRing(board, pivot);
  if (ring == null || turns < 1 || turns > 5) return null;
  final next = arrows.split('');
  String turn(int cell) => '${(int.parse(arrows[cell]) + turns) % 6}';
  next[pivot] = turn(pivot);
  for (var i = 0; i < ring.length; i++) {
    next[ring[(i + turns) % ring.length]] = turn(ring[i]);
  }
  return next.join();
}

bool hexArrowsAligned(String arrows) =>
    arrows.isNotEmpty &&
    arrows.codeUnits.every((arrow) => arrow == arrows.codeUnitAt(0));

class HexArrowsScreen extends StatefulWidget {
  const HexArrowsScreen({super.key, required this.state});
  final SharedState state;

  @override
  State<HexArrowsScreen> createState() => _HexArrowsScreenState();
}

class HexArrowsField extends StatelessWidget {
  const HexArrowsField({
    super.key,
    required this.board,
    required this.arrows,
    required this.unit,
    this.pivot,
    this.onPick,
  });
  final HexArrowBoard board;
  final String arrows;
  final double unit;
  final int? pivot;
  final ValueChanged<int>? onPick;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    final grid = SpatialHexGrid(board.width, board.height, unit);
    final selected = pivot == null ? const <int>[] : arrowRing(board, pivot!)!;
    return SizedBox(
      width: grid.size.width,
      height: grid.size.height,
      child: Stack(
        children: [
          for (var cell = 0; cell < arrows.length; cell++)
            Positioned.fromRect(
              rect: grid.at(cell),
              child: Semantics(
                selected: cell == pivot,
                label:
                    '${cell ~/ board.width + 1}, ${cell % board.width + 1} · ${int.parse(arrows[cell]) * 60}°',
                child: SpatialHexTile(
                  tapKey: ValueKey('hex-arrows-$cell'),
                  fill: cell == pivot
                      ? colors.selected
                      : selected.contains(cell)
                      ? Color.alphaBlend(
                          colors.highlight.withValues(alpha: .19),
                          colors.cell,
                        )
                      : arrowRing(board, cell) == null
                      ? colors.cellAlt
                      : colors.cell,
                  edge: cell == pivot
                      ? colors.selected
                      : selected.contains(cell)
                      ? colors.highlight
                      : colors.boardLine,
                  highlighted: selected.contains(cell) || cell == pivot,
                  onTap: onPick == null || arrowRing(board, cell) == null
                      ? null
                      : () => onPick!(cell),
                  child: Transform.rotate(
                    angle: int.parse(arrows[cell]) * math.pi / 3,
                    child: Icon(
                      Icons.arrow_forward_rounded,
                      size: unit * .45,
                      color: cell == pivot ? colors.onStrong : colors.onCell,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

NativeSpatialLesson _hexArrowLesson() {
  const board = (width: 3, height: 3, minimum: 1, start: '111111111');
  const center = 4;
  final initial = rotateHexArrows(board, board.start, center, 5)!;
  final restored = rotateHexArrows(board, initial, center, 1)!;
  SpatialLessonFrame frame(String explanation, String arrows) => (
    explanation: explanation,
    field: (_, side) => Center(
      child: HexArrowsField(
        board: board,
        arrows: arrows,
        unit: side / 4,
        pivot: center,
      ),
    ),
  );
  return NativeSpatialLesson([
    frame(L.t('spatialHexArrowsLessonRing'), initial),
    frame(L.t('spatialHexArrowsLessonRotate'), restored),
  ]);
}

class _HexArrowsScreenState extends State<HexArrowsScreen> {
  late final _ladder = LevelLadder(
    gameId: hexArrowsLevelKey,
    store: SharedLevelStore(widget.state),
    maxLevel: hexArrowBoards.length,
  );
  final _history = <String>[];
  int? _index;
  int? _pivot;
  late String _arrows;
  bool _settled = false;
  late final _completion = DiogenBoardCompletion(
    widget.state,
    _ladder,
    playVictorySound: true,
  );
  bool get _won => hexArrowsAligned(_arrows);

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

  void _start(int level) {
    LessonUsed.reset();
    _completion.reset();
    setState(() {
      _index = level;
      _arrows = hexArrowBoards[level].start;
      _history.clear();
      _pivot = null;
      _settled = false;
    });
  }

  Future<void> _turn(int count) async {
    final pivot = _pivot;
    if (pivot == null || _won) return;
    final next = rotateHexArrows(
      hexArrowBoards[_index!],
      _arrows,
      pivot,
      count,
    );
    if (next == null) return;
    setState(() {
      _history.add(_arrows);
      _arrows = next;
    });
    if (!_won) {
      _completion.editAccepted();
      return;
    }
    await _completion.saveInlineWin(
      stars: _history.length == hexArrowBoards[_index!].minimum ? 3 : 2,
    );
    if (mounted) setState(() => _settled = true);
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _index != null,
    rule: L.t('spatialHexArrowsRules'),
    prepare: (level) => _start(level - 1),
    game: _game(context),
    nativeLesson: _hexArrowLesson,
  );

  GameShell _game(BuildContext context) {
    final index = _index;
    final won = index != null && _won;
    return GameShell(
      title: L.t('spatialHexArrows'),
      onRules: () => showGameRules(
        context,
        title: L.t('spatialHexArrows'),
        ruleKey: 'spatialHexArrowsRules',
      ),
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
        final board = hexArrowBoards[index];
        final colors = GamePlaySurface.boardOf(context);
        return LayoutBuilder(
          builder: (context, constraints) {
            const rowSpacing = .87;
            final cols = board.width + (board.height - 1) / 2;
            final rows = 1 + (board.height - 1) * rowSpacing;
            final unit = math.max(
              0.0,
              math.min(
                (constraints.maxWidth - 8) / cols,
                (height - 172) / rows,
              ),
            );
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      L.t('spatialHexArrowsRules'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  const SizedBox(height: 6),
                  HexArrowsField(
                    board: board,
                    arrows: _arrows,
                    pivot: _pivot,
                    unit: unit,
                    onPick: won
                        ? null
                        : (cell) => setState(() => _pivot = cell),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    alignment: WrapAlignment.center,
                    children: [
                      for (var angle = 1; angle <= 5; angle++)
                        TextButton(
                          key: ValueKey('hex-arrows-turn-$angle'),
                          onPressed: won || _pivot == null
                              ? null
                              : () => _turn(angle),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                            foregroundColor: colors.selected,
                          ),
                          child: Text('${angle * 60}°'),
                        ),
                    ],
                  ),
                  Text(
                    '${L.t('level')} ${index + 1}/${hexArrowBoards.length} · '
                    '${L.t('trafficJamMoves')} ${_history.length}/${board.minimum}',
                  ),
                ],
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
                  onPressed: won || _history.isEmpty
                      ? null
                      : () => setState(() => _arrows = _history.removeLast()),
                ),
                AuxAction(
                  inPause: true,
                  icon: Icons.refresh,
                  label: L.t('restart'),
                  onPressed: won && !_settled ? null : () => _start(index),
                ),
              ],
            ),
    );
  }
}
