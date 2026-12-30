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
import '../diogen/logic_model.dart';
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';
import '../spatial_hub/spatial_hud.dart';
import '../sudoku/keypad.dart';
import 'board.dart';
import 'deals.dart';
import 'model.dart';

const invisibleMathraxRoute = '/games/invisible-mathrax';
const invisibleMathraxGameId = 'invisible_mathrax';

class InvisibleMathraxScreen extends StatefulWidget {
  const InvisibleMathraxScreen({super.key, required this.state});

  final SharedState state;

  @override
  State<InvisibleMathraxScreen> createState() => _InvisibleMathraxScreenState();
}

class _InvisibleMathraxScreenState extends State<InvisibleMathraxScreen> {
  late final _personal = SpatialCourse.personal;
  late final _resume = ResumeStore(
    widget.state,
    invisibleMathraxGameId,
    1,
    profile: widget.state.activeProfile,
  );
  late final _ladder = LevelLadder(
    gameId: invisibleMathraxGameId,
    store: SharedLevelStore(widget.state),
    maxLevel: invisibleMathraxCourse.length,
  );
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);
  final _undo = <(List<int>, Set<int>)>[];
  late List<int> _values = _deal.opening();
  Set<int> _invisible = const {};
  Set<int> _conflicts = const {};
  int? _selected;
  var _level = 1;
  var _ready = false;
  var _won = false;
  Future<void> _writes = Future.value();

  InvisibleMathraxDeal get _deal => invisibleMathraxCourse[_level - 1];
  String get _title => L.t('worldInvisibleMathrax');
  String get _rule => L.t('worldInvisibleMathraxRule');
  bool get _readyToCheck =>
      !_values.contains(unentered) && _invisible.length >= _deal.size;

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
      _values = _deal.opening();
      final raw = saved?['values'];
      final marks = saved?['invisible'];
      if (!GamePreset.params.containsKey('menuReplayLevel') &&
          saved?['level'] == _level &&
          raw is List &&
          marks is List &&
          raw.every((v) => v is int) &&
          marks.every((v) => v is int)) {
        final values = raw.cast<int>();
        final invisible = marks.cast<int>().toSet();
        if (_deal.canRestore(values, invisible) &&
            !_deal.solved(values, invisible)) {
          _values = values.toList();
          _invisible = invisible;
          if (_readyToCheck) _conflicts = _deal.conflicts(_values, _invisible);
        }
      }
      _ready = true;
    });
  }

  void _save() {
    if (!_personal) return;
    final values = _values;
    final marks = _invisible.toList();
    final level = _level;
    final opening = _deal.opening();
    final clear =
        _won ||
        (marks.isEmpty &&
            values.indexed.every((entry) => opening[entry.$1] == entry.$2));
    _writes = _writes
        .then((_) async {
          if (clear) {
            await _resume.clear();
          } else {
            await _resume.save({
              'level': level,
              'values': values,
              'invisible': marks,
            });
          }
        })
        .catchError((Object _) {});
  }

  void _start(int level) {
    _completion.reset();
    setState(() {
      _level = level;
      _values = _deal.opening();
      _invisible = const {};
      _conflicts = const {};
      _selected = null;
      _undo.clear();
      _won = false;
    });
    _save();
  }

  void _enter(int digit) {
    final cell = _selected;
    if (cell == null ||
        _deal.givens.containsKey(cell) ||
        _values[cell] == digit) {
      return;
    }
    _edit([..._values]..[cell] = digit, _invisible);
  }

  void _toggle() {
    final cell = _selected;
    if (cell == null) return;
    final marks = {..._invisible};
    if (!marks.remove(cell)) marks.add(cell);
    _edit(_values, marks);
  }

  void _edit(List<int> values, Set<int> invisible) {
    if (_won || !_ready) return;
    setState(() {
      _undo.add((_values, _invisible));
      _values = values;
      _invisible = invisible;
      _won = _readyToCheck && _deal.solved(values, invisible);
      _conflicts = _readyToCheck && !_won
          ? _deal.conflicts(values, invisible)
          : const {};
    });
    _save();
    if (_won) {
      unawaited(_finish());
    } else if (_conflicts.isNotEmpty) {
      unawaited(_completion.rejectBoard());
    } else {
      _completion.editAccepted();
    }
  }

  void _rewind() {
    final (values, marks) = _undo.removeLast();
    setState(() {
      _values = values;
      _invisible = marks;
      _conflicts = _readyToCheck ? _deal.conflicts(values, marks) : const {};
    });
    _completion.editAccepted();
    _save();
  }

  Future<void> _finish() async {
    await _completion.saveInlineWin(stars: 3);
    if (mounted) setState(() {});
  }

  NativeSpatialLesson _lesson() {
    final example = InvisibleMathraxDeal(
      size: 3,
      givens: const {},
      clues: const [MathraxClue(0, MathraxOperation.sum, 2)],
    );
    return NativeSpatialLesson([
      (
        explanation: L.t('worldInvisibleMathraxLesson'),
        field: (_, side) => SizedBox.square(
          dimension: side,
          child: InvisibleMathraxBoard(
            deal: example,
            values: const [3, 1, 2, 1, 2, 3, 2, 3, 1],
            invisible: const {0},
          ),
        ),
      ),
    ]);
  }

  Widget _keys() => SudokuKeys(
    n: _deal.size,
    maxRows: 1,
    enabled: _selected != null && !_deal.givens.containsKey(_selected),
    digitKey: sudokuDigitKeys('invisible-mathrax'),
    onDigit: _enter,
    onErase: null,
    onPaint: (_) {},
  );

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _ready,
    rule: _rule,
    route: invisibleMathraxRoute,
    prepare: _start,
    nativeLesson: _lesson,
    levelPreview: (level) {
      final deal = invisibleMathraxCourse[level - 1];
      return SizedBox(
        height: 150,
        child: InvisibleMathraxBoard(deal: deal, values: deal.opening()),
      );
    },
    game: GameShell(
      title: _title,
      onRules: () => showGameRules(context, title: _title, ruleText: _rule),
      hud: [
        spatialLevelHud(_level - 1, invisibleMathraxCourse.length),
        HudItem(
          icon: Icons.visibility_off_outlined,
          label: L.t('worldInvisibleMathraxMark'),
          value: '${_invisible.length}/${_deal.size}',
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
      field: (context, _) => !_ready
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Expanded(
                    child: InvisibleMathraxBoard(
                      deal: _deal,
                      values: _values,
                      invisible: _invisible,
                      conflicts: _conflicts,
                      selected: _won ? null : _selected,
                      onCell: _won
                          ? null
                          : (cell) => setState(() => _selected = cell),
                    ),
                  ),
                  if (!_won) ...[
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        _conflicts.isEmpty
                            ? L.t('worldInvisibleMathraxPrompt')
                            : L.t('worldInvisibleMathraxWrong'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    _keys(),
                  ],
                ],
              ),
            ),
      auxRow: !_ready || _won
          ? null
          : AuxBar(
              children: [
                AuxAction(
                  key: const Key('invisible-mathrax-toggle'),
                  label: L.t('worldInvisibleMathraxMark'),
                  icon: Icons.visibility_off_outlined,
                  onPressed: _selected == null ? null : _toggle,
                  active: _invisible.contains(_selected),
                ),
                AuxAction(
                  label: L.t('a11yErase'),
                  icon: Icons.backspace_outlined,
                  onPressed:
                      _selected == null || _deal.givens.containsKey(_selected)
                      ? null
                      : () => _enter(unentered),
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
                if (_level == invisibleMathraxCourse.length) {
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
