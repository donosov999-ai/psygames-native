import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/attention_controls.dart';
import '../../shell/attention_presentation.dart';
import '../../shell/attention_game_flow.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../../shell/level_ladder.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail_checkpoint.dart';
import 'model.dart';
import 'solver.dart';
import 'trail_replay.dart';

/// ЭКРАН «РИСКНИ И СОХРАНИ» — развилка «Конфликт внимания», рядом с пробами
/// решений, но НЕ в их наборе (там выбор по скрытой обратной связи, здесь явный
/// кубик — план каталога). Движок MindLab, решение Дениса 30.09.2026 «добавляем
/// нативно, дорабатываем потом»; дальше экран ведёт «Внимание» (задача ddb5da3b).
///
/// Ход бота показывается бросок за броском: человек видит, чем бот рискует, и
/// учится на нём, а не получает готовый итог.
class RollAndBankScreen extends StatefulWidget {
  const RollAndBankScreen({
    super.key,
    required this.state,
    this.seed,
    this.botDelay = const Duration(milliseconds: 650),
  });

  final SharedState state;

  /// Зерно кубика для проб; без него — случайное.
  final int? seed;

  /// Пауза между бросками бота.
  final Duration botDelay;

  @override
  State<RollAndBankScreen> createState() => _RollAndBankScreenState();
}

