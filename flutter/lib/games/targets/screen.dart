/// «Мишени» в разделе «Объём памяти».
///
/// 🔴 ЛЕСТНИЦА ЗДЕСЬ ИДЁТ ВНУТРИ ПАРТИИ. Каждые десять раундов уровень растёт
/// прямо по ходу игры, и достигнутое сохраняется сразу (`pick`), а не в конце:
/// партия кончается потерей жизней, и ждать конца значило бы терять ступень,
/// которую человек уже взял.
///
/// ⚠️ ОТЛИЧИЕ ОТ ВЕБ-ВЕРСИИ, НАМЕРЕННОЕ И ОБЩЕЕ ДЛЯ ВСЕХ ПЕРЕНЕСЁННЫХ ИГР:
/// конец партии идёт через `win`/`fail` каркаса, и три провала подряд опускают
/// текущий уровень на один. В веб-версии уровень только рос. Правило каркаса
/// (см. `LevelLadder`) одно на тридцать шесть экранов, и расходиться с ним ради
/// одной игры дороже, чем принять его здесь.
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/ability_wallet.dart';
import '../../shell/answer_feedback.dart';
import '../../shell/attention_game_flow.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_clock.dart';
import '../../shell/preset_cap.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/resume_store.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/reaction_answer.dart';
import '../../shell/tap_latency.dart' show measureStimulusFrame;
import '../span_hub/trail_seed.dart';
import 'model.dart';

export 'model.dart' show targetsFeedbackMs, targetsGapMs, targetsFirstGapMs;

enum TargetsPhase { ready, playing, settling, checkpoint, done }

/// Партия начинается сама: касания в нативный слой панель симулятора не доставляет.
///   flutter run --dart-define=AUTOSTART=true
const bool targetsAutostart = bool.fromEnvironment('AUTOSTART');

class TargetsScreen extends StatefulWidget {
  const TargetsScreen({super.key, required this.state, this.mode = TargetsMode.field, this.clock, this.rnd});

  final SharedState state;

  /// «Поле» — совпадение внутри раунда, «Джокер» — с кругом прошлого раунда.
  final TargetsMode mode;
  final int Function()? clock;

  /// Розыгрыши партии. Не задан — настоящие.
  ///
  /// ⚠️ Нужен ПРОБАМ: на неспящем Random партия иногда доживала до перехода
  /// уровня, а иногда нет, и одна и та же проба то краснела, то зеленела. Плавающая
  /// проба не сторожит ничего — мутация на ней с равным успехом «краснеет».
  final Random? rnd;

  @override
  State<TargetsScreen> createState() => _TargetsScreenState();
}

class _TargetsScreenState extends State<TargetsScreen> with WidgetsBindingObserver {
  late final _answerFeedback = AnswerFeedback(
    widget.state, adapter: const InlineAnswerFeedbackAdapter(),
  );
  late LevelLadder _ladder;
  TargetsGame? _game;
  TargetsPhase _phase = TargetsPhase.ready;
  TargetsOutcome? _flash;
  GameTimer? _timer;
  String? _prevCircle;
  int? _prevSymbol;
  int _startedAt = 0;
  int _completedLevel = 0;
  int _levelErrorsAtStart = 0;
  int? _checkpointStartedAt;
  bool _counted = false;

