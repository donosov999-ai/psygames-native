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
    final theme = Theme.of(context).colorScheme;
    final selected = pivot == null ? const <int>[] : arrowRing(board, pivot!)!;
    return SizedBox(
      width: (board.width + (board.height - 1) / 2) * unit,
      height: (1 + (board.height - 1) * .87) * unit,
      child: Stack(
        children: [
          for (var cell = 0; cell < arrows.length; cell++)
            Positioned(
              left: (cell % board.width + cell ~/ board.width / 2) * unit,
              top: (cell ~/ board.width) * .87 * unit,
              width: unit,
              height: unit,
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: ClipPath(
                  clipper: const _HexTileClip(),
                  child: Material(
                    color: cell == pivot
                        ? theme.primary
                        : selected.contains(cell)
                        ? theme.primaryContainer
                        : arrowRing(board, cell) == null
                        ? theme.surfaceContainerHighest
                        : theme.secondaryContainer,
                    child: InkWell(
                      key: ValueKey('hex-arrows-$cell'),
                      onTap: onPick == null || arrowRing(board, cell) == null
                          ? null
                          : () => onPick!(cell),
                      child: Center(
                        child: Transform.rotate(
                          angle: int.parse(arrows[cell]) * math.pi / 3,
                          child: Icon(
                            Icons.arrow_forward_rounded,
                            size: unit * .41,
                            color: cell == pivot
                                ? theme.onPrimary
                                : theme.onSurface,
                          ),
                        ),
                      ),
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
  bool get _won => hexArrowsAligned(_arrows);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await _ladder.load();
    if (mounted) _start(_ladder.level - 1);
  }

  void _start(int level) {
    LessonUsed.reset();
    _ladder.startIndependentAttempt();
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
    if (!_won) return;
    await _ladder.win(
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
        final board = hexArrowBoards[index];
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
                          ),
                          child: Text('${angle * 60}°'),
                        ),
                    ],
                  ),
                  Text(
                    '${L.t('level')} ${index + 1}/${hexArrowBoards.length} · '
                    '${L.t('navigatorHexMoves')} ${_history.length}/${board.minimum}',
                  ),
                  if (_settled)
                    TextButton(
                      onPressed: () => _start(
                        index == hexArrowBoards.length - 1 ? index : index + 1,
                      ),
                      child: Text(
                        L.t(
                          index == hexArrowBoards.length - 1
                              ? 'retry'
                              : 'nextLabel',
                        ),
                      ),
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
                  icon: Icons.refresh,
                  label: L.t('restart'),
                  onPressed: won && !_settled ? null : () => _start(index),
                ),
              ],
            ),
    );
  }
}

class _HexTileClip extends CustomClipper<Path> {
  const _HexTileClip();

  @override
  Path getClip(Size size) => Path()
    ..moveTo(size.width / 2, 0)
    ..lineTo(size.width, size.height / 4)
    ..lineTo(size.width, size.height * 3 / 4)
    ..lineTo(size.width / 2, size.height)
    ..lineTo(0, size.height * 3 / 4)
    ..lineTo(0, size.height / 4)
    ..close();

  @override
  bool shouldReclip(_HexTileClip oldClipper) => false;
}
