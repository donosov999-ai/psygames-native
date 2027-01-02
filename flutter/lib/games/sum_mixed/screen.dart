import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/game_sound_family.dart';
import '../../shell/aux_action.dart';
import '../../shell/authored_attempt.dart';
import '../../shell/boss_round.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_time_strip.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_shell.dart';
import '../../shell/game_preset.dart';
import '../../shell/l10n.dart';
import '../../shell/js_compat.dart' show Rng, createRng;
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/setup_scroll.dart' show showPersonalGameHome;
import '../counting_common/mode_setup.dart';
import '../../shell/suite_switch.dart' show SuiteModeAction;
import '../../shell/trail/seeded_random.dart';
import '../counter/model.dart' show counterLevelParams, makeCounterRound;
import '../counter/screen.dart' show CounterField, CounterFeedback, previewCounterField;
import '../number_bonds/model.dart' show bondsMinPicked;
import '../number_bonds/screen.dart' show BondsField, previewBondsField;
import 'model.dart';
import 'route.dart';

/// «Собери сумму · Вперемешку»: правило раунда меняется — то «Считалка» (на скорость), то «Числовые
/// пары» (состав числа). Правила и поля — те же, что у родителей (`CounterField`, `BondsField`,
/// генераторы `makeCounterRound` / `makePuzzle`); здесь только смена правила и плашка правила.
///
/// 🔴 ПРАВИЛО ВИДНО ДО РАУНДА. Перед каждым раундом поле занимает крупная плашка с названием правила
/// ([_RuleBanner]), таймер раунда стартует ПОСЛЕ неё: человек, не успевший понять, что правило
/// сменилось, терял бы раунд на прочтении, а не на счёте. В ходе раунда правило остаётся в шапке
/// показателей («Режим»).
///
/// 🔴 СВОЯ ЛЕСТНИЦА `sum_mixed`; лестницы `counter` и `number_bonds` не читаются и не пишутся.
class SumMixedScreen extends StatefulWidget {
  const SumMixedScreen({super.key, required this.state, this.rnd});

  final SharedState state;

  /// Только для проб: делает раздачу повторяемой.
  final Rng? rnd;

  @override
  State<SumMixedScreen> createState() => _SumMixedScreenState();
}

enum _Phase { banner, playing, feedback, result }

