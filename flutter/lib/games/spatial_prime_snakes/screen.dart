import 'dart:async';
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
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';
import '../diogen/board_completion.dart';

const primeSnakesRoute = '/games/spatial-prime-snakes';
const primeSnakesKey = 'spatial_prime_snakes';
typedef PrimeSnakeBoard = ({int width, int height, List<int> clues});
const primeSnakeBoards = <PrimeSnakeBoard>[
  (width: 5, height: 2, clues: [4, 1, 2, 1, 1, 1, 2, 1, 2, 2, 1, 1, 1, 2]),
  (width: 5, height: 2, clues: [1, 1, 2, 1, 1, 1, 2, 1, 4, 2, 1, 1, 1, 2]),
  (width: 5, height: 2, clues: [2, 3, 1, 1, 2, 1, 2, 1, 2, 1, 1, 2, 1, 2]),
  (
    width: 6,
    height: 2,
    clues: [6, 1, 2, 1, 1, 1, 1, 1, 6, 5, 2, 1, 1, 1, 1, 1],
  ),
  (
    width: 6,
    height: 2,
    clues: [5, 6, 1, 1, 1, 1, 1, 2, 1, 6, 1, 1, 1, 1, 1, 2],
  ),
  (
    width: 5,
    height: 4,
    clues: [2, 3, 2, 5, 1, 3, 3, 2, 4, 3, 3, 2, 5, 3, 1, 3, 2, 4],
  ),
  (
    width: 5,
    height: 4,
    clues: [2, 4, 4, 5, 1, 1, 3, 2, 4, 3, 4, 1, 5, 2, 2, 3, 2, 4],
  ),
  (
    width: 5,
    height: 4,
    clues: [5, 2, 2, 4, 4, 2, 1, 2, 4, 5, 2, 2, 4, 4, 2, 2, 2, 4],
  ),
  (
    width: 6,
    height: 3,
    clues: [6, 1, 6, 3, 2, 2, 2, 2, 2, 6, 3, 6, 3, 2, 2, 2, 2, 2],
  ),
  (
    width: 6,
    height: 3,
    clues: [6, 2, 5, 3, 2, 1, 2, 2, 3, 6, 2, 5, 3, 2, 2, 2, 2, 3],
  ),
];

List<int> snakePrimes(int area) => [
  for (var n = 2; n <= area; n++)
    if (!List.generate(
      math.max(0, math.sqrt(n).floor() - 1),
      (i) => i + 2,
    ).any((divisor) => n % divisor == 0))
      n,
];

// This board bank uses lengths up to 19. Keep a length's color stable even
// when a smaller board offers fewer lengths in its picker.
final _primeColors = {
  for (final (index, prime) in snakePrimes(20).indexed)
    prime: RegionMarkPalette.distinct[index],
};

Color _paintedCell(GameColors colors, int prime) =>
    Color.lerp(colors.cell, _primeColors[prime], .82)!;

Color _inkOn(Color fill) =>
    ThemeData.estimateBrightnessForColor(fill) == Brightness.dark
    ? Colors.white
    : Colors.black;

bool primeSnakesSolved(PrimeSnakeBoard board, List<int> cells) {
  final total = board.width * board.height;
  if (cells.length != total) return false;
  final groups = <int, Set<int>>{};
  final primes = snakePrimes(total).toSet();
  for (final (cell, prime) in cells.indexed) {
    if (!primes.contains(prime)) return false;
    groups.putIfAbsent(prime, () => {}).add(cell);
  }
  (int, int) separation(int a, int b) => (
    (a % board.width - b % board.width).abs(),
    (a ~/ board.width - b ~/ board.width).abs(),
  );
  for (final (prime, region) in groups.entries.map((e) => (e.key, e.value))) {
    if (region.length != prime) return false;
    final graph = <int, List<int>>{
      for (final a in region)
        a: region.where((b) {
          final (dx, dy) = separation(a, b);
          return dx + dy == 1;
        }).toList(),
    };
    if (graph.values.any((links) => links.isEmpty || links.length > 2)) {
      return false;
    }
    final ends = region.where((a) => graph[a]!.length == 1).toList();
    if (ends.length != 2) return false;
    final path = [ends.first];
    while (path.last != ends.last) {
      final previous = path.length < 2 ? -1 : path[path.length - 2];
      path.add(graph[path.last]!.firstWhere((a) => a != previous));
    }
    if (path.length != prime) return false;
    for (var a = 0; a < prime; a++) {
      for (var b = a + 3; b < prime; b++) {
        final (dx, dy) = separation(path[a], path[b]);
        if (dx <= 1 && dy <= 1) return false;
      }
    }
  }
  final lines = [
    for (var y = 0; y < board.height; y++)
      [for (var x = 0; x < board.width; x++) y * board.width + x],
    for (var x = 0; x < board.width; x++)
      [for (var y = 0; y < board.height; y++) y * board.width + x],
  ];
  final actual = [
    for (final reverse in [false, true])
      for (final line in lines)
        line
            .where((i) => cells[i] == cells[reverse ? line.last : line.first])
            .length,
  ];
  return actual.indexed.every((e) => e.$2 == board.clues[e.$1]);
}

