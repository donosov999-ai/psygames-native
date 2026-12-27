import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../diogen/board_completion.dart';
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';

const diceRoute = '/games/navigator-dice-route';
const diceRouteLevelKey = 'navigator_dice_route';

typedef DiceBoard = ({
  int finish,
  int target,
  Map<int, int> jumps,
  Set<int> penalties,
});
typedef DiceTurn = ({List<int> stops, int cost});
typedef DicePreview = ({List<DiceTurn> turns, int? cost});

const diceBoards = <DiceBoard>[
  (
    finish: 15,
    target: 3,
    jumps: {13: -3, 4: 1, 10: 1, 6: 1, 11: 3, 12: 1},
    penalties: {3, 14},
  ),
  (
    finish: 15,
    target: 3,
    jumps: {4: -3, 10: -2, 5: -3, 12: 3, 6: -1, 8: -1},
    penalties: {9, 13},
  ),
  (
    finish: 15,
    target: 3,
    jumps: {8: -2, 9: 1, 13: 1, 7: -1, 6: 2, 12: -7},
    penalties: {4, 5},
  ),
  (
    finish: 21,
    target: 4,
    jumps: {7: 1, 11: 1, 19: -2, 13: 3, 5: 2, 18: 3, 6: -1, 12: -7, 10: 7},
    penalties: {3, 4, 8, 15},
  ),
  (
    finish: 21,
    target: 4,
    jumps: {14: 1, 13: -3, 12: 3, 5: -1, 10: 7, 19: -1, 6: -7, 16: 3, 17: -7},
    penalties: {1, 2, 7, 18},
  ),
  (
    finish: 21,
    target: 5,
    jumps: {9: 1, 17: 3, 4: -7, 15: -3, 10: -1, 14: -7, 16: 3, 11: 2, 6: -3},
    penalties: {8, 12, 13, 20},
  ),
  (
    finish: 28,
    target: 5,
    jumps: {
      20: -1,
      6: -3,
      18: -1,
      22: 1,
      19: -1,
      25: 3,
      10: -2,
      21: 7,
      8: -1,
      24: 2,
      17: -3,
      16: 7,
    },
    penalties: {1, 5, 13, 27},
  ),
  (
    finish: 28,
    target: 5,
    jumps: {
      8: -2,
      16: 7,
      21: 2,
      26: 7,
      11: -1,
      14: 7,
      20: -7,
      13: -7,
      17: 7,
      5: 1,
      9: 2,
      7: 2,
    },
    penalties: {15, 18, 22, 25},
  ),
  (
    finish: 28,
    target: 6,
    jumps: {
      4: 7,
      23: 2,
      20: -7,
      19: -1,
      26: -3,
      11: 1,
      8: -7,
      13: 7,
      22: -2,
      12: -7,
      16: -2,
      9: -3,
    },
    penalties: {2, 15, 18, 27},
  ),
  (
    finish: 28,
    target: 7,
    jumps: {
      6: 2,
      16: 1,
      27: 1,
      19: -2,
      8: -7,
      13: -7,
      18: -1,
      23: -2,
      14: 1,
      10: 3,
      20: -7,
      5: -3,
    },
    penalties: {3, 9, 12, 17},
  ),
];

DicePreview runDiceRoute(DiceBoard board, List<int> rolls) {
  if (rolls.length != 3 || rolls.any((roll) => roll < 1 || roll > 6)) {
    return (turns: const [], cost: null);
  }
  final turns = <DiceTurn>[];
  final seen = <(int, int)>{};
  var turn = 0;
  var cell = 0;
  var cost = 0;
  while (cell < board.finish) {
    if (!seen.add((cell, turn))) return (turns: turns, cost: null);
    final roll = rolls[turn];
    cell += roll;
    final stops = [cell];
    var jump = board.jumps[cell];
    while (jump != null) {
      cell += jump.abs() == 7 ? roll * jump.sign : jump;
      if (cell < 0 || stops.contains(cell)) return (turns: turns, cost: null);
      stops.add(cell);
      jump = board.jumps[cell];
    }
    final price = board.penalties.contains(cell) ? 2 : 1;
    turns.add((stops: stops, cost: price));
    cost += price;
    turn = (turn + 1) % rolls.length;
  }
  return (turns: turns, cost: cost);
}

String _delta(int value) => switch (value) {
  7 => '+N',
  -7 => '−N',
  > 0 => '+$value',
  _ => '−${value.abs()}',
};

Widget _diceField(BuildContext context, DiceBoard board, int current) {
  final theme = Theme.of(context).colorScheme;
  return GridView.builder(
    shrinkWrap: true,
    padding: EdgeInsets.zero,
    physics: const NeverScrollableScrollPhysics(),
    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 6,
      childAspectRatio: 1.25,
      crossAxisSpacing: 3,
      mainAxisSpacing: 3,
    ),
    itemCount: board.finish + 1,
    itemBuilder: (context, cell) {
      final penalty = board.penalties.contains(cell);
      final jump = board.jumps[cell];
      return DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          color: current == cell
              ? theme.primary
              : penalty
              ? theme.errorContainer
              : theme.surfaceContainerHighest,
        ),
        child: Center(
          child: Text(
            cell == 0
                ? 'S'
                : cell == board.finish
                ? 'F'
                : penalty
                ? '!$cell'
                : jump == null
                ? '$cell'
                : _delta(jump),
            style: TextStyle(
              color: current == cell ? theme.onPrimary : theme.onSurface,
            ),
          ),
        ),
      );
    },
  );
}

