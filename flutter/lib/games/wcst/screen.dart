/// WCST — «Сортировка карт», шестнадцатый экран раздела «Конфликт внимания».
///
/// 🔴 ПРАВИЛО ЧЕЛОВЕКУ НЕ ПОКАЗЫВАЕТСЯ И МЕНЯЕТСЯ МОЛЧА — в этом вся проба.
/// На экране нет ни имени правила, ни отметки «правило сменилось» до того, как
/// человек на нём ошибётся: подсказка «правило только что сменилось»
/// показывается ПОСЛЕ ошибки и объясняет, что она не его вина, а механика теста.
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/attention_game_flow.dart';
import '../../shell/delayed_trial_flow.dart';
import '../../shell/game_preset.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/level_result.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/tap_latency.dart';
import '../../shell/attention_controls.dart';
import '../../shell/trail_checkpoint.dart';
import 'model.dart';
import 'trail_replay.dart';

enum WcstPhase { ready, playing, done }

/// Сколько держится отклик, мс. Из веб-версии.
const int wcstFeedbackMs = 600;

/// Партия начинается сама: касания в нативный слой панель симулятора не доставляет.
///   flutter run --dart-define=AUTOSTART=true
const bool wcstAutostart = bool.fromEnvironment('AUTOSTART');

/// Цвета карт. Значения те же, что в веб-версии.
const Map<CardColor, Color> wcstColorHex = {
  CardColor.r: Color(0xFFEF4444),
  CardColor.g: Color(0xFF22C55E),
  CardColor.b: Color(0xFF3B82F6),
  CardColor.y: Color(0xFFEAB308),
};

class WcstScreen extends StatefulWidget {
  const WcstScreen({super.key, required this.state, this.classic = false, this.rnd});

  final SharedState state;

  /// Классический режим: серия 10, классическая раздача, лестница не трогается.
  final bool classic;

  /// Розыгрыши партии. Не задан — настоящие; пробам нужен сид, иначе они плавают.
  final Random? rnd;

  @override
  State<WcstScreen> createState() => _WcstScreenState();
}