  /// Вторая жизнь из кошелька: одна на партию, лестницу не двигает (c66573de).
  late final _wallet = AbilityWallet(widget.state);
  bool _lifeSpent = false;
  bool _deathOffer = false;
  bool _spending = false;
  int _offeredAt = 0;
  bool _trailLeaving = false;
  int? _trailWaitDue;
  bool _trailFeedback = false;
  late final int? _trailSeed = spanTrailSeed();
  late final _profile = widget.state.activeProfile;
  late final ResumeStore? _trailResume = _trailSeed == null ? null : ResumeStore(
    widget.state,
    'span_grid_${GamePreset.str('spanTrailTask').replaceAll('/', '_')}',
    1,
  );
  final _trailResponses = <int?>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ladder = LevelLadder(gameId: 'targets', store: SharedLevelStore(widget.state), maxLevel: targetsMaxLevel);
    _boot();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _flushTrail();
    _timer?.cancel();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    await _ladder.load();
    if (!mounted) return;
    setState(_reset);
    // Шаг зарядки начинается сам — перенос веб-`useAutostartWhenReady` (отчёт Дениса 01.10.2026).
    if (targetsAutostart || GamePreset.autostart) {
      if (!_restoreTrail()) _start();
    }
  }

  int _now() => widget.clock?.call() ?? gameNow();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _flushTrail();
  }

  void _flushTrail() {
    final store = _trailResume;
    final game = _game;
    if (_trailLeaving || store == null || game == null || _phase != TargetsPhase.playing ||
        widget.state.activeProfile != _profile || game.over ||
        (!game.live && _trailWaitDue == null)) {
      return;
    }
    unawaited(store.save({
      'responses': [..._trailResponses],
      'elapsedMs': max(0, _now() - _startedAt),
      if (game.live) 'stimulusMs': game.stimulusElapsedMs,
      if (!game.live)
        if (_trailWaitDue case final int due) ...{
          'remainingMs': max(0, due - _now()),
          'feedback': _trailFeedback,
        },
      'lesson': LessonUsed.inRound,
    }).onError((Object _, StackTrace _) {}));
  }

  void _leaveTrail() {
    if (_trailResume == null || _trailLeaving) return;
    _flushTrail();
    _trailLeaving = true;
    // Navigator disposes the screen after its exit animation, not at pop.
    // The disappearing board must not spend any more of the player's time.
    _timer?.cancel();
  }

  bool _restoreTrail() {
    final saved = _trailResume?.peek();
    final g = _game!;
    if (saved == null) return false;
    try {
      final responses = (saved['responses'] as List).cast<int?>().toList();
      final elapsed = saved['elapsedMs'] as int;
      final active = saved['stimulusMs'] as int?;
      final remaining = saved['remainingMs'] as int?;
      final pendingFeedback = saved['feedback'] == true;
      final waitLimit = pendingFeedback ? targetsFeedbackMs
          : responses.isEmpty ? targetsFirstGapMs : targetsGapMs;
      if (elapsed < 0 || (active != null && (active < 0 || active > g.params.delayMs)) ||
          (remaining != null && (remaining < 0 || remaining > waitLimit || active != null)) ||
          (pendingFeedback && remaining == null)) {
        throw const FormatException('Invalid Targets trail clock');
      }
      final result = g.restoreTrailResponses(responses, feedbackPending: pendingFeedback);
      if (pendingFeedback && (result == null || result == TargetsOutcome.correctReject)) {
        throw const FormatException('Invalid Targets trail feedback');
      }
      _trailResponses.addAll(responses);
      if (saved['lesson'] == true) LessonUsed.mark();
      _startedAt = _now() - elapsed;
      setState(() => _phase = TargetsPhase.playing);
      if (pendingFeedback) {
        _presentFeedback(result!, remaining!, resume: true);
      } else if (active == null) {
        _waitForRound(remaining ?? targetsGapMs);
      } else {
        _showRound(elapsedMs: active);
      }
      return true;
    } on FormatException {
      setState(_reset);
      return false;
    } on TypeError {
      setState(_reset);
      return false;
    }
  }

  /// Режим из адреса — как веб (`str('mode', 'field')`); неизвестное имя — режим экрана; потом —
  /// выбор на настройке.
  late TargetsMode _mode = TargetsMode.values.asNameMap()[GamePreset.str('mode')] ?? widget.mode;

  /// Выбор режима — только до начала партии.
  void _pickMode(TargetsMode m) {
    if (_phase != TargetsPhase.ready || m == _mode) return;
    setState(() {
      _mode = m;
      _reset();
    });
  }

  /// Стартовый уровень. Шаг зарядки — уровень из шага, но не выше освоенного больше чем на
  /// ступень (веб `capPresetByLevel({ want: num('level', 1), atLevel: lvl.level })`); до
  /// 08.10.2026 натив брал личный уровень и тут (сторож параметров, 9137fda8).
  int _startLevel() {
    final level = GamePreset.isPreset
        ? capPresetByLevel(want: GamePreset.num('level', 1), atLevel: _ladder.level)
        : _ladder.level;
    return GamePreset.isWarmup ? min(level, targetsLegacyMaxLevel) : level;
  }

  void _reset() {
    _timer?.cancel();
    _trailWaitDue = null;
    _trailFeedback = false;
    final seed = _trailSeed;
    _game = TargetsGame(
      startLevel: _startLevel(),
      mode: _mode,
      singleLevel: seed != null,
      rnd: seed == null ? widget.rnd : Random(seed),
      nowMs: _now,
      maxLevel: GamePreset.isWarmup ? targetsLegacyMaxLevel : targetsMaxLevel,
    );
    _trailResponses.clear();
    _phase = TargetsPhase.ready;
    _flash = null;
    _prevCircle = null;
    _prevSymbol = null;
    _levelErrorsAtStart = 0;
    _counted = false;
    _checkpointStartedAt = null;
    _lifeSpent = false;
    _deathOffer = false;
  }

  void _start() {
    _startedAt = _now();
    setState(() {
      _phase = TargetsPhase.playing;
      _flash = null;
    });
    _waitForRound(targetsFirstGapMs);
  }

  void _waitForRound(int delay) {
    _trailWaitDue = _now() + delay;
    _trailFeedback = false;
    _timer = gameTimeout(Duration(milliseconds: delay), () => _showRound());
    _flushTrail();
  }

  void _showRound({int elapsedMs = 0}) {
    if (!mounted || _phase != TargetsPhase.playing || _trailLeaving) return;
    _trailWaitDue = null;
    final g = _game!;
    // Цвет круга ПРОШЛОГО раунда показывается в «Джокере» — он и есть то, что
    // надо удержать. Снимаем его ДО нового раунда, иначе подсказка показывала бы
    // текущий круг, и удерживать стало бы нечего.
    _prevCircle = g.current?.circle;
    _prevSymbol = g.current?.circleSymbol;
    if (!g.nextRound(elapsedMs: elapsedMs)) {
      _finish();
      return;
    }
    setState(() {});
    // Замер: отметка показа уже поставлена в nextRound(), меряем до кадра.
    measureStimulusFrame('Flutter/Targets');
    _timer = gameTimeout(Duration(milliseconds: g.params.delayMs - elapsedMs), () {
      if (!mounted || _phase != TargetsPhase.playing) return;
      _after(g.timeout());
    });
    _flushTrail();
  }

  void _tap() {
    if (_phase != TargetsPhase.playing || _trailLeaving || isGameHeld()) return;
    final game = _game!;
    final elapsed = game.stimulusElapsedMs;
    _after(game.tap(elapsedMs: _trailSeed == null ? null : elapsed), responseMs: elapsed);
  }

  void _after(TargetsOutcome? outcome, {int? responseMs}) {
    if (outcome == null) return;
    _timer?.cancel();
    final g = _game!;
    if (g.over) {
      _outOfLives();
      return;
    }
    if (_trailSeed != null) {
      _trailResponses.add(responseMs);
    }
    // Верное торможение отклика не получает: человек ничего не делал, и зелёная
    // галочка за бездействие обесценила бы её на попаданиях.
    if (outcome == TargetsOutcome.correctReject) {
      // 🔴 И ЗДЕСЬ ТОЖЕ СОХРАНЯЕМ СТУПЕНЬ. Раньше стояло `setState(g.advance)` —
      // возврат отбрасывался, и когда десятым раундом уровня оказывалось верное
      // торможение (а это половина раундов), взятая ступень не записывалась
      // вовсе. Дефект нашёлся только потому, что проба плавала на неспящем
      // Random: при одних раскладах десятый раунд был мишенью, при других нет.
      unawaited(_completeRound());
      return;
    }
    // Верное торможение (выше) отклика не получает — за бездействие ни галочки, ни толчка.
    _presentFeedback(outcome, targetsFeedbackMs);
  }

  void _presentFeedback(TargetsOutcome outcome, int delay, {bool resume = false}) {
    final right = outcome == TargetsOutcome.hit;
    final correct = right ? 'answer' : null;
    if (resume) {
      unawaited(_answerFeedback.resumeVisual(
        'answer', correct, Duration(milliseconds: delay), right: right,
      ));
    } else {
      unawaited(_answerFeedback.show('answer', correct, right: right));
    }
    setState(() => _flash = outcome);
    _trailWaitDue = _now() + delay;
    _trailFeedback = true;
    _timer = gameTimeout(Duration(milliseconds: delay), () {
      if (!mounted || _trailLeaving) return;
      _trailWaitDue = null;
      _flash = null;
      unawaited(_completeRound());
    });
    _flushTrail();
  }

  /// Жизни кончились. Штука в кошельке есть и в этой партии её не тратили — партия замирает
  /// и спрашивает; иначе конец. Автосписания нет, как в вебе (`onOutOfLives`). В тропе не
  /// предлагаем: её начатая партия восстанавливается по ответам и о покупке не знает.
  void _outOfLives() {
    if (!_lifeSpent && _trailSeed == null && _wallet.count(AbilityWallet.secondLife) > 0) {
      _offeredAt = _now();
      setState(() => _deathOffer = true);
      return;
    }
    _finish();
  }

  Future<void> _takeLife() async {
    if (_spending || _lifeSpent || !_deathOffer) return;
    final g = _game!;
    setState(() => _spending = true);
    final ok = await _wallet.spend(AbilityWallet.secondLife);
    if (!mounted || !identical(g, _game)) return;
    setState(() {
      _spending = false;
      if (!ok) return;
      _lifeSpent = true;
      _deathOffer = false;
      g.revive();
      // Раздумье над предложением временем партии не считается.
      _startedAt += _now() - _offeredAt;
    });
    if (ok) unawaited(_completeRound());
  }

  void _declineLife() {
    if (!_deathOffer || _spending) return;
    setState(() => _deathOffer = false);
    _finish();
  }

  /// A stage in this endurance run is part of the same game. Pause at a
  /// certified unlock, then resume the same model with its score and lives.
  Future<void> _completeRound() async {
    final g = _game!;
    final played = g.level;
    final stageErrors = g.errors - _levelErrorsAtStart;
    final advanced = g.advance();
    if (g.over) {
      await _finish();
      return;
    }
    if (advanced) {
      _levelErrorsAtStart = g.errors;
      if (_lifeSpent) {
        // Купленная жизнь лестницу не двигает: ступень остаётся заработанной.
      } else if (GamePreset.progressive) {
        await _ladder.pick(g.level);
      } else if (!GamePreset.isWarmup && !GamePreset.isTransit &&
          !LessonUsed.inRound && _ladder.level == played) {
        setState(() => _phase = TargetsPhase.settling);
        final counted = await _ladder.win(errors: stageErrors, report: false);
        if (!mounted || !identical(g, _game)) return;
        if (counted && _ladder.lastUnlock?.from == played) {
          setState(() {
            _completedLevel = played;
            _checkpointStartedAt = _now();
            _counted = counted;
            _phase = TargetsPhase.checkpoint;
          });
          return;
        }
        // A replay can reach other previously opened stages without changing
        // personal progress; sync the in-memory selection for that next stage.
        _ladder.selectForSetup(g.level);
      }
    }
    if (mounted && identical(g, _game)) _resumeRun();
  }

  void _resumeRun() {
    if (_checkpointStartedAt case final start?) {
      _startedAt += _now() - start;
      _checkpointStartedAt = null;
    }
    setState(() => _phase = TargetsPhase.playing);
    _waitForRound(targetsGapMs);
  }

  Future<void> _finish() async {
    final g = _game!;
    if (_phase == TargetsPhase.settling || _phase == TargetsPhase.done) return;
    _timer?.cancel();
    setState(() => _phase = TargetsPhase.settling);
    if (_trailResume case final store? when widget.state.activeProfile == _profile) {
      await store.clear().onError((Object _, StackTrace _) {});
    }
    final seconds = ((_now() - _startedAt) / 1000).round();
    final details = _lifeSpent ? const <String, Object?>{'second_life': true} : null;
    // В своём режиме это финиш всей сессии, в тропе — одной заданной ступени.
    var counted = false;
    if (g.lives > 0) {
      counted = await _ladder.win(
        score: g.score, timeSeconds: seconds, errors: g.errors, mode: _mode.name,
        stars: LevelLadder.starsForErrors(g.errors - _levelErrorsAtStart),
        details: details, advance: !_lifeSpent,
      );
    } else {
      await _ladder.fail(
        score: g.score, timeSeconds: seconds, errors: g.errors, mode: _mode.name,
        details: details, advance: !_lifeSpent,
      );
    }
    if (!mounted || !identical(g, _game)) return;
    setState(() {
      _counted = counted;
      _phase = TargetsPhase.done;
    });
  }

  /// Примеры разбора: раунд С совпадением и БЕЗ него. Сличать надо цвет круга с
  /// квадратами — этим «Мишени» и отличаются от простого «жми на зелёное».
  List<DemoTrial> _demoTrials() {
    final rule = L.t('targetsDesc');
    const a = '#22C55E', b = '#3B82F6', c = '#EF4444';
    return [
      DemoTrial(
        text: '',
        art: const TargetsRow(
          round: TargetsRound(circle: a, squares: [b, a, c], isTarget: true),
        ),
        answer: L.t('demoPress'),
        rule: rule,
      ),
      DemoTrial(
        text: '',
        art: const TargetsRow(
          round: TargetsRound(circle: a, squares: [b, c, b], isTarget: false),
        ),
        answer: L.t('demoHold'),
        rule: rule,
      ),
    ];
  }

  Widget _setupField(TargetsGame game) {
    final previous = game.mode == TargetsMode.joker ? (game.params.isGrid ? targetGridColors.first : targetColors.first) : null;
    final round = buildRoundColors(
      numSquares: game.params.numSquares,
      mode: game.mode,
      wantTarget: true,
      prevColor: previous,
      prevSymbol: previous != null && game.params.isGrid ? 1 : null,
      gridMode: game.params.isGrid,
      rnd: Random(5371 + game.level).nextDouble,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (game.params.isGrid)
          SizedBox.square(dimension: 96, child: TargetsGrid(round: round, keyPrefix: 'setup-'))
        else
          FittedBox(fit: BoxFit.scaleDown, child: TargetsRow(round: round, keyPrefix: 'setup-')),
        if (previous != null) ...[
          const SizedBox(height: 8),
          _PreviousCircle(color: previous, symbol: game.params.isGrid ? 1 : null, preview: true),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = _game;
    if (g == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final home = showPersonalGameHome(_phase == TargetsPhase.ready);
    void retry() {
      setState(() {
        _ladder.selectForSetup(g.level);
        _reset();
      });
      _start();
    }
    return PopScope<void>(
      onPopInvokedWithResult: (popped, _) {
        if (popped) _leaveTrail();
      },
      child: GameShell(
      allowPause: !home,
      startAction: home ? GameStartAction(onTap: _start) : null,
      title: L.t('targets'),
      hud: [
        HudItem(label: L.t('level'), value: '${g.level}', icon: Icons.flag_outlined),
        HudItem(label: L.t('score'), value: '${g.score}', icon: Icons.star_outline),
        HudItem(label: L.t('label_lives'), value: '${g.lives}', icon: Icons.favorite_outline),
      ],
      onLesson: () => openDemoLesson(context, title: L.t('targets'), trials: _demoTrials()),
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: _Field(
        game: g,
        mode: _mode,
        phase: _phase,
        flash: _flash,
        prevCircle: g.params.isGrid && _prevSymbol == null ? null : _prevCircle,
        prevSymbol: _prevSymbol,
        completedLevel: _completedLevel,
        counted: _counted,
        lifeSpent: _lifeSpent,
        ladder: _ladder,
        setupLead: home ? AttentionHomeLead(
          route: '/games/targets', state: widget.state, ladder: _ladder,
          preview: _setupField(g),
          onPick: (level) => setState(() {
            _ladder.selectForSetup(level);
            _reset();
          }),
        ) : null,
        height: h,
        onStart: _start,
        onAgain: retry,
        onContinue: _resumeRun,
        onMode: _pickMode,
      ),
        ),
      toolbar: _phase != TargetsPhase.playing
          ? null
          : _deathOffer
              ? SecondLifeOffer(
                  left: _wallet.count(AbilityWallet.secondLife),
                  onTake: _spending ? null : _takeLife,
                  onDecline: _declineLife,
                )
              : _TargetButton(onTap: _tap),
      ),
    );
  }
}

Color _hex(String hex) => Color(int.parse(hex.substring(1), radix: 16) | 0xFF000000);

/// Ряд раунда: круг и квадраты. Вынесен из поля, чтобы разбор показывал ровно ту
/// же картинку, а не «похожую»: цель здесь — СОВПАДЕНИЕ цвета круга с одним из
/// квадратов, и своя раскладка в разборе легко перестала бы это показывать.
class TargetsRow extends StatelessWidget {
  const TargetsRow({super.key, required this.round, this.keyPrefix = ''});

  final TargetsRound round;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) => Wrap(
        alignment: WrapAlignment.center,
        spacing: 12,
        runSpacing: 12,
        children: [
          TargetsShape(color: round.circle, round: true, id: '${keyPrefix}circle', dy: 0),
          for (var i = 0; i < round.squares.length; i += 1)
            TargetsShape(color: round.squares[i], round: false, id: '$keyPrefix$i', dy: 0),
        ],
      );
}

