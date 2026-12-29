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
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';
import '../spatial_hub/spatial_hud.dart';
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

Iterable<int> vaneRay(VaneBoard board, FanPosition fan, int direction) sync* {
  final (dx, dy) = windVectors[direction];
  var (x, y) = (fan.$1 + dx, fan.$2 + dy);
  while (_inside(board, x, y)) {
    yield y * board.width + x;
    x += dx;
    y += dy;
  }
}

List<List<int>>? vaneVotes(VaneBoard board, List<int> directions) {
  final fans = vaneFans(board);
  if (fans.length != directions.length) return null;
  final votes = List.generate(board.width * board.height, (_) => [0, 0, 0, 0]);
  for (final (i, fan) in fans.indexed) {
    final direction = directions[i];
    if (!fanDirections(board, fan).contains(direction)) return null;
    final (dx, dy) = windVectors[direction];
    for (final cell in vaneRay(board, fan, direction)) {
      final row = votes[cell];
      if (dx != 0) row[dx > 0 ? 1 : 3]++;
      if (dy != 0) row[dy > 0 ? 2 : 0]++;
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

  String _mark(String reading) => switch (reading) {
    'N' => 'N ↑',
    'E' => 'E →',
    'S' => 'S ↓',
    'W' => 'W ←',
    _ => reading,
  };

  @override
  Widget build(BuildContext context) {
    if (unit <= 0) return const SizedBox.shrink();
    final positions = vaneFans(board);
    final fans = {for (final (i, point) in positions.indexed) point: i};
    final roles = GamePlaySurface.boardOf(context);
    final selected = focusFan;
    final wind = selected == null
        ? const <int>{}
        : vaneRay(board, positions[selected], directions[selected]).toSet();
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
            final focus = fan == selected;
            final direction = directions[fan];
            return Semantics(
              key: ValueKey('spatial-fan-$fan'),
              label:
                  '${L.t('spatialVaneFan')} ${fan + 1} · ${'↑↗→↘↓↙←↖'[direction]}',
              selected: focus,
              button: change != null,
              onTap: change == null ? null : () => change!(fan, (x, y)),
              excludeSemantics: true,
              child: Material(
                color: focus
                    ? Color.alphaBlend(
                        roles.link.withValues(alpha: .20),
                        roles.cell,
                      )
                    : roles.cellAlt,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                  side: BorderSide(
                    color: focus ? roles.link : roles.boardLine,
                    width: focus ? 2 : 1,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: change == null ? null : () => change!(fan, (x, y)),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox.square(
                        dimension: unit * .41,
                        child: CustomPaint(painter: _FanRotor(roles.onCell)),
                      ),
                      Transform.rotate(
                        angle: direction * math.pi / 4,
                        child: Icon(
                          Icons.arrow_upward_rounded,
                          size: unit * .36,
                          color: focus ? roles.link : roles.onCell,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }
          if (!_inside(board, x, y)) return const SizedBox.shrink();
          final cell = y * board.width + x, clue = board.clues[cell];
          final reading = actual?[cell];
          final matched = reading == clue;
          final blown = wind.contains(cell);
          final focus = cell == focusCell;
          final edge = focus
              ? roles.hint
              : blown
              ? roles.link
              : roles.boardLine;
          final base = matched
              ? Color.alphaBlend(
                  roles.correct.withValues(alpha: .13),
                  roles.cell,
                )
              : roles.cell;
          return DecoratedBox(
            key: ValueKey('spatial-vane-cell-$cell'),
            decoration: BoxDecoration(
              color: blown
                  ? Color.alphaBlend(roles.link.withValues(alpha: .11), base)
                  : base,
              border: Border.all(color: edge, width: focus || blown ? 1.6 : 1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _mark(clue),
                        style: TextStyle(
                          color: roles.onCell,
                          fontSize: unit * .43,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  if (reading != null)
                    Flexible(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (matched)
                            Icon(
                              Icons.check_rounded,
                              color: roles.correct,
                              size: unit * .22,
                            ),
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                _mark(reading),
                                key: ValueKey('spatial-vane-reading-$cell'),
                                style: TextStyle(
                                  color: matched
                                      ? roles.correct
                                      : roles.notesInk,
                                  fontSize: unit * .28,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _FanRotor extends CustomPainter {
  const _FanRotor(this.ink);

  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    canvas.translate(r, r);
    final blade = Paint()..color = ink;
    canvas.drawCircle(
      Offset.zero,
      r * .92,
      Paint()
        ..color = ink.withValues(alpha: .55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * .11,
    );
    for (var i = 0; i < 3; i++) {
      canvas.drawPath(
        Path()
          ..moveTo(0, -r * .10)
          ..quadraticBezierTo(-r * .76, -r * .77, 0, -r * .77)
          ..quadraticBezierTo(r * .43, -r * .68, r * .18, -r * .10)
          ..close(),
        blade,
      );
      canvas.rotate(2 * math.pi / 3);
    }
    canvas.drawCircle(Offset.zero, r * .22, blade);
  }

  @override
  bool shouldRepaint(_FanRotor oldDelegate) => ink != oldDelegate.ink;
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
  int? _focus;
  final _moves = <(int, int)>[];
  bool _won = false;
  bool _settled = false;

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
      _focus = null;
      _moves.clear();
      _won = _settled = false;
    });
  }

  void _cycle(VaneBoard board, int i, FanPosition fan) {
    if (_won) return;
    final choices = fanDirections(board, fan);
    setState(() {
      _moves.add((i, _directions[i]));
      _focus = i;
      _directions[i] =
          choices[(choices.indexOf(_directions[i]) + 1) % choices.length];
    });
    _completion.editAccepted();
    if (vaneReadings(board, _directions) == board.clues) _finish();
  }

  void _undo() {
    if (_won || _moves.isEmpty) return;
    final (fan, previous) = _moves.removeLast();
    setState(() {
      _directions[fan] = previous;
      _focus = fan;
    });
    _completion.editAccepted();
  }

  Future<void> _finish() async {
    if (_won) return;
    setState(() => _won = true);
    final next = await _completion.win(context);
    if (!mounted) return;
    if (next) {
      _start(_completion.playingLevel - 1);
    } else {
      setState(() => _settled = true);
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
    route: weatherVanesRoute,
  );

  GameShell _game(BuildContext context) {
    final index = _index;
    final board = index == null ? null : vaneBoards[index];
    final actual = board == null ? null : vaneReadings(board, _directions);
    final matched = actual == null
        ? 0
        : [
            for (var cell = 0; cell < actual.length; cell++)
              if (actual[cell] == board!.clues[cell]) cell,
          ].length;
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
      onRules: () => showGameRules(
        context,
        title: L.t('spatialWeatherVanes'),
        ruleKey: 'spatialWeatherVanesRules',
      ),
      toolbar: _won ? _completion.guestResult(context) : null,
      hud: [
        if (index != null) spatialLevelHud(index, vaneBoards.length),
        if (board != null)
          HudItem(
            label: L.t('spatialVaneMatched'),
            value: '$matched/${board.clues.length}',
            widthSample: '${board.clues.length}/${board.clues.length}',
            icon: Icons.fact_check_outlined,
          ),
      ],
      field: (context, height) {
        if (board == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final columns = board.width + 2, rows = board.height + 2;
        return LayoutBuilder(
          builder: (context, constraints) {
            final unit = math.max(
              0.0,
              math.min(
                (constraints.maxWidth - 8) / columns,
                (height - 60) / rows,
              ),
            );
            return Center(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    WeatherVanesField(
                      board: board,
                      directions: _directions,
                      unit: unit,
                      actual: actual,
                      focusFan: _focus,
                      change: _won ? null : (i, p) => _cycle(board, i, p),
                    ),
                    const SizedBox(height: 6),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        L.t('spatialVaneLive'),
                        textAlign: TextAlign.center,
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
                  key: const Key('spatial-vane-undo'),
                  icon: Icons.undo,
                  label: L.t('btn_undo'),
                  onPressed: _won || _moves.isEmpty ? null : _undo,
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
