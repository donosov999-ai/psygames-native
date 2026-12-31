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

const linesweeperRoute = '/games/linesweeper';
const linesweeperGameId = 'linesweeper';

class LinesweeperScreen extends StatefulWidget {
  const LinesweeperScreen({super.key, required this.state});

  final SharedState state;

  @override
  State<LinesweeperScreen> createState() => _LinesweeperScreenState();
}

class _LinesweeperScreenState extends State<LinesweeperScreen> {
  late final _personal = SpatialCourse.personal;
  late final _resume = ResumeStore(
    widget.state,
    linesweeperGameId,
    1,
    profile: widget.state.activeProfile,
  );
  late final _ladder = LevelLadder(
    gameId: linesweeperGameId,
    store: SharedLevelStore(widget.state),
    maxLevel: linesweeperCourse.length,
  );
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);
  var _level = 1;
  List<int> _path = const [];
  var _ready = false;
  var _won = false;
  var _badClosure = false;
  Future<void> _writes = Future.value();

  LinesweeperPuzzle get _puzzle => linesweeperCourse[_level - 1];
  String get _title => L.t('worldLinesweeper');
  String get _rule => L.t('worldLinesweeperRule');

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  Future<void> _open() async {
    await _ladder.load();
    if (!mounted) return;
    final level = _completion.playingLevel;
    final saved = _personal ? _resume.peek() : null;
    final path = saved?['path'];
    setState(() {
      _level = level;
      if (saved?['level'] == level &&
          !GamePreset.params.containsKey('menuReplayLevel') &&
          path is List &&
          path.every((value) => value is int) &&
          _puzzle.canRestore(path.cast<int>())) {
        _path = List.unmodifiable(path.cast<int>());
      }
      _ready = true;
    });
  }

  void _save() {
    if (!_personal) return;
    final level = _level;
    final path = _path;
    final clear = _won || path.isEmpty;
    _writes = _writes
        .then((_) async {
          if (clear) {
            await _resume.clear();
          } else {
            await _resume.save({'level': level, 'path': path});
          }
        })
        .catchError((Object _) {});
  }

  void _start(int level) {
    _completion.reset();
    setState(() {
      _level = level;
      _path = const [];
      _won = false;
      _badClosure = false;
    });
    _save();
  }

  void _tap(int cell) {
    if (!_ready || _won || !_puzzle.canUse(cell)) return;
    if (_path.isNotEmpty && cell == _path.first && _puzzle.canClose(_path)) {
      final won = _puzzle.won(_path);
      setState(() {
        _won = won;
        _badClosure = !won;
      });
      if (won) {
        _save();
        unawaited(_finish());
      } else {
        unawaited(_completion.rejectBoard());
      }
      return;
    }
    if (_path.length > 1 && _path[_path.length - 2] == cell) {
      _undo();
      return;
    }
    if (_path.isEmpty ||
        (!_path.contains(cell) &&
            _puzzle.layout.neighbors(_path.last).contains(cell))) {
      setState(() {
        _path = [..._path, cell];
        _badClosure = false;
      });
      _completion.editAccepted();
      _save();
    }
  }

  void _undo() {
    setState(() {
      _path = _path.sublist(0, _path.length - 1);
      _badClosure = false;
    });
    _completion.editAccepted();
    _save();
  }

  Future<void> _finish() async {
    await _completion.saveInlineWin(stars: 3);
    if (mounted) setState(() {});
  }

  NativeSpatialLesson _lesson() {
    final sample = LinesweeperPuzzle(side: 3, clues: {2: 2, 6: 2});
    return NativeSpatialLesson([
      (
        explanation: L.t('worldLinesweeperRule'),
        field: (_, side) => SizedBox.square(
          dimension: side,
          child: LinesweeperBoard(puzzle: sample),
        ),
      ),
      (
        explanation: L.t('worldLinesweeperLesson'),
        field: (_, side) => SizedBox.square(
          dimension: side,
          child: LinesweeperBoard(
            puzzle: sample,
            path: const [0, 1, 4, 3],
            closed: true,
          ),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _ready,
    rule: _rule,
    route: linesweeperRoute,
    prepare: _start,
    nativeLesson: _lesson,
    levelPreview: (level) => SizedBox(
      height: 150,
      child: LinesweeperBoard(puzzle: linesweeperCourse[level - 1]),
    ),
    game: GameShell(
      title: _title,
      onRules: () => showGameRules(context, title: _title, ruleText: _rule),
      hud: [spatialLevelHud(_level - 1, linesweeperCourse.length)],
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
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Expanded(
                    child: LinesweeperBoard(
                      puzzle: _puzzle,
                      path: _path,
                      closed: _won,
                      showLimits: _badClosure,
                      onTap: _won ? null : _tap,
                    ),
                  ),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _badClosure
                          ? L.t('worldLinesweeperWrong')
                          : _puzzle.canClose(_path)
                          ? L.t('spatialSnakeClose')
                          : L.t('worldLinesweeperPrompt'),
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
                  onPressed: _path.isEmpty ? null : _undo,
                ),
              ],
            ),
      toolbar: _won
          ? _completion.inlineResult(
              context,
              playNext: () {
                if (_level == linesweeperCourse.length) {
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