Color _labelColor(String color) => _hex(color).computeLuminance() > .35 ? Colors.black : Colors.white;

/// Игровые элементы не нажимаются: сетка масштабируется под оставшееся поле.
class TargetsGrid extends StatelessWidget {
  const TargetsGrid({super.key, required this.round, this.keyPrefix = '', this.highlighted = const {}});
  final TargetsRound round;
  final String keyPrefix;
  final Set<int> highlighted;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
    final count = round.squares.length + 1;
    final side = sqrt(count).ceil();
    final available = min(box.maxWidth, box.maxHeight);
    final cell = max(0.0, (available - (side - 1) * 2) / side);
    return Center(child: SizedBox.square(
      dimension: available,
      child: GridView.count(
        key: Key('${keyPrefix}targets-grid-$side'),
        padding: EdgeInsets.zero,
        crossAxisCount: side, crossAxisSpacing: 2, mainAxisSpacing: 2,
        physics: const NeverScrollableScrollPhysics(),
        children: [for (var pos = 0; pos < count; pos++)
          _shape(context, pos, cell),
        ],
      ),
    ));
  });

  Widget _shape(BuildContext context, int position, double size) {
    final circle = position == round.circleIndex;
    final index = position < round.circleIndex ? position : position - 1;
    final shape = TargetsShape(
      color: circle ? round.circle : round.squares[index],
      round: circle,
      id: circle ? '${keyPrefix}circle' : '$keyPrefix$index',
      dy: 0,
      size: size,
      symbol: circle ? round.circleSymbol : round.squareSymbols[index],
    );
    if (!highlighted.contains(position)) return shape;
    final roles = GameColors.of(context);
    return Container(
      key: ValueKey('targets-match-$position'),
      foregroundDecoration: BoxDecoration(
        border: Border.all(color: roles.onStrong, width: 2),
        borderRadius: BorderRadius.circular(size / 5),
      ),
      child: shape,
    );
  }
}

