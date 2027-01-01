/// IGT — «Карточная игра Айовы», тринадцатый экран раздела «Конфликт внимания».
///
/// 🔴 ПРОВАЛИТЬ ЭТУ ПРОБУ НЕЛЬЗЯ. Её доводят до конца или бросают; результат —
/// банк и доля выгодных выборов, а не «прошёл / не прошёл». Поэтому на экране
/// итога нет ни «уровень взят», ни «ещё раз»: есть числа.
///
/// ⚠️ ЗАДЕРЖКА ОБРАТНОЙ СВЯЗИ — ЕДИНСТВЕННАЯ ОСЬ, и она устроена так, что
/// выплаты не меняются вовсе: тяжелее становится связать выбор с исходом.
/// Банк двигается ВМЕСТЕ с показом исхода, а не при нажатии — прыгнувшее число
/// выдавало бы результат до обратной связи, и задержка не нагружала бы ничего.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/attention_game_flow.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_clock.dart';
import '../../shell/attention_controls.dart';
import '../../shell/attention_presentation.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/level_result.dart';
import '../../shell/level_ladder.dart';
import '../../shell/lesson.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/tap_latency.dart';
import '../../shell/trail_checkpoint.dart';
import 'model.dart';
import 'trail_replay.dart';

enum IowaPhase { ready, playing, done }

/// Сколько держится отклик, мс. Из веб-версии.
const int iowaFeedbackMs = 1300;

/// Партия начинается сама: касания в нативный слой панель симулятора не доставляет.
///   flutter run --dart-define=AUTOSTART=true
const bool iowaAutostart = bool.fromEnvironment('AUTOSTART');

class IowaScreen extends StatefulWidget {
  const IowaScreen({super.key, required this.state, this.trials = 60});

  final SharedState state;

  /// Длина партии: 40 / 60 / 100. Канонная длина методики, НЕ ось сложности.
  final int trials;

  @override
  State<IowaScreen> createState() => _IowaScreenState();
}

