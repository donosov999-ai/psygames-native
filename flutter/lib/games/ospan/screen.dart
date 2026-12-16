import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/aux_action.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_clock.dart';
import '../../shell/l10n.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/level_rules.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../counting_common/generator_shadow.dart';
import '../span_hub/trail_checkpoint.dart';
import '../span_hub/trail_seed.dart';
import 'model.dart';

/// OSpan на общем каркасе: равенство → буква → равенство → буква, потом назвать
/// буквы по порядку.
///
/// 🔴 ВСПОМИНАНИЕ — ВВОДОМ, А НЕ ВЫБОРОМ ИЗ СПИСКА. Это не придирка к вёрстке:
/// узнавание среди подсказанных букв — другая задача и другой навык. В вебе тут
/// поле ввода, и здесь тоже поле.
class OspanScreen extends StatefulWidget {
  const OspanScreen({super.key, required this.state, this.rnd});

  final SharedState state;

  /// Только для проб: делает раздачу повторяемой.
  final Rng? rnd;

  @override
  State<OspanScreen> createState() => _OspanScreenState();
}

enum _Phase { equation, letter, recall, result }

class _OspanScreenState extends State<OspanScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  late LevelLadder _ladder;
  late Rng _rng;
  late OspanParams _params;
  late final _trail = SpanTrailCheckpoint.capture(widget.state);
  late final _seed = spanTrailSeed();
  List<({Equation eq, String letter})>? _fixed;

  Equation? _eq;
  final List<String> _letters = [];
  int _step = 0;
  int _mathHits = 0;
  int _mathErrors = 0;
  int _recallErrors = 0;
  bool _won = false;
  bool _counted = false;

  /// Сыгранный уровень — для общего итога: после победы лестница уже на следующем.
  int _levelPlayed = 1;
  bool _ready = false;
  late bool _showHome = showPersonalGameHome(true);
  bool _submitted = false;
  int _attempt = 0;
  _Phase _phase = _Phase.equation;
  final TextEditingController _input = TextEditingController();
  GameTimer? _letterTimer;
  int? _letterUntil;
  bool _restoring = false;

  /// Тень генератора уровней (звено 4, задача 4e584381): раздача с новой партией, исход до лестницы.
  late final LadderShadow _shadow = LadderShadow(
    widget.state,
    gameId: 'ospan',
    stepKeys: ospanStepKeys,
  );

  @override
  void initState() {
    super.initState();
    _input.addListener(_writeTrail);
    _rng = widget.rnd ?? math.Random().nextDouble;
    _ladder = LevelLadder(
      gameId: 'ospan',
      store: SharedLevelStore(widget.state),
      maxLevel: 999,
    );
    _boot();
  }

  @override
  void dispose() {
    _writeTrail();
    _letterTimer?.cancel();
    _input.dispose();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    await _ladder.load();
    if (!mounted) return;
    setState(() {
      if (!_showHome) _reset(restore: true);
      _ready = true;
    });
  }

  bool _introOpen = false;

  /// Мягкий старт: на первом уровне «Урок» с главной игры предлагает пробный заход —
  /// три коротких захода на 1, 2 и 3 буквы в диалоге, без лестницы и сохранений.
  /// Партия сама по-прежнему раздаётся сразу по «Начать»: обучалка её не подменяет.
  Future<void> _openLesson() async {
    final canPractice = _showHome && !GamePreset.isPreset && _ladder.level == 1;
    if (!canPractice) {
      await openDemoLesson(context, title: _title, trials: _demoTrials());
      return;
    }
    if (_introOpen) return;
    _introOpen = true;
    final choice = await askDemoOrPractice(context, 'ospan');
    if (mounted && choice == 'demo') {
      await openDemoLesson(context, title: _title, trials: _demoTrials());
    } else if (mounted && choice == 'practice') {
      final begin = await showPracticeDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _OspanIntro(pool: _pool),
      );
      if (mounted && begin == true) {
        setState(() {
          _showHome = false;
          _reset();
        });
      }
    }
    _introOpen = false;
  }

  /// Письменность как в вебе: у русского языка кириллица, иначе латиница.
  List<String> get _pool {
    final lang =
        widget.state.get('${SharedState.prefix}language') ??
        widget.state.get('language') ??
        'ru';
    return lang.startsWith('ru') ? lettersRu : lettersEn;
  }

  void _reset({bool restore = false}) {
    _restoring = true;
    final saved = restore ? _trail?.read() : null;
    if (!restore) _trail?.clear();
    _attempt += 1;
    _answerFeedback.clear();
    _submitted = false;
    // Новая партия — снова зачётная (договор shell/lesson.dart: отметку «разбор
    // смотрели» снимает новая раздача). Отметка общая на всё приложение, и без
    // сброса один открытый разбор выключал бы рост уровня во всех играх.
    LessonUsed.reset();
    _letterTimer?.cancel();
    _letterUntil = null;
    _params = levelParams(_ladder.level);
    _shadow.deal(_ladder.level);
    _letters.clear();
    _input.clear();
    _step = 0;
    _mathHits = 0;
    _mathErrors = 0;
    _recallErrors = 0;
    _won = false;
    _counted = false;
    _phase = _Phase.equation;
    final seed = _seed;
    if (seed != null) {
      final random = math.Random(seed).nextDouble;
      final pool = _pool;
      _fixed = [
        for (var i = 0; i < _params.setSize; i++)
          (
            eq: makeEquation(_params.mathLoad, _params.hardMath, random),
            letter: pool[(random() * pool.length).floor()],
          ),
      ];
    }
    _eq = _equationAt(0);
    _restore(saved);
    _restoring = false;
    _writeTrail();
  }

  Equation _equationAt(int index) => _fixed?[index].eq ??
      makeEquation(_params.mathLoad, _params.hardMath, _rng);

  String get _boardKey =>
      _fixed?.map((pair) => '${pair.eq.left}=${pair.eq.right}/${pair.letter}').join('|') ?? '';

  void _restore(Map<String, Object?>? saved) {
    final fixed = _fixed;
    if (fixed == null || saved?['board'] != _boardKey) return;
    final hits = saved?['hits'];
    final errors = saved?['errors'];
    final phase = saved?['phase'];
    final step = saved?['step'];
    if (hits is! int || errors is! int || step is! int || step < 0 ||
        hits < 0 || errors < 0 || step > fixed.length) {
      return;
    }
    final answered = hits + errors;
    final valid = switch (phase) {
      'equation' => step < fixed.length && answered == step,
      'letter' => step < fixed.length && answered == step + 1,
      'recall' => step == fixed.length && answered == step,
      _ => false,
    };
    if (!valid) return;
    _step = step;
    _mathHits = hits;
    _mathErrors = errors;
    _letters.addAll(fixed.take(answered).map((entry) => entry.letter));
    if (saved?['lesson'] == true) LessonUsed.mark();
    if (phase == 'recall') {
      _phase = _Phase.recall;
      final draft = saved?['draft'];
      if (draft is String) _input.text = draft;
    } else {
      _eq = _equationAt(step);
      if (phase == 'letter') {
        _phase = _Phase.letter;
        final left = saved?['letterLeft'];
        _advanceAfterLetter(left is int ? left.clamp(0, _params.letterMs) : _params.letterMs);
      }
    }
  }

  void _writeTrail() {
    final slot = _trail;
    if (slot == null || _fixed == null || _restoring || _submitted ||
        _phase == _Phase.result) {
      return;
    }
    final deadline = _letterUntil;
    slot.write({
      'board': _boardKey, 'phase': _phase.name, 'step': _step,
      'hits': _mathHits, 'errors': _mathErrors, 'draft': _input.text,
      'letterLeft': deadline == null ? 0 : math.max(0, deadline - gameNow()),
    });
  }

  void _answerEquation(bool saidCorrect) {
    if (_phase != _Phase.equation) return;
    final right = saidCorrect == _eq!.isCorrect;
    unawaited(
      _answerFeedback.show('answer', right ? 'answer' : null, right: right),
    );
    setState(() {
      if (saidCorrect == _eq!.isCorrect) {
        _mathHits += 1;
      } else {
        _mathErrors += 1;
      }
      // Буква показывается ПОСЛЕ ответа на равенство — счёт мешает запоминанию,
      // в этом и смысл упражнения.
      final pool = _pool;
      _letters.add(_fixed?[_step].letter ?? pool[(_rng() * pool.length).floor()]);
      _phase = _Phase.letter;
    });
    _advanceAfterLetter(_params.letterMs);
    _writeTrail();
  }

  void _advanceAfterLetter(int ms) {
    _letterUntil = gameNow() + ms;
    _letterTimer = gameTimeout(Duration(milliseconds: ms), () {
      if (!mounted) return;
      setState(() {
        _letterUntil = null;
        _step += 1;
        if (_step >= _params.setSize) {
          _phase = _Phase.recall;
        } else {
          _phase = _Phase.equation;
          _eq = _equationAt(_step);
        }
      });
      _writeTrail();
    });
  }

  Future<void> _checkRecall() async {
    if (_phase != _Phase.recall || _submitted) return;
    // Claim before awaiting storage; restart alone opens another attempt.
    setState(() => _submitted = true);
    _trail?.clear();
    final attempt = _attempt;
    final typed = _input.text
        .toUpperCase()
        .replaceAll(RegExp(r'[^А-ЯЁA-Z]'), '')
        .split('');
    var errors = 0;
    for (var i = 0; i < _letters.length; i += 1) {
      if (i >= typed.length || typed[i] != _letters[i]) errors += 1;
    }
    errors += math.max(
      0,
      typed.length - _letters.length,
    ); // лишние буквы — тоже промах
    final passed = ospanPassed(errors);
    final played = _ladder.level;
    unawaited(
      _answerFeedback.show(
        'answer',
        passed ? 'answer' : null,
        right: passed,
      ),
    );
    _shadow.outcome(passed: passed, errors: errors + _mathErrors);
    var counted = false;
    if (passed) {
      counted = await _ladder.win();
    } else {
      await _ladder.fail();
    }
    if (!mounted || attempt != _attempt) return;
    setState(() {
      _recallErrors = errors;
      _won = passed;
      _counted = counted;
      _levelPlayed = played;
      _phase = _Phase.result;
    });
  }

  /// Заголовок один на экран и на разбор: вторая такая строка — второй долг
  /// храповика подписей (`test/ui_text_debt_does_not_grow_test.dart`).
  String get _title => L.t('ospan');

  /// Разбор объясняет ПРИЁМ: верный ответ человек и так увидит по итогу раунда,
  /// а вот чем объём берётся — нет.
  List<DemoTrial> _demoTrials() => [
    DemoTrial(text: '', rule: L.t('teachOspanOrder')),
    DemoTrial(text: '', rule: L.t('teachSpanChunks')),
  ];

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_showHome) {
      final level = _ladder.level;
      final params = levelParams(level);
      return GameShell(
        title: _title,
        allowPause: false,
        startAction: GameStartAction(key: const Key('ospan-start'), onTap: () => setState(() {
          _showHome = false;
          _reset();
        })),
        onLesson: _openLesson,
        field: (context, h) => SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            GameSetupLead.ranked(
              slug: 'ospan', icon: Icons.calculate_outlined, ladder: _ladder,
              preview: _equationExample(level, params),
              onPick: (level) => setState(() => _ladder.selectForSetup(level)),
            ),
            Text('${L.t('level')} $level · ${L.t('label_letters')}: ${params.setSize}'),
            const SizedBox(height: 8),
            Text(L.t('ospanIntroDesc'), textAlign: TextAlign.center),
          ]),
        ),
      );
    }
    return GameShell(
      // Правило уровня объявляет каркас — в спокойный момент, не поверх партии (задача e371fd3a).
      levelRule: LevelRuleSpot(
        gameId: 'ospan',
        level: _ladder.level,
        state: widget.state,
        calm:
            (_phase == _Phase.equation && _step == 0) ||
            _phase == _Phase.result,
      ),
      title: _title,
      onLesson: () =>
          openDemoLesson(context, title: _title, trials: _demoTrials()),
      hud: [
        HudItem(
          label: L.t('level'),
          value: '${_ladder.level}',
          icon: Icons.flag_outlined,
        ),
        HudItem(
          label: L.t('personalBest'),
          value: '${_ladder.best}',
          icon: Icons.emoji_events_outlined,
        ),
        HudItem(
          label: L.t('hud_step'),
          value: '${math.min(_step + 1, _params.setSize)}/${_params.setSize}',
          icon: Icons.directions_walk,
        ),
        HudItem(
          label: L.t('hud_correct'),
          value: '$_mathHits',
          icon: Icons.check_circle_outline,
        ),
        HudItem(
          label: L.t('hud_errors'),
          value: '$_mathErrors',
          icon: Icons.error_outline,
        ),
      ],
      field: (context, h) {
        final field = _Field(
          phase: _phase,
          eq: _eq,
          letter: _letters.isEmpty ? '' : _letters.last,
          letters: _letters,
          recallErrors: _recallErrors,
          won: _won,
          input: _input,
          height: h,
        );
        if (_phase != _Phase.result) {
          return AnswerMark(
            feedback: _answerFeedback,
            value: 'answer',
            child: field,
          );
        }
        // Итог — общий каркаса ([LevelResult], задача e90a53d5): автопереход на следующий уровень, а разбор
        // «какие буквы были и что набрано» остаётся в подробностях.
        return SizedBox(
          height: h,
          child: AnswerMark(
            feedback: _answerFeedback,
            value: 'answer',
            child: LevelResult.rankedRound(
              passed: _won,
              playedLevel: _levelPlayed,
              ladder: _ladder,
              countedWin: _counted,
              score: _won
                  ? L.f('ospanResultWin', {'n': '${_letters.length}'})
                  : L.f('ospanResultFail', {'n': '$_recallErrors'}),
              details: field,
              next: () => setState(_reset),
            ),
          ),
        );
      },
      auxRow: AuxBar(
        children: [
          AuxAction(
            inPause: true,
            icon: Icons.refresh,
            label: L.t('restart'),
            onPressed: () => setState(_reset),
          ),
        ],
      ),
      toolbar: _toolbar(context),
      pauseActions: [
        PauseAction(
          label: L.t('restart'),
          icon: Icons.refresh,
          onPressed: () => setState(_reset),
        ),
      ],
    );
  }

  Widget _equationExample(int level, OspanParams params) {
    final eq = makeEquation(params.mathLoad, params.hardMath,
        createRng('ospan-setup-$level'));
    return CompactGameExample(
      key: Key('ospan-setup-field-$level'),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _EquationText(eq, textKey: const Key('ospan-setup-equation')),
          const _EquationButtons(),
        ],
      ),
    );
  }

  Widget _toolbar(BuildContext context) {
    switch (_phase) {
      case _Phase.equation:
        return _EquationButtons(onAnswer: _answerEquation);
      case _Phase.letter:
        return Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            L.t('ospanRememberLetter'),
            key: const Key('подсказка'),
            textAlign: TextAlign.center,
          ),
        );
      case _Phase.recall:
        return Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: const Key('ввод'),
                controller: _input,
                readOnly: _submitted,
                autofocus: true,
                textCapitalization: TextCapitalization.characters,
                // Ответ — набор букв, а не слово: автозамена клавиатуры его переписывает. Отчёт 6589e751
                // (2.56.24, iPhone): набрал «ЛВБ», Т9 подменил на «ДУБ», ответ ушёл ошибкой.
                autocorrect: false,
                enableSuggestions: false,
                spellCheckConfiguration:
                    const SpellCheckConfiguration.disabled(),
                decoration: InputDecoration(
                  labelText: L.t('ospanRecallTitle'),
                  // Пример — из букв ТОГО набора, которым идёт игра: «АБВ» по-русски, «ABC» иначе.
                  hintText: L.f('ospanExample', {'x': _pool.take(3).join()}),
                ),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                key: const Key('проверить'),
                onPressed: _submitted ? null : _checkRecall,
                icon: const Icon(Icons.check),
                label: Text(L.t('check')),
              ),
            ],
          ),
        );
      case _Phase.result:
        // Итог со счётом и кнопками рисует общий [LevelResult] в поле.
        return const SizedBox.shrink();
    }
  }
}