class _PreviousCircle extends StatelessWidget {
  const _PreviousCircle({required this.color, this.symbol, this.preview = false, this.highlighted = false});

  final String color;
  final int? symbol;
  final bool preview;
  final bool highlighted;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Flexible(child: Text(L.t('label_prev_circle'), style: Theme.of(context).textTheme.bodySmall)),
      const SizedBox(width: 8),
      Container(
        key: Key(preview ? 'targets-setup-prev-circle' : 'targets-prev-circle'),
        width: symbol == null ? 18 : 24,
        height: symbol == null ? 18 : 24,
        decoration: BoxDecoration(color: _hex(color), shape: BoxShape.circle,
          border: highlighted ? Border.all(color: GameColors.of(context).onStrong, width: 2) : null),
        child: symbol == null ? null : Center(child: FittedBox(child: Text('$symbol', style: TextStyle(fontWeight: FontWeight.bold, color: _labelColor(color))))),
      ),
    ],
  );
}

class _Field extends StatelessWidget {
  const _Field({
    required this.game,
    required this.mode,
    required this.phase,
    required this.flash,
    required this.prevCircle,
    required this.prevSymbol,
    required this.completedLevel,
    required this.counted,
    required this.lifeSpent,
    required this.ladder,
    required this.setupLead,
    required this.height,
    required this.onStart,
    required this.onAgain,
    required this.onContinue,
    required this.onMode,
  });

