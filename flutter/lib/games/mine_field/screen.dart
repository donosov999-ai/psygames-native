import 'dart:async';

import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/game_colors.dart';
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

const mineFieldRoute = '/games/mine-field';
const mineFieldGameId = 'mine_field';

class MineFieldScreen extends StatefulWidget {
  const MineFieldScreen({super.key, required this.state});

  final SharedState state;

  @override
  State<MineFieldScreen> createState() => _MineFieldScreenState();
}

class _MineFieldScreenState extends State<MineFieldScreen> {
  late final _personal = SpatialCourse.personal;
  late final _resume = ResumeStore(
    widget.state,
    mineFieldGameId,
    1,
    profile: widget.state.activeProfile,
  );
  late final _ladder = LevelLadder(
    gameId: mineFieldGameId,
    store: SharedLevelStore(widget.state),
    maxLevel: mineFieldCourse.length,
  );
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);
  final _undo = <({Set<int> mines, List<int> path})>[];

  var _round = MineFieldRound(mineFieldCourse.first);
  var _level = 1;
  var _ready = false;
  var _won = false;
  var _mineTool = true;
  int? _rejected;
  Future<void> _writes = Future.value();

  String get _title => L.t('worldMineField');
  String get _rule => L.t('worldMineFieldRule');

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  Future<void> _open() async {
    await _ladder.load();
    if (!mounted) return;
    final level = _completion.playingLevel;
    final puzzle = mineFieldCourse[level - 1];
    final draft = _personal ? _resume.peek() : null;
    final mines = draft?['mines'];
    final path = draft?['path'];
    final restored =
        draft?['level'] == level &&
            !GamePreset.params.containsKey('menuReplayLevel') &&
            mines is List &&
            mines.every((value) => value is int) &&
            path is List &&
            path.every((value) => value is int)
        ? MineFieldRound(
            puzzle,
            mines: mines.cast<int>().toSet(),
            path: path.cast<int>(),
          )
        : MineFieldRound(puzzle);
    setState(() {
      _level = level;
      _round = restored.solved ? MineFieldRound(puzzle) : restored;
      _ready = true;
    });
  }

  void _save() {
    if (!_personal) return;
    final level = _level;
    final mines = _round.mines.toList()..sort();
    final path = _round.path;
    final clear = _won || mines.isEmpty && path.length == 1;
    _writes = _writes
        .then((_) async {
          if (clear) {
            await _resume.clear();
          } else {
            await _resume.save({'level': level, 'mines': mines, 'path': path});
          }
        })
        .catchError((Object _) {});
  }

  void _deal(int level) {
    _completion.reset();
    setState(() {
      _level = level;
      _round = MineFieldRound(mineFieldCourse[level - 1]);
      _mineTool = true;
      _won = false;
      _rejected = null;
      _undo.clear();
    });
    _save();
  }

  void _tap(int cell) {
    if (!_ready || _won) return;
    final snapshot = (mines: _round.mines, path: _round.path);
    final changed = _mineTool ? _round.toggleMine(cell) : _round.trace(cell);
    if (!changed) {
      setState(() => _rejected = cell);
      unawaited(_completion.rejectBoard());
      return;
    }
    setState(() {
      _undo.add(snapshot);
      _rejected = null;
      _won = _round.solved;
    });
    _save();
    if (_won) {
      unawaited(_finish());
    } else {
      _completion.editAccepted();
    }
  }

  void _undoMove() {
    final snapshot = _undo.removeLast();
    setState(() {
      _round = MineFieldRound(
        _round.puzzle,
        mines: snapshot.mines,
        path: snapshot.path,
      );
      _rejected = null;
    });
    _completion.editAccepted();
    _save();
  }

  Future<void> _finish() async {
    await _completion.saveInlineWin(stars: 3);
    if (mounted) setState(() {});
  }

  NativeSpatialLesson _lesson() {
    final puzzle = mineFieldCourse.first;
    return NativeSpatialLesson([
      (
        explanation: L.t('worldMineFieldLessonMines'),
        field: (_, side) => SizedBox.square(
          dimension: side,
          child: MineFieldBoard(
            round: MineFieldRound(
              puzzle,
              mines: {3, 4, 10},
              path: [puzzle.start],
            ),
          ),
        ),
      ),
      (
        explanation: L.t('worldMineFieldLessonPath'),
        field: (_, side) => SizedBox.square(
          dimension: side,
          child: MineFieldBoard(
            round: MineFieldRound(
              puzzle,
              mines: {3, 4, 10},
              path: [0, 1, 2, 6],
            ),
          ),
        ),
      ),
    ]);
  }

  void _tool(bool mine) => setState(() {
    _mineTool = mine;
    _rejected = null;
  });

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _ready,
    rule: _rule,
    route: mineFieldRoute,
    prepare: _deal,
    nativeLesson: _lesson,
    levelPreview: (level) => SizedBox(
      height: 150,
      child: MineFieldBoard(round: MineFieldRound(mineFieldCourse[level - 1])),
    ),
    game: GameShell(
      title: _title,
      onRules: () => showGameRules(context, title: _title, ruleText: _rule),
      hud: [spatialLevelHud(_level - 1, mineFieldCourse.length)],
      levelMap: _ready && _personal,
      playLevel: _personal
          ? (level) => SpatialCourse.play(context, _ladder, level, _deal)
          : null,
      pauseActions: [
        PauseAction(
          label: L.t('restart'),
          icon: Icons.refresh_rounded,
          onPressed: () {
            _ladder.restoreAttemptLevel(_level);
            _deal(_level);
          },
        ),
      ],
      field: (context, _) {
        if (!_ready) return const Center(child: CircularProgressIndicator());
        final colors = GameColors.of(context);
        final incomplete = _round.path.last == _round.puzzle.end && !_won;
        return Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Expanded(
                child: MineFieldBoard(
                  round: _round,
                  rejected: _rejected,
                  onCell: _won ? null : _tap,
                ),
              ),
              Semantics(
                liveRegion: true,
                child: Text(
                  _rejected != null
                      ? L.t('worldMineFieldInvalid')
                      : incomplete
                      ? L.t('worldMineFieldCluesIncomplete')
                      : _mineTool
                      ? L.t('worldMineFieldMinePrompt')
                      : L.t('worldMineFieldPathPrompt'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _rejected == null ? colors.onCell : colors.wrongInk,
                  ),
                ),
              ),
            ],
          ),
        );
      },
      auxRow: !_ready || _won
          ? null
          : AuxBar(
              children: [
                AuxAction(
                  key: const Key('mine-field-tool-mine'),
                  icon: Icons.warning_rounded,
                  label: L.t('worldMineFieldMine'),
                  active: _mineTool,
                  onPressed: () => _tool(true),
                ),
                AuxAction(
                  key: const Key('mine-field-tool-path'),
                  icon: Icons.route_rounded,
                  label: L.t('worldMineFieldPath'),
                  active: !_mineTool,
                  onPressed: () => _tool(false),
                ),
                AuxAction(
                  key: const Key('mine-field-undo'),
                  icon: Icons.undo_rounded,
                  label: L.t('btn_undo'),
                  onPressed: _undo.isEmpty ? null : _undoMove,
                ),
              ],
            ),
      toolbar: _won
          ? _completion.inlineResult(
              context,
              playNext: () {
                if (_level == mineFieldCourse.length) {
                  _ladder.restoreAttemptLevel(_level);
                  _deal(_level);
                } else {
                  unawaited(
                    SpatialCourse.play(context, _ladder, _level + 1, _deal),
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