/// Пробный заход: заходы на 1, 2 и 3 буквы. В каждом — уравнение, буква, …,
/// затем набрать буквы по порядку. Ошибка не двигает шаг, а подсказывает.
class _OspanIntro extends StatefulWidget {
  const _OspanIntro({required this.pool});
  final List<String> pool;
  @override
  State<_OspanIntro> createState() => _OspanIntroState();
}

enum _IntroKind { equation, letter, recall }

class _OspanIntroState extends State<_OspanIntro> {
  final _input = TextEditingController();
  late final List<(_IntroKind, int, int)> _steps = [
    for (var round = 1; round <= 3; round++) ...[
      for (var i = 0; i < round; i++) ...[
        (_IntroKind.equation, round, i),
        (_IntroKind.letter, round, i),
      ],
      (_IntroKind.recall, round, round),
    ],
  ];
  int _step = 0;
  bool _wrong = false;

  bool get _finished => _step >= _steps.length;
  String _letter(int round, int i) => widget.pool[(round * 3 + i * 5) % widget.pool.length];
  Equation _equation(int round, int i) => makeEquation(0, false, createRng('ospan-intro-$round-$i'));

  void _next() => setState(() {
    _wrong = false;
    _step++;
  });

  void _answer(bool saidCorrect) {
    final (_, round, i) = _steps[_step];
    if (saidCorrect == _equation(round, i).isCorrect) {
      _next();
    } else {
      setState(() => _wrong = true);
    }
  }