class _RollAndBankScreenState extends State<RollAndBankScreen>
    with WidgetsBindingObserver {
  late final _answerFeedback = AnswerFeedback(
    widget.state,
    adapter: const InlineAnswerFeedbackAdapter(keepInputHold: true),
  );
  late final LevelLadder _ladder;
  late final math.Random _rnd;
  RollAndBank? _game;
  bool _loaded = false;
  bool _settled = false;
  bool _counted = false;
  int _levelNo = 1;
  GameTimer? _botTimer;
  int? _botDue;
  TrailCheckpoint? _trail;
  TrailRollDice? _trailDice;
  final _moves = <int>[];
  bool _leaving = false;
  bool _finishing = false;
  String _note = '';
  bool _burnt = false;
  int _startedMs = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _trail = TrailCheckpoint.current(widget.state, host: 'attention_trail');
    _rnd = math.Random(widget.seed);
    _ladder = LevelLadder(gameId: 'roll_and_bank', store: SharedLevelStore(widget.state),
        maxLevel: rollAndBankSteps,
        lastLevel: rollAndBankSteps);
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
    await _ladder.load();
    if (!mounted) return;
    setState(() {
      _loaded = true;
      if (!showPersonalGameHome(true)) _deal(restore: true);
    });
  }

  void _deal({bool restore = false}) {
    _botTimer?.cancel();
    _botDue = null;
    _finishing = false;
    LessonUsed.reset();
    _moves.clear();
    _levelNo = _ladder.level;
    final step = rollAndBankStep(_levelNo);
    RollAndBank newGame() => RollAndBank(
      goal: step.goal,
      botHold: step.botHold,
      headStart: step.headStart,
      policy: step.solved ? RollAndBankPolicy.ready(step.goal) : null,
      rnd: _rnd,
    );
    var game = newGame();
    final trail = _trail;
    RollAndBankReplay? saved;
    final raw = restore ? trail?.read() : null;
    if (raw != null) {
      saved = RollAndBankReplay.restore(
        raw, level: _levelNo, game: game, botDelayMs: widget.botDelay.inMilliseconds,
      );
      if (saved == null) game = newGame();
    }
    _game = game;
    _settled = false;
    _counted = false;
    // Таблица решения считается в изоляте, пока ходит человек: первый ход — его.
    if (step.solved && game.policy == null) {
      RollAndBankPolicy.warm(step.goal).then((p) => game.policy = p);
    }
    _startedMs = gameNow() - (saved?.elapsedMs ?? 0);
    if (trail != null) {
      // Reopening keeps the cursor; an explicit restart deals a fresh die
      // stream just like standalone play.
      _trailDice = TrailRollDice(
        saved?.diceState ?? widget.seed ?? _rnd.nextInt(0x7fffffff),
      );
    }
    if (saved != null) {
      _moves.addAll(saved.moves);
      if (saved.usedLesson) LessonUsed.mark();
    }
    _burnt = _moves.lastOrNull == 1;
    _note = L.t(_burnt
        ? (game.side == 0 ? 'rbBotBust' : 'rbBust')
        : (game.side == 0 ? 'rbYourTurn' : 'rbBotTurn'));
    if (game.side == 1) _botLater(ms: saved!.botRemainingMs);
    _flushTrail();
  }

  bool get _myTurn => !_leaving && _game != null && !_game!.over && _game!.side == 0;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _flushTrail();
  }

  void _flushTrail() {
    final trail = _trail;
    final game = _game;
    final dice = _trailDice;
    if (trail == null || game == null || dice == null ||
        game.over || _leaving || _finishing) {
      return;
    }
    final delay = widget.botDelay.inMilliseconds;
    final replay = RollAndBankReplay(
      moves: _moves, diceState: dice.state,
      elapsedMs: math.max(0, gameNow() - _startedMs),
      botRemainingMs: game.side == 0 ? null : ((_botDue ?? gameNow()) - gameNow()).clamp(0, delay),
      usedLesson: LessonUsed.inRound,
    );
    unawaited(trail.save(replay.encode(_levelNo)).onError((Object _, StackTrace _) {}));
  }

  void _depart() {
    if (_leaving) return;
    _flushTrail();
    _leaving = true;
    _botTimer?.cancel();
  }

  int _throw(RollAndBank game) {
    final value = game.roll(_trailDice?.next());
    if (_trail != null) _moves.add(value);
    return value;
  }

  Future<void> _roll() async {
    final g = _game;
    if (g == null || !_myTurn || isGameHeld()) return;
    final v = _throw(g);
    unawaited(_answerFeedback.show('answer', v == 1 ? null : 'answer', right: v != 1));
    setState(() {
      _burnt = v == 1;
      _note = v == 1 ? L.t('rbBust') : L.t('rbYourTurn');
    });
    if (g.over) return _finish();
    if (g.side == 1) _botLater();
    _flushTrail();
  }

  void _bank() {
    final g = _game;
    if (g == null || !_myTurn || isGameHeld() || g.unbanked(0) <= 0) return;
    unawaited(_answerFeedback.show('answer', 'answer'));
    setState(() {
      g.bank();
      if (_trail != null) _moves.add(0);
      _burnt = false;
      _note = L.t('rbBotTurn');
    });
    _botLater();
    _flushTrail();
  }

  void _botLater({int? ms}) {
    _botTimer?.cancel();
    final delay = ms ?? widget.botDelay.inMilliseconds;
    _botDue = gameNow() + delay;
    _botTimer = gameTimeout(Duration(milliseconds: delay), _botStep);
  }

  Future<void> _botStep() async {
    final g = _game;
    if (!mounted || _leaving || g == null || g.over || g.side != 1) return;
    // Бот по решению игры не ходит наугад, пока таблица не готова, — ждёт её.
    if (rollAndBankStep(_levelNo).solved && g.policy == null) {
      _botLater();
      _flushTrail();
      return;
    }
    if (g.botWantsToBank) {
      setState(() {
        g.bank();
        if (_trail != null) _moves.add(0);
        _burnt = false;
        _note = L.t('rbYourTurn');
      });
      _botDue = null;
      _flushTrail();
      return;
    }
    final v = _throw(g);
    unawaited(_answerFeedback.show('answer', v == 1 ? null : 'answer', right: v != 1));
    setState(() {
      _burnt = v == 1;
      _note = v == 1 ? L.t('rbBotBust') : L.t('rbBotTurn');
    });
    if (g.over) return _finish();
    if (g.side == 1) {
      _botLater();
    } else {
      _botDue = null;
    }
    _flushTrail();
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    final g = _game!;
    final details = <String, Object?>{
      'winner': g.winner == 0 ? 'player' : 'bot',
      'player_position': g.position[0],
      'bot_position': g.position[1],
      /*
       * УСЛОВИЕ УРОВНЯ — В САМУ ПАРТИЮ, как у всех проб раздела: трасса, бот и его
       * фора. Иначе победа на L3 и на L20 в статистике неразличимы.
       */
      'goal': g.goal,
      'bot_hold': g.botHold,
      // «solved» — бот по таблице решения (трасса 60, с L9); на трассе 30 решение и есть «не сохранять».
      'bot': g.policy != null ? 'solved' : (g.botHold == null ? 'never_banks' : 'threshold'),
      'head_start': g.headStart,
      'rolls': g.rolls,
      'busts': g.busts,
      'banks': g.banks,
      /*
       * МЕРА РИСКА — рядом с BART (задача ddb5da3b): по ХОДАМ, а не по броскам.
       * Сколько бросков до «сохранить» (только ходы, закрытые сохранением), какая доля
       * ходов сгорела и сколько несохранённого человек в среднем сохраняет — его порог.
       * Пустое плечо — null, а не 0: «ни разу не сохранял» не равно «сохранял сразу».
       */
      'turns': g.turns,
      'mean_rolls_to_bank': g.meanRollsToBank,
      'bust_rate': g.bustRate,
      'mean_bank_total': g.meanBankTotal,
    };
    final seconds = math.max(0, gameNow() - _startedMs) ~/ 1000;
    setState(() => _note = g.winner == 0 ? L.t('rbWin') : L.t('rbLose'));
    var counted = false;
    if (g.winner == 0) {
      counted = await _ladder.win(errors: g.busts, timeSeconds: seconds, score: g.position[0], details: details);
    } else {
      await _ladder.fail(errors: g.busts, timeSeconds: seconds, score: g.position[0], details: details);
    }
    await _trail?.clear();
    if (!mounted || !identical(g, _game)) return;
    setState(() {
      _settled = true;
      _counted = counted;
    });
  }

  void _next() => setState(_deal);

  void _retry() => setState(() {
    _ladder.selectForSetup(_levelNo);
    _deal();
  });

  /*
   * РАЗБОР — ПРИЁМ, А НЕ ПОДСКАЗКА «ОСТАНОВИСЬ ЗДЕСЬ»: считать ожидание броска против
   * риска, и смотреть на соперника. Доска на всех шагах — эта партия как есть.
   */
  Future<void> _openLesson() async {
    final g = _game;
    if (g == null) return;
    final steps = [
      LessonStep(payload: 0, techniqueKey: 'teachBankAverage', text: L.t('teachBankAverage')),
      // Второй шаг зависит от трассы: «сохранить» выгодно только на длинной (solver.dart);
      // в гонке до 30 решение игры — не сохранять, и разбор обязан говорить это честно.
      g.goal >= 50
          ? LessonStep(payload: 1, techniqueKey: 'teachBankRule', text: L.t('teachBankRule'))
          : LessonStep(payload: 1, techniqueKey: 'teachBankShort', text: L.t('teachBankShort')),
      LessonStep(payload: 2, techniqueKey: 'teachBankRace', text: L.t('teachBankRace')),
    ];
    LessonUsed.mark();
    _flushTrail();
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => LessonPlayerScreen(
        title: L.t('rollAndBank'),
        steps: steps,
        board: (context, side, shown) => SizedBox(
          width: side,
          height: side,
          child: _Board(game: g, burnt: false),
        ),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final g = _game;
    if (g == null) {
      if (!_loaded) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      final step = rollAndBankStep(_ladder.level);
      return GameShell(
        title: L.t('rollAndBank'),
        allowPause: false,
        startAction: GameStartAction(onTap: _next),
        field: (context, h) => SetupScroll(
          height: h,
          onStart: null,
          shellOwnsStart: true,
          children: [
            AttentionHomeLead(
              route: '/games/roll-and-bank',
              state: widget.state,
              ladder: _ladder,
              previewHeight: 208,
              preview: SizedBox.expand(
                child: _Board(
                  game: RollAndBank(
                    goal: step.goal,
                    headStart: step.headStart,
                    rnd: math.Random(1),
                  ),
                  burnt: false,
                  preview: true,
                ),
              ),
              onPick: (level) => setState(() => _ladder.selectForSetup(level)),
            ),
            Text(L.t('rollAndBankDesc'), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text('${L.t('rbGoal')}: ${step.goal}', key: const Key('rb-setup-goal')),
            if (step.headStart > 0) Text(L.f('rbHeadStart', {'n': '${step.headStart}'})),
          ],
        ),
      );
    }
    final shell = GameShell(
      attentionPlayfield: !g.over,
      title: L.t('rollAndBank'),
      onLesson: g.over ? null : _openLesson,
      hud: [
        HudItem(label: L.t('level'), value: '$_levelNo', icon: Icons.flag_outlined),
        HudItem(label: L.t('rbGoal'), value: '${g.goal}', icon: Icons.sports_score),
        HudItem(label: L.t('rbBusts'), value: '${g.busts}', icon: Icons.local_fire_department_outlined),
      ],
      // Do not show the next action before the result and personal stars are saved.
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: g.over
          ? SizedBox(
              height: h,
              child: !_settled ? const Center(child: CircularProgressIndicator()) : attentionRoundResult(
                passed: g.winner == 0,
                ladder: _ladder,
                played: _levelNo,
                counted: _counted,
                retry: _retry,
                playOn: _next,
                nextLevelKey: const Key('level-result-next'),
                score: _note,
                details: Text(
                  '${L.t('rbYou')}: ${g.position[0]}/${g.goal} · ${L.t('rbBot')}: ${g.position[1]}/${g.goal}',
                  key: const ValueKey('rb-final'),
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : Column(
        children: [
          Container(
            height: MediaQuery.textScalerOf(context).scale(20) * 2 + 12,
            alignment: Alignment.center,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Text(
              _note,
              key: const ValueKey('rb-note'),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: _burnt ? const Color(0xFFDC2626) : null,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
          Expanded(child: _Board(game: g, burnt: _burnt)),
        ],
      ),
        ),
      auxRow: AuxBar(children: [
        AuxAction(inPause: true, icon: Icons.refresh, label: L.t('restart'), onPressed: () => setState(_deal)),
      ]),
      toolbar: g.over
          // На итоге кнопки рисует общий LevelResult.
          ? const SizedBox.shrink()
          : AttentionActionRow(children: [
              AttentionAction(
                buttonKey: const ValueKey('rb-roll'),
                onPressed: _myTurn ? _roll : null,
                icon: Icons.casino_outlined,
                label: L.t('rbRoll'),
              ),
              AttentionAction(
                buttonKey: const ValueKey('rb-bank'),
                onPressed: _myTurn && g.unbanked(0) > 0 ? _bank : null,
                icon: Icons.savings_outlined,
                label: g.unbanked(0) > 0
                    ? '${L.t('rbBank')} +${g.unbanked(0)}'
                    : L.t('rbBank'),
              ),
            ]),
      pauseActions: [
        PauseAction(label: L.t('restart'), icon: Icons.refresh, onPressed: () => setState(_deal)),
      ],
    );
    return _trail == null ? shell : PopScope<void>(
      onPopInvokedWithResult: (popped, _) {
        if (popped) _depart();
      },
      child: shell,
    );
  }
}

/// Две дорожки (ты и бот) и кубик между ними.
class _Board extends StatelessWidget {
  const _Board({required this.game, required this.burnt, this.preview = false});

  final RollAndBank game;
  final bool burnt;
  final bool preview;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final die = math.min(96.0, math.max(56.0, c.maxHeight * 0.3));
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _Lane(
              label: L.t('rbYou'),
              pos: game.position[0],
              banked: game.banked[0],
              goal: game.goal,
              color: const Color(0xFF1E88E5),
              active: !game.over && game.side == 0,
            ),
            SizedBox(
              key: ValueKey(preview ? 'rb-setup-die' : 'rb-die'),
              width: die,
              height: die,
              child: preview
                  ? const AttentionIllustration(asset: 'ivory-die')
                  : CustomPaint(
                      painter: _DiePainter(
                        game.lastRoll, burnt, attentionControlTone(context).face,
                      ),
                    ),
            ),
            _Lane(
              label: L.t('rbBot'),
              /*
               * Фора видна на самой дорожке бота: без подписи человек увидел бы бота,
               * стоящего впереди с первого хода, и счёл бы это ошибкой игры.
               * ⚠️ ОТДЕЛЬНОЙ СТРОКОЙ, А НЕ В ЗАГОЛОВКЕ: «Bot · head start 28» рядом
               * с «28 / 30» и «(+12)» переполнял строку на 28 px уже на 375 px.
               */
              caption: game.headStart > 0 ? L.f('rbHeadStart', {'n': '${game.headStart}'}) : null,
              pos: game.position[1],
              banked: game.banked[1],
              goal: game.goal,
              color: const Color(0xFFFB8C00),
              active: !game.over && game.side == 1,
            ),
          ],
        ),
      );
    });
  }
}