class _IowaScreenState extends State<IowaScreen> with WidgetsBindingObserver {
  late final _answerFeedback = AnswerFeedback(
    widget.state,
    adapter: const InlineAnswerFeedbackAdapter(keepInputHold: true),
  );
  late LevelLadder _runs;
  IowaGame? _game;
  IowaPhase _phase = IowaPhase.ready;
  GameTimer? _timer;
  TrailCheckpoint? _trail;
  int? _due;
  bool _leaving = false;
  bool _finishing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _trail = TrailCheckpoint.current(widget.state, host: 'attention_trail');
    // ⚠️ У этой игры «уровень» — это число ПРОЙДЕННЫХ ПАРТИЙ: провала нет, и
    // лестница двигается фактом завершения. Имя ключа то же, что у веб-версии.
    _runs = LevelLadder(gameId: 'iowa', store: SharedLevelStore(widget.state), maxLevel: iowaMaxLevel);
    _boot();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _depart();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    await _runs.load();
    if (!mounted) return;
    setState(_reset);
    // Шаг зарядки начинается сам — перенос веб-`useAutostartWhenReady` (отчёт Дениса 01.10.2026).
    if (iowaAutostart || GamePreset.autostart) {
      if (!_restoreTrail()) _start();
    }
  }

  bool _restoreTrail() {
    final raw = _trail?.read();
    if (raw == null) return false;
    final restored = IowaGame(level: _runs.level, trials: widget.trials);
    final replay = IowaReplay.restore(raw, restored, iowaFeedbackMs);
    if (replay == null) return false;
    if (replay.usedLesson) LessonUsed.mark();
    setState(() {
      _game = restored;
      _phase = IowaPhase.playing;
    });
    switch (replay.phase) {
      case IowaFeedbackPhase.ready:
        _flushTrail();
      case IowaFeedbackPhase.waiting:
        _arm(replay.remainingMs, _reveal);
      case IowaFeedbackPhase.shown:
        _arm(replay.remainingMs, _closeFeedback);
    }
    return true;
  }

  void _reset() {
    _timer?.cancel();
    _due = null;
    _finishing = false;
    _game = IowaGame(level: _runs.level, trials: widget.trials);
    _phase = IowaPhase.ready;
  }

  void _start() {
    _game!.begin();
    setState(() => _phase = IowaPhase.playing);
    _flushTrail();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _flushTrail();
  }

  void _flushTrail() {
    final trail = _trail;
    final game = _game;
    if (trail == null || game == null || _phase != IowaPhase.playing ||
        game.finished || _leaving || _finishing) {
      return;
    }
    final phase = !game.locked ? IowaFeedbackPhase.ready :
        game.revealed ? IowaFeedbackPhase.shown : IowaFeedbackPhase.waiting;
    final cap = switch (phase) {
      IowaFeedbackPhase.ready => 0,
      IowaFeedbackPhase.waiting => game.params.feedbackDelayMs,
      IowaFeedbackPhase.shown => iowaFeedbackMs,
    };
    final replay = IowaReplay(
      phase: phase,
      remainingMs: ((_due ?? gameNow()) - gameNow()).clamp(0, cap),
      usedLesson: LessonUsed.inRound,
    );
    unawaited(trail.save(replay.encode(game)).onError((Object _, StackTrace _) {}));
  }

  void _depart() {
    if (_leaving) return;
    _flushTrail();
    _leaving = true;
    _timer?.cancel();
  }

  void _arm(int ms, VoidCallback run) {
    _timer?.cancel();
    _due = gameNow() + ms;
    _flushTrail();
    _timer = gameTimeout(Duration(milliseconds: ms), () {
      if (mounted && !_leaving && _phase == IowaPhase.playing) run();
    });
  }

  void _pick(Deck d) {
    if (_phase != IowaPhase.playing || _leaving || _finishing || isGameHeld()) return;
    final g = _game!;
    if (g.pick(d) == null) return;
    if (g.params.feedbackDelayMs > 0) _answerFeedback.acceptedInput();
    setState(() {});
    _arm(g.params.feedbackDelayMs, _reveal);
  }

  void _reveal() {
    final g = _game!;
    setState(g.revealPending);
    final right = (g.pending?.net ?? 0) >= 0;
    unawaited(_answerFeedback.show(
      'answer', right ? 'answer' : null,
      right: right, haptic: !right || g.params.feedbackDelayMs == 0,
    ));
    _arm(iowaFeedbackMs, _closeFeedback);
  }

  void _closeFeedback() {
    final g = _game!;
    _due = null;
    setState(g.closeTrial);
    if (g.finished) {
      unawaited(_finish());
    } else {
      _flushTrail();
    }
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    final g = _game!;
    _timer?.cancel();
    // Прохождение засчитано фактом завершения: провалить тест нельзя.
    await _runs.win(score: g.bank < 0 ? 0 : g.bank, errors: g.result.disadvantageous);
    await _trail?.clear();
    if (!mounted || !identical(g, _game)) return;
    setState(() => _phase = IowaPhase.done);
  }

  /// 🔴 КАРТОЧКИ БЕЗ ОТВЕТА — И ЭТО НЕ ПРОПУСК. Верного хода на ОТДЕЛЬНОЙ пробе
  /// здесь нет: выигрывает стратегия. Подписать карточке «верно: так» значило бы
  /// соврать — человек сделает так и проиграет на следующем шаге.
  List<DemoTrial> _demoTrials() => [
        DemoTrial(text: '', rule: L.t('teachIowaTotal'),
          art: const SizedBox(width: 312, child: IowaDecks())),
        DemoTrial(text: '', rule: L.t('teachIowaSwitch'),
          art: const SizedBox(width: 312, child: IowaDecks())),
      ];

  @override
  Widget build(BuildContext context) {
    final g = _game;
    if (g == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final home = showPersonalGameHome(_phase == IowaPhase.ready);
    final shell = GameShell(
      attentionPlayfield: _phase == IowaPhase.playing,
      allowPause: !home,
      startAction: home ? GameStartAction(onTap: _start) : null,
      title: L.t('iowa'),
      onLesson: () => openDemoLesson(context, title: L.t('iowa'), trials: _demoTrials()),
      hud: [
        HudItem(label: L.t('hud_bank'), value: '${g.bank}', icon: Icons.account_balance_wallet_outlined),
        HudItem(label: L.t('hud_card'), value: '${g.round}/${g.trials}', icon: Icons.style_outlined),
        HudItem(label: L.t('hud_goodDecks'), value: '${g.result.advantageous}', icon: Icons.thumb_up_outlined),
        HudItem(label: L.t('hud_badDecks'), value: '${g.result.disadvantageous}', icon: Icons.thumb_down_outlined),
      ],
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: _Field(
        game: g,
        phase: _phase,
        setupLead: home ? AttentionHomeLead(
          route: '/games/iowa', state: widget.state, ladder: _runs,
          preview: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('${L.t('hud_bank')}: ${g.bank}',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            const IowaDecks(),
          ]),
          onPick: (level) => setState(() {
            _runs.selectForSetup(level);
            _reset();
          }),
        ) : null,
        height: h,
        onStart: _start,
        onAgain: () => setState(_reset),
        onPick: _pick,
      ),
        ),
    );
    return _trail == null ? shell : PopScope<void>(
      onPopInvokedWithResult: (popped, _) {
        if (popped) _depart();
      },
      child: shell,
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.game,
    required this.phase,
    required this.setupLead,
    required this.height,
    required this.onStart,
    required this.onAgain,
    required this.onPick,
  });

  final IowaGame game;
  final IowaPhase phase;
  final Widget? setupLead;

  /// Высота поля приходит числом от каркаса — доска не считается от окна.
  final double height;
  final VoidCallback onStart;
  final VoidCallback onAgain;
  final ValueChanged<Deck> onPick;

  @override
  Widget build(BuildContext context) {
    switch (phase) {
      case IowaPhase.ready:
        return SetupScroll(
          height: height,
          onStart: onStart,
          shellOwnsStart: setupLead != null,
          children: [
            ?setupLead,
            Text(L.t('iowa'), style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(L.t('iowaHint'), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              '${L.t('trialsLabel')}: ${game.trials}',
              key: const Key('iowa-trials'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        );
      case IowaPhase.done:
        final r = game.result;
        final details = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${L.t('hud_goodDecks')}: ${r.advantageous} · ${L.t('hud_badDecks')}: ${r.disadvantageous}',
            ),
            Text(
              '${L.t('trialsLabel')}: ${r.nTrials}',
              key: const Key('iowa-result-trials'),
            ),
          ],
        );
        return SizedBox(
          height: height,
          child: LevelResult.adapt(
            ReportOutcomeAdapter(
              title: '${L.t('hud_bank')}: ${r.finalBank}',
              titleKey: const Key('iowa-bank'),
              action: GameResultAction(
                label: L.t('start'),
                icon: Icons.replay,
                onTap: onAgain,
              ),
              details: details,
            ),
          ),
        );
      case IowaPhase.playing:
        final p = game.pending;
        final revealed = p != null && game.revealed;
        return SizedBox(
          height: height,
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('${L.t('hud_bank')}: ${game.bank}',
                      key: const Key('iowa-live-bank'),
                      style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 14),
                  IowaDecks(onPick: onPick),
                  // Место исхода остаётся пустым, пока идёт задержка.
                  SizedBox(
                    height: 72,
                    child: revealed
                        ? Column(
                            key: const Key('iowa-feedback'),
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('+${p.win}',
                                  key: const Key('iowa-win'),
                                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: Color(0xFF22C55E))),
                              if (p.loss != 0)
                                Text('${p.loss}',
                                    key: const Key('iowa-loss'),
                                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: Color(0xFFEF4444))),
                            ],
                          )
                        : const SizedBox.shrink(key: Key('iowa-waiting')),
                  ),
                ],
              ),
            ),
          ),
        );
    }
  }
}

