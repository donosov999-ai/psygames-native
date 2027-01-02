import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/puzzle_cover_art.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/authored_attempt.dart';
import '../../shell/design_template.dart';
import '../../shell/game_colors.dart';
import '../../shell/aux_action.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/l10n.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_shell.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/setup_scroll.dart';
import '../counting_common/generator_shadow.dart';
import '../counting_common/mode_setup.dart';
import 'increasing_walk_screen.dart';
import 'model.dart';

/// «Паттерны» на общем каркасе: игрок видит ряд и называет следующее число.
///
/// 🔴 РАСКЛАДКА РЯДА ПЕРЕНЕСЕНА ПРАВИЛОМ (`cellSize`), а не нарисована заново.
/// В ряду бывает пять и шесть чисел (L17, L19), а в смеси (L23+) числа в тысячи:
/// клетки и кегль считаются от ШИРИНЫ ПОЛЯ, иначе «?» уезжает на вторую строку —
/// ровно это и чинил замер 17.09.2026 в вебе.
///
/// Подсказка в две ступени, как в вебе: сперва класс ряда, потом само правило.
class PatternScreen extends StatefulWidget {
  const PatternScreen({super.key, required this.state, this.rnd, this.trailRounds});

  final SharedState state;
  final int? trailRounds;

  /// Только для проб: делает раздачу повторяемой.
  final Rng? rnd;

  @override
  State<PatternScreen> createState() => _PatternScreenState();
}

enum _Phase { setup, playing, feedback, result }