  void _check() {
    final (_, round, _) = _steps[_step];
    final typed = _input.text.toUpperCase().split('').where(widget.pool.contains).join();
    final want = [for (var i = 0; i < round; i++) _letter(round, i)].join();
    if (typed != want) {
      setState(() => _wrong = true);
      return;
    }
    _input.clear();
    _next();
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_finished) {
      return AlertDialog(
        title: Text('${L.t('level')} 1'),
        content: Text(L.t('ospanIntroDesc')),
        actions: practiceFinishActions(context, 'ospan', onRepeat: () => setState(() {
          _step = 0;
          _wrong = false;
        })),
      );
    }
    final (kind, round, i) = _steps[_step];
    final body = switch (kind) {
      _IntroKind.equation => [
        Text(L.t('ospanDesc'), textAlign: TextAlign.center),
        _EquationText(_equation(round, i), textKey: const Key('ospan-intro-equation')),
        _EquationButtons(onAnswer: _answer),
      ],
      _IntroKind.letter => [
        Text(L.t('ospanRememberLetter'), textAlign: TextAlign.center),
        Text(
          _letter(round, i),
          key: const Key('ospan-intro-letter'),
          style: Theme.of(context).textTheme.displayLarge,
        ),
      ],
      _IntroKind.recall => [
        Text(L.f('ospanRecallPrompt', {'n': '$round'}), textAlign: TextAlign.center),
        TextField(
          key: const Key('ospan-intro-input'),
          controller: _input,
          textCapitalization: TextCapitalization.characters,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(labelText: L.t('ospanRecallTitle')),
        ),
      ],
    };
    return AlertDialog(
      title: Text(L.t('abName_practice_run')),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ...body,
          if (_wrong)
            Text(
              L.t('incorrect'),
              key: const Key('ospan-intro-wrong'),
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ]),
      ),
      actions: switch (kind) {
        _IntroKind.equation => null,
        _IntroKind.letter => [
          FilledButton(
            key: const Key('ospan-intro-next'),
            onPressed: _next,
            child: Text(L.t('eyeStereoNext')),
          ),
        ],
        _IntroKind.recall => [
          FilledButton(
            key: const Key('ospan-intro-check'),
            onPressed: _check,
            child: Text(L.t('check')),
          ),
        ],
      },
    );
  }
}