Widget _primeSnakeField(
  BuildContext context,
  PrimeSnakeBoard board,
  double side,
  List<int> cells, {
  ValueChanged<int>? onTap,
}) {
  final colors = GamePlaySurface.boardOf(context);
  final theme = Theme.of(context);
  final trail = GameColors.snakeTrail(theme.brightness);
  final columns = board.width + 2, rows = board.height + 2;
  final half = board.width + board.height;
  return SizedBox(
    key: const Key('prime-snakes-board'),
    width: columns * side,
    height: rows * side,
    child: GridView.builder(
      padding: EdgeInsets.zero,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
      ),
      itemCount: columns * rows,
      itemBuilder: (context, i) {
        final x = i % columns - 1, y = i ~/ columns - 1;
        final inX = x >= 0 && x < board.width, inY = y >= 0 && y < board.height;
        if (!inX && !inY) return const SizedBox.shrink();
        if (!inX || !inY) {
          final clue = inX
              ? board.height + x + (y < 0 ? 0 : half)
              : y + (x < 0 ? 0 : half);
          return Center(
            child: Text(
              '${board.clues[clue]}',
              style: theme.textTheme.titleMedium?.copyWith(
                color: colors.onCell,
              ),
            ),
          );
        }
        final cell = y * board.width + x;
        final value = cells[cell];
        final pigment = _primeColors[value];
        final fill = pigment == null
            ? colors.cell
            : Color.alphaBlend(pigment.withValues(alpha: .24), colors.cell);
        bool matches(int dx, int dy) =>
            value != 0 &&
            x + dx >= 0 &&
            x + dx < board.width &&
            y + dy >= 0 &&
            y + dy < board.height &&
            cells[cell + dx + dy * board.width] == value;
        return Padding(
          padding: EdgeInsets.all(side * .035),
          child: Material(
            color: fill,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(side * .13),
              side: BorderSide(color: colors.boardLine),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: ValueKey('spatial-prime-snake-$cell'),
              onTap: onTap == null ? null : () => onTap(cell),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (pigment != null)
                    CustomPaint(
                      painter: _PrimeTrack([
                        for (final (dx, dy) in const [
                          (0, -1),
                          (1, 0),
                          (0, 1),
                          (-1, 0),
                        ])
                          if (matches(dx, dy))
                            Offset(dx.toDouble(), dy.toDouble()),
                      ], Color.lerp(trail, pigment, .24)!),
                    ),
                  if (value != 0)
                    Center(
                      child: Text(
                        '$value',
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: colors.onStrong,
                          fontSize: (side * .30).clamp(10.0, 21.0),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

class _PrimeTrack extends CustomPainter {
  const _PrimeTrack(this.directions, this.ink);
  final List<Offset> directions;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final stroke = Paint()
      ..color = ink
      ..strokeWidth = size.shortestSide * .25;
    for (final delta in directions) {
      canvas.drawLine(
        center,
        center + Offset(delta.dx * size.width / 2, delta.dy * size.height / 2),
        stroke,
      );
    }
    canvas.drawCircle(center, size.shortestSide * .27, stroke);
  }

  @override
  bool shouldRepaint(_PrimeTrack oldDelegate) =>
      oldDelegate.directions != directions || oldDelegate.ink != ink;
}

NativeSpatialLesson primeSnakeLesson() {
  const board = (
    width: 5,
    height: 2,
    clues: [3, 5, 1, 1, 1, 1, 1, 2, 5, 1, 1, 1, 1, 1],
  );
  SpatialLessonFrame frame(String explanation, List<int> cells) => (
    explanation: explanation,
    field: (context, side) =>
        Center(child: _primeSnakeField(context, board, side / 7, cells)),
  );
  return NativeSpatialLesson([
    frame(L.t('spatialPrimeLessonLength'), [3, 3, 3, 0, 0, 0, 0, 0, 0, 0]),
    frame(L.t('spatialPrimeLessonLook'), [3, 3, 3, 2, 2, 5, 5, 5, 5, 5]),
  ]);
}

class PrimeSnakesScreen extends StatefulWidget {
  const PrimeSnakesScreen({super.key, required this.state});

  final SharedState state;
  @override
  State<PrimeSnakesScreen> createState() => _PrimeSnakesScreenState();
}

class _PrimeSnakesScreenState extends State<PrimeSnakesScreen> {
  late final _ladder = LevelLadder(
    gameId: primeSnakesKey,
    store: SharedLevelStore(widget.state),
    maxLevel: primeSnakeBoards.length,
  );
  late final _completion = DiogenBoardCompletion(
    widget.state,
    _ladder,
    playVictorySound: true,
  );
  int? _index;
  int _prime = 2;
  late List<int> _cells;
  bool _won = false;
  bool _wrong = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await _ladder.load();
    if (!mounted) return;
    _start(_completion.playingLevel - 1);
  }

  void _start(int index) {
    LessonUsed.reset();
    _completion.reset();
    final board = primeSnakeBoards[index];
    setState(() {
      _index = index;
      _prime = 2;
      _cells = List.filled(board.width * board.height, 0);
      _won = _wrong = false;
    });
  }

  void _paint(PrimeSnakeBoard board, int cell) {
    if (_won) return;
    setState(() {
      _cells[cell] = _cells[cell] == _prime ? 0 : _prime;
      _wrong = false;
    });
    if (_cells.contains(0)) {
      _completion.editAccepted();
    } else {
      unawaited(_finishBoard(board));
    }
  }

  Future<void> _finishBoard(PrimeSnakeBoard board) async {
    if (_won) return;
    setState(() {
      _won = primeSnakesSolved(board, _cells);
      _wrong = !_won;
    });
    if (!_won) {
      await _completion.rejectBoard();
      return;
    }
    final next = await _completion.win(context);
    if (!mounted) return;
    if (next) {
      _start(_ladder.level - 1);
    } else {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _completion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _index != null,
    rule: L.t('spatialPrimeSnakesRules'),
    nativeLesson: primeSnakeLesson,
    prepare: (level) => _start(level - 1),
    game: _game(context),
  );

  Widget _lengthPicker(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(L.t('lengthLabel'), style: theme.textTheme.labelLarge),
          SingleChildScrollView(
            key: const Key('prime-snakes-lengths'),
            scrollDirection: Axis.horizontal,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final prime in snakePrimes(_cells.length))
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: ChoiceChip(
                      key: ValueKey('prime-snakes-length-$prime'),
                      label: Text('$prime'),
                      showCheckmark: false,
                      selected: _prime == prime,
                      labelStyle: theme.textTheme.titleMedium?.copyWith(
                        color: _inkOn(_paintedCell(colors, prime)),
                        fontWeight: FontWeight.w700,
                      ),
                      backgroundColor: _paintedCell(colors, prime),
                      selectedColor: _paintedCell(colors, prime),
                      side: BorderSide(
                        color: _prime == prime
                            ? colors.selected
                            : colors.boardLine,
                        width: _prime == prime ? 2 : 1,
                      ),
                      labelPadding: const EdgeInsets.symmetric(horizontal: 8),
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      onSelected: (_) => setState(() => _prime = prime),
                    ),
                  ),
              ],
            ),
          ),
          Visibility(
            visible: _wrong,
            maintainState: true,
            maintainAnimation: true,
            maintainSize: true,
            child: Semantics(
              key: const Key('prime-snakes-error'),
              liveRegion: true,
              child: Text(
                L.t('spatialPuzzleIncorrect'),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(color: colors.wrong),
              ),
            ),
          ),
        ],
      ),
    );
  }

  GameShell _game(BuildContext context) => GameShell(
    levelMap: SpatialCourse.personal,
    playLevel: SpatialCourse.personal
        ? (n) => SpatialCourse.play(
            context,
            _ladder,
            n,
            (level) => _start(level - 1),
          )
        : null,
    title: L.t('spatialPrimeSnakes'),
    onRules: () => showGameRules(
      context,
      title: L.t('spatialPrimeSnakes'),
      ruleKey: 'spatialPrimeSnakesRules',
    ),
    hud: [
      if (_index case final index?) ...[
        HudItem(
          label: L.t('level'),
          value: '${index + 1}/${primeSnakeBoards.length}',
          widthSample: '88/88',
          meaning: HudMeaning.level,
        ),
        HudItem(
          label: L.t('navigatorHexCells'),
          value:
              '${_cells.where((value) => value != 0).length}/${_cells.length}',
          widthSample: '88/88',
          icon: Icons.grid_4x4,
        ),
      ],
    ],
    toolbar: _index == null
        ? null
        : _won
        ? _completion.guestResult(context)
        : Builder(builder: _lengthPicker),
    field: (context, height) {
      final index = _index;
      if (index == null) {
        return const Center(child: CircularProgressIndicator());
      }
      final board = primeSnakeBoards[index];
      final columns = board.width + 2;
      final rows = board.height + 2;

      return LayoutBuilder(
        builder: (context, constraints) {
          final side = math
              .min(
                (constraints.maxWidth - 16) / columns,
                (math.min(constraints.maxHeight, height) - 16) / rows,
              )
              .clamp(0.0, 64.0)
              .toDouble();
          return Center(
            child: side <= 0
                ? null
                : _primeSnakeField(
                    context,
                    board,
                    side,
                    _cells,
                    onTap: _won ? null : (cell) => _paint(board, cell),
                  ),
          );
        },
      );
    },
    auxRow: _index == null
        ? null
        : AuxBar(
            children: [
              AuxAction(
                inPause: true,
                icon: Icons.refresh,
                label: L.t('restart'),
                onPressed: _won ? null : () => _start(_index!),
              ),
            ],
          ),
  );
}