  final TargetsGame game;
  final TargetsMode mode;
  final TargetsPhase phase;
  final TargetsOutcome? flash;
  final String? prevCircle;
  final int? prevSymbol;
  final int completedLevel;
  final bool counted;
  final bool lifeSpent;
  final LevelLadder ladder;
  final Widget? setupLead;

  /// Высота поля приходит числом от каркаса — доска не считается от окна.
  final double height;
  final VoidCallback onStart;
  final VoidCallback onAgain;
  final VoidCallback onContinue;
  final ValueChanged<TargetsMode> onMode;

  @override
  Widget build(BuildContext context) {
    switch (phase) {
      case TargetsPhase.ready:
        return SetupScroll(
          height: height,
          onStart: onStart,
          shellOwnsStart: setupLead != null,
          children: [
            ?setupLead,
            Text('${L.t('level')} ${game.level}', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(L.t('targetsDesc'), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            // Режим — выбором, как у веба («Поле / Джокер»).
            SetupChoice<TargetsMode>(
              label: L.t('mode'),
              options: [
                (TargetsMode.field, L.t('field'), 'targets-mode-field'),
                (TargetsMode.joker, L.t('joker'), 'targets-mode-joker'),
              ],
              value: mode,
              onPick: onMode,
            ),
            const SizedBox(height: 4),
            // Правило ВЫБРАННОГО режима. Общая строка «реакция на цветные объекты» не говорит,
            // когда жать, — «Мишени» читали как «непонятно, что делать» (отзыв 4ae9b5d4).
            Text(_ruleOf(mode, game.params.isGrid), key: const Key('targets-rule-setup'), textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall),
          ],
        );
      case TargetsPhase.settling:
        return SizedBox(height: height, child: const Center(child: CircularProgressIndicator()));
      case TargetsPhase.checkpoint:
      case TargetsPhase.done:
        final checkpoint = phase == TargetsPhase.checkpoint;
        final details = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${L.t('score')}: ${game.score}'),
            Text(
              game.meanRtMs == null
                  ? '${L.t('meanReaction')}: —'
                  : '${L.t('meanReaction')}: ${game.meanRtMs} ${L.t('msShort')}',
            ),
            if (lifeSpent) Text(L.t('sudokuSecondLifeUsed'), key: const Key('targets-life-used')),
          ],
        );
        return SizedBox(
          height: height,
          child: attentionRoundResult(
              ladder: ladder,
              passed: checkpoint || game.lives > 0,
              played: checkpoint ? completedLevel : game.level,
              counted: counted,
              titleKey: const Key('targets-verdict'),
              nextLevelKey: const Key('level-next'),
              retry: onAgain,
              playOn: checkpoint ? onContinue : onAgain,
              details: details,
          ),
        );
      case TargetsPhase.playing:
        final r = game.current;
        final hit = flash == TargetsOutcome.hit;
        return SizedBox(
          height: height,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                height: game.params.isGrid ? 68 : 32,
                child: switch (flash) {
                  TargetsOutcome.hit => const InlineAnswerCue(right: true, key: Key('targets-hit')),
                  TargetsOutcome.commission => const InlineAnswerCue(right: false, key: Key('targets-wrong')),
                  TargetsOutcome.omission => const InlineAnswerCue(right: false, missed: true, key: Key('targets-miss')),
                  _ => const SizedBox.shrink(),
                },
              ),
              const SizedBox(height: 12),
              if (r != null && game.params.isGrid)
                Flexible(child: TargetsGrid(
                  round: r,
                  highlighted: hit
                      ? r.matchingPositions(mode, previousColor: prevCircle, previousSymbol: prevSymbol)
                      : const {},
                ))
              else if (r != null)
                // Высота ряда с запасом на разброс (±26 px): без него фигуры
                // верхних уровней вылезали бы за поле и резались.
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    TargetsShape(color: r.circle, round: true, id: 'circle', dy: r.dy.isEmpty ? 0 : r.dy[0]),
                    for (var i = 0; i < r.squares.length; i++)
                      TargetsShape(color: r.squares[i], round: false, id: '$i', dy: r.dy.length > i + 1 ? r.dy[i + 1] : 0),
                  ],
                ),
              const SizedBox(height: 16),
              // Подсказка «Джокера»: круг ПРОШЛОГО раунда. В «Поле» её нет —
              // там сличать надо внутри раунда, и память не при чём.
              SizedBox(
                height: 28,
                child: mode == TargetsMode.joker && prevCircle != null
                    ? _PreviousCircle(color: prevCircle!, symbol: prevSymbol, highlighted: hit)
                    : const SizedBox.shrink(),
              ),
              // Правило не пропадает, пока идёт партия: на уровне 1 человек видит три фигуры и
              // кнопку, и без строки «жми, когда…» нечего сличать. В вебе она стояла под полем.
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(_ruleOf(mode, game.params.isGrid), key: const Key('targets-rule-play'), textAlign: TextAlign.center,
                    maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall),
              ),
            ],
          ),
        );
    }
  }
}