class _SumMixedScreenState extends State<SumMixedScreen>
    with WidgetsBindingObserver, AuthoredAttempt<SumMixedScreen> {
  /// Сколько стоит плашка правила до раунда.
  static const _bannerDelay = Duration(milliseconds: 1400);
  static const _feedbackDelay = Duration(milliseconds: 700);
  static const _resetDelay = Duration(milliseconds: 300);
  static const _tickMs = 100;

  late final GameCues _haptics = GameCues(widget.state);
  late LevelLadder _ladder;
  late Rng _rng;
  late MixedCfg _cfg;
  List<SumRule> _rules = const [];

  MixedRound? _deal;
  final List<int> _picked = [];
  int _round = 1;
  int _hits = 0;
  int _errors = 0;
  int _timeouts = 0;
  bool? _right;
  bool _won = false;
  bool? _boss;

  /// Уровень, который играется в этой партии: после победы лестница уже на следующем.
  int _levelPlayed = 1;
  bool _ready = false;
  bool _home = false;
  bool _countedWin = false;
  _Phase _phase = _Phase.banner;
  int _leftMs = 0;
  int _deadline = 0;
  GameTimer? _tick;
  GameTimer? _next;
  GameTimer? _clear;

  @override
  void initState() {
    super.initState();
    _rng = widget.rnd ?? math.Random().nextDouble;
    _ladder = LevelLadder(gameId: 'sum_mixed', store: SharedLevelStore(widget.state), maxLevel: 999);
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
    _clear?.cancel();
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

  Rng _roundRng(String part) {
    final id = authoredTaskId;
    return id == null ? _rng : TrailSeededRandom('$id/$part').nextDouble;
  }

  void _reset({bool resumeAuthored = false}) {
    _home = false;
    _countedWin = false;
    // Новая партия — снова зачётная (договор shell/lesson.dart).
    LessonUsed.reset();
    _tick?.cancel();
    _next?.cancel();
    _clear?.cancel();
    _levelPlayed = _ladder.level;
    _cfg = mixedLevelParams(_ladder.level);
    _rules = dealRules(_cfg.rounds, _roundRng('rules'));
    _round = 1;
    _hits = 0;
    _errors = 0;
    _timeouts = 0;
    _won = false;
    _boss = null;
    if (resumeAuthored && _restoreAuthoredRound()) return;
    _beginRound();
  }

  SumRule get _rule => _rules[_round - 1];

  /// Раздача раунда и плашка правила; таймер включится, когда плашка уйдёт.
  void _beginRound() {
    _tick?.cancel();
    _clear?.cancel();
    _picked.clear();
    _right = null;
    _deal = makeMixedRound(_rule, _cfg, _roundRng('round/$_round'));
    _leftMs = _cfg.limitMs(_rule);
    _phase = _Phase.banner;
    _next?.cancel();
    _next = gameTimeout(_bannerDelay, _startPlaying);
    saveAuthoredAttempt();
  }

  void _startPlaying() {
    if (!mounted || _phase != _Phase.banner) return;
    setState(() => _phase = _Phase.playing);
    _armRound();
    saveAuthoredAttempt();
  }

  void _armRound() {
    _deadline = gameNow() + _leftMs;
    if (_cfg.limitMs(_rule) <= 0) return;
    if (_leftMs <= 0) {
      _tick = gameTimeout(Duration.zero, _onTimeout);
      return;
    }
    _tick = gameInterval(const Duration(milliseconds: _tickMs), () {
      if (!mounted) return;
      setState(() => _leftMs = math.max(0, _deadline - gameNow()));
      if (_leftMs <= 0) _onTimeout();
    });
  }

  bool _restoreAuthoredRound() {
    if (savedAuthoredAttempt case {
      'level': final int level, 'round': final int round,
      'hits': final int hits, 'errors': final int errors,
      'timeouts': final int timeouts, 'picked': final List<Object?> raw,
      'leftMs': final int left, 'phase': final String phase,
      'right': final bool? right, 'beatMs': final int beat, 'clearMs': final int? clear,
    } when level == _levelPlayed && round >= 1 && round <= _cfg.rounds &&
        hits >= 0 && hits <= round && errors >= 0 && timeouts >= 0 &&
        timeouts <= errors && left >= 0 && left <= _cfg.limitMs(_rules[round - 1]) &&
        beat >= 0 && beat <= _bannerDelay.inMilliseconds &&
        (clear == null || clear >= 0 && clear <= _resetDelay.inMilliseconds) &&
        (phase == 'feedback' && right != null ||
         const {'banner', 'playing'}.contains(phase) && right == null && hits < round)) {
      final rule = _rules[round - 1];
      final deal = makeMixedRound(rule, _cfg, _roundRng('round/$round'));
      if (raw.any((i) => i is! int || i < 0 || i >= deal.values.length) ||
          raw.toSet().length != raw.length) {
        return false;
      }
      _round = round;
      _hits = hits;
      _errors = errors;
      _timeouts = timeouts;
      _deal = deal;
      _picked..clear()..addAll(raw.cast<int>());
      _leftMs = left;
      _right = right;
      _phase = _Phase.values.byName(phase);
      if (_phase == _Phase.banner) {
        _next = gameTimeout(Duration(milliseconds: beat), _startPlaying);
      } else if (_phase == _Phase.feedback) {
        _after(Duration(milliseconds: beat));
      } else {
        _armRound();
        if (clear != null) _clearSelectionAfter(Duration(milliseconds: clear));
      }
      return true;
    }
    return false;
  }

  @override
  Map<String, Object?>? authoredSnapshot() {
    if (_home || _deal == null || _phase == _Phase.result) return null;
    final playing = _phase == _Phase.playing;
    final beat = playing ? 0 : _next?.remainingMs;
    if (beat == null) return null;
    return {
      'level': _levelPlayed, 'round': _round, 'hits': _hits, 'errors': _errors,
      'timeouts': _timeouts, 'picked': _picked, 'phase': _phase.name, 'right': _right,
      'beatMs': beat, 'clearMs': _clear?.remainingMs,
      'leftMs': playing ? math.max(0, _deadline - gameNow()) : _leftMs,
    };
  }

  int get _sum => _picked.fold(0, (s, i) => s + _deal!.values[i]);

  void _toggle(int index) {
    if (_phase != _Phase.playing) return;
    setState(() {
      if (!_picked.remove(index)) _picked.add(index);
    });
    final target = _deal!.target;
    if (_rule == SumRule.speed) {
      if (_sum == target) {
        _hit();
      } else if (_sum > target) {
        _overshoot();
      }
    } else if (_picked.length >= bondsMinPicked && _sum == target) {
      _hit();
    }
    saveAuthoredAttempt();
  }

  /// Протяжка (общий жест каркаса): берёт плитку, не переключая её; возврат снимает последнюю.
  void _swipePick(int index) {
    // Пока выбор гаснет после перебора («Считалка», 300 мс), протяжка новых плиток не берёт: иначе
    // каждая следующая плитка заново «перебирала» бы сумму — «ошибки 0 → 3» за одно движение.
    if (_clear?.isActive ?? false) return;
    if (_phase == _Phase.playing && !_picked.contains(index)) _toggle(index);
  }

  void _swipeUnpick(int index) {
    if (_phase == _Phase.playing && _picked.contains(index)) _toggle(index);
  }

  void _hit() {
    _haptics.win();
    _tick?.cancel();
    setState(() {
      _hits += 1;
      _right = true;
      _phase = _Phase.feedback;
    });
    _after();
  }

  /// Перебор в «Считалке» — ошибка с задержкой сброса, раунд продолжается (правило родителя).
  void _overshoot() {
    _haptics.miss();
    setState(() => _errors += 1);
    _clearSelectionAfter(_resetDelay);
  }

  void _clearSelectionAfter(Duration delay) {
    _clear?.cancel();
    _clear = gameTimeout(delay, () {
      if (!mounted) return;
      setState(_picked.clear);
      saveAuthoredAttempt();
    });
  }

  /// «Проверить» в «Числовых парах»: неверная сумма или меньше двух фишек — ошибка, раунд потерян.
  void _validate() {
    if (_phase != _Phase.playing || _rule != SumRule.composition) return;
    if (_picked.length < bondsMinPicked || _sum != _deal!.target) {
      _failRound();
      return;
    }
    _hit();
  }

  void _failRound() {
    _haptics.miss();
    _tick?.cancel();
    setState(() {
      _errors += 1;
      _right = false;
      _phase = _Phase.feedback;
    });
    _after();
  }

  void _onTimeout() {
    _haptics.miss();
    _tick?.cancel();
    setState(() {
      _timeouts += 1;
      _errors += 1;
      _right = false;
      _phase = _Phase.feedback;
    });
    _after();
  }

  void _after([Duration delay = _feedbackDelay]) {
    _next?.cancel();
    _next = gameTimeout(delay, _advance);
    saveAuthoredAttempt();
  }

  Future<void> _advance() async {
    if (!mounted) return;
    if (_round >= _cfg.rounds) {
      final passed = _hits >= _cfg.passNeed;
      bool? boss;
      var counted = false;
      if (passed) {
        final win = await BossRound.countedWinThenBoss(context, _ladder,
            type: BossType.counting, color: GameColors.of(context).selected);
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
      _beginRound();
    });
  }

  String get _title => L.t('suiteSum');

  String _ruleName(SumRule r) => L.t(r == SumRule.speed ? 'suiteModeSpeed' : 'suiteModeComposition');

  /// Разбор — на настоящих раздачах обоих правил: первый пример у генератора «Считалки», второй —
  /// приём «Числовых пар».
  List<DemoTrial> _demoTrials() {
    final cfg = counterLevelParams(1);
    final deal = makeCounterRound(cfg.gridSize, cfg.cellMax, cfg.tripleShare, createRng('lesson-mixed'));
    final nums = deal.numbers;
    List<int> pick = const [];
    for (var i = 0; i < nums.length && pick.isEmpty; i++) {
      for (var j = i + 1; j < nums.length; j++) {
        if (nums[i] + nums[j] == deal.target) {
          pick = [i, j];
          break;
        }
      }
    }
    return [
      DemoTrial(
        text: '${deal.target}',
        sub: pick.map((i) => '${nums[i]}').join(' + '),
        answer: pick.map((i) => '${nums[i]}').join(' · '),
        rule: L.t('counterHint'),
      ),
      DemoTrial(text: '', rule: L.t('teachBondsTen')),
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_home) {
      final level = _ladder.level;
      final cfg = mixedLevelParams(level);
      final rule = dealRules(1, createRng('setup:sum-mixed:$level')).single;
      return CountingModeSetup(
        title: _title,
        mode: L.t('suiteModeMixed'),
        slug: 'counter',
        icon: Icons.shuffle,
        ladder: _ladder,
        preview: Column(
          children: [
            Text(_ruleName(rule), style: Theme.of(context).textTheme.labelLarge),
            Expanded(child: rule == SumRule.speed
                ? previewCounterField(cfg.speed, level, mode: 'sum-mixed')
                : previewBondsField(cfg.composition, level, mode: 'sum-mixed')),
          ],
        ),
        rules: L.t('sumMixedRuleChanges'),
        summary: '${L.t('hud_trials')}: ${cfg.rounds} · ${L.t('suiteModeSpeed')}: '
            '${countingRoundTime(cfg.speed.roundLimitMs)}',
        onPick: (level) => setState(() => _ladder.selectForSetup(level)),
        onStart: () => setState(_reset),
        onLesson: () => openDemoLesson(context, title: _title, trials: _demoTrials()),
      );
    }
    final deal = _deal!;
    final limitMs = _cfg.limitMs(_rule);
    final timed = limitMs > 0;
    return GameShell(
      title: _title,
      timeProgress: timed && (_phase == _Phase.playing || _phase == _Phase.feedback)
          ? GameTimeProgress.fromRemaining(remainingMs: _leftMs, totalMs: limitMs)
          : null,
      onLesson: () => openDemoLesson(context, title: _title, trials: _demoTrials()),
      hud: [
        HudItem(label: L.t('level'), value: '${_ladder.level}', icon: Icons.flag_outlined),
        HudItem(label: L.t('personalBest'), value: '${_ladder.best}', icon: Icons.emoji_events_outlined),
        HudItem(label: L.t('round'), value: '$_round/${_cfg.rounds}', icon: Icons.repeat),
        HudItem(label: L.t('mode'), value: _ruleName(_rule), icon: Icons.shuffle),
        if (timed)
          HudItem(
            label: L.t('timeLeftLabel'),
            value: '${(_leftMs / 1000).ceil()}${L.t('secShort')}',
            icon: Icons.timer_outlined,
          ),
        HudItem(label: L.t('hud_correct'), value: '$_hits', icon: Icons.check_circle_outline),
        HudItem(label: L.t('errors'), value: '$_errors', icon: Icons.error_outline),
      ],
      field: (context, h) {
        if (_phase == _Phase.result) return SizedBox(height: h, child: _result());
        if (_phase == _Phase.banner) return _RuleBanner(rule: _rule, name: _ruleName(_rule));
        if (_rule == SumRule.speed) {
          final c = deal.speed!;
          return CounterField(
            numbers: c.numbers,
            picked: _picked.toSet(),
            gridSize: _cfg.speed.gridSize,
            target: c.target,
            sum: _sum,
            feedback: _phase != _Phase.feedback
                ? CounterFeedback.none
                : _right == true
                    ? CounterFeedback.success
                    : CounterFeedback.timeout,
            height: h,
            onTap: _toggle,
            onSwipePick: _swipePick,
            onSwipeUnpick: _swipeUnpick,
          );
        }
        return BondsField(
          puzzle: deal.composition!,
          picked: _picked,
          sum: _sum,
          right: _right,
          height: h,
          onTap: _toggle,
          onSwipePick: _swipePick,
          onSwipeUnpick: _swipeUnpick,
        );
      },
      auxRow: AuxBar(children: [
        // Лист режимов набора: «Вперемешку» — текущий.
        SuiteModeAction(route: '/games/counter', state: widget.state, current: sumMixedRoute, extra: sumMixedMode),
        AuxAction(
          icon: Icons.backspace_outlined,
          label: L.t('clear'),
          onPressed: _phase == _Phase.playing && _picked.isNotEmpty ? () => setState(_picked.clear) : null,
        ),
        AuxAction(inPause: true, icon: Icons.refresh, label: L.t('restart'), onPressed: () => setState(_reset)),
      ]),
      toolbar: _phase == _Phase.result ? null : _toolbar(context),
      pauseActions: [
        PauseAction(label: L.t('restart'), icon: Icons.refresh, onPressed: () => setState(_reset)),
      ],
    );
  }

  /// Итог — общий каркаса ([LevelResult]): автопереход — сразу новая партия (после победы лестница уже
  /// на следующем уровне).
  Widget _result() => LevelResult.rankedRound(
        passed: _won,
        countedWin: _countedWin,
        playedLevel: _levelPlayed,
        ladder: _ladder,
        score: '$_hits/${_cfg.rounds} · ${L.t('errors')} $_errors · ${L.t('hud_missed')} $_timeouts',
        details: BossOutcomeLine(_boss),
        next: () => setState(() {
          if (!_countedWin || _ladder.lastUnlock?.from != _levelPlayed) {
            _ladder.selectForSetup(_levelPlayed);
          }
          _reset();
        }),
        settings: () => setState(() => _home = true),
      );

  Widget _toolbar(BuildContext context) {
    final text = Theme.of(context).textTheme;
    if (_rule == SumRule.composition) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: FilledButton.icon(
          key: const Key('check'),
          onPressed: _phase == _Phase.playing ? _validate : null,
          icon: const Icon(Icons.check),
          label: Text(L.t('check')),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Text(
        L.t('counterHint'),
        key: const Key('hint'),
        textAlign: TextAlign.center,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: text.bodySmall,
      ),
    );
  }
}

/// Крупная плашка правила перед раундом: значок, название правила, одна строка о том, что делать, и
/// напоминание, что правило может смениться.
class _RuleBanner extends StatelessWidget {
  const _RuleBanner({required this.rule, required this.name});

  final SumRule rule;
  final String name;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          key: Key('rule-banner-${rule.name}'),
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(L.t('suiteModeMixed'), key: const Key('mode-caption'), style: text.labelLarge?.copyWith(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 8),
            Icon(rule == SumRule.speed ? Icons.bolt : Icons.extension, size: 72, color: scheme.primary),
            const SizedBox(height: 12),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                name,
                key: const Key('rule-banner-name'),
                textAlign: TextAlign.center,
                style: text.displaySmall?.copyWith(fontWeight: FontWeight.w800, color: scheme.primary),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              // Ключи — литералами в `L.t(...)`: сборщик словаря (`embed-l10n.mjs`) ищет их именно так.
              rule == SumRule.speed ? L.t('sumRuleSpeedSub') : L.t('sumRuleCompSub'),
              textAlign: TextAlign.center,
              style: text.titleMedium,
            ),
            const SizedBox(height: 16),
            Text(
              L.t('sumMixedRuleChanges'),
              textAlign: TextAlign.center,
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