/// Дорожка: сохранённое — сплошным, несохранённое — светлым, финиш — флажком.
class _Lane extends StatelessWidget {
  const _Lane({
    required this.label,
    this.caption,
    required this.pos,
    required this.banked,
    required this.goal,
    required this.color,
    required this.active,
  });

  final String label;

  /// Строка под заголовком дорожки (фора бота); `null` — нет строки.
  final String? caption;
  final int pos;
  final int banked;
  final int goal;
  final Color color;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(children: [
          if (active) Icon(Icons.play_arrow, size: 18, color: color),
          Text(label, style: TextStyle(fontWeight: active ? FontWeight.w800 : FontWeight.w500)),
          const Spacer(),
          Text('$pos / $goal', style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()])),
          if (pos > banked) Text('  (+${pos - banked})', style: TextStyle(color: color)),
        ]),
        if (caption != null)
          Text(caption!, style: TextStyle(fontSize: 12, color: color), maxLines: 1, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 4),
        LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth;
          return SizedBox(
            height: 22,
            child: Stack(children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: w * pos / goal,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: w * banked / goal,
                child: DecoratedBox(
                  decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(11)),
                ),
              ),
              const Positioned(right: 2, top: 1, child: Icon(Icons.flag, size: 18)),
            ]),
          );
        }),
      ],
    );
  }
}

