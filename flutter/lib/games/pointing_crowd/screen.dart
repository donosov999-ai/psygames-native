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
import 'board.dart';
import 'deals.dart';
import 'model.dart';

const pointingCrowdRoute = '/games/pointing-crowd';
const pointingCrowdGameId = 'pointing_crowd';

class PointingCrowdScreen extends StatefulWidget {
  const PointingCrowdScreen({super.key, required this.state});

  final SharedState state;

  @override
  State<PointingCrowdScreen> createState() => _PointingCrowdScreenState();
}

class _PointingCrowdScreenState extends State<PointingCrowdScreen> {
  late final _personal = SpatialCourse.personal;
  late final _resume = ResumeStore(
    widget.state,
    pointingCrowdGameId,
    1,
    profile: widget.state.activeProfile,
  );
  late final _ladder = LevelLadder(
    gameId: pointingCrowdGameId,
    store: SharedLevelStore(widget.state),
    maxLevel: pointingCrowdCourse.length,
  );
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);
  final _marked = <int>{};
  final _undo = <int>[];
  int _level = 1;
  bool _ready = false;
  bool _won = false;
  Future<void> _writes = Future.value();

  PointingCrowdPuzzle get _puzzle => pointingCrowdCourse[_level - 1];
  String get _rule => L.t('worldPointingCrowdRule');
  String get _title => L.t('worldPointingCrowd');

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  Future<void> _open() async {
    await _ladder.load();
    if (!mounted) return;
    final saved = _personal ? _resume.peek() : null;
    setState(() {
      _level = _completion.playingLevel;
      final marks = saved?['marked'];
      if (!GamePreset.params.containsKey('menuReplayLevel') &&
          saved?['level'] == _level &&
          marks is List &&
          marks.every((cell) => cell is int && _puzzle.canMark(cell))) {
        final restored = marks.cast<int>().toSet();
        if (!_puzzle.won(restored)) _marked.addAll(restored);
      }
      _ready = true;
    });
  }

  void _save() {
    if (!_personal) return;
    final level = _level;
    final marked = _marked.toList()..sort();
    final clear = _won || marked.isEmpty;
    _writes = _writes
        .then((_) async {
          if (clear) {
            await _resume.clear();
          } else {
            await _resume.save({'level': level, 'marked': marked});
          }
        })
        .catchError((Object _) {});
  }

  void _start(int level) {
    _completion.reset();
    setState(() {
      _level = level;
      _marked.clear();
      _undo.clear();
      _won = false;
    });
    _save();
  }

  void _toggle(int cell) {
    if (!_marked.remove(cell)) _marked.add(cell);
  }

  void _mark(int cell) {
    if (!_ready || _won || !_puzzle.canMark(cell)) return;
    setState(() {
      _toggle(cell);
      _undo.add(cell);
      _won = _puzzle.won(_marked);
    });
    _save();
    if (_won) {
      unawaited(_finish());
    } else {
      _completion.editAccepted();
    }
  }

  void _rewind() {
    setState(() => _toggle(_undo.removeLast()));
    _completion.editAccepted();
    _save();
  }

  Future<void> _finish() async {
    await _completion.saveInlineWin(stars: 3);
    if (mounted) setState(() {});
  }

  NativeSpatialLesson _lesson() {
    final sample = PointingCrowdPuzzle(
      radius: 1,
      arrows: {3: CrowdDirection.east},
    );
    Widget frame(double side, Set<int> marked) => SizedBox.square(
      dimension: side,
      child: PointingCrowdBoard(puzzle: sample, marked: marked),
    );
    return NativeSpatialLesson([
      (
        explanation: L.t('worldPointingCrowdLessonTie'),
        field: (_, side) => frame(side, {0, 4}),
      ),
      (
        explanation: L.t('worldPointingCrowdLessonPeak'),
        field: (_, side) => frame(side, {4}),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final matches = _puzzle.arrows.keys
        .where((cell) => _puzzle.satisfied(cell, _marked))
        .length;
    final tied = _puzzle.arrows.keys.any(
      (cell) => _puzzle.tiesAtArrow(cell, _marked),
    );
    return SpatialCourse(
      ladder: _ladder,
      ready: _ready,
      rule: _rule,
      route: pointingCrowdRoute,
      prepare: _start,
      nativeLesson: _lesson,
      levelPreview: (level) => SizedBox(
        height: 150,
        child: PointingCrowdBoard(puzzle: pointingCrowdCourse[level - 1]),
      ),
      game: GameShell(
        title: _title,
        onRules: () => showGameRules(context, title: _title, ruleText: _rule),
        hud: [
          spatialLevelHud(_level - 1, pointingCrowdCourse.length),
          HudItem(
            label: L.t('worldPointingCrowdMatched'),
            value: '$matches/${_puzzle.arrows.length}',
            widthSample: '88/88',
            icon: Icons.alt_route_rounded,
          ),
        ],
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
        field: (_, _) => !_ready
            ? const Center(child: CircularProgressIndicator())
            : Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Expanded(
                      child: PointingCrowdBoard(
                        puzzle: _puzzle,
                        marked: _marked,
                        onMark: _won ? null : _mark,
                      ),
                    ),
                    Text(
                      tied
                          ? L.t('worldPointingCrowdTie')
                          : L.t('worldPointingCrowdPrompt'),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
        auxRow: !_ready || _won
            ? null
            : AuxBar(
                children: [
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
                  if (_level == pointingCrowdCourse.length) {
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
  }

  @override
  void dispose() {
    _completion.dispose();
    super.dispose();
  }
}
