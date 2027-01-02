import 'dart:async';

import 'package:flutter/material.dart';

import '../../shell/answer_controls.dart';
import '../../shell/answer_feedback.dart' show InlineAnswerCue;
import '../../shell/game_clock.dart';
import '../../shell/game_rules.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../diogen/board_completion.dart';
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';
import '../spatial_hub/spatial_hud.dart';
import '../sudoku/keypad.dart';
import 'archive_exercises.dart';
import 'model.dart';

enum _FlashPhase { waiting, showing, answer }

const _inputAction = -1;

String _weekday(int index) => switch (index) {
  1 => L.t('champMonday'),
  2 => L.t('champTuesday'),
  3 => L.t('champWednesday'),
  4 => L.t('champThursday'),
  5 => L.t('champFriday'),
  6 => L.t('champSaturday'),
  _ => L.t('champSunday'),
};

class ChampionshipCountScreen extends StatefulWidget {
  const ChampionshipCountScreen({
    super.key,
    required this.state,
    required this.mode,
  });

  final SharedState state;
  final ChampionshipCountMode mode;

  @override
  State<ChampionshipCountScreen> createState() =>
      _ChampionshipCountScreenState();
}

class _ChampionshipCountScreenState extends State<ChampionshipCountScreen> {
  late final _ladder = LevelLadder(
    gameId: widget.mode.gameId,
    store: SharedLevelStore(widget.state),
    maxLevel: widget.mode.levelCount,
  );
  late final _completion = DiogenBoardCompletion(widget.state, _ladder);
  var _level = 1;
  var _ready = false;
  var _solved = false;
  var _saving = false;
  var _errors = 0;
  var _digitIndex = 0;
  var _draft = '';
  var _feedback = '';
  var _flashPhase = _FlashPhase.waiting;
  GameTimer? _timer;

  ChampionshipCountMode get _mode => widget.mode;
  bool get _flash => _mode == ChampionshipCountMode.flash;
  bool get _calendar => _mode == ChampionshipCountMode.weekday;
  ArchiveExercise? _exercise(int level) => switch (_mode.exercise) {
    final kind? => archiveExercise(kind, level),
    null => null,
  };
  bool get _canAnswer =>
      _ready && !_solved && (!_flash || _flashPhase == _FlashPhase.answer);

  String get _title => switch (_mode) {
    ChampionshipCountMode.flash => L.t('champFlashTitle'),
    ChampionshipCountMode.weekday => L.t('champCalendarTitle'),
    ChampionshipCountMode.roots => L.t('champRootsTitle'),
    ChampionshipCountMode.signed => L.t('champSignedTitle'),
    ChampionshipCountMode.digits => L.t('champDigitsTitle'),
    ChampionshipCountMode.fractionCompare => L.t('champFractionCompareTitle'),
    ChampionshipCountMode.largestResult => L.t('champLargestResultTitle'),
    ChampionshipCountMode.closestDenominator => L.t('champDenominatorTitle'),
    ChampionshipCountMode.fractionSum => L.t('champFractionSumTitle'),
    ChampionshipCountMode.productRoot => L.t('champProductRootTitle'),
    ChampionshipCountMode.divisionRemainder => L.t('champRemainderTitle'),
    ChampionshipCountMode.productCheck => L.t('champProductCheckTitle'),
  };

