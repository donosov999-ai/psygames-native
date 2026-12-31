import 'dart:async';

import 'package:flutter/material.dart';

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
import '../sudoku/keypad.dart';
import 'board.dart';
import 'deals.dart';
import 'model.dart';

const rectangleCountRoute = '/games/rectangle-count';
const _gameId = 'rectangle_count';

class RectangleCountScreen extends StatefulWidget {
  const RectangleCountScreen({super.key, required this.state});

  final SharedState state;

  @override
  State<RectangleCountScreen> createState() => _RectangleCountScreenState();
}

class _RectangleCountScreenState extends State<RectangleCountScreen> {
  late final _personal = SpatialCourse.personal;
  late final _resume = ResumeStore(
    widget.state,
    _gameId,
    1,
    profile: widget.state.activeProfile,
  );
  late final _store = SharedLevelStore(widget.state);
  late final _ladder = LevelLadder(
    gameId: _gameId,
    store: _store,
    maxLevel: rectangleCountCourse.length,
  );
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);
  var _level = 1;
  var _answer = '';
  var _ready = false;
  var _won = false;
  Future<void> _writes = Future.value();

  RectangleFigure get _figure => rectangleCountCourse[_level - 1];
  String get _title => L.t('worldRectangleCount');
  String get _rule => L.t('worldRectangleCountRule');
  bool get _incorrect => _answer.length == 2 && !_won;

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
    final draft = saved?['input'];
    final replay = GamePreset.params.containsKey('menuReplayLevel');
    setState(() {
      _level = level;
      if (!replay &&
          saved?['level'] == level &&
          draft is String &&
          RegExp(r'^\d{1,2}$').hasMatch(draft)) {
        // A correct terminal answer is owned by the ladder, never replayed
        // into a second win after restarting the app.
        if (!rectangleCountCourse[level - 1].accepts(int.parse(draft))) {
          _answer = draft;
        }
      }
      _ready = true;
    });
  }

  void _writeDraft() {
    if (!_personal) return;
    final level = _level;
    final answer = _answer;
    final clear = _won || answer.isEmpty;
    _writes = _writes
        .then((_) async {
          if (clear) {
            await _resume.clear();
          } else {
            await _resume.save({'level': level, 'input': answer});
          }
        })
        .catchError((Object _) {});
  }

  void _deal(int level) {
    _completion.reset();
    setState(() {
      _level = level;
      _answer = '';
      _won = false;
    });
    _writeDraft();
  }

  void _digit(int digit) {
    if (!_ready || _won) return;
    final next = _answer.length == 2 ? '$digit' : '$_answer$digit';
    final won = next.length == 2 && _figure.accepts(int.parse(next));
    setState(() {
      _answer = next;
      _won = won;
    });
    _writeDraft();
    if (won) {
      unawaited(_finish());
    } else if (next.length == 2) {
      unawaited(_completion.rejectBoard());
    } else {
      _completion.editAccepted();
    }
  }

  void _erase() {
    if (_answer.isEmpty || _won) return;
    setState(() => _answer = _answer.substring(0, _answer.length - 1));
    _completion.editAccepted();
    _writeDraft();
  }

  Future<void> _finish() async {
    await _completion.saveInlineWin(stars: 3);
    if (mounted) setState(() {});
  }

  NativeSpatialLesson _lesson() {
    final figure = RectangleFigure(
      width: 3,
      height: 1,
      horizontal: {
        for (final row in [0, 1])
          for (var column = 0; column < 3; column++) (row: row, column: column),
      },
      vertical: {
        for (var column = 0; column <= 3; column++) (row: 0, column: column),
      },
    );
    return NativeSpatialLesson([
      (
        explanation: L.t('worldRectangleCountLessonSquare'),
        field: (_, side) => SizedBox.square(
          dimension: side,
          child: RectangleCountBoard(
            figure: figure,
            highlight: (top: 0, left: 0, bottom: 1, right: 1),
          ),
        ),
      ),
      (
        explanation: L.t('worldRectangleCountLessonSpan'),
        field: (_, side) => SizedBox.square(
          dimension: side,
          child: RectangleCountBoard(
            figure: figure,
            highlight: (top: 0, left: 0, bottom: 1, right: 3),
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
    route: rectangleCountRoute,
    prepare: _deal,
    nativeLesson: _lesson,
    levelPreview: (level) => SizedBox(
      height: 145,
      child: RectangleCountBoard(figure: rectangleCountCourse[level - 1]),
    ),
    game: GameShell(
      title: _title,
      onRules: () => showGameRules(context, title: _title, ruleText: _rule),
      hud: [spatialLevelHud(_level - 1, rectangleCountCourse.length)],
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
        return Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Expanded(child: RectangleCountBoard(figure: _figure)),
              Semantics(
                liveRegion: true,
                child: Text(
                  _answer.padRight(2, '·'),
                  key: const Key('rectangle-count-answer'),
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: _incorrect ? colors.wrongInk : colors.onCell,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              SizedBox(
                height: 27,
                child: Text(
                  _incorrect
                      ? L.t('worldRectangleCountWrong')
                      : L.t('worldRectangleCountPrompt'),
                ),
              ),
            ],
          ),
        );
      },
      toolbar: !_ready
          ? null
          : _won
          ? _completion.inlineResult(
              context,
              playNext: () {
                if (_level == rectangleCountCourse.length) {
                  _ladder.restoreAttemptLevel(_level);
                  _deal(_level);
                } else {
                  final next = _level + 1;
                  unawaited(SpatialCourse.play(context, _ladder, next, _deal));
                }
              },
            )
          : SudokuKeys(
              values: sudokuDecimalDigits,
              digitKey: sudokuDigitKeys('rectangle-count'),
              eraseKey: const ValueKey('rectangle-count-erase'),
              firstRowCount: 5,
              maxRows: 2,
              onDigit: _digit,
              onErase: _erase,
              onPaint: (_) {},
            ),
    ),
  );

  @override
  void dispose() {
    _completion.dispose();
    super.dispose();
  }
}