class _PatternScreenState extends State<PatternScreen>
    with WidgetsBindingObserver, AuthoredAttempt<PatternScreen> {
  late LevelLadder _ladder;
  late final _answerFeedback = AnswerFeedback(widget.state);
  late Rng _rng;

  Sequence? _seq;
  List<int> _options = const [];
  int _round = 1;

  /// Проб в партии. В шаге зарядки число задаёт шаг (`trials`, по умолчанию
  /// 10) — так же, как в вебе (`pattern.tsx`: `num('trials', 10)`); вне
  /// зарядки — постоянное число партии.
  int _trials = trialsPerRound;
  int _hits = 0;
  int _errors = 0;
  int _hintStage = 0;
  bool _hintUsed = false;
  bool? _right;
  _Phase _phase = _Phase.setup;
  bool _won = false;
  bool _countedWin = false;
  /// Сыгранный уровень — для общего итога: после победы лестница уже на следующем.
  int _levelPlayed = 1;
  bool _ready = false;
  int? _pendingAnswer;
  bool _settling = false;

  /// Тень генератора уровней (звено 4, задача 4e584381): раздача с новой партией, исход до лестницы.
  late final LadderShadow _shadow =
      LadderShadow(widget.state, gameId: 'pattern', stepKeys: patternStepKeys);

  @override
  void initState() {
    super.initState();
    watchAuthoredAttempt(widget.state);
    final base = math.Random();
    _rng = widget.rnd ?? base.nextDouble;
    _ladder = LevelLadder(gameId: 'pattern', store: SharedLevelStore(widget.state));
    _boot();
  }

  @override
  void dispose() {
    closeAuthoredAttempt();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    await _ladder.load();
    if (!mounted) return;
    setState(() {
      if (!showPersonalGameHome(true)) _startRound(restore: true);
      _ready = true;
    });
  }

  void _startRound({bool restore = false}) {
    _ladder.startIndependentAttempt();
    _answerFeedback.clear();
    _trials = GamePreset.isPreset
        ? math.max(1, GamePreset.num('trials', trialsPerRound))
        : GamePreset.isTransit
            ? widget.trailRounds ?? trialsPerRound
            : trialsPerRound;
    _round = 1;
    _hits = 0;
    _errors = 0;
    _hintUsed = false;
    _won = false;
    _countedWin = false;
    _settling = false;
    _phase = _Phase.playing;
    _shadow.deal(_ladder.level);
    _newRound();
    if (restore) _restoreAttempt();
  }

  void _restart({bool play = false, int? level}) {
    setState(() {
      if (level != null) _ladder.selectForSetup(level);
      LessonUsed.reset();
      if (play || GamePreset.isWarmup || GamePreset.isTransit) {
        _startRound();
      } else {
        _answerFeedback.clear();
        _seq = null;
        _phase = _Phase.setup;
      }
    });
  }

  void _next() => _restart(
    play: true,
    level: _ladder.lastUnlock?.from == _levelPlayed && _countedWin
        ? null
        : _levelPlayed,
  );

  void _newRound() {
    _hintStage = 0;
    _right = null;
    _pendingAnswer = null;
    final practice =
        authoredTaskId == null && showPersonalGameHome(true) && !GamePreset.isWarmup
        ? practiceSequence(_ladder.level, _round)
        : null;
    final s = practice ?? makeSequence(_ladder.level, _rng);
    _seq = s;
    // Приманка у хвоста: «последний + последний шаг» стоит среди вариантов (задача 94f9c7c1).
    _options = makeOptions(s.answer, _rng, tail: tailLure(s.items));
  }

  @override
  Map<String, Object?>? authoredSnapshot() => !_ready || _settling ||
      (_phase != _Phase.playing && _phase != _Phase.feedback) ? null : {
    'round': _round, 'hits': _hits, 'errors': _errors,
    'hint': _hintStage, 'hintUsed': _hintUsed, 'pending': ?_pendingAnswer,
  };

  void _restoreAttempt() {
    final saved = savedAuthoredAttempt;
    if (saved == null) return;
    final round = saved['round'];
    final hits = saved['hits'];
    final errors = saved['errors'];
    final hint = saved['hint'];
    final pending = saved['pending'];
    if (round is! int || round < 1 || round > _trials ||
        hits is! int || hits < 0 || errors is! int || errors < 0 ||
        hits + errors != (pending == null ? round - 1 : round) ||
        hint is! int || hint < 0 || hint > 2 ||
        (pending != null && pending is! int)) {
      return;
    }
    for (var i = 1; i < round; i++) {
      _newRound();
    }
    _round = round;
    _hits = hits;
    _errors = errors;
    _hintStage = hint;
    _hintUsed = saved['hintUsed'] == true;
    if (pending is int) {
      _pendingAnswer = pending;
      _phase = _Phase.feedback;
      final seq = _seq!;
      _right = pending == seq.answer;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && identical(seq, _seq)) unawaited(_settleAnswer(seq));
      });
    }
  }

  /// 🔴 МЕТРИКА ДОМЕНА «ОЦЕНКИ» — те же поля, что `saveSession` веба (`pattern.tsx:177`).
  /// Биомаркер — ДОЛЯ `hit_rate` (норма в `assessment.ts` 0,8 ± 0,2), а не сырые
  /// попадания: число проб задаёт шаг, и 12 из 15 давало бы z = +8 за длину партии.
  Map<String, Object?> _details() => {
        'level': _ladder.level,
        'hits': _hits,
        'errors': _errors,
        'trials': _trials,
        'hint_used': _hintUsed,
        'hit_rate': _trials > 0 ? double.parse((_hits / _trials).toStringAsFixed(3)) : 0,
      };

  Future<void> _answer(int value) async {
    if (_phase != _Phase.playing || _answerFeedback.busy) return;
    final seq = _seq!;
    final correct = value == seq.answer;
    setState(() {
      _right = correct;
      _phase = _Phase.feedback;
      _pendingAnswer = value;
      if (correct) {
        _hits += 1;
      } else {
        _errors += 1;
      }
    });
    saveAuthoredAttempt();
    await _answerFeedback.show(value, seq.answer, right: correct);
    await _settleAnswer(seq);
  }

  Future<void> _settleAnswer(Sequence seq) async {
    if (!mounted || !identical(seq, _seq)) return;
    if (_round >= _trials) {
      _settling = true;
      final passed = _hits / _trials >= passHitRate;
      _shadow.outcome(passed: passed, assisted: _hintUsed, errors: _errors, hints: _hintUsed ? 1 : 0);
      final details = _details();
      final played = _ladder.level;
      var counted = false;
      if (passed) {
        counted = await _ladder.win(details: details, stars: _stars);
      } else {
        await _ladder.fail(details: details);
      }
      if (!mounted || !identical(seq, _seq)) return;
      clearAuthoredAttempt();
      setState(() {
        _won = passed;
        _countedWin = counted;
        _levelPlayed = played;
        _phase = _Phase.result;
      });
      return;
    }
    setState(() {
      _round += 1;
      _phase = _Phase.playing;
      _newRound();
    });
    saveAuthoredAttempt();
  }

  /// Звёзды как в вебе: без ошибок — три, до двух — две, дальше одна;
  /// подсказка за партию опускает потолок до двух.
  int get _stars {
    final base = _errors == 0 ? 3 : (_errors <= 2 ? 2 : 1);
    return _hintUsed ? math.min(2, base) : base;
  }

  /// Заголовок один на экран и на разбор: вторая такая строка — второй долг
  /// храповика подписей (`test/ui_text_debt_does_not_grow_test.dart`).
  String get _title => L.t('pattern');

  /// Разбор объясняет ПРИЁМ: верный ответ человек и так увидит по итогу раунда,
  /// а вот чем объём берётся — нет.
  List<DemoTrial> _demoTrials() => [
        DemoTrial(text: '', rule: L.t('teachPatternPeriod')),
      ];

  void _openLesson() => openDemoLesson(context, title: _title, trials: _demoTrials());

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_phase == _Phase.setup) {
      final level = _ladder.level;
      return CountingModeSetup(
        title: _title,
        slug: 'patterns',
        icon: Icons.pattern,
        ladder: _ladder,
        preview: _Field(
          key: ValueKey('pattern-preview-$level'),
          seq: makeSequence(level, createRng('setup:pattern:$level')),
          height: 146,
          right: null,
          hintStage: 0,
          preview: true,
        ),
        rules: L.t('patternDesc'),
        summary: '${L.t('hud_trials')}: $trialsPerRound',
        settings: [
          OutlinedButton(
            onPressed: () => IncreasingWalkScreen.open(context),
            child: PuzzleCoverLabel('068', IncreasingWalkScreen.title),
          ),
        ],
        onPick: (level) => setState(() => _ladder.selectForSetup(level)),
        onStart: () => setState(_startRound),
        onLesson: _openLesson,
      );
    }
    final seq = _seq!;
    return GameShell(
      title: _title,
      onLesson: _openLesson,
      playLevel: (level) async => _restart(level: level),
      hud: [
        HudItem(label: L.t('level'), value: '${_phase == _Phase.result ? _levelPlayed : _ladder.level}', icon: Icons.flag_outlined),
        HudItem(label: L.t('personalBest'), value: '${_ladder.best}', icon: Icons.emoji_events_outlined),
        HudItem(label: L.t('round'), value: '$_round/$_trials', icon: Icons.repeat),
        HudItem(label: L.t('hud_correct'), value: '$_hits', icon: Icons.check_circle_outline),
        HudItem(label: L.t('errors'), value: '$_errors', icon: Icons.error_outline),
      ],
      // Итог — общий каркаса ([LevelResult], задача e90a53d5): автопереход на следующий уровень.
      field: (context, h) => _phase == _Phase.result
          ? SizedBox(
              height: h,
              child: LevelResult.rankedRound(
                passed: _won,
                countedWin: _countedWin,
                playedLevel: _levelPlayed,
                ladder: _ladder,
                score: _resultLine,
                next: _next,
                settings: () => _restart(),
              ),
            )
          : _Field(
              seq: seq,
              height: h,
              right: _right,
              hintStage: _hintStage,
            ),
      auxRow: _phase == _Phase.result ? null : AuxBar(children: [
        AuxAction(
          icon: Icons.lightbulb_outline,
          label: _hintStage == 0
              ? L.t('btn_hint')
              : (_hintStage == 1 ? L.t('hintMoreRule') : L.t('hintUsed')),
          active: _hintStage > 0,
          onPressed: _phase == _Phase.playing && _hintStage < 2
              ? () {
                  setState(() {
                    _hintStage = math.min(2, _hintStage + 1);
                    _hintUsed = true;   // подсказка за партию → потолок 2 звезды
                  });
                  saveAuthoredAttempt();
                }
              : null,
        ),
      ]),
      toolbar: _toolbar(context),
      pauseActions: [
        PauseAction(label: L.t('restart'), icon: Icons.refresh, onPressed: () => _restart()),
      ],
    );
  }

  /// Счёт партии строкой — для общего итога.
  String get _resultLine {
    final percent = (_hits / _trials * 100).round();
    if (_won || GamePreset.isWarmup || GamePreset.isTransit) {
      return '${L.t('hud_correct')}: $_hits/$_trials';
    }
    return L.f('qcResultFail', {'p': '$percent', 'need': '${(passHitRate * 100).round()}'});
  }

  Widget _toolbar(BuildContext context) {
    // На итоге счёт и кнопки рисует общий [LevelResult] в поле.
    if (_phase == _Phase.result) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.center,
        children: [
          for (final o in _options)
            SizedBox(
              height: 56,
              child: AnswerMark(
                feedback: _answerFeedback,
                value: o,
                child: FilledButton(
                  key: Key('ответ$o'),
                  style: _answerStyle(context),
                  onPressed: _phase == _Phase.playing ? () => _answer(o) : null,
                  child: Text(showNumber(o), style: const TextStyle(fontSize: 18)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Поле: строка-вопрос, ряд клеток по правилу `cellSize` и — по запросу — подсказка.
class _Field extends StatelessWidget {
  const _Field({
    super.key,
    required this.seq,
    required this.height,
    required this.right,
    required this.hintStage,
    this.preview = false,
  });

  final Sequence seq;
  final double height;
  final bool? right;
  final int hintStage;
  final bool preview;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: LayoutBuilder(builder: (context, c) {
        final labels = [...seq.items.map(showNumber), '?'];
        final size = cellSizeFor(c.maxWidth, height, labels, hasHint: hintStage >= 1);
        final cellH = cellHeight(size.font);
        final content = Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(L.t('patternHint'), style: text.bodyMedium, textAlign: TextAlign.center),
            SizedBox(height: math.min(16, height * 0.04)),
            Wrap(
              key: preview ? const Key('pattern-preview-row') : const Key('ряд'),
              spacing: size.gap,
              runSpacing: size.gap,
              alignment: WrapAlignment.center,
              children: [
                for (var i = 0; i < labels.length; i += 1)
                  Container(
                    key: preview
                        ? Key('pattern-preview-cell-$i')
                        : i == labels.length - 1
                            ? const Key('клетка-вопрос')
                            : Key('клетка$i'),
                    // ⚠️ ШИРИНА КЛЕТКИ ЗАДАЁТСЯ ЧИСЛОМ ПРАВИЛА, а не минимумом:
                    // с `minWidth` контейнер растягивался на всю ширину поля, и
                    // ряд вставал СТОЛБЦОМ — поймано пробой раскладки.
                    width: size.cell,
                    height: cellH,
                    padding: EdgeInsets.symmetric(horizontal: size.pad),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i < labels.length - 1
                          ? scheme.surfaceContainerHighest
                          : (right == null
                              ? Colors.transparent
                              : (right! ? GameColors.of(context).correct : _auroraOr(context, GameColors.of(context).wrong, const Color(0xFFF43F5E)))),
                      border: Border.all(
                        color: i < labels.length - 1 ? scheme.outlineVariant : scheme.primary,
                        width: i < labels.length - 1 ? 1 : 2,
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      labels[i],
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: size.font,
                        fontWeight: FontWeight.w700,
                        color: i < labels.length - 1
                            ? scheme.onSurface
                            : (right == null ? scheme.primary : GameColors.of(context).onStrong),
                      ),
                    ),
                  ),
              ],
            ),
            if (hintStage >= 1) ...[
              SizedBox(height: math.min(16, height * 0.04)),
              Container(
                key: const Key('подсказка'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  border: Border.all(color: scheme.primary, width: 1.5),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(
                    L.t(seq.classKey),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (hintStage >= 2)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        fillParams(L.t(seq.ruleKey), seq.ruleParams),
                        textAlign: TextAlign.center,
                        style: text.bodySmall,
                      ),
                    ),
                ]),
              ),
            ],
          ],
        );
        if (preview) {
          return Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(width: c.maxWidth, child: content),
            ),
          );
        }
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: c.maxHeight),
            child: content,
          ),
        );
      }),
    );
  }
}

/// «Аврора» — роль `GameColors`, Classic — прежний цвет игры: Classic до ворот Г3/Г4 не меняется
/// (`flutter/DESIGN_SYSTEM.md`, правило 6). Там, где classic-значение роли совпадает с прежним цветом,
/// роль стоит напрямую.
Color _auroraOr(BuildContext context, Color role, Color classic) =>
    Theme.of(context).extension<UiTemplateTheme>()?.template == UiTemplate.aurora ? role : classic;

/// «Аврора» (лист 23, «Выбрать ответ»): вариант ответа — нейтральная плитка `cell` с цифрой `onCell`,
/// а не заливка акцентом профиля. В Classic — `null`, прежний вид кнопки (правило 6).
ButtonStyle? _answerStyle(BuildContext context) {
  if (Theme.of(context).extension<UiTemplateTheme>()?.template != UiTemplate.aurora) return null;
  final roles = GameColors.of(context);
  return FilledButton.styleFrom(
    backgroundColor: roles.cell,
    foregroundColor: roles.onCell,
    // В светлой «Авроре» клетка белая на белом — без обводки плитки не видно.
    side: BorderSide(color: roles.boardLine),
  );
}