  String get _rule => switch (_mode) {
    ChampionshipCountMode.flash => L.t('champFlashRule'),
    ChampionshipCountMode.weekday => L.t('champCalendarRule'),
    ChampionshipCountMode.roots => L.t('champRootsRule'),
    ChampionshipCountMode.signed => L.t('champSignedRule'),
    ChampionshipCountMode.digits => L.t('champDigitsRule'),
    ChampionshipCountMode.fractionCompare => L.t('champFractionCompareRule'),
    ChampionshipCountMode.largestResult => L.t('champLargestResultRule'),
    ChampionshipCountMode.closestDenominator => L.t('champDenominatorRule'),
    ChampionshipCountMode.fractionSum => L.t('champFractionSumRule'),
    ChampionshipCountMode.productRoot => L.t('champProductRootRule'),
    ChampionshipCountMode.divisionRemainder => L.t('champRemainderRule'),
    ChampionshipCountMode.productCheck => L.t('champProductCheckRule'),
  };

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  Future<void> _open() async {
    await _ladder.load();
    if (!mounted) return;
    setState(() {
      _level = _completion.playingLevel;
      _ready = true;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _completion.dispose();
    super.dispose();
  }

  void _start(int level) {
    if (_saving) return;
    _timer?.cancel();
    _completion.reset();
    LessonUsed.reset();
    setState(() {
      _level = level;
      _draft = '';
      _feedback = '';
      _solved = false;
      _errors = 0;
      _flashPhase = _FlashPhase.waiting;
    });
  }

  void _showFlash() {
    if (_flashPhase != _FlashPhase.waiting || _solved) return;
    setState(() {
      _digitIndex = 0;
      _flashPhase = _FlashPhase.showing;
      _feedback = '';
    });
    _timer = gameInterval(const Duration(milliseconds: 950), () {
      if (_digitIndex + 1 < flashRounds[_level - 1].length) {
        setState(() => _digitIndex++);
      } else {
        _timer?.cancel();
        setState(() => _flashPhase = _FlashPhase.answer);
      }
    });
  }

  void _edit(String value) {
    if (!_canAnswer || value.length > 6 || value == _draft) return;
    setState(() {
      _draft = value;
      _feedback = '';
    });
    if (completedChampionshipNumber(_mode, _level, value) case final answer?) {
      unawaited(_answer(answer));
    } else {
      _completion.editAccepted();
    }
  }

  Future<void> _answer(int answer) async {
    if (!_canAnswer) return;
    if (answer != championshipAnswer(_mode, _level)) {
      setState(() {
        _errors++;
        _feedback = L.t('diogenTryAgain');
        if (_flash) {
          _draft = '';
          _flashPhase = _FlashPhase.waiting;
        }
      });
      await _completion.rejectBoard();
      return;
    }
    setState(() {
      _solved = true;
      _saving = true;
      _feedback = '';
    });
    await _completion.saveInlineWin(stars: (3 - _errors).clamp(1, 3));
    if (mounted) setState(() => _saving = false);
  }

  Widget _problem(BuildContext context, int level, {bool preview = false}) {
    final title = Theme.of(context).textTheme.headlineMedium;
    if (_flash) {
      final label = _flashPhase == _FlashPhase.showing
          ? '${flashRounds[level - 1][_digitIndex]}'
          : _flashPhase == _FlashPhase.answer
          ? L.t('champEnterSum')
          : L.f('champFlashLength', {'n': championshipPrompt(_mode, level)});
      return Text(
        label,
        key: const Key('champ-flash-stimulus'),
        style: title,
        textAlign: TextAlign.center,
      );
    }
    final exercise = _exercise(level);
    // Дата — как принято в языке игрока, без дня недели: это и есть ответ.
    String day(DateTime date) =>
        MaterialLocalizations.of(context).formatShortDate(date);
    final prompt = _calendar
        ? day(championshipDate(level))
        : exercise?.prompt ?? championshipPrompt(_mode, level);
    if (prompt.isEmpty) {
      return Text(
        preview ? exercise!.choices.join('\n') : _rule,
        key: const Key('champ-prompt'),
        textAlign: TextAlign.center,
        style: preview ? title : Theme.of(context).textTheme.titleMedium,
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          prompt,
          key: const Key('champ-prompt'),
          style: title,
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
        ),
        if (_calendar)
          Text(
            '${day(championshipAnchor(level))} · '
            '${_weekday(championshipAnchor(level).weekday)}',
            textAlign: TextAlign.center,
          ),
      ],
    );
  }

  Widget _controls(BuildContext context) {
    if (_calendar) {
      return Wrap(
        alignment: WrapAlignment.center,
        spacing: 6,
        runSpacing: 6,
        children: [
          for (var day = 1; day <= 7; day++)
            FilledButton(
              key: ValueKey('champ-day-$day'),
              style: answerControlStyle(
                context,
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              onPressed: _canAnswer ? () => unawaited(_answer(day)) : null,
              child: Text(_weekday(day)),
            ),
        ],
      );
    }
    final choices = _exercise(_level)?.choices ?? const <String>[];
    if (choices.isNotEmpty) {
      return Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (index, option) in choices.indexed)
            FilledButton(
              key: ValueKey('champ-choice-$index'),
              style: answerControlStyle(context),
              onPressed: _canAnswer ? () => unawaited(_answer(index)) : null,
              child: Text(option, textDirection: TextDirection.ltr),
            ),
        ],
      );
    }
    final roots = _mode == ChampionshipCountMode.roots;
    final answer = parseChampionshipAnswer(_mode, _draft);
    final chooseSign = _mode == ChampionshipCountMode.signed && answer == null;
    final action = roots
        ? 'champ-point'
        : chooseSign
        ? 'champ-sign'
        : 'champ-done';
    final decimalPlaces = _draft.contains('.')
        ? _draft.length - _draft.indexOf('.') - 1
        : null;
    final keypad = Directionality(
      textDirection: TextDirection.ltr,
      child: SudokuKeys(
        values: const [...sudokuDecimalDigits, _inputAction],
        firstRowCount: 6,
        digitKey: (value) => value == _inputAction
            ? ValueKey(action)
            : sudokuDigitKeys('champ')(value),
        eraseKey: const Key('champ-erase'),
        enabled: _canAnswer,
        label: (value) => value != _inputAction
            ? '$value'
            : roots
            ? '.'
            : '±',
        icon: (value) => value == _inputAction && !roots && !chooseSign
            ? Icon(Icons.keyboard_return_rounded, semanticLabel: L.t('done'))
            : null,
        canUse: (value) {
          if (value == _inputAction) {
            return roots ? decimalPlaces == null : chooseSign || answer != null;
          }
          return !roots ||
              (decimalPlaces == null ? _draft.length < 2 : decimalPlaces < 2);
        },
        onDigit: (value) {
          if (value != _inputAction) {
            _edit('$_draft$value');
          } else if (roots) {
            _edit(_draft.isEmpty ? '0.' : '$_draft.');
          } else if (chooseSign) {
            _edit(_draft.startsWith('-') ? '' : '-');
          } else if (answer != null) {
            unawaited(_answer(answer));
          }
        },
        onErase: () {
          if (_draft.isNotEmpty) {
            _edit(_draft.substring(0, _draft.length - 1));
          }
        },
        onPaint: (_) {},
      ),
    );
    final chrome = GameShell.auroraFrameOf(context);
    return chrome == null ? keypad : Theme(data: chrome, child: keypad);
  }

  Widget _playfield(BuildContext context, double height) {
    if (!_ready) return const Center(child: CircularProgressIndicator());
    final prompt = [
      _problem(context, _level),
      if (!_calendar && !(_exercise(_level)?.choices.isNotEmpty ?? false))
        Text(
          _draft.isEmpty ? '—' : _draft,
          key: const Key('champ-draft'),
          textDirection: TextDirection.ltr,
          style: Theme.of(context).textTheme.titleLarge,
        ),
      if (_flash)
        SizedBox(
          height: 48,
          child: Center(
            child: FilledButton(
              key: const Key('champ-show'),
              style: answerControlStyle(
                context,
                padding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              onPressed: _flashPhase == _FlashPhase.waiting && !_solved
                  ? _showFlash
                  : null,
              child: Text(L.t('champShow')),
            ),
          ),
        ),
    ];
    final controls = _controls(context);
    final feedback = SizedBox(
      height: 34,
      child: _feedback.isEmpty
          ? null
          : Center(
              child: Semantics(
                liveRegion: true,
                child: Row(
                  key: const Key('champ-feedback-rail'),
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const InlineAnswerCue(right: false),
                    const SizedBox(width: 6),
                    Flexible(child: Text(_feedback, maxLines: 2)),
                  ],
                ),
              ),
            ),
    );
    // Very short accessibility windows still need to scroll; on phone-sized
    // windows the keyboard stays directly above the shared footer.
    final scaled = MediaQuery.textScalerOf(context).scale(16) / 16;
    if (height < 260 || (height < 420 && scaled > 1.5)) {
      return CenteredGameField.list(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        children: [...prompt, controls, feedback],
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        children: [
          Expanded(
            child: CenteredGameField.list(
              padding: const EdgeInsets.symmetric(vertical: 12),
              children: prompt,
            ),
          ),
          controls,
          feedback,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _ready,
    rule: _rule,
    route: _mode.route,
    prepare: _start,
    nativeLesson: () => NativeSpatialLesson([
      (
        explanation: _rule,
        field: (_, _) => Center(
          child: _flash
              ? const Text('3 → 7 → 2 = 12')
              : _problem(context, 1, preview: true),
        ),
      ),
    ]),
    levelPreview: (level) => SizedBox(
      height: 90,
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: _problem(context, level, preview: true),
        ),
      ),
    ),
    game: GameShell(
      title: _title,
      // Status is shown in the reserved rail below the keys. The standard
      // sound and haptic still fire; the full-screen X would cover the input.
      suppressAnswerCue: true,
      onRules: () => showGameRules(context, title: _title, ruleText: _rule),
      hud: [spatialLevelHud(_level - 1, _mode.levelCount)],
      levelMap: _ready && SpatialCourse.personal,
      playLevel: SpatialCourse.personal && !_saving
          ? (level) => SpatialCourse.play(context, _ladder, level, _start)
          : null,
      pauseActions: [
        PauseAction(
          label: L.t('restart'),
          icon: Icons.refresh_rounded,
          onPressed: () {
            if (_saving) return;
            _ladder.restoreAttemptLevel(_level);
            _start(_level);
          },
        ),
      ],
      toolbar: _completion.inlineResult(
        context,
        playNext: () {
          if (_level < _mode.levelCount) {
            unawaited(SpatialCourse.play(context, _ladder, _level + 1, _start));
          } else {
            _ladder.restoreAttemptLevel(_level);
            _start(_level);
          }
        },
      ),
      field: _playfield,
    ),
  );
}
