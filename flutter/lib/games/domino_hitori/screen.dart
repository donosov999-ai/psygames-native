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

const dominoHitoriRoute = '/games/domino-hitori';
const dominoHitoriGameId = 'domino_hitori';

class DominoHitoriScreen extends StatefulWidget {
  const DominoHitoriScreen({super.key, required this.state});

  final SharedState state;

  @override
  State<DominoHitoriScreen> createState() => _DominoHitoriScreenState();
}

class _DominoHitoriScreenState extends State<DominoHitoriScreen> {
  late final _personal = SpatialCourse.personal;
  late final _resume = ResumeStore(
    widget.state,
    dominoHitoriGameId,
    1,
    profile: widget.state.activeProfile,
  );
  late final _ladder = LevelLadder(
    gameId: dominoHitoriGameId,
    store: SharedLevelStore(widget.state),
    maxLevel: dominoHitoriCourse.length,
  );
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);
  final _shaded = <int>{};
  final _undo = <int>[];
  int _level = 1;
  bool _ready = false;
  bool _won = false;
  Future<void> _writes = Future.value();

  DominoHitoriPuzzle get _puzzle => dominoHitoriCourse[_level - 1];
  String get _rule => L.t('worldDominoHitoriRule');
  String get _title => L.t('worldDominoHitori');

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
      final marks = saved?['shaded'];
      if (!GamePreset.params.containsKey('menuReplayLevel') &&
          saved?['level'] == _level &&
          marks is List &&
          marks.every((cell) => cell is int && _puzzle.contains(cell))) {
        final restored = marks.cast<int>().toSet();
        if (!_puzzle.won(restored)) _shaded.addAll(restored);
      }
      _ready = true;
    });
  }

  void _save() {
    if (!_personal) return;
    final level = _level;
    final marked = _shaded.toList()..sort();
    final clear = _won || marked.isEmpty;
    _writes = _writes
        .then((_) async {
          if (clear) {
            await _resume.clear();
          } else {
            await _resume.save({'level': level, 'shaded': marked});
          }
        })
        .catchError((Object _) {});
  }

  void _start(int level) {
    _completion.reset();
    setState(() {
      _level = level;
      _shaded.clear();
      _undo.clear();
      _won = false;
    });
    _save();
  }

  void _toggle(int cell) {
    if (!_shaded.remove(cell)) _shaded.add(cell);
  }

  void _mark(int cell) {
    if (!_ready || _won || !_puzzle.contains(cell)) return;
    setState(() {
      _toggle(cell);
      _undo.add(cell);
      _won = _puzzle.won(_shaded);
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
    final sample = DominoHitoriPuzzle(
      side: 3,
      numbers: const [3, 3, 3, 2, 3, 1, 3, 1, 2],
    );
    Widget frame(double side, Set<int> shaded) => SizedBox.square(
      dimension: side,
      child: DominoHitoriBoard(puzzle: sample, shaded: shaded),
    );
    return NativeSpatialLesson([
      (
        explanation: L.t('worldDominoHitoriLessonRepeat'),
        field: (_, side) => frame(side, {}),
      ),
      (
        explanation: L.t('worldDominoHitoriLessonDomino'),
        field: (_, side) => frame(side, {0, 1}),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return SpatialCourse(
      ladder: _ladder,
      ready: _ready,
      rule: _rule,
      route: dominoHitoriRoute,
      prepare: _start,
      nativeLesson: _lesson,
      levelPreview: (level) => SizedBox(
        height: 150,
        child: DominoHitoriBoard(puzzle: dominoHitoriCourse[level - 1]),
      ),
      game: GameShell(
        title: _title,
        onRules: () => showGameRules(context, title: _title, ruleText: _rule),
        hud: [spatialLevelHud(_level - 1, dominoHitoriCourse.length)],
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
                      child: DominoHitoriBoard(
                        puzzle: _puzzle,
                        shaded: _shaded,
                        onTap: _won ? null : _mark,
                      ),
                    ),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        _puzzle
                                .dominoComponents(_shaded)
                                .any((part) => part.length > 2)
                            ? L.t('worldDominoHitoriWrong')
                            : L.t('worldDominoHitoriPrompt'),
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
                  if (_level == dominoHitoriCourse.length) {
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