class IowaDecks extends StatelessWidget {
  const IowaDecks({super.key, this.onPick});
  final void Function(Deck)? onPick;

  /// ⚠️ Буквы колод — НЕ текст интерфейса и переводу не подлежат: это имена
  /// колод из методики, и человек следит именно за буквой.
  static const _labels = {Deck.a: 'A', Deck.b: 'B', Deck.c: 'C', Deck.d: 'D'};

  @override
  Widget build(BuildContext context) {
    final pick = onPick;
    final colors = attentionControlColors(context);
    final tone = attentionControlTone(context);
    Widget deck(Deck d) {
      final button = SizedBox(
        height: pick == null ? 68 : 94,
        child: FilledButton(
          key: Key('${pick == null ? 'setup-' : ''}iowa-deck-${d.name}'),
          // In a round the model handles the lock, not the button.
          onPressed: pick == null ? null : () => pick(d),
          style: FilledButton.styleFrom(
            padding: EdgeInsets.zero,
            backgroundColor: Colors.transparent,
            foregroundColor: tone.ink,
            disabledBackgroundColor: Colors.transparent,
            disabledForegroundColor: tone.ink,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            fit: StackFit.expand,
            children: [
              Positioned.fill(
                left: 5,
                top: 6,
                child: Ink(
                  decoration: BoxDecoration(
                    color: Color.lerp(colors.cellAlt, colors.selected, .29),
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              Positioned.fill(
                right: 4,
                bottom: 6,
                child: Ink(
                  decoration: BoxDecoration(
                    color: tone.face,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Stack(
                      alignment: Alignment.bottomCenter,
                      fit: StackFit.expand,
                      children: [
                        const AttentionIllustration(asset: 'deck-backs'),
                        Align(
                          alignment: Alignment.bottomCenter,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: tone.face,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(_labels[d]!, style: const TextStyle(
                                    fontWeight: FontWeight.w800, fontSize: 17,
                                  )),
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
          ),
        ),
      );
      return pick == null ? button : TapLatency(where: 'Flutter/Iowa', child: button);
    }

    return Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Row(
          children: [
            for (final d in Deck.values)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: deck(d),
                ),
              ),
          ],
        ),
      );
  }
}