class _WcstScreenState extends State<WcstScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  late LevelLadder _ladder;
  WcstGame? _game;
  WcstPhase _phase = WcstPhase.ready;
  int? _flashIdx;
  bool _flashOk = false;
  bool _ruleShiftNote = false;
  bool _counted = false;
  late final DelayedTrialFlow _feedbackFlow;
  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    _ladder = LevelLadder(gameId: 'wcst', store: SharedLevelStore(widget.state), maxLevel: wcstMaxLevel);
    _feedbackFlow = DelayedTrialFlow(
      widget.classic || GamePreset.isPreset
          ? null
          : TrailCheckpoint.current(widget.state, host: 'attention_trail'),
      active: () => mounted && _phase == WcstPhase.playing && !_finishing,
      visibleMs: wcstFeedbackMs,
      reveal: () {},
      close: _closeTrial,
      capture: (phase, remaining) =>
          snapshotWcst(_game!, phase, remaining, usedLesson: LessonUsed.inRound),
    );
    _boot();
  }

  @override
  void dispose() {
    _feedbackFlow.dispose();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    await _ladder.load();
    if (!mounted) return;
    setState(_reset);
    // Шаг зарядки начинается сам — перенос веб-`useAutostartWhenReady` (отчёт Дениса 01.10.2026).
    if (wcstAutostart || GamePreset.autostart) {
      if (!_restoreTrail()) _start();
    }
  }

  bool _restoreTrail() {
    final raw = _feedbackFlow.read();
    if (raw == null) return false;
    final saved = restoreWcst(raw, _ladder.level, wcstFeedbackMs);
    if (saved == null) return false;
    if (saved.usedLesson) LessonUsed.mark();
    setState(() {
      _game = saved.game;
      _phase = WcstPhase.playing;
      _flashIdx = saved.flashIdx;
      _flashOk = saved.flashOk;
      _ruleShiftNote = saved.ruleShiftNote;
    });
    _feedbackFlow.resume(saved.stage, saved.remaining);
    return true;
  }

  void _reset() {
    _feedbackFlow.reset();
    _finishing = false;
    final level = _ladder.level;
    _game = WcstGame(
      level: level,
      classic: widget.classic,
      rnd: widget.rnd,
      deal: _feedbackFlow.seed == null
          ? null
          : wcstDeal(WcstLevel.of(level), widget.rnd ?? Random()),
    );
    _phase = WcstPhase.ready;
    _counted = false;
    _flashIdx = null;
    _ruleShiftNote = false;
  }

  void _start() {
    _game!.begin();
    setState(() {
      _phase = WcstPhase.playing;
      _flashIdx = null;
      _ruleShiftNote = false;
    });
    _feedbackFlow.persist();
  }

  void _pick(int idx) {
    if (!_feedbackFlow.accepts) return;
    final g = _game!;
    // ⚠️ Признак «правило только что сменилось» снимается ДО выбора: сам выбор
    // его гасит, и после него объяснить ошибку было бы уже нечем.
    final wasJustChanged = g.awaitingCatch;
    final out = g.pick(idx);
    if (out == null) return;
    final right = out == WcstOutcome.hit;
    unawaited(_answerFeedback.show('answer', right ? 'answer' : null, right: right));
    setState(() {
      _flashIdx = idx;
      _flashOk = out == WcstOutcome.hit;
      // Ошибка сразу после смены правила — не вина человека, а механика теста.
      _ruleShiftNote = out == WcstOutcome.miss && wasJustChanged;
    });
    _feedbackFlow.resume(DelayedTrialStage.shown, wcstFeedbackMs);
  }

  void _closeTrial() {
    final g = _game!;
    g.closeTrial();
    if (!g.nextTrial()) {
      unawaited(_finish());
      return;
    }
    setState(() {
      _flashIdx = null;
      _ruleShiftNote = false;
    });
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    final g = _game!;
    // ⚠️ В классике лестница не трогается: там нет и уровня.
    var counted = false;
    if (!widget.classic) {
      if (g.passed) {
        counted = await _ladder.win(score: g.hits * 10, errors: g.errors);
      } else {
        await _ladder.fail(score: g.hits * 10, errors: g.errors);
      }
    }
    await _feedbackFlow.clear();
    if (!mounted || !identical(g, _game)) return;
    setState(() {
      _counted = counted;
      _phase = WcstPhase.done;
    });
  }

  /// 🔴 КАРТОЧКИ БЕЗ ОТВЕТА — И ЭТО НЕ ПРОПУСК. Верного хода на ОТДЕЛЬНОЙ пробе
  /// здесь нет: выигрывает стратегия. Подписать карточке «верно: так» значило бы
  /// соврать — человек сделает так и проиграет на следующем шаге.
  List<DemoTrial> _demoTrials() => [
        for (final rule in [
          L.t('teachWcstHypothesis'),
          L.t('teachWcstSwitch'),
          L.t('teachWcstHold'),
        ])
          DemoTrial(
            text: '',
            rule: rule,
            art: SizedBox(
              width: 330,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const _ReferenceCards(),
                const SizedBox(height: 12),
                _CardView(card: _setupTarget(_game!),
                  keyName: 'wcst-demo-target', onTap: null, border: null),
              ]),
            ),
          ),
      ];

  WcstCard _setupTarget(WcstGame game) {
    final next = Random(925 + game.level).nextDouble;
    for (var i = 0; i < 12; i++) {
      final card = makeTarget(game.discShare, next);
      if (!wcstRefCards.contains(card)) return card;
    }
    return const WcstCard(color: CardColor.r, shape: CardShape.square, count: 2);
  }

  @override
  Widget build(BuildContext context) {
    final g = _game;
    if (g == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final home = showPersonalGameHome(_phase == WcstPhase.ready);
    void startLevel(int? level) {
      setState(() {
        if (level != null) _ladder.selectForSetup(level);
        _reset();
      });
      _start();
    }
    return _feedbackFlow.withDepartureSave(GameShell(
      attentionPlayfield: _phase == WcstPhase.playing,
      allowPause: !home,
      startAction: home ? GameStartAction(onTap: _start) : null,
      title: L.t('wcst'),
      onLesson: () => openDemoLesson(context, title: L.t('wcst'), trials: _demoTrials()),
      hud: [
        if (!widget.classic) HudItem(label: L.t('level'), value: '${_ladder.level}', icon: Icons.flag_outlined),
        HudItem(label: L.t('round'), value: '${g.round}/${g.trialsTotal}', icon: Icons.repeat),
        HudItem(label: L.t('hud_correct'), value: '${g.hits}', icon: Icons.check),
        HudItem(label: L.t('hud_streak'), value: '${g.streak}', icon: Icons.trending_up),
        // «Повторы» — персеверативные ошибки, главная мера пробы.
        HudItem(label: L.t('hud_repeats'), value: '${g.perseverative}', icon: Icons.replay),
      ],
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: _Field(
        game: g,
        classic: widget.classic,
        phase: _phase,
        flashIdx: _flashIdx,
        flashOk: _flashOk,
        ruleShiftNote: _ruleShiftNote,
        counted: _counted,
        ladder: _ladder,
        setupLead: home ? AttentionHomeLead(
          route: '/games/wcst', state: widget.state,
          ladder: widget.classic ? null : _ladder,
          previewHeight: 210,
          preview: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const _ReferenceCards(),
              const SizedBox(height: 12),
              _CardView(
                card: _setupTarget(g),
                keyName: 'wcst-setup-target', onTap: null, border: null,
              ),
            ]),
          ),
          onPick: (level) => setState(() {
            _ladder.selectForSetup(level);
            _reset();
          }),
        ) : null,
        height: h,
        onStart: _start,
        onAgain: () => startLevel(widget.classic ? null : g.level),
        onContinue: () => startLevel(null),
        onPick: _pick,
      ),
        ),
    ));
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.game,
    required this.classic,
    required this.phase,
    required this.flashIdx,
    required this.flashOk,
    required this.ruleShiftNote,
    required this.counted,
    required this.ladder,
    required this.setupLead,
    required this.height,
    required this.onStart,
    required this.onAgain,
    required this.onContinue,
    required this.onPick,
  });

  final WcstGame game;
  final bool classic;
  final WcstPhase phase;
  final int? flashIdx;
  final bool flashOk;
  final bool ruleShiftNote;
  final bool counted;
  final LevelLadder ladder;
  final Widget? setupLead;

  /// Высота поля приходит числом от каркаса — доска не считается от окна.
  final double height;
  final VoidCallback onStart;
  final VoidCallback onAgain;
  final VoidCallback onContinue;
  final void Function(int) onPick;

  @override
  Widget build(BuildContext context) {
    switch (phase) {
      case WcstPhase.ready:
        return SetupScroll(
          height: height,
          onStart: onStart,
          shellOwnsStart: setupLead != null,
          children: [
            ?setupLead,
            Text(L.t('wcst'), style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(L.t('wcstHint'), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              L.t('wcstLvlParams')
                  .replaceAll('{n}', '${game.trialsTotal}')
                  .replaceAll('{s}', '${game.ruleStreak}'),
              key: const Key('wcst-params'),
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        );
      case WcstPhase.done:
        final rc = game.ruleCatch;
        final details = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${L.t('hud_correct')}: ${game.hits} · ${L.t('hud_repeats')}: ${game.perseverative}',
            ),
            // ⚠️ Прочерк, а не ноль: сдвигов не было — перехватывать было нечего,
            // и ноль означал бы мгновенный перехват, которого не случалось.
            Text(
              rc.mean == null
                  ? '${L.t('hud_streak')}: —'
                  : '${L.t('hud_streak')}: ${rc.mean} (${rc.shifts})',
              key: const Key('wcst-catch'),
            ),
            const SizedBox(height: 8),
            Text(
              L.t('wcstPass').replaceAll('{c}', '${game.params.persevCap}'),
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        );
        return SizedBox(
          height: height,
          child: classic
                ? LevelResult.adapt(ReportOutcomeAdapter(
                    title:
                        '${L.t('hud_correct')}: ${game.hits}/${game.trialsTotal}',
                    titleKey: const Key('wcst-verdict'),
                    action: GameResultAction(
                      label: L.t('start'),
                      icon: Icons.replay,
                      onTap: onAgain,
                    ),
                    details: details,
                  ))
                : attentionRoundResult(
                    ladder: ladder,
                    passed: game.passed,
                    counted: counted,
                    played: game.level,
                    titleKey: const Key('wcst-verdict'),
                    nextLevelKey: const Key('level-next'),
                    retry: onAgain,
                    playOn: onContinue,
                    details: details,
                  ),
        );
      case WcstPhase.playing:
        final t = game.target!;
        return SizedBox(
          height: height,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Четыре эталона — по ним и сортируют.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: _ReferenceCards(onPick: onPick, flashIdx: flashIdx, flashOk: flashOk),
              ),
              const SizedBox(height: 24),
              _CardView(card: t, keyName: 'wcst-target', onTap: null, border: null),
              const SizedBox(height: 12),
              SizedBox(
                height: 32,
                child: ruleShiftNote
                    ? Text(L.t('wcstRuleShifted'),
                        key: const Key('wcst-shift-note'),
                        style: Theme.of(context).textTheme.labelLarge,
                        textAlign: TextAlign.center)
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        );
    }
  }
}

class _ReferenceCards extends StatelessWidget {
  const _ReferenceCards({this.onPick, this.flashIdx, this.flashOk = false});

  final ValueChanged<int>? onPick;
  final int? flashIdx;
  final bool flashOk;

  @override
  Widget build(BuildContext context) {
    final pick = onPick;
    Widget reference(int index, WcstCard card) {
      final tile = _CardView(
        card: card,
        keyName: pick == null ? 'wcst-setup-ref-$index' : 'wcst-ref-$index',
        onTap: pick == null ? null : () => pick(index),
        border: flashIdx == index
            ? (flashOk ? const Color(0xFF22C55E) : const Color(0xFFEF4444))
            : null,
      );
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: pick == null ? tile : TapLatency(where: 'Flutter/WCST', child: tile),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [for (final (index, card) in wcstRefCards.indexed) reference(index, card)],
    );
  }
}

/// Карта: N фигур одного цвета.
class _CardView extends StatelessWidget {
  const _CardView({required this.card, required this.keyName, required this.onTap, required this.border});
  final WcstCard card;
  final String keyName;
  final VoidCallback? onTap;
  final Color? border;

  @override
  Widget build(BuildContext context) {
    final color = wcstColorHex[card.color]!;
    final roles = attentionControlColors(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        key: Key(keyName),
        width: 72,
        height: 96,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: onTap == null
              ? roles.cell
              : Color.lerp(roles.cellAlt, roles.selected, .10),
          borderRadius: BorderRadius.circular(14),
        ),
        // Feedback is paint only. An implicit border inset can rewrap the
        // symbols inside a card on a narrow screen.
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: border != null
              ? Border.all(width: 3, color: border!)
              : (onTap == null ? Border.all(color: roles.boardLine) : null),
        ),
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 4,
          runSpacing: 4,
          // Каждая фигура названа своим ключом: и число, и форма, и цвет карты
          // читаются с экрана, а не из модели. ПРАВИЛО при этом остаётся скрытым.
          children: [
            for (var i = 0; i < card.count; i++)
              _Shape(
                key: Key('$keyName-glyph-${card.shape.name}-${card.color.name}-$i'),
                shape: card.shape,
                color: color,
              ),
          ],
        ),
      ),
    );
  }
}

class _Shape extends StatelessWidget {
  const _Shape({super.key, required this.shape, required this.color});
  final CardShape shape;
  final Color color;

  @override
  Widget build(BuildContext context) {
    const size = 16.0;
    switch (shape) {
      case CardShape.circle:
        return Container(width: size, height: size, decoration: BoxDecoration(color: color, shape: BoxShape.circle));
      case CardShape.square:
        return Container(
            width: size,
            height: size,
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)));
      case CardShape.triangle:
        return Icon(Icons.change_history, size: size + 4, color: color);
      case CardShape.star:
        return Icon(Icons.star, size: size + 4, color: color);
    }
  }
}
