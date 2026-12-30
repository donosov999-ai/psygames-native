import 'dart:async';

import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_rules.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/resume_store.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../diogen/board_completion.dart';
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';
import '../spatial_hub/spatial_hud.dart';
import 'model.dart';
import 'quad_board.dart';
import 'quad_deals.dart';
import 'quad_fleet.dart';

const quadFleetRoute = '/games/logical-fleet?mode=quad';
const quadFleetGameId = 'logical_fleet_WW-224';

class QuadFleetScreen extends StatefulWidget {
  const QuadFleetScreen({super.key, required this.state});

  final SharedState state;

  @override
  State<QuadFleetScreen> createState() => _QuadFleetScreenState();
}

class _QuadFleetScreenState extends State<QuadFleetScreen> {
  late final _personal = SpatialCourse.personal;
  late final _resume = ResumeStore(
    widget.state,
    quadFleetGameId,
    1,
    profile: widget.state.activeProfile,
  );
  late final _ladder = LevelLadder(
    gameId: quadFleetGameId,
    store: SharedLevelStore(widget.state),
    maxLevel: quadFleetCourse.length,
  );
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);
  final _undo = <(int, int, int)>[];

  int _level = 1;
  int _ink = 1;
  int? _focus;
  bool _ready = false;
  bool _won = false;
  late List<FleetRound> _rounds;
  Future<void> _writes = Future.value();

  QuadFleetPuzzle get _puzzle => quadFleetCourse[_level - 1];
  String get _title => L.t('worldQuadFleet');
  String get _rule => L.t('worldQuadFleetRule');

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  List<FleetRound> _newRounds(QuadFleetPuzzle puzzle, [List<dynamic>? data]) =>
      [
        for (final (i, quadrant) in puzzle.quadrants.indexed)
          FleetRound(quadrant, saved: _savedCells(data?[i])),
      ];

  List<int>? _savedCells(Object? data) =>
      data is List && data.every((value) => value is int)
      ? data.cast<int>()
      : null;

  Future<void> _open() async {
    await _ladder.load();
    if (!mounted) return;
    final level = _completion.playingLevel;
    final saved = _personal ? _resume.peek() : null;
    final cells = saved?['cells'];
    setState(() {
      _level = level;
      _rounds = _newRounds(
        _puzzle,
        saved?['level'] == level &&
                !GamePreset.params.containsKey('menuReplayLevel') &&
                cells is List &&
                cells.length == 4
            ? cells
            : null,
      );
      if (_puzzle.won(_rounds.map((round) => round.positions).toList())) {
        _rounds = _newRounds(_puzzle);
      }
      _ready = true;
    });
  }

  void _save() {
    if (!_personal) return;
    final level = _level;
    final cells = [
      for (final round in _rounds) [...round.cells],
    ];
    final clear = _won;
    _writes = _writes
        .then((_) async {
          if (clear) {
            await _resume.clear();
          } else {
            await _resume.save({'level': level, 'cells': cells});
          }
        })
        .catchError((Object _) {});
  }

  void _start(int level) {
    _completion.reset();
    setState(() {
      _level = level;
      _rounds = _newRounds(_puzzle);
      _undo.clear();
      _won = false;
      _focus = null;
      _ink = 1;
    });
    _save();
  }

  void _paint(int quadrant, FleetCell cell) {
    if (_won) return;
    final round = _rounds[quadrant];
    final index = round.index(cell);
    final before = round.cells[index];
    setState(() {
      round.mark(cell, _ink);
      _undo.add((quadrant, index, before));
      _won = _puzzle.won(_rounds.map((item) => item.positions).toList());
    });
    _save();
    if (_won) {
      unawaited(_finish());
    } else {
      _completion.editAccepted();
    }
  }

  void _rewind() {
    final (quad, cell, ink) = _undo.removeLast();
    setState(() {
      _rounds[quad].cells[cell] = ink;
      if (_focus != null) _focus = quad;
    });
    _completion.editAccepted();
    _save();
  }

  Future<void> _finish() async {
    await _completion.saveInlineWin(stars: 3);
    if (mounted) setState(() {});
  }

  NativeSpatialLesson _lesson() {
    final sample = quadFleetCourse.first;
    return NativeSpatialLesson([
      (
        explanation: L.t('worldQuadFleetRule'),
        field: (_, side) => SizedBox.square(
          dimension: side,
          child: QuadFleetBoard(puzzle: sample, rounds: _newRounds(sample)),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _ready,
    route: quadFleetRoute,
    rule: _rule,
    prepare: _start,
    nativeLesson: _lesson,
    levelPreview: (level) => SizedBox.square(
      dimension: 180,
      child: QuadFleetBoard(
        puzzle: quadFleetCourse[level - 1],
        rounds: _newRounds(quadFleetCourse[level - 1]),
      ),
    ),
    game: GameShell(
      title: _title,
      onRules: () => showGameRules(context, title: _title, ruleText: _rule),
      hud: [spatialLevelHud(_level - 1, quadFleetCourse.length)],
      levelMap: _ready && _personal,
      playLevel: _personal
          ? (level) => SpatialCourse.play(context, _ladder, level, _start)
          : null,
      pauseActions: [
        PauseAction(
          label: L.t('restart'),
          icon: Icons.refresh_rounded,
          onPressed: () {
            _ladder.restoreAttemptLevel(_level);
            _start(_level);
          },
        ),
      ],
      field: (context, _) => !_ready
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                children: [
                  Wrap(
                    spacing: 5,
                    children: [
                      ChoiceChip(
                        key: const Key('quad-fleet-all'),
                        label: Text(L.t('worldQuadFleetAll')),
                        selected: _focus == null,
                        onSelected: (_) => setState(() => _focus = null),
                      ),
                      for (var i = 0; i < 4; i++)
                        ChoiceChip(
                          key: ValueKey('quad-fleet-focus-$i'),
                          label: Text('${i + 1}'),
                          selected: _focus == i,
                          onSelected: (_) => setState(() => _focus = i),
                        ),
                    ],
                  ),
                  Text(
                    '${L.t('worldFleetRetrogradeRoster')} ${_puzzle.quadrants.first.fleets.single.join(' · ')}',
                  ),
                  Expanded(
                    child: QuadFleetBoard(
                      puzzle: _puzzle,
                      rounds: _rounds,
                      focus: _focus,
                      onMark: _won ? null : _paint,
                    ),
                  ),
                  if (!_won &&
                      _rounds.indexed.every(
                        (entry) =>
                            _puzzle.solvedQuadrant(
                              entry.$1,
                              entry.$2.positions,
                            ) !=
                            null,
                      ))
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        L.t('worldQuadFleetSeamWrong'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                ],
              ),
            ),
      auxRow: !_ready || _won
          ? null
          : AuxBar(
              children: [
                AuxAction(
                  icon: Icons.directions_boat_filled,
                  label: L.t('diogenUiLogicalFleetShip'),
                  active: _ink == 1,
                  onPressed: () => setState(() => _ink = 1),
                ),
                AuxAction(
                  icon: Icons.waves_rounded,
                  label: L.t('diogenUiLogicalFleetWater'),
                  active: _ink == 2,
                  onPressed: () => setState(() => _ink = 2),
                ),
                AuxAction(
                  icon: Icons.undo_rounded,
                  label: L.t('btn_undo'),
                  onPressed: _undo.isEmpty ? null : _rewind,
                ),
              ],
            ),
      toolbar: _won
          ? _completion.inlineResult(
              context,
              playNext: () {
                if (_level == quadFleetCourse.length) {
                  _ladder.restoreAttemptLevel(_level);
                  _start(_level);
                } else {
                  unawaited(
                    SpatialCourse.play(context, _ladder, _level + 1, _start),
                  );
                }
              },
            )
          : null,
    ),
  );

  @override
  void dispose() {
    _completion.dispose();
    super.dispose();
  }
}
