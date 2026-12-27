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
import '../diogen/board_completion.dart';

const weatherVanesRoute = '/games/spatial-weather-vanes';
const weatherVanesKey = 'spatial_weather_vanes';
typedef VaneBoard = ({int width, int height, String clues});
typedef FanPosition = (int, int);

const vaneBoards = <VaneBoard>[
  (width: 3, height: 3, clues: 'W32EEEWE3'),
  (width: 3, height: 3, clues: '2E3EE2WW2'),
  (width: 3, height: 3, clues: 'W32EE3N2N'),
  (width: 3, height: 3, clues: 'E2443N2N3'),
  (width: 3, height: 3, clues: 'WW33EEEEE'),
  (width: 4, height: 3, clues: 'WEW3N2SN4E2E'),
  (width: 4, height: 3, clues: '4E2ESW2S2EW2'),
  (width: 4, height: 3, clues: 'N3232W3WW3WE'),
  (width: 4, height: 3, clues: '224E224W34WE'),
  (width: 4, height: 3, clues: 'N2S322242322'),
];

const windVectors = [
  (0, -1),
  (1, -1),
  (1, 0),
  (1, 1),
  (0, 1),
  (-1, 1),
  (-1, 0),
  (-1, -1),
];

List<FanPosition> vaneFans(VaneBoard board) => [
  for (var x = 0; x < board.width; x++) (x, -1),
  for (var y = 0; y < board.height; y++) (board.width, y),
  for (var x = 0; x < board.width; x++) (x, board.height),
  for (var y = 0; y < board.height; y++) (-1, y),
];

bool _inside(VaneBoard board, int x, int y) =>
    x >= 0 && x < board.width && y >= 0 && y < board.height;

List<int> fanDirections(VaneBoard board, FanPosition fan) => [
  for (final (index, (dx, dy)) in windVectors.indexed)
    if (_inside(board, fan.$1 + dx, fan.$2 + dy)) index,
];

List<List<int>>? vaneVotes(VaneBoard board, List<int> directions) {
  final fans = vaneFans(board);
  if (fans.length != directions.length) return null;
  final votes = List.generate(board.width * board.height, (_) => [0, 0, 0, 0]);
  for (final (i, fan) in fans.indexed) {
    final direction = directions[i];
    if (!fanDirections(board, fan).contains(direction)) return null;
    final (dx, dy) = windVectors[direction];
    var (x, y) = fan;
    x += dx;
    y += dy;
    while (_inside(board, x, y)) {
      final row = votes[y * board.width + x];
      if (dx != 0) row[dx > 0 ? 1 : 3]++;
      if (dy != 0) row[dy > 0 ? 2 : 0]++;
      x += dx;
      y += dy;
    }
  }
  return votes;
}

String vaneReadings(VaneBoard board, List<int> directions) {
  final votes = vaneVotes(board, directions);
  if (votes == null) return '';
  final result = StringBuffer();
  for (final row in votes) {
    final best = row.reduce(math.max);
    if (best == 0) {
      result.write('0');
      continue;
    }
    final tied = row.where((n) => n == best).length;
    result.write(tied > 1 ? tied : 'NESW'[row.indexOf(best)]);
  }
  return result.toString();
}

class WeatherVanesScreen extends StatefulWidget {
  const WeatherVanesScreen({super.key, required this.state});
  final SharedState state;

  @override
  State<WeatherVanesScreen> createState() => _WeatherVanesScreenState();
}

class WeatherVanesField extends StatelessWidget {
  const WeatherVanesField({
    super.key,
    required this.board,
    required this.directions,
    required this.unit,
    this.actual,
    this.focusFan,
    this.focusCell,
    this.change,
  });

  final VaneBoard board;
  final List<int> directions;
  final double unit;
  final String? actual;
  final int? focusFan, focusCell;
  final void Function(int, FanPosition)? change;

