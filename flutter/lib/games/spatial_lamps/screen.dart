import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_rules.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../diogen/board_completion.dart';
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';

const fourLampsRoute = '/games/spatial-four-lamps';
const fourLampsLevelKey = 'spatial_four_lamps';

typedef LampReading = ({bool on, int heat});

class LampPuzzle {
  LampPuzzle(this.switchForLamp);

  final List<int> switchForLamp;
  final _on = List<bool>.filled(4, false);
  final _heat = List<int>.filled(4, 0);
  List<LampReading>? _observed;
  bool isOn(int switchIndex) => _on[switchIndex];
  List<LampReading>? get observed => _observed;
  bool get canIdentify => _observed?.toSet().length == 4;

  void toggle(int switchIndex) {
    if (_observed != null) return;
    _on[switchIndex] = !_on[switchIndex];
  }

  void waitMinute() {
    if (_observed != null) return;
    for (var i = 0; i < _heat.length; i++) {
      _heat[i] = (_heat[i] + (_on[i] ? 2 : -1)).clamp(0, 4);
    }
  }

  void inspect() {
    _observed ??= List.unmodifiable([
      for (final switchIndex in switchForLamp)
        (on: _on[switchIndex], heat: _heat[switchIndex]),
    ]);
  }

  bool matches(Map<int, int> assignments) {
    if (!canIdentify || assignments.length != switchForLamp.length) {
      return false;
    }
    for (var i = 0; i < switchForLamp.length; i++) {
      if (assignments[i] != switchForLamp[i]) return false;
    }
    return true;
  }
}

class FourLampsScreen extends StatefulWidget {
  const FourLampsScreen({super.key, required this.state});
  final SharedState state;

  @override
  State<FourLampsScreen> createState() => _FourLampsScreenState();
}

class FourLampsField extends StatelessWidget {
  const FourLampsField({
    super.key,
    required this.puzzle,
    required this.minutes,
    required this.assignment,
    this.highlight = const {},
    this.won = false,
    this.wrong = false,
    this.toggle,
    this.wait,
    this.inspect,
    this.assign,
  });

