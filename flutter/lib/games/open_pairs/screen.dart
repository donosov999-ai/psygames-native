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

const openPairsRoute = '/games/open-pairs';
const _gameId = 'open_pairs';

class OpenPairsScreen extends StatefulWidget {
  const OpenPairsScreen({super.key, required this.state});
  final SharedState state;

  @override
  State<OpenPairsScreen> createState() => _OpenPairsScreenState();
}

class _OpenPairsScreenState extends State<OpenPairsScreen> {
  late final _personal = SpatialCourse.personal;
  late final _resume = ResumeStore(
    widget.state,
    _gameId,
    1,
    profile: widget.state.activeProfile,
  );
  late final _ladder = LevelLadder(
    gameId: _gameId,
    store: SharedLevelStore(widget.state),
    maxLevel: openPairsCourse.length,
  );
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);
  final _pairs = <(int, int)>[];
  var _wrong = <int>{};
  int? _selected;
  var _level = 1;
  var _ready = false;
  var _won = false;
  Future<void> _writes = Future.value();

  OpenPairsPuzzle get _puzzle => openPairsCourse[_level - 1];
  Set<int> get _found => {
    for (final (a, b) in _pairs) ...[a, b],
  };
  String get _title => L.t('worldOpenPairs');
  String get _rule => L.t('worldOpenPairsRule');

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  Future<void> _open() async {
    await _ladder.load();
    if (!mounted) return;
    final draft = _personal ? _resume.peek() : null;
    setState(() {
      _level = _completion.playingLevel;
      if (!GamePreset.params.containsKey('menuReplayLevel') &&
          draft?['level'] == _level) {
        final stored = draft?['pairs'];
        if (stored is! List) {
          _ready = true;
          return;
        }
        final pairs = [
          for (final item in stored)
            if (item case [final int a, final int b] when _puzzle.matches(a, b))
              (a, b),
        ];
        final marks = {
          for (final (a, b) in pairs) ...[a, b],
        };
        if (stored.length == pairs.length &&
            marks.length == 2 * pairs.length &&
            _puzzle.validFound(marks) &&
            !_puzzle.solved(marks)) {
          _pairs.addAll(pairs);
          if (draft?['selected'] case final int index
              when index >= 0 &&
                  index < _puzzle.pictures.length &&
                  !marks.contains(index)) {
            _selected = index;
          }
        }
      }
      _ready = true;
    });
  }

  void _save() {
    if (!_personal) return;
    final level = _level;
    final selected = _selected;
    final pairs = [
      for (final (a, b) in _pairs) [a, b],
    ];
    final clear = _won || (pairs.isEmpty && selected == null);
    _writes = _writes
        .then((_) async {
          if (clear) {
            await _resume.clear();
          } else {
            await _resume.save({
              'level': level,
              'pairs': pairs,
              'selected': selected,
            });
          }
        })
        .catchError((Object _) {});
  }

  void _start(int level) {
    _completion.reset();
    setState(() {
      _level = level;
      _pairs.clear();
      _selected = null;
      _wrong = {};
      _won = false;
    });
    _save();
  }

  void _pick(int index) {
    if (_won || _found.contains(index)) return;
    final first = _selected;
    final matches = first != null && _puzzle.matches(first, index);
    setState(() {
      _wrong = {};
      if (first == null) {
        _selected = index;
      } else {
        _selected = null;
        if (matches) {
          _pairs.add((first, index));
          _won = _puzzle.solved(_found);
        } else if (first != index) {
          _wrong = {first, index};
        }
      }
    });
    _save();
    if (_won) {
      unawaited(_finish());
    } else if (_wrong.isNotEmpty) {
      unawaited(_completion.rejectBoard());
    } else {
      _completion.editAccepted();
    }
  }

  void _undo() {
    setState(() {
      if (_selected != null) {
        _selected = null;
      } else {
        _pairs.removeLast();
      }
      _wrong = {};
    });
    _completion.editAccepted();
    _save();
  }

  Future<void> _finish() async {
    await _completion.saveInlineWin(stars: 3);
    if (mounted) setState(() {});
  }

  NativeSpatialLesson _lesson() {
    final lesson = OpenPairsPuzzle(
      side: 2,
      pictures: const [
        '1002',
        '0102',
        '1002',
        '2010',
        '0220',
        '0201',
        '0201',
        '2010',
        '2001',
      ],
    );
    return NativeSpatialLesson([
      (
        explanation: L.t('worldOpenPairsLessonMatch'),
        field: (_, side) => SizedBox.square(
          dimension: side,
          child: OpenPairsBoard(puzzle: lesson, found: const {0, 2}),
        ),
      ),
      (
        explanation: L.t('worldOpenPairsLessonRotate'),
        field: (_, side) => SizedBox.square(
          dimension: side,
          child: OpenPairsBoard(puzzle: lesson, wrong: const {3, 5}),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _ready,
    rule: _rule,
    route: openPairsRoute,
    prepare: _start,
    nativeLesson: _lesson,
    levelPreview: (level) => SizedBox(
      height: 145,
      child: OpenPairsBoard(puzzle: openPairsCourse[level - 1]),
    ),
    game: GameShell(
      title: _title,
      onRules: () => showGameRules(context, title: _title, ruleText: _rule),
      hud: [
        spatialLevelHud(_level - 1, openPairsCourse.length),
        HudItem(
          label: L.t('worldOpenPairs'),
          value: '${_pairs.length}/${OpenPairsPuzzle.requiredPairs}',
          widthSample: '8/8',
          icon: Icons.link_rounded,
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
      auxRow: _ready && !_won
          ? AuxBar(
              children: [
                AuxAction(
                  key: const ValueKey('open-pairs-undo'),
                  icon: Icons.undo_rounded,
                  label: L.t('btn_undo'),
                  onPressed: _pairs.isEmpty && _selected == null ? null : _undo,
                ),
              ],
            )
          : null,
      toolbar: _completion.inlineResult(
        context,
        playNext: () {
          if (_level == openPairsCourse.length) {
            _ladder.restoreAttemptLevel(_level);
            _start(_level);
          } else {
            unawaited(SpatialCourse.play(context, _ladder, _level + 1, _start));
          }
        },
      ),
      field: (_, _) => !_ready
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Expanded(
                    child: OpenPairsBoard(
                      puzzle: _puzzle,
                      selected: _selected,
                      found: _found,
                      wrong: _wrong,
                      onPick: _won ? null : _pick,
                    ),
                  ),
                  SizedBox(
                    height: 40,
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        _wrong.isEmpty
                            ? L.t('worldOpenPairsPrompt')
                            : L.t('worldOpenPairsWrong'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              ),
            ),
    ),
  );

  @override
  void dispose() {
    _completion.dispose();
    super.dispose();
  }
}
