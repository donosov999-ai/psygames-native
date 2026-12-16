import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/design_template.dart';
import '../../shell/game_colors.dart';
import '../../shell/aux_action.dart';
import '../../shell/boss_round.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_preset.dart';
import '../../shell/authored_attempt.dart';
import '../../shell/l10n.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_time_strip.dart';
import '../../shell/game_shell.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/trail/seeded_random.dart';
import '../../shell/shared_state.dart';
import '../../shell/setup_scroll.dart' show showPersonalGameHome;
import '../counting_common/mode_setup.dart';
import '../../shell/suite_switch.dart' show SuiteModeAction;
import '../sum_mixed/route.dart' show sumMixedMode;
import '../sum_mixed/target_display.dart';
import '../../shell/swipe_select.dart';
import '../counting_common/generator_shadow.dart';
import 'model.dart';

/// «Состав числа» на общем каркасе: собрать цель из нескольких фишек.
///
/// 🔴 ВЕРНЫЙ ОТВЕТ ПРИНИМАЕТСЯ САМ, как только выбранные фишки дают цель, —
/// правило веб-версии: спорить не о чем, а лишний шаг между «решил» и
/// «засчитано» читается как «игра не заметила». НЕВЕРНУЮ сумму сама игра не
/// отвергает: человек мог не закончить набор, и мгновенная ошибка отняла бы у
/// него право доложить фишку. Поэтому кнопка «Проверить» остаётся — она для
/// «я закончил», а не для «подтверди очевидное».
class NumberBondsScreen extends StatefulWidget {
  const NumberBondsScreen({super.key, required this.state, this.rnd});

  final SharedState state;

  /// Только для проб: делает раздачу повторяемой.
  final Rng? rnd;

  @override
  State<NumberBondsScreen> createState() => _NumberBondsScreenState();
}

enum _Phase { playing, feedback, result }

