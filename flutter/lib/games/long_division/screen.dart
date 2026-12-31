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
import '../sudoku/keypad.dart';
import 'board.dart';
import 'deals.dart';
import 'model.dart';

const longDivisionRoute = '/games/long-division';
const longDivisionGameId = 'long_division';

class LongDivisionScreen extends StatefulWidget {
  const LongDivisionScreen({super.key, required this.state});

  final SharedState state;

  @override
  State<LongDivisionScreen> createState() => _LongDivisionScreenState();
}

class _LongDivisionScreenState extends State<LongDivisionScreen> {
  late final _personal = SpatialCourse.personal;
  late final _resume = ResumeStore(
    widget.state,
    longDivisionGameId,
    1,
    profile: widget.state.activeProfile,
  );
  late final _ladder = LevelLadder(
    gameId: longDivisionGameId,
    store: SharedLevelStore(widget.state),
    maxLevel: longDivisionCourse.length,
  );
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);
  final _undo = <(Map<String, int>, String)>[];
  Map<String, int> _values = const {};
  String? _selected;
  String? _notice;
  var _level = 1;
  var _ready = false;
  var _won = false;
  Future<void> _writes = Future.value();

  LongDivisionDeal get _deal => longDivisionCourse[_level - 1];
  String get _title => L.t('worldLongDivision');
  String get _rule => L.t('worldLongDivisionRule');

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    await _ladder.load();
    if (!mounted) return;
    _level = _completion.playingLevel;
    final saved = _personal ? _resume.peek() : null;
    final values = saved?['letters'];
    final restored = <String, int>{};
    if (!GamePreset.params.containsKey('menuReplayLevel') &&
        saved?['level'] == _level &&
        values is Map) {
      for (final entry in values.entries) {
        final (key, value) = (entry.key, entry.value);
        if (key is! String ||
            value is! int ||
            !_deal.letters.contains(key) ||
            value < 0 ||
            value > 9 ||
            restored.containsValue(value) ||
            (value == 0 && _deal.leadingLetters.contains(key))) {
          restored.clear();
          break;
        }
        restored[key] = value;
      }
    }
    setState(() {
      _values = _deal.solved(restored) ? const {} : restored;
      _selected = _nextLetter();
      _ready = true;
    });
  }

  String _nextLetter() => _deal.letters.firstWhere(
    (letter) => !_values.containsKey(letter),
    orElse: () => _deal.letters.first,
  );

  void _save() {
    if (!_personal) return;
    final level = _level;
    final values = _values;
    final clear = _won || values.isEmpty;
    _writes = _writes
        .then((_) async {
          if (clear) {
            await _resume.clear();
          } else {
            await _resume.save({'level': level, 'letters': values});
          }
        })
        .catchError((Object _) {});
  }

  void _start(int level) {
    _completion.reset();
    setState(() {
      _level = level;
      _values = const {};
      _selected = _nextLetter();
      _notice = null;
      _undo.clear();
      _won = false;
    });
    _save();
  }

  void _enter(int? digit) {
    final letter = _selected;
    if (letter == null || _won || !_ready || _values[letter] == digit) return;
    final otherLetter = digit != null && _values.containsValue(digit);
    final leadingZero = digit == 0 && _deal.leadingLetters.contains(letter);
    if (otherLetter || leadingZero) {
      setState(
        () => _notice = otherLetter
            ? L.t('worldLongDivisionUsed')
            : L.t('worldLongDivisionZero'),
      );
      unawaited(_completion.rejectBoard());
      return;
    }

    setState(() {
      _undo.add((_values, letter));
      _values = {..._values};
      if (digit == null) {
        _values.remove(letter);
      } else {
        _values[letter] = digit;
      }
      _won = _deal.solved(_values);
      final full = _values.length == _deal.letters.length;
      _notice = full && !_won ? L.t('worldLongDivisionWrong') : null;
      if (digit != null && !full) _selected = _nextLetter();
      if (_won) _selected = null;
    });
    _save();
    if (_won) {
      unawaited(_finish());
    } else if (_notice != null) {
      unawaited(_completion.rejectBoard());
    } else {
      _completion.editAccepted();
    }
  }

  void _rewind() {
    final (values, letter) = _undo.removeLast();
    setState(() {
      _values = values;
      _selected = letter;
      _notice = null;
    });
    _completion.editAccepted();
    _save();
  }

  Future<void> _finish() async {
    await _completion.saveInlineWin(stars: 3);
    if (mounted) setState(() {});
  }

  NativeSpatialLesson _lesson() {
    const example = LongDivisionDeal(
      dividend: 'AB',
      divisor: 'C',
      quotient: 'DE',
      steps: [LongDivisionStep(0, 'A', 'C'), LongDivisionStep(1, 'FB', 'FB')],
      remainder: 'G',
    );
    return NativeSpatialLesson([
      (
        explanation: L.t('worldLongDivisionLesson'),
        field: (_, side) => SizedBox.square(
          dimension: side,
          child: const LongDivisionBoard(
            deal: example,
            values: {'A': 5, 'C': 3, 'D': 1},
            selected: 'C',
          ),
        ),
      ),
      (
        explanation: L.t('worldLongDivisionLessonResult'),
        field: (_, side) => SizedBox.square(
          dimension: side,
          child: const LongDivisionBoard(
            deal: example,
            values: {'A': 5, 'B': 4, 'C': 3, 'D': 1, 'E': 8, 'F': 2, 'G': 0},
          ),
        ),
      ),
    ]);
  }

  Widget _keys() => SudokuKeys(
    values: sudokuDecimalDigits,
    firstRowCount: 5,
    maxRows: 2,
    digitKey: sudokuDigitKeys('long-division-key'),
    onDigit: _enter,
    onErase: null,
    onPaint: (_) {},
  );

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _ready,
    rule: _rule,
    route: longDivisionRoute,
    prepare: _start,
    nativeLesson: _lesson,
    levelPreview: (level) => SizedBox(
      height: 150,
      child: LongDivisionBoard(deal: longDivisionCourse[level - 1]),
    ),
    game: GameShell(
      title: _title,
      onRules: () => showGameRules(context, title: _title, ruleText: _rule),
      hud: [spatialLevelHud(_level - 1, longDivisionCourse.length)],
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
                    child: LongDivisionBoard(
                      deal: _deal,
                      values: _values,
                      selected: _selected,
                      onSelect: _won
                          ? null
                          : (letter) => setState(() {
                              _selected = letter;
                              _notice = null;
                            }),
                    ),
                  ),
                  if (!_won) ...[
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        _notice ?? L.t('worldLongDivisionPrompt'),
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
                  icon: Icons.backspace_outlined,
                  label: L.t('a11yErase'),
                  onPressed: _values.containsKey(_selected)
                      ? () => _enter(null)
                      : null,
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
                if (_level == longDivisionCourse.length) {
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