NativeSpatialLesson _diceLesson() {
  const board = (finish: 11, target: 4, jumps: {3: 2}, penalties: {7});
  final turns = runDiceRoute(board, [3, 2, 4]).turns;
  SpatialLessonFrame frame(String explanation, int i) => (
    explanation: explanation,
    field: (context, side) => Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _diceField(context, board, turns[i].stops.last),
          const SizedBox(height: 8),
          Text(
            i == 0
                ? '0 → ${turns[i].stops.join(' → ')}'
                : '5 → ${turns[i].stops.last}',
          ),
        ],
      ),
    ),
  );
  return NativeSpatialLesson([
    frame(L.t('spatialDiceLessonJump'), 0),
    frame(L.t('spatialDiceLessonPenalty'), 1),
  ]);
}

class DiceRouteScreen extends StatefulWidget {
  const DiceRouteScreen({super.key, required this.state});
  final SharedState state;

  @override
  State<DiceRouteScreen> createState() => _DiceRouteScreenState();
}

class _DiceRouteScreenState extends State<DiceRouteScreen> {
  late final _ladder = LevelLadder(
    gameId: diceRouteLevelKey,
    store: SharedLevelStore(widget.state),
    maxLevel: diceBoards.length,
  );
  List<int> _rolls = [1, 1, 1];
  DicePreview? _preview;
  int? _index;
  int _shown = 0;
  bool _settled = false;
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);

  DiceBoard get _board => diceBoards[_index!];
  bool get _won =>
      _preview?.cost == _board.target && _shown == _preview!.turns.length;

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
      _rolls = [1, 1, 1];
      _preview = null;
      _shown = 0;
      _settled = false;
    });
  }

  Future<void> _advance() async {
    if (_won) return;
    setState(() {
      _preview ??= runDiceRoute(_board, _rolls);
      if (_shown < _preview!.turns.length) {
        _shown++;
        _completion.editAccepted();
      }
    });
    if (!_won) return;
    await _completion.saveInlineWin(stars: 3);
    if (mounted) setState(() => _settled = true);
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _index != null,
    rule: L.t('navigatorDiceRouteRules'),
    nativeLesson: _diceLesson,
    prepare: (level) => _start(level - 1),
    game: _game(context),
  );

  GameShell _game(BuildContext context) {
    final ready = _index != null;
    final won = ready && _won;
    final shown = _preview?.turns.take(_shown).toList() ?? const <DiceTurn>[];
    final current = shown.isEmpty
        ? 0
        : shown.last.stops.last.clamp(0, _board.finish);
    final ended = _preview != null && _shown == _preview!.turns.length;
    return GameShell(
      title: L.t('navigatorDiceRoute'),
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
        if (!ready) return const Center(child: CircularProgressIndicator());
        final board = _board;
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(6),
                child: Text(
                  L.t('navigatorDiceRouteRules'),
                  textAlign: TextAlign.center,
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (var slot = 0; slot < _rolls.length; slot++)
                    DropdownButton<int>(
                      key: ValueKey('dice-route-roll-$slot'),
                      value: _rolls[slot],
                      items: [
                        for (var value = 1; value <= 6; value++)
                          DropdownMenuItem(
                            value: value,
                            child: Text('${'ABC'[slot]}: $value'),
                          ),
                      ],
                      onChanged: _preview != null && !ended || won
                          ? null
                          : (value) {
                              if (value == null) return;
                              setState(() {
                                _rolls[slot] = value;
                                _preview = null;
                                _shown = 0;
                              });
                            },
                    ),
                ],
              ),
              _diceField(context, board, current),
              const SizedBox(height: 6),
              Text(
                '${L.t('trafficJamMoves')} '
                '${shown.fold(0, (sum, turn) => sum + turn.cost)}/${board.target} · '
                '${L.t('level')} ${_index! + 1}/${diceBoards.length}',
              ),
              if (shown.isNotEmpty) Text(shown.last.stops.join(' → ')),
              if (ended && _preview?.cost == null)
                Text(L.t('navigatorDiceLoop')),
              if (!ended)
                FilledButton(
                  key: const ValueKey('dice-route-turn'),
                  onPressed: _advance,
                  child: Text(
                    _preview == null ? L.t('start') : L.t('navigatorDiceTurn'),
                  ),
                ),
            ],
          ),
        );
      },
      auxRow: ready
          ? AuxBar(
              children: [
                AuxAction(
                  inPause: true,
                  icon: Icons.refresh,
                  label: L.t('restart'),
                  onPressed: won && !_settled ? null : () => _start(_index!),
                ),
              ],
            )
          : null,
    );
  }
}
