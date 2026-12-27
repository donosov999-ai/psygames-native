import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../diogen/board_completion.dart';
import '../spatial_hub/course.dart';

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

class _FourLampsScreenState extends State<FourLampsScreen> {
  final _assignment = <int, int>{};
  late final _ladder = LevelLadder(
    gameId: fourLampsLevelKey,
    store: SharedLevelStore(widget.state),
    maxLevel: 1,
  );
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);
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

  Future<void> _submit() async {
    if (_won || _completion.checking) return;
    final matched = _puzzle.matches(_assignment);
    setState(() {
      _won = matched;
      _wrong = !matched;
    });
    if (!matched) {
      await _completion.rejectBoard();
      return;
    }
    await _completion.win(context);
    if (mounted) setState(() {});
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
  );

  GameShell _game(BuildContext context) {
    final readings = _puzzle.observed;
    return GameShell(
      title: L.t('spatialFourLamps'),
      toolbar: _won ? _completion.guestResult(context) : null,
      field: (context, height) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(L.t('spatialFourLampsRules'), textAlign: TextAlign.center),
              const SizedBox(height: 10),
              if (readings == null) ...[
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  children: [
                    for (var i = 0; i < 4; i++)
                      FilterChip(
                        key: ValueKey('lamps-switch-$i'),
                        label: Text('${i + 1}'),
                        selected: _puzzle.isOn(i),
                        onSelected: (_) => _edit(() => _puzzle.toggle(i)),
                      ),
                  ],
                ),
                Text('${L.t('spatialLampMinutes')} $_minutes'),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  children: [
                    OutlinedButton(
                      key: const ValueKey('lamps-wait'),
                      onPressed: () => _edit(() {
                        _puzzle.waitMinute();
                        _minutes++;
                      }),
                      child: Text(L.t('spatialLampWait')),
                    ),
                    FilledButton(
                      key: const ValueKey('lamps-inspect'),
                      onPressed: () => _edit(_puzzle.inspect),
                      child: Text(L.t('spatialLampInspect')),
                    ),
                  ],
                ),
              ] else ...[
                for (var i = 0; i < readings.length; i++)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        readings[i].on
                            ? Icons.lightbulb
                            : Icons.lightbulb_outline,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          '${'ABCD'[i]} · ${L.t('spatialLampHeat')} ${readings[i].heat}/4',
                        ),
                      ),
                      const SizedBox(width: 10),
                      DropdownButton<int>(
                        key: ValueKey('lamps-match-$i'),
                        value: _assignment[i],
                        hint: const Text('—'),
                        items: [
                          for (var s = 0; s < 4; s++)
                            DropdownMenuItem(value: s, child: Text('${s + 1}')),
                        ],
                        onChanged: _won || !_puzzle.canIdentify
                            ? null
                            : (s) {
                                if (s == null) return;
                                _edit(() {
                                  _assignment[i] = s;
                                  _wrong = false;
                                });
                              },
                      ),
                    ],
                  ),
                if (_won)
                  Text(L.t('spatialLampSolved'))
                else if (!_puzzle.canIdentify)
                  Text(L.t('spatialLampAmbiguous'))
                else ...[
                  if (_wrong) Text(L.t('spatialLampMismatch')),
                  FilledButton(
                    onPressed: _assignment.values.toSet().length == 4
                        ? _submit
                        : null,
                    child: Text(L.t('spatialPuzzleCheck')),
                  ),
                ],
              ],
            ],
          ),
        ),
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
