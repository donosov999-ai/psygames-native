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

const pyramidClimbersRoute = '/games/pyramid-climbers';
const pyramidClimbersGameId = 'pyramid_climbers';

class PyramidClimbersScreen extends StatefulWidget {
  const PyramidClimbersScreen({super.key, required this.state});
  final SharedState state;

  @override
  State<PyramidClimbersScreen> createState() => _PyramidClimbersScreenState();
}

class _PyramidClimbersScreenState extends State<PyramidClimbersScreen> {
  late final _personal = SpatialCourse.personal;
  late final _resume = ResumeStore(
    widget.state,
    pyramidClimbersGameId,
    1,
    profile: widget.state.activeProfile,
  );
  late final _ladder = LevelLadder(
    gameId: pyramidClimbersGameId,
    store: SharedLevelStore(widget.state),
    maxLevel: pyramidClimbersCourse.length,
  );
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);
  final _undo = <List<List<int>>>[];
  late List<List<int>> _paths = _deal.start();
  int? _selected;
  int? _rejected;
  var _level = 1;
  var _ready = false;
  var _won = false;
  Future<void> _writes = Future.value();

  ClimbersDeal get _deal => pyramidClimbersCourse[_level - 1];
  String get _title => L.t('worldPyramidClimbers');
  String get _rule => L.t('worldPyramidClimbersRule');

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    await _ladder.load();
    if (!mounted) return;
    final saved = _personal ? _resume.peek() : null;
    setState(() {
      _level = _completion.playingLevel;
      _paths = _deal.start();
      final raw = saved?['paths'];
      if (!GamePreset.params.containsKey('menuReplayLevel') &&
          saved?['level'] == _level &&
          raw is List &&
          raw.every((p) => p is List && p.every((i) => i is int))) {
        final paths = [
          for (final path in raw) (path as List).cast<int>().toList(),
        ];
        if (_deal.canRestore(paths) && !_deal.solved(paths)) _paths = paths;
      }
      _ready = true;
    });
  }

  void _start(int level) {
    _completion.reset();
    setState(() {
      _level = level;
      _paths = _deal.start();
      _undo.clear();
      _selected = null;
      _rejected = null;
      _won = false;
    });
    _save();
  }

  void _save() {
    if (!_personal) return;
    final level = _level;
    final paths = _paths;
    final clear = _won || paths.every((path) => path.length == 1);
    _writes = _writes
        .then((_) async {
          if (clear) {
            await _resume.clear();
          } else {
            await _resume.save({'level': level, 'paths': paths});
          }
        })
        .catchError((Object _) {});
  }

  void _tap(int cell) {
    if (!_ready || _won) return;
    final occupied = _paths.indexWhere((path) => path.contains(cell));
    if (occupied != -1) {
      setState(() {
        _selected = occupied;
        _rejected = null;
      });
      return;
    }
    final selected = _selected;
    if (selected == null) return;
    if (!_deal.legalExtension(_paths, selected, cell)) {
      setState(() => _rejected = cell);
      unawaited(_completion.rejectBoard());
      return;
    }
    _edit([..._paths]..[selected] = [..._paths[selected], cell]);
  }

  void _trim() {
    final path = _selected;
    if (path == null || _paths[path].length == 1) return;
    _edit(
      [..._paths]..[path] = _paths[path].sublist(0, _paths[path].length - 1),
    );
  }

  void _edit(List<List<int>> paths) {
    setState(() {
      _undo.add(_paths);
      _paths = paths;
      _rejected = null;
      _won = _deal.solved(paths);
    });
    _save();
    if (_won) {
      unawaited(_finish());
    } else {
      _completion.editAccepted();
    }
  }

  void _rewind() {
    final paths = _undo.removeLast();
    setState(() {
      _paths = paths;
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
    final demo = ClimbersDeal(
      sideLetters: const ['C'],
      baseLetters: const ['AB'],
    );
    return NativeSpatialLesson([
      (
        explanation: L.t('worldPyramidClimbersLesson'),
        field: (_, side) => SizedBox.square(
          dimension: side,
          child: ClimbersBoard(deal: demo, paths: demo.start(), selected: 0),
        ),
      ),
      (
        explanation: L.t('worldPyramidClimbersLessonResult'),
        field: (_, side) => SizedBox.square(
          dimension: side,
          child: ClimbersBoard(
            deal: demo,
            paths: const [
              [1, 0],
              [2],
            ],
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
    route: pyramidClimbersRoute,
    prepare: _start,
    nativeLesson: _lesson,
    levelPreview: (level) {
      final deal = pyramidClimbersCourse[level - 1];
      return SizedBox(
        height: 150,
        child: ClimbersBoard(deal: deal, paths: deal.start()),
      );
    },
    game: GameShell(
      title: _title,
      onRules: () => showGameRules(context, title: _title, ruleText: _rule),
      hud: [
        spatialLevelHud(_level - 1, pyramidClimbersCourse.length),
        HudItem(
          icon: Icons.route_outlined,
          label: L.t('worldPyramidClimbersCoverage'),
          widthSample: '88/88',
          value:
              '${_paths.fold(0, (n, path) => n + path.length)}/${_deal.cells.length}',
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
                    child: ClimbersBoard(
                      deal: _deal,
                      paths: _paths,
                      selected: _won ? null : _selected,
                      rejected: _rejected,
                      onCell: _won ? null : _tap,
                    ),
                  ),
                  if (!_won)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        _rejected == null
                            ? L.t('worldPyramidClimbersPrompt')
                            : L.t('worldPyramidClimbersRejected'),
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
                  key: const Key('pyramid-climbers-trim'),
                  icon: Icons.backspace_outlined,
                  label: L.t('worldPyramidClimbersTrim'),
                  onPressed: _selected == null || _paths[_selected!].length < 2
                      ? null
                      : _trim,
                ),
                AuxAction(
                  label: L.t('btn_undo'),
                  icon: Icons.undo_rounded,
                  onPressed: _undo.isEmpty ? null : _rewind,
                ),
              ],
            ),
      toolbar: _won
          ? _completion.inlineResult(
              context,
              playNext: () {
                if (_level == pyramidClimbersCourse.length) {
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