/// Грань кубика: точки как на настоящем; единица — красным, она сжигает.
class _DiePainter extends CustomPainter {
  const _DiePainter(this.value, this.burnt, this.rim);
  final int? value;
  final bool burnt;
  final Color rim;

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);
    final face = Rect.fromLTWH(s * .025, s * .025, s * .95, s * .91);
    final radius = Radius.circular(s * .18);
    final rect = RRect.fromRectAndRadius(face, radius);
    final edge = burnt ? const Color(0xFFB63438) : rim;
    canvas.drawRRect(rect.shift(Offset(0, s * .045)), Paint()..color = edge);
    canvas.drawRRect(
      rect,
      Paint()..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Colors.white, burnt ? const Color(0xFFFEE2E2) : const Color(0xFFDCEAF2)],
      ).createShader(face),
    );
    canvas.drawRRect(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.04
          ..color = edge);
    final v = value;
    if (v == null) {
      // No pips until a real roll. A dash is a state, not a made-up face.
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(s * .36, s * .455, s * .28, s * .05), radius),
        Paint()..color = const Color(0xFF547386),
      );
      return;
    }
    final pip = Paint()..color = v == 1 ? const Color(0xFFDC2626) : Colors.black87;
    final r = s * 0.09;
    final a = s * 0.27, m = s * 0.5, b = s * 0.73;
    const layout = {
      1: [(1, 1)],
      2: [(0, 0), (2, 2)],
      3: [(0, 0), (1, 1), (2, 2)],
      4: [(0, 0), (2, 0), (0, 2), (2, 2)],
      5: [(0, 0), (2, 0), (1, 1), (0, 2), (2, 2)],
      6: [(0, 0), (2, 0), (0, 1), (2, 1), (0, 2), (2, 2)],
    };
    final xs = [a, m, b];
    for (final (x, y) in layout[v]!) {
      canvas.drawCircle(Offset(xs[x], xs[y]), r, pip);
    }
  }

  @override
  bool shouldRepaint(_DiePainter old) =>
      old.value != value || old.burnt != burnt || old.rim != rim;
}