  @override
  Widget build(BuildContext context) {
    final fans = {for (final (i, point) in vaneFans(board).indexed) point: i};
    final color = Theme.of(context).colorScheme;
    final cols = board.width + 2, rows = board.height + 2;
    return SizedBox(
      width: cols * unit,
      height: rows * unit,
      child: GridView.builder(
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols,
          mainAxisSpacing: 2,
          crossAxisSpacing: 2,
        ),
        itemCount: cols * rows,
        itemBuilder: (_, tile) {
          final x = tile % cols - 1, y = tile ~/ cols - 1;
          final fan = fans[(x, y)];
          if (fan != null) {
            return OutlinedButton(
              key: ValueKey('spatial-fan-$fan'),
              style: OutlinedButton.styleFrom(
                padding: EdgeInsets.zero,
                backgroundColor: color.primaryContainer,
                disabledBackgroundColor: fan == focusFan
                    ? color.tertiaryContainer
                    : color.primaryContainer,
                disabledForegroundColor: color.onPrimaryContainer,
                side: fan == focusFan
                    ? BorderSide(color: color.tertiary, width: 2)
                    : null,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: change == null ? null : () => change!(fan, (x, y)),
              child: Transform.rotate(
                angle: directions[fan] * math.pi / 4,
                child: Icon(Icons.arrow_upward_rounded, size: unit * .46),
              ),
            );
          }
          if (!_inside(board, x, y)) return const SizedBox.shrink();
          final cell = y * board.width + x, clue = board.clues[cell];
          return DecoratedBox(
            decoration: BoxDecoration(
              color: cell == focusCell
                  ? color.tertiaryContainer
                  : actual != null && actual![cell] != clue
                  ? color.errorContainer
                  : color.surfaceContainerHighest,
              border: cell == focusCell
                  ? Border.all(color: color.tertiary, width: 2)
                  : null,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Center(child: Text(clue)),
          );
        },
      ),
    );
  }
}

NativeSpatialLesson _vaneLesson() {
  const board = (width: 2, height: 2, clues: '····');
  const target = 1;
  final before = [
    for (final fan in vaneFans(board)) fanDirections(board, fan).first,
  ]..[0] = 4;
  final after = [...before]..[0] = 3;
  final oldVotes = vaneVotes(board, before)![target];
  final newVotes = vaneVotes(board, after)![target];
  SpatialLessonFrame frame(String explanation, List<int> directions) => (
    explanation: explanation,
    field: (_, side) => Center(
      child: WeatherVanesField(
        board: board,
        directions: directions,
        unit: side / 4,
        focusFan: 0,
        focusCell: target,
      ),
    ),
  );
  return NativeSpatialLesson([
    frame(L.t('spatialVaneLessonBefore'), before),
    frame(
      L.f('spatialVaneLessonAfter', {
        'east': '${oldVotes[1]} → ${newVotes[1]}',
        'south': '${oldVotes[2]} → ${newVotes[2]}',
      }),
      after,
    ),
  ]);
}

class _WeatherVanesScreenState extends State<WeatherVanesScreen> {
  late final _ladder = LevelLadder(
    gameId: weatherVanesKey,
    store: SharedLevelStore(widget.state),
    maxLevel: vaneBoards.length,
  );
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);
  late List<int> _directions;
  int? _index;
  bool _wrong = false;
  bool _won = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await _ladder.load();
    if (mounted) _start(_completion.playingLevel - 1);
  }

  void _start(int index) {
    LessonUsed.reset();
    _completion.reset();
    setState(() {
      _index = index;
      final board = vaneBoards[index];
      _directions = [
        for (final fan in vaneFans(board)) fanDirections(board, fan).first,
      ];
      _wrong = false;
      _won = false;
    });
  }

  void _cycle(VaneBoard board, int i, FanPosition fan) {
    final choices = fanDirections(board, fan);
    setState(() {
      _directions[i] =
          choices[(choices.indexOf(_directions[i]) + 1) % choices.length];
      _wrong = false;
    });
    _completion.editAccepted();
  }

  Future<void> _check() async {
    if (_won || _completion.checking) return;
    setState(() {
      _won =
          vaneReadings(vaneBoards[_index!], _directions) ==
          vaneBoards[_index!].clues;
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
    rule: L.t('spatialWeatherVanesRules'),
    prepare: (level) => _start(level - 1),
    game: _game(context),
    nativeLesson: _vaneLesson,
  );

  GameShell _game(BuildContext context) {
    final index = _index;
    return GameShell(
      levelMap: SpatialCourse.personal,
      playLevel: SpatialCourse.personal
          ? (n) => SpatialCourse.play(
              context,
              _ladder,
              n,
              (level) => _start(level - 1),
            )
          : null,
      title: L.t('spatialWeatherVanes'),
      toolbar: _won ? _completion.guestResult(context) : null,
      field: (context, height) {
        if (index == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final board = vaneBoards[index];
        final actual = _wrong ? vaneReadings(board, _directions) : null;
        final columns = board.width + 2, rows = board.height + 2;
        return LayoutBuilder(
          builder: (context, constraints) {
            final unit = math.max(
              0.0,
              math.min(
                (constraints.maxWidth - 8) / columns,
                (height - 174) / rows,
              ),
            );
            return Center(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        L.t('spatialWeatherVanesRules'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 6),
                    WeatherVanesField(
                      board: board,
                      directions: _directions,
                      unit: unit,
                      actual: actual,
                      change: _won ? null : (i, p) => _cycle(board, i, p),
                    ),
                    const SizedBox(height: 6),
                    Text('${L.t('level')} ${index + 1}/${vaneBoards.length}'),
                    if (_wrong) Text(L.t('spatialCutCheckFailed')),
                    if (!_won)
                      FilledButton(
                        key: const ValueKey('spatial-fan-check'),
                        onPressed: _check,
                        child: Text(L.t('spatialPuzzleCheck')),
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
                  inPause: true,
                  icon: Icons.refresh,
                  label: L.t('restart'),
                  onPressed: _won ? null : () => _start(index),
                ),
              ],
            ),
    );
  }
}