  final LampPuzzle puzzle;
  final int minutes;
  final Map<int, int> assignment;
  final Set<int> highlight;
  final bool won, wrong;
  final ValueChanged<int>? toggle;
  final VoidCallback? wait, inspect;
  final void Function(int lamp, int source)? assign;

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    final glass = ChromePalette.of(
      Theme.of(context).brightness == Brightness.dark,
    );
    final readings = puzzle.observed;
    final playing = toggle != null;
    String stateLabel(bool on) =>
        on ? L.t('spatialLampOn') : L.t('spatialLampOff');
    Widget panel(int i, Widget child) => Container(
      margin: const EdgeInsets.symmetric(vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: highlight.contains(i) ? colors.cellAlt : colors.cell,
        border: Border.all(
          color: highlight.contains(i) ? colors.selected : colors.boardLine,
        ),
      ),
      child: child,
    );
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (playing) ...[
              Text(L.t('spatialFourLampsRules'), textAlign: TextAlign.center),
              const SizedBox(height: 10),
            ],
            if (readings == null) ...[
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                children: [
                  for (var i = 0; i < 4; i++)
                    panel(
                      i,
                      FilterChip(
                        key: ValueKey('lamps-switch-$i'),
                        avatar: Icon(
                          puzzle.isOn(i)
                              ? Icons.power
                              : Icons.power_off_outlined,
                        ),
                        label: Text('${i + 1} · ${stateLabel(puzzle.isOn(i))}'),
                        labelStyle: TextStyle(color: colors.onCell),
                        selectedColor: colors.cellAlt,
                        backgroundColor: colors.cell,
                        disabledColor: colors.cellAlt,
                        checkmarkColor: colors.selected,
                        side: BorderSide(color: colors.boardLine),
                        selected: puzzle.isOn(i),
                        onSelected: playing ? (_) => toggle!(i) : null,
                      ),
                    ),
                ],
              ),
              Text('${L.t('spatialLampMinutes')} $minutes'),
              if (playing)
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  children: [
                    OutlinedButton(
                      key: const ValueKey('lamps-wait'),
                      onPressed: wait,
                      child: Text(L.t('spatialLampWait')),
                    ),
                    FilledButton(
                      key: const ValueKey('lamps-inspect'),
                      onPressed: inspect,
                      child: Text(L.t('spatialLampInspect')),
                    ),
                  ],
                ),
            ] else ...[
              for (final (i, reading) in readings.indexed)
                panel(
                  i,
                  Row(
                    children: [
                      _ObservedBulb(
                        key: ValueKey('lamps-bulb-$i'),
                        reading: reading,
                        glass: glass,
                        colors: colors,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${'ABCD'[i]} · ${stateLabel(reading.on)}',
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              Text(
                                '${L.t('spatialLampHeat')} ${reading.heat}/4',
                              ),
                              const SizedBox(height: 4),
                              ExcludeSemantics(
                                child: Row(
                                  children: [
                                    for (var step = 0; step < 4; step++)
                                      Flexible(
                                        child: Padding(
                                          padding:
                                              const EdgeInsetsDirectional.only(
                                                end: 3,
                                              ),
                                          child: Container(
                                            width: 20,
                                            height: 5,
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(2),
                                              color: step < reading.heat
                                                  ? colors.highlight
                                                  : colors.boardLine,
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
                      ),
                      if (playing)
                        DropdownButton<int>(
                          key: ValueKey('lamps-match-$i'),
                          value: assignment[i],
                          dropdownColor: colors.cell,
                          hint: const Text('—'),
                          items: [
                            for (var s = 0; s < 4; s++)
                              DropdownMenuItem(
                                value: s,
                                child: Text('${s + 1}'),
                              ),
                          ],
                          onChanged: won || !puzzle.canIdentify
                              ? null
                              : (s) {
                                  if (s != null) assign?.call(i, s);
                                },
                        )
                      else
                        Text(
                          assignment[i] == null ? '—' : '${assignment[i]! + 1}',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                    ],
                  ),
                ),
              if (playing)
                if (won)
                  Text(L.t('spatialLampSolved'))
                else if (!puzzle.canIdentify)
                  Text(L.t('spatialLampAmbiguous'))
                else if (wrong)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      L.t('spatialLampMismatch'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: colors.wrong),
                    ),
                  ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ObservedBulb extends StatelessWidget {
  const _ObservedBulb({
    super.key,
    required this.reading,
    required this.glass,
    required this.colors,
  });
  final LampReading reading;
  final ChromePalette glass;
  final GameColors colors;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: TweenAnimationBuilder<double>(
      tween: Tween(end: reading.on ? 1.0 : 0.0),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 300),
      curve: Curves.easeOut,
      builder: (context, light, _) {
        final heat = reading.heat / 4;
        return SizedBox.square(
          dimension: 54,
          child: Stack(
            alignment: Alignment.center,
            fit: StackFit.expand,
            children: [
              if (reading.on)
                Opacity(
                  opacity: light,
                  child: DecoratedBox(
                    key: const ValueKey('lamps-lit-halo'),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          glass.goldSoft.withValues(alpha: .92),
                          glass.gold.withValues(alpha: .5 + heat * .2),
                          glass.gold.withValues(alpha: 0),
                        ],
                        stops: const [0, .42, 1],
                      ),
                    ),
                  ),
                ),
              Icon(
                reading.on ? Icons.lightbulb : Icons.lightbulb_outline,
                size: 34,
                color: reading.on
                    ? Color.lerp(colors.notesInk, colors.highlight, light)
                    : heat > 0
                    ? colors.highlight
                    : colors.notesInk,
              ),
            ],
          ),
        );
      },
    ),
  );
}

NativeSpatialLesson _lampLesson() {
  LampPuzzle first() => LampPuzzle(const [1, 3, 0, 2])
    ..toggle(0)
    ..toggle(1)
    ..waitMinute()
    ..waitMinute();
  LampPuzzle second() => first()
    ..toggle(1)
    ..toggle(2)
    ..waitMinute();
  SpatialLessonFrame frame(
    String text,
    LampPuzzle puzzle,
    int minutes,
    Set<int> highlight, [
    Map<int, int> matches = const {},
  ]) => (
    explanation: text,
    field: (_, _) => FourLampsField(
      puzzle: puzzle,
      minutes: minutes,
      assignment: matches,
      highlight: highlight,
    ),
  );
  return NativeSpatialLesson([
    frame(L.t('spatialLampLessonWarm'), first(), 2, {0, 1}),
    frame(L.t('spatialLampLessonSwitch'), second(), 3, {1, 2}),
    frame(L.t('spatialLampLessonCompare'), second()..inspect(), 3, {0, 3}),
    frame(
      L.t('spatialLampLessonMatch'),
      second()..inspect(),
      3,
      {1, 2},
      {0: 1, 1: 3, 2: 0, 3: 2},
    ),
  ]);
}

class _FourLampsScreenState extends State<FourLampsScreen> {
  final _assignment = <int, int>{};
  late final _ladder = LevelLadder(
    gameId: fourLampsLevelKey,
    store: SharedLevelStore(widget.state),
    maxLevel: 1,
  );
  late final _completion = DiogenBoardCompletion(
    widget.state,
    _ladder,
    playVictorySound: true,
  );
  LampPuzzle _puzzle = LampPuzzle(const [2, 0, 3, 1]);
  bool _won = false;
  bool _wrong = false;
  bool _ready = false;
  int _minutes = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await _ladder.load();
    if (mounted) setState(() => _ready = true);
  }

  void _restart() {
    _completion.reset();
    setState(() {
      _puzzle = LampPuzzle(const [2, 0, 3, 1]);
      _assignment.clear();
      _won = false;
      _wrong = false;
      _minutes = 0;
    });
  }

  Future<void> _assign(int lamp, int source) async {
    if (_won || !_puzzle.canIdentify || _assignment[lamp] == source) return;
    final next = {..._assignment, lamp: source};
    final complete = next.values.toSet().length == 4;
    final matched = complete && _puzzle.matches(next);
    setState(() {
      _assignment[lamp] = source;
      _won = matched;
      _wrong = complete && !matched;
    });
    if (matched) {
      await _completion.win(context);
      if (mounted) setState(() {});
    } else if (complete) {
      await _completion.rejectBoard();
    } else {
      _completion.editAccepted();
    }
  }

  void _edit(VoidCallback action) {
    setState(action);
    _completion.editAccepted();
  }

  @override
  void dispose() {
    _completion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _ready,
    rule: L.t('spatialFourLampsRules'),
    prepare: (_) => _restart(),
    game: _game(context),
    nativeLesson: _lampLesson,
  );

  GameShell _game(BuildContext context) {
    return GameShell(
      title: L.t('spatialFourLamps'),
      onRules: () => showGameRules(
        context,
        title: L.t('spatialFourLamps'),
        ruleKey: 'spatialFourLampsRules',
      ),
      toolbar: _won ? _completion.guestResult(context) : null,
      field: (_, _) => FourLampsField(
        puzzle: _puzzle,
        minutes: _minutes,
        assignment: _assignment,
        won: _won,
        wrong: _wrong,
        toggle: (i) => _edit(() => _puzzle.toggle(i)),
        wait: () => _edit(() {
          _puzzle.waitMinute();
          _minutes++;
        }),
        inspect: () => _edit(_puzzle.inspect),
        assign: _assign,
      ),
      auxRow: AuxBar(
        children: [
          AuxAction(
            inPause: true,
            icon: Icons.refresh,
            label: L.t('restart'),
            onPressed: _won && _completion.guestResult(context) != null
                ? null
                : _restart,
          ),
        ],
      ),
    );
  }
}
