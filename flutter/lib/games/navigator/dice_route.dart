import 'package:flutter/material.dart';

import '../../shell/aurora_glass.dart';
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
import '../diogen/board_completion.dart';
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';
import '../spatial_hub/spatial_hud.dart';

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

Widget _diceField(
  BuildContext context,
  DiceBoard board,
  int current, {
  Set<int> prior = const {},
  Set<int> recent = const {},
}) {
  final colors = GamePlaySurface.boardOf(context);
  return GridView.builder(
    shrinkWrap: true,
    padding: EdgeInsets.zero,
    physics: const NeverScrollableScrollPhysics(),
    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: 6,
      childAspectRatio: 1.12,
      crossAxisSpacing: 4,
      mainAxisSpacing: 4,
    ),
    itemCount: board.finish + 1,
    itemBuilder: (context, cell) {
      final penalty = board.penalties.contains(cell);
      final jump = board.jumps[cell];
      final active = current == cell;
      final marker = cell == 0
          ? Icons.play_arrow_rounded
          : cell == board.finish
          ? Icons.flag_outlined
          : penalty
          ? Icons.more_time
          : jump == null
          ? null
          : jump.isNegative
          ? Icons.arrow_back_rounded
          : Icons.arrow_forward_rounded;
      final cue = penalty
          ? colors.wrong
          : jump != null && jump.isNegative
          ? colors.highlight
          : colors.link;
      return Container(
        key: ValueKey('dice-route-cell-$cell'),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: active || recent.contains(cell)
                ? colors.link
                : colors.boardLine,
            width: active || recent.contains(cell) ? 2 : 1,
          ),
          color: active
              ? colors.selected
              : recent.contains(cell)
              ? Color.lerp(colors.cell, colors.link, .22)
              : prior.contains(cell)
              ? Color.lerp(colors.cell, colors.link, .10)
              : penalty
              ? Color.lerp(colors.cell, colors.wrong, .12)
              : colors.cell,
        ),
        child: LayoutBuilder(
          builder: (context, box) {
            final compact = box.maxWidth < 47;
            final scale = compact ? .86 : 1.0;
            final ink = active ? colors.onStrong : colors.onCell;
            if (marker == null) {
              return Center(
                child: Text(
                  '$cell',
                  style: TextStyle(
                    fontSize: 16 * scale,
                    fontWeight: FontWeight.w700,
                    color: ink,
                  ),
                ),
              );
            }
            return Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$cell',
                  style: TextStyle(
                    fontSize: 12 * scale,
                    height: 1,
                    color: ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(marker, color: active ? ink : cue, size: 15 * scale),
                      if (jump != null || penalty)
                        Text(
                          penalty ? '! +1' : _delta(jump!),
                          style: TextStyle(
                            fontSize: 13 * scale,
                            height: 1,
                            color: ink,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      );
    },
  );
}

class _DieFace extends StatelessWidget {
  const _DieFace(this.value, this.active);
  final int value;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    const pips = [
      [4],
      [0, 8],
      [0, 4, 8],
      [0, 2, 6, 8],
      [0, 2, 4, 6, 8],
      [0, 2, 3, 5, 6, 8],
    ];
    return SizedBox.square(
      dimension: 26,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          color: active ? colors.selected : colors.cell,
          border: Border.all(color: active ? colors.link : colors.boardLine),
        ),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Stack(
            children: [
              for (final pip in pips[value - 1])
                Align(
                  alignment: Alignment(pip % 3 - 1.0, pip ~/ 3 - 1.0),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: active ? colors.onStrong : colors.onCell,
                    ),
                    child: const SizedBox.square(dimension: 3.5),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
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
          _diceField(
            context,
            board,
            turns[i].stops.last,
            recent: turns[i].stops.toSet(),
          ),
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
  late final _completion = DiogenBoardCompletion(
    widget.state,
    _ladder,
    playVictorySound: true,
  );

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
    if (mounted) _start(_completion.playingLevel - 1);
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
    final was = _shown;
    setState(() {
      _preview ??= runDiceRoute(_board, _rolls);
      if (_shown < _preview!.turns.length) {
        _shown++;
      }
    });
    if (!_won) {
      if (_shown > was) _completion.editAccepted();
      return;
    }
    await _completion.saveInlineWin(stars: 3);
    if (mounted) setState(() => _settled = true);
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    route: diceRoute,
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
    final score = shown.fold(0, (sum, turn) => sum + turn.cost);
    final title = L.t('navigatorDiceRoute');
    final nextSlot = _shown % _rolls.length;
    return GameShell(
      title: title,
      onRules: () => showGameRules(
        context,
        title: title,
        ruleKey: 'navigatorDiceRouteRules',
      ),
      hud: ready
          ? [
              spatialLevelHud(_index!, diceBoards.length),
              HudItem(
                key: const ValueKey('dice-route-cost'),
                label: L.t('trafficJamMoves'),
                value: '$score/${_board.target}',
                widthSample: '88/88',
                icon: Icons.timer_outlined,
              ),
            ]
          : const [],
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
        final from = shown.length < 2 ? 0 : shown[shown.length - 2].stops.last;
        final colors = GamePlaySurface.boardOf(context);
        final aurora = GamePlaySurface.usesCrystal(context);
        final dark = Theme.of(context).brightness == Brightness.dark;
        final action = FilledButton.icon(
          key: const ValueKey('dice-route-turn'),
          onPressed: _advance,
          style: FilledButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            backgroundColor: aurora ? Colors.transparent : colors.selected,
            foregroundColor: aurora
                ? ChromePalette.of(dark).onPrimary
                : colors.onStrong,
            shadowColor: Colors.transparent,
          ),
          icon: const Icon(Icons.casino_outlined),
          label: Text('${L.t('navigatorDiceTurn')} · ${'ABC'[nextSlot]}'),
        );
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_preview == null)
                  Text(
                    L.t('navigatorDicePickRolls'),
                    textAlign: TextAlign.center,
                  ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (var slot = 0; slot < _rolls.length; slot++)
                      Expanded(
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int>(
                            key: ValueKey('dice-route-roll-$slot'),
                            value: _rolls[slot],
                            isExpanded: true,
                            iconSize: 18,
                            selectedItemBuilder: (context) => [
                              for (var value = 1; value <= 6; value++)
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _DieFace(
                                        value,
                                        !ended && nextSlot == slot,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${'ABC'[slot]}: $value',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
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
                                    if (value == null ||
                                        value == _rolls[slot]) {
                                      return;
                                    }
                                    setState(() {
                                      _rolls[slot] = value;
                                      _preview = null;
                                      _shown = 0;
                                    });
                                    _completion.editAccepted();
                                  },
                          ),
                        ),
                      ),
                  ],
                ),
                _diceField(
                  context,
                  board,
                  current,
                  prior: {for (final turn in shown) ...turn.stops},
                  recent: shown.isEmpty
                      ? const {}
                      : {from, ...shown.last.stops},
                ),
                const SizedBox(height: 8),
                if (shown.isNotEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: colors.cell,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: colors.boardLine),
                    ),
                    child: Text(
                      <int>[
                            from,
                            ...shown.last.stops.map(
                              (cell) => cell.clamp(0, board.finish),
                            ),
                          ].join(' → ') +
                          (shown.last.cost == 2 ? '  ·  +1 !' : ''),
                      key: const ValueKey('dice-route-trace'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: colors.onCell,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                if (ended && !won)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      _preview!.cost == null
                          ? L.t('navigatorDiceLoop')
                          : L.t('navigatorDiceSlower'),
                      key: const ValueKey('dice-route-incomplete'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                if (!ended) ...[
                  const SizedBox(height: 8),
                  if (aurora)
                    DecoratedBox(
                      decoration: AuroraGlass.primary(dark, radius: 14),
                      child: action,
                    )
                  else
                    action,
                ],
              ],
            ),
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