/// Правило режима — те же ключи словаря, что у веба (`hint_targets_field` / `hint_targets_joker`).
/// ⚠️ Каждый ключ — своим `L.t`: ключ внутри тернарника выгрузчик словаря не видит.
String _ruleOf(TargetsMode mode, bool grid) {
  if (grid && mode == TargetsMode.joker) return L.t('targetsGridJokerHint');
  if (grid) return L.t('targetsGridFieldHint');
  if (mode == TargetsMode.joker) return L.t('hint_targets_joker');
  return L.t('hint_targets_field');
}

class TargetsShape extends StatelessWidget {
  const TargetsShape({super.key, required this.color, required this.round, required this.id, required this.dy, this.size = 56, this.symbol});
  final String color;
  final bool round;
  final String id;
  final double size;
  final int? symbol;

  /// Смещение по вертикали — третья ось сложности.
  ///
  /// ⚠️ Именно СДВИГ, а не отступ: отступ подвинул бы соседей и менял бы заодно
  /// расстояние между фигурами, то есть вторую ось разом.
  final int dy;

  @override
  Widget build(BuildContext context) => Transform.translate(
        offset: Offset(0, dy.toDouble()),
        child: Container(
          key: Key('targets-shape-$id-$color'),
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: _hex(color),
            shape: round ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: round ? null : BorderRadius.circular(min(8, size / 7)),
          ),
          child: symbol == null ? null : Center(child: FittedBox(child: Text('$symbol',
            key: Key('targets-symbol-$id'),
            style: TextStyle(fontSize: size * .65, fontWeight: FontWeight.w800, color: _labelColor(color))))),
        ),
      );
}

class _TargetButton extends StatelessWidget {
  const _TargetButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ReactionAnswerBar(children: [
    ReactionAnswerButton.target(
      controlKey: const Key('targets-press'),
      onPressed: onTap,
      latencySource: 'Flutter/Targets',
    ),
  ]);
}