class _EquationText extends StatelessWidget {
  const _EquationText(this.equation, {required this.textKey});
  final Equation equation;
  final Key textKey;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      '${equation.left} = ${equation.right}',
      key: textKey,
      style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w700),
    ),
  );
}

class _EquationButtons extends StatelessWidget {
  const _EquationButtons({this.onAnswer});
  final ValueChanged<bool>? onAnswer;

  @override
  Widget build(BuildContext context) {
    Widget button(bool answer, Key key, IconData icon, String label) => SizedBox(
      height: 56,
      child: FilledButton.icon(
        key: key,
        onPressed: onAnswer == null ? null : () => onAnswer!(answer),
        icon: Icon(icon),
        label: Text(label),
      ),
    );
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Wrap(
        spacing: 12, runSpacing: 8, alignment: WrapAlignment.center,
        children: [
          button(true, Key(onAnswer == null ? 'ospan-setup-true' : 'верно'), Icons.check, L.t('hud_correct')),
          button(false, Key(onAnswer == null ? 'ospan-setup-false' : 'неверно'), Icons.close, L.t('a11yWrong')),
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.phase,
    required this.eq,
    required this.letter,
    required this.letters,
    required this.recallErrors,
    required this.won,
    required this.input,
    required this.height,
  });

  final _Phase phase;
  final Equation? eq;
  final String letter;
  final List<String> letters;
  final int recallErrors;
  final bool won;
  final TextEditingController input;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: switch (phase) {
          _Phase.equation => _EquationText(eq!, textKey: const Key('равенство')),
          _Phase.letter => Text(
            letter,
            key: const Key('буква'),
            style: TextStyle(
              fontSize: 72,
              fontWeight: FontWeight.w800,
              color: scheme.primary,
            ),
          ),
          _Phase.recall => Text(
            L.f('ospanRecallPrompt', {'n': '${letters.length}'}),
            key: const Key('спросили'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          _Phase.result => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                letters.join(' '),
                key: const Key('правда'),
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w700,
                  color: won ? const Color(0xFF22C55E) : scheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                L.f('ospanYouSaid', {'x': input.text.toUpperCase()}),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        },
      ),
    );
  }
}