class _NumberBondsScreenState extends State<NumberBondsScreen>
    with WidgetsBindingObserver, AuthoredAttempt<NumberBondsScreen> {
  static const _feedbackDelay = Duration(milliseconds: 600);

  late LevelLadder _ladder;
  late final _answerFeedback = AnswerFeedback(widget.state);
  late Rng _rng;
  late BondsCfg _cfg;

  BondsPuzzle? _puzzle;
  final List<int> _picked = [];
  int _round = 1;
  int _hits = 0;
  int _errors = 0;
  bool? _right;
  bool _won = false;

  /// Уровень партии — для итога: после победы лестница уже на следующем.
  int _levelPlayed = 1;

  /// Итог боя с боссом после этой партии; `null` — боя не было (веб: `bossWon`).
  bool? _boss;
  bool _ready = false;
  bool _home = false;
  bool _countedWin = false;
  _Phase _phase = _Phase.playing;
  int _leftMs = 0;
  int _deadline = 0;
  GameTimer? _tick;
  GameTimer? _next;

  /// Тень генератора уровней (звено 4, задача 4e584381): раздача с новой партией, исход до лестницы.
  late final LadderShadow _shadow =
      LadderShadow(widget.state, gameId: 'number_bonds', stepKeys: bondsStepKeys);

  @override
  void initState() {
    super.initState();
    _rng = widget.rnd ?? math.Random().nextDouble;
    _ladder = LevelLadder(gameId: 'number_bonds', store: SharedLevelStore(widget.state), maxLevel: 999);
    if (GamePreset.str('ladderGame') == 'counting_hub_trail') {
      watchAuthoredAttempt(widget.state);
    }
    _boot();
  }

  @override
  void dispose() {
    closeAuthoredAttempt();
    _tick?.cancel();
    _next?.cancel();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    await _ladder.load();
    if (!mounted) return;
    setState(() {
      _home = showPersonalGameHome(true);
      if (!_home) _reset(resumeAuthored: true);
      _ready = true;
    });
  }

  void _reset({bool resumeAuthored = false}) {
    _home = false;
    _countedWin = false;
    // Новая партия — снова зачётная (договор shell/lesson.dart: отметку «разбор
    // смотрели» снимает новая раздача). Отметка общая на всё приложение, и без
    // сброса один открытый разбор выключал бы рост уровня во всех играх.
    LessonUsed.reset();
    _tick?.cancel();
    _next?.cancel();
    _answerFeedback.clear();
    _levelPlayed = _ladder.level;
    _cfg = levelParams(_ladder.level);
    // ШАГ ЗАРЯДКИ — СВОЁ ЧИСЛО ЗАДАЧ (`?trials=`, по умолчанию 8), как веб (`number-bonds.tsx:115`,
    // `:187–189`). Трудность — личного уровня: тир `?diff=` веб-пресета снят решением 09.09
    // «зарядка с личного уровня» (строгий сторож #273, задача 945f9d4d).
    if (GamePreset.isPreset) _cfg = _cfg.withTrials(math.max(1, GamePreset.num('trials', 8)));
    _shadow.deal(_ladder.level);
    _round = 1;
    _hits = 0;
    _errors = 0;
    _won = false;
    _phase = _Phase.playing;
    if (resumeAuthored && _restoreAuthoredRound()) return;
    _newTask();
  }

  BondsPuzzle _dealRound(int round) {
    final id = authoredTaskId;
    return makePuzzle(_cfg, id == null ? _rng : TrailSeededRandom('$id/round/$round').nextDouble);
  }

  void _newTask() {
    _tick?.cancel();
    _picked.clear();
    _right = null;
    _puzzle = _dealRound(_round);
    _armRound(_cfg.windowMs);
    saveAuthoredAttempt();
  }

  void _armRound(int remaining) {
    _leftMs = remaining;
    _deadline = gameNow() + remaining;
    if (_cfg.windowMs <= 0) return;
    // Окно на задачу: просрочка засчитывается ошибкой, как в вебе.
    _tick = gameInterval(const Duration(milliseconds: 100), () {
      if (!mounted) return;
      setState(() => _leftMs = math.max(0, _deadline - gameNow()));
      if (_leftMs <= 0) _fail(late: true);
    });
  }

  bool _restoreAuthoredRound() {
    if (savedAuthoredAttempt case {
      'level': final int level, 'round': final int round,
      'hits': final int hits, 'errors': final int errors,
      'picked': final List<Object?> raw, 'leftMs': final int left,
      'phase': final String phase, 'right': final bool? right,
      'beatMs': final int beat,
    } when level == _levelPlayed && round >= 1 && round <= _cfg.trials &&
        left >= 0 && left <= _cfg.windowMs && beat >= 0 &&
        beat <= _feedbackDelay.inMilliseconds && hits >= 0 && errors >= 0 &&
        (phase == 'playing' && right == null && hits + errors == round - 1 ||
         phase == 'feedback' && right != null && hits + errors == round)) {
      final puzzle = _dealRound(round);
      if (raw.any((i) => i is! int || i < 0 || i >= puzzle.chips.length) ||
          raw.toSet().length != raw.length) {
        return false;
      }
      _puzzle = puzzle;
      _round = round;
      _hits = hits;
      _errors = errors;
      _picked..clear()..addAll(raw.cast<int>());
      _right = right;
      if (phase == 'feedback') {
        _phase = _Phase.feedback;
        _leftMs = left;
        _after(Duration(milliseconds: beat));
      } else {
        _armRound(left);
      }
      return true;
    }
    return false;
  }

  @override
  Map<String, Object?>? authoredSnapshot() {
    if (_home || _puzzle == null || _phase == _Phase.result) return null;
    final playing = _phase == _Phase.playing;
    final beat = playing ? 0 : _next?.remainingMs;
    if (beat == null) return null;
    return {
      'level': _levelPlayed, 'round': _round, 'hits': _hits, 'errors': _errors,
      'picked': _picked, 'phase': _phase.name, 'right': _right, 'beatMs': beat,
      'leftMs': playing ? math.max(0, _deadline - gameNow()) : _leftMs,
    };
  }

  int get _sum => _picked.fold(0, (s, i) => s + _puzzle!.chips[i]);

  void _toggle(int index) {
    if (_phase != _Phase.playing) return;
    setState(() {
      if (_picked.contains(index)) {
        _picked.remove(index);
      } else {
        _picked.add(index);
      }
    });
    // Автоприём: собранная цель засчитывается без кнопки.
    if (_picked.length >= bondsMinPicked && _sum == _puzzle!.target) {
      _accept();
    } else {
      saveAuthoredAttempt();
    }
  }

  /// Протяжка по фишкам (общий жест каркаса, `shell/swipe_select.dart`): берёт фишку, не
  /// переключая её; возврат на предыдущую снимает последнюю. Автоприём — тот же, что у тапа.
  void _swipePick(int index) {
    if (_phase == _Phase.playing && !_picked.contains(index)) _toggle(index);
  }

  void _swipeUnpick(int index) {
    if (_phase == _Phase.playing && _picked.contains(index)) _toggle(index);
  }

  void _accept() {
    _tick?.cancel();
    unawaited(_answerFeedback.show('board', 'board'));
    setState(() {
      _hits += 1;
      _right = true;
      _phase = _Phase.feedback;
    });
    _after();
  }

  void _fail({bool late = false}) {
    _tick?.cancel();
    unawaited(_answerFeedback.show('board', null, right: false));
    setState(() {
      _errors += 1;
      _right = false;
      _phase = _Phase.feedback;
    });
    _after();
  }

  void _after([Duration delay = _feedbackDelay]) {
    _next?.cancel();
    _next = gameTimeout(delay, () async {
      if (!mounted) return;
      if (_round >= _cfg.trials) {
        final passed = _errors <= bondsErrorsAllowed;
        _shadow.outcome(passed: passed, errors: _errors);
        // Веха как в вебе: каждый третий ЗАСЧИТАННЫЙ уровень — бой «сложи подсвеченные».
        bool? boss;
        var counted = false;
        if (passed) {
          final win = await BossRound.countedWinThenBoss(context, _ladder,
              type: BossType.counting, color: const Color(0xFF36D1DC));
          counted = win.counted;
          boss = win.boss;
        } else {
          await _ladder.fail();
        }
        if (!mounted) return;
        clearAuthoredAttempt();
        setState(() {
          _won = passed;
          _countedWin = counted;
          _boss = boss;
          _phase = _Phase.result;
        });
        return;
      }
      setState(() {
        _round += 1;
        _phase = _Phase.playing;
        _newTask();
      });
    });
    saveAuthoredAttempt();
  }

  void _validate() {
    if (_phase != _Phase.playing) return;
    // Меньше двух фишек — не ответ: это ошибка, как в вебе.
    if (_picked.length < bondsMinPicked || _sum != _puzzle!.target) {
      _fail();
      return;
    }
    _accept();
  }

  /// Заголовок один на экран и на разбор: вторая такая строка — второй долг
  /// храповика подписей (`test/ui_text_debt_does_not_grow_test.dart`).
  String get _title => L.t('suiteSum');

  /// Разбор объясняет ПРИЁМ: верный ответ человек и так увидит по итогу раунда,
  /// а вот чем объём берётся — нет.
  List<DemoTrial> _demoTrials() => [
        DemoTrial(text: '', rule: L.t('teachBondsTen')),
      ];

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_home) {
      final cfg = levelParams(_ladder.level);
      return CountingModeSetup(
        title: _title,
        mode: L.t('suiteModeComposition'),
        slug: 'counter',
        icon: Icons.add_circle_outline,
        ladder: _ladder,
        preview: previewBondsField(cfg, _ladder.level),
        rules: L.t('numberBondsDesc'),
        summary: '${L.t('hud_trials')}: ${cfg.trials} · ${L.t('time')}: '
            '${cfg.windowMs > 0 ? countingRoundTime(cfg.windowMs) : '—'}',
        onPick: (level) => setState(() => _ladder.selectForSetup(level)),
        onStart: () => setState(_reset),
        onLesson: () => openDemoLesson(context, title: _title, trials: _demoTrials()),
      );
    }
    final p = _puzzle!;
    return GameShell(
      title: _title,
      timeProgress: _phase == _Phase.result
          ? null
          : GameTimeProgress.fromRemaining(
              remainingMs: _leftMs,
              totalMs: _cfg.windowMs,
            ),
      onLesson: () => openDemoLesson(context, title: _title, trials: _demoTrials()),
      hud: [
        HudItem(label: L.t('level'), value: '${_ladder.level}', icon: Icons.flag_outlined),
        HudItem(label: L.t('personalBest'), value: '${_ladder.best}', icon: Icons.emoji_events_outlined),
        HudItem(label: L.t('round'), value: '$_round/${_cfg.trials}', icon: Icons.repeat),
        HudItem(label: L.t('hud_correct'), value: '$_hits', icon: Icons.check_circle_outline),
        HudItem(label: L.t('errors'), value: '$_errors/$bondsErrorsAllowed', icon: Icons.error_outline),
        if (_cfg.windowMs > 0)
          HudItem(label: L.t('timeLeftLabel'), value: '${(_leftMs / 1000).ceil()} ${L.t('secShort')}', icon: Icons.timer_outlined),
      ],
      // Итог — общий каркаса ([LevelResult], задача e90a53d5): автопереход на следующий уровень, итог
      // вехи — в подробностях.
      field: (context, h) => _phase == _Phase.result
          ? SizedBox(
              height: h,
              child: LevelResult.rankedRound(
                passed: _won,
                countedWin: _countedWin,
                playedLevel: _levelPlayed,
                ladder: _ladder,
                score: _won
                    ? L.f('nbResultWin', {'hits': '$_hits', 'errors': '$_errors'})
                    : L.f('nbResultFail', {'errors': '$_errors', 'max': '$bondsErrorsAllowed'}),
                details: BossOutcomeLine(_boss),
                next: () => setState(() {
                  if (!_countedWin || _ladder.lastUnlock?.from != _levelPlayed) {
                    _ladder.selectForSetup(_levelPlayed);
                  }
                  _reset();
                }),
                settings: () => setState(() => _home = true),
              ),
            )
          : AnswerMark(
              feedback: _answerFeedback,
              value: 'board',
              child: BondsField(
                puzzle: p,
                picked: _picked,
                sum: _sum,
                right: _right,
                height: h,
                onTap: _toggle,
                onSwipePick: _swipePick,
                onSwipeUnpick: _swipeUnpick,
              ),
            ),
      auxRow: AuxBar(children: [
        // Набор «Собери сумму»: режим — листом (экрана настройки у партии нет).
        SuiteModeAction(route: '/games/number-bonds', state: widget.state, extra: sumMixedMode),
        AuxAction(
          icon: Icons.backspace_outlined,
          label: L.t('clear'),
          onPressed: _phase == _Phase.playing && _picked.isNotEmpty
              ? () => setState(_picked.clear)
              : null,
        ),
        AuxAction(inPause: true, icon: Icons.refresh, label: L.t('restart'), onPressed: () => setState(_reset)),
      ]),
      toolbar: _phase == _Phase.result ? null : _toolbar(context),
      pauseActions: [
        PauseAction(label: L.t('restart'), icon: Icons.refresh, onPressed: () => setState(_reset)),
      ],
    );
  }

  Widget _toolbar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: FilledButton.icon(
        key: const Key('проверить'),
        onPressed: _phase == _Phase.playing ? _validate : null,
        icon: const Icon(Icons.check),
        label: Text(L.t('check')),
      ),
    );
  }
}

