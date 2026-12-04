import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/aux_action.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/l10n.dart';
import '../../shell/game_shell.dart';
import '../../shell/game_preset.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/level_rules.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../counting_common/generator_shadow.dart';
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
  bool _introShown = false;
  int _introStep = -1;
  bool _introWrong = false;
  late final List<Equation> _introEquations = List.generate(6, (i) => makeEquation(0, false, createRng('ospan-intro-$i')));
  int _attempt = 0;
  _Phase _phase = _Phase.equation;
  final TextEditingController _input = TextEditingController();
  Timer? _letterTimer;

  /// Тень генератора уровней (звено 4, задача 4e584381): раздача с новой партией, исход до лестницы.
  late final LadderShadow _shadow = LadderShadow(
    widget.state,
    gameId: 'ospan',
    stepKeys: ospanStepKeys,
  );

  @override
  void initState() {
    super.initState();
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
    _letterTimer?.cancel();
    _input.dispose();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    await _ladder.load();
    if (!mounted) return;
    setState(() {
      if (!_showHome) _reset();
      _ready = true;
    });
  }

  void _startFromHome() {
    setState(() {
      _showHome = false;
      if (!_introShown && _ladder.level == 1 && !GamePreset.isWarmup && !GamePreset.isTransit && !GamePreset.autostart) {
        _introStep = 0;
        _introWrong = false;
        _input.clear();
      } else {
        _reset();
      }
    });
  }

  bool get _introEquation => const [0, 3, 5, 8, 10, 12].contains(_introStep);
  bool get _introLetter => const [1, 4, 6, 9, 11, 13].contains(_introStep);
  Equation get _currentIntroEquation => _introEquations[const [0, 3, 5, 8, 10, 12].indexOf(_introStep)];
  String get _introLetterValue => _pool[_introStep == 6 || _introStep == 11 ? 1 : _introStep == 13 ? 2 : 0];
  String get _introExpected => _pool.take(_introStep == 2 ? 1 : _introStep == 7 ? 2 : 3).join();

  void _answerIntroEquation(bool saidCorrect) {
    if (!_introEquation) return;
    setState(() {
      if (saidCorrect == _currentIntroEquation.isCorrect) { _introWrong = false; _introStep++; }
      else { _introWrong = true; }
    });
  }

  void _advanceIntroLetter() {
    if (!_introLetter) return;
    setState(() { _introWrong = false; _introStep++; });
  }

  void _answerIntroRecall() {
    if (_introStep != 2 && _introStep != 7 && _introStep != 14) return;
    final answer = _input.text.toUpperCase().replaceAll(RegExp(r'[^А-ЯЁA-Z]'), '');
    if (answer != _introExpected) { setState(() => _introWrong = true); return; }
    setState(() {
      _introWrong = false;
      _input.clear();
      if (_introStep == 14) { _introShown = true; _introStep = -1; _reset(); }
      else { _introStep++; }
    });
  }

  Widget _introScreen(BuildContext context) {
    final prompt = _introEquation ? L.t('ospanDesc') : _introLetter ? L.t('ospanRememberLetter')
        : L.f('ospanRecallPrompt', {'n': _introStep == 2 ? '1' : _introStep == 7 ? '2' : '3'});
    final field = Column(mainAxisSize: MainAxisSize.min, children: [
      if (_introEquation) _EquationText(_currentIntroEquation, textKey: const Key('ospan-intro-equation'))
      else if (_introLetter) Text(_introLetterValue, key: const Key('ospan-intro-letter'), style: Theme.of(context).textTheme.displayLarge),
      const SizedBox(height: 12),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(prompt, textAlign: TextAlign.center)),
      if (_introWrong) Text(L.t('incorrect'), key: const Key('ospan-intro-wrong'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
    ]);
    final toolbar = _introEquation ? _EquationButtons(onAnswer: _answerIntroEquation)
      : _introLetter ? Padding(padding: const EdgeInsets.all(12), child: SizedBox(width: double.infinity, height: 56,
          child: FilledButton(key: const Key('ospan-intro-next'), onPressed: _advanceIntroLetter, child: Text(L.t('nextLabel')))))
      : Padding(padding: const EdgeInsets.all(12), child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(key: const Key('ospan-intro-input'), controller: _input, textCapitalization: TextCapitalization.characters,
            autocorrect: false, enableSuggestions: false, decoration: InputDecoration(labelText: L.t('ospanRecallTitle'))),
          const SizedBox(height: 8),
          FilledButton(key: const Key('ospan-intro-check'), onPressed: _answerIntroRecall, child: Text(L.t('check'))),
        ]));
    return GameShell(
      title: _title, practice: true, levelMap: false,
      hud: GameShell.auroraFrameOf(context) == null ? const [] : [
        HudItem(label: L.t('sudokuPracticeOnly'), value: L.t('sudokuPracticeBadge'),
          widthSample: L.t('sudokuPracticeBadge'), icon: Icons.school_outlined, priority: HudPriority.essential),
      ],
      field: (_, _) => Center(child: field), toolbar: toolbar,
    );
  }

  /// Письменность как в вебе: у русского языка кириллица, иначе латиница.
  List<String> get _pool {
    final lang =
        widget.state.get('${SharedState.prefix}language') ??
        widget.state.get('language') ??
        'ru';
    return lang.startsWith('ru') ? lettersRu : lettersEn;
  }

  void _reset() {
    _attempt += 1;
    _answerFeedback.clear();
    _submitted = false;
    // Новая партия — снова зачётная (договор shell/lesson.dart: отметку «разбор
    // смотрели» снимает новая раздача). Отметка общая на всё приложение, и без
    // сброса один открытый разбор выключал бы рост уровня во всех играх.
    LessonUsed.reset();
    _letterTimer?.cancel();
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
    _eq = makeEquation(_params.mathLoad, _params.hardMath, _rng);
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
      _letters.add(pool[(_rng() * pool.length).floor()]);
      _phase = _Phase.letter;
    });
    _letterTimer = Timer(Duration(milliseconds: _params.letterMs), () {
      if (!mounted) return;
      setState(() {
        _step += 1;
        if (_step >= _params.setSize) {
          _phase = _Phase.recall;
        } else {
          _phase = _Phase.equation;
          _eq = makeEquation(_params.mathLoad, _params.hardMath, _rng);
        }
      });
    });
  }

  Future<void> _checkRecall() async {
    if (_phase != _Phase.recall || _submitted) return;
    // Claim before awaiting storage; restart alone opens another attempt.
    setState(() => _submitted = true);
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
        startAction: GameStartAction(key: const Key('ospan-start'), onTap: _startFromHome),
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
    if (_introStep >= 0) return _introScreen(context);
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