/// Read-only sample with a separate seed for each mode and selected level.
Widget previewBondsField(BondsCfg cfg, int level, {String mode = 'number-bonds'}) {
  final puzzle = makePuzzle(cfg, createRng('setup:$mode:$level'));
  const height = 254.0;
  return countingFieldPreview(
    key: ValueKey('$mode-preview-$level'),
    width: 310,
    height: height,
    field: BondsField(
      puzzle: puzzle,
      picked: const [],
      sum: 0,
      right: null,
      height: height,
      onTap: (_) {},
      onSwipePick: (_) {},
      onSwipeUnpick: (_) {},
    ),
  );
}

/// Поле: цель, набранная сумма и фишки. То же поле рисует режим «Вперемешку».
class BondsField extends StatelessWidget {
  const BondsField({
    super.key,
    required this.puzzle,
    required this.picked,
    required this.sum,
    required this.right,
    required this.height,
    required this.onTap,
    required this.onSwipePick,
    required this.onSwipeUnpick,
  });

  final BondsPuzzle puzzle;
  final List<int> picked;
  final int sum;
  final bool? right;
  final double height;
  final void Function(int) onTap;
  final void Function(int) onSwipePick;
  final void Function(int) onSwipeUnpick;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: LayoutBuilder(builder: (context, c) {
        const head = SumTargetDisplay.height + 12;
        final size = chipSize(c.maxWidth, math.max(0, height - head), puzzle.chips.length);
        return Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SumTargetDisplay(
              value: puzzle.target,
              status: picked.isEmpty ? L.t('nbPickChips') : L.f('nbCollected', {'sum': '$sum'}),
              targetKey: const Key('цель'),
              statusKey: const Key('сумма'),
              color: right == null
                  ? null
                  : (right! ? GameColors.of(context).correct : _auroraOr(context, GameColors.of(context).wrong, const Color(0xFFF43F5E))),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                child: SwipeSelect(
                  isSelected: picked.contains,
                  onSelect: onSwipePick,
                  onUnselect: onSwipeUnpick,
                  child: Wrap(
                    key: const Key('фишки'),
                    spacing: 10,
                    runSpacing: 10,
                    alignment: WrapAlignment.center,
                    children: [
                      for (var i = 0; i < puzzle.chips.length; i += 1)
                        SwipeTarget(
                          index: i,
                          child: SizedBox(
                            width: size,
                            height: size,
                            child: Material(
                              color: picked.contains(i) ? scheme.primary : scheme.surfaceContainerHighest,
                              shape: CircleBorder(side: BorderSide(
                                color: picked.contains(i) ? scheme.primary : scheme.outlineVariant,
                                width: 2,
                              )),
                              child: InkWell(
                                key: Key('фишка$i'),
                                customBorder: const CircleBorder(),
                                onTap: () => onTap(i),
                                child: Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      '${puzzle.chips[i]}',
                                      style: TextStyle(
                                        fontSize: SumTargetDisplay.tileFontSize(size),
                                        fontWeight: FontWeight.w800,
                                        color: picked.contains(i) ? scheme.onPrimary : scheme.onSurface,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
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
