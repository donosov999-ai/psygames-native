import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/authored_attempt.dart';
import '../../shell/l10n.dart';
import '../../shell/boss_round.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_clock.dart';
import '../../shell/design_template.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_shell.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/setup_scroll.dart';
import 'model.dart';

/// «SDMT: символ→цифра» на общем каркасе: легенда сверху, значок посередине,
/// цифры внизу. Меряется скорость обработки, поэтому легенда ВИДНА всё время —
/// прятать её значило бы мерить память.
///
/// 🔴 РАСКЛАДКА ПЕРЕНЕСЕНА ПРАВИЛОМ (`sdmtLayout`): пад цифр когда-то ложился в
/// ПЯТЬ рядов вместо трёх и прятал легенду под шапку. Полоса ответа отступает по
/// 66 точек с ОБЕИХ сторон — это и есть причина, а не округление.
class SdmtScreen extends StatefulWidget {
  const SdmtScreen({super.key, required this.state, this.rnd, this.seconds});

  final SharedState state;

  /// Только для проб: делает раздачу повторяемой.
  final Rng? rnd;

  /// Только для проб: укорачивает раунд.
  final int? seconds;

  @override
  State<SdmtScreen> createState() => _SdmtScreenState();
}

enum _Phase { ready, playing, settling, result }

/// Значки берутся по силуэту, а не по красоте: огонь и каплю на 22 точках
/// путали, поэтому вместо огня — месяц.
const Map<String, IconData> _icons = {
  'star': Icons.star,
  'heart': Icons.favorite,
  'leaf': Icons.eco,
  'flash': Icons.bolt,
  'cloud': Icons.cloud,
  'flower': Icons.local_florist,
  'snow': Icons.ac_unit,
  'water': Icons.water_drop,
  'moon': Icons.nightlight_round,
};

IconData sdmtSymbolIcon(String name) => _icons[name] ?? Icons.help_outline;

class _SdmtScreenState extends State<SdmtScreen>
    with WidgetsBindingObserver, AuthoredAttempt<SdmtScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  late LevelLadder _ladder;
  late Rng _rng;
  late SdmtParams _params;

  List<KeyMap> _keymap = const [];
  String _stim = '';
  int _hits = 0;
  int _errors = 0;
  double _left = 0;
  int _elapsedMs = 0;
  bool _won = false;
  bool _countedWin = false;
  int _attempt = 0;

  /// Сыгранный уровень — для итога (после победы лестница уже на следующем).
  int _levelPlayed = 1;

  /// Итог боя с боссом после этой партии; `null` — боя не было (веб: `bossWon`).
  bool? _boss;
  bool _ready = false;
  _Phase _phase = _Phase.ready;
  GameTimer? _tick;

  @override
  void initState() {
    super.initState();
    watchAuthoredAttempt(widget.state);
    _rng = widget.rnd ?? math.Random().nextDouble;
    _ladder = LevelLadder(
      gameId: 'sdmt',
      store: SharedLevelStore(widget.state),
      maxLevel: 999,
    );
    _boot();
  }

  @override
  void dispose() {
    closeAuthoredAttempt();
    _tick?.cancel();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    await _ladder.load();
    if (!mounted) return;
    setState(() {
      _reset();
      _ready = true;
    });
    // 🔴 ШАГ ЗАРЯДКИ (и «вызов дня») СТАРТУЕТ САМ. Посреди серии ждать кнопку
    // «Начать» нельзя — человек идёт по шагам. Как в вебе
    // (`sdmt.tsx`: `useAutostartWhenReady(() => autostart && lvl.loaded, …)`):
    // запуск только ПОСЛЕ загрузки уровня, иначе партия ушла бы с первого.
    // Один раз, при открытии: «Начать заново» после этого — снова ручное.
    if (!showPersonalGameHome(true)) _start(restoreTrail: true);
  }

  int get _duration => widget.seconds ?? _params.durationSec;

  /// Попадания: с целью уровня — «12/20»; у шага зарядки цели нет (веб `sdmt.tsx:207`), и «/0» там — ложь.
  String get _hitsText => _params.targetHits > 0 ? '$_hits/${_params.targetHits}' : '$_hits';

  void _reset() {
    _attempt += 1;
    _answerFeedback.clear();
    _tick?.cancel();
    _params = levelParams(_ladder.level);
    // ШАГ ЗАРЯДКИ — СВОЙ ЗАМЕР: длительность шага (`?duration=`, 60 по умолчанию), классические 9
    // символов и без цели по попаданиям — как веб (`sdmt.tsx:203–207`). Без этого «Оценка» мерила
    // темп на параметрах личного уровня (50 или 45 с, другой набор символов), и замер шага не
    // сравнивался с вебом (сторож каркаса 44f7e4e0, задача 50139f1d).
    if (GamePreset.isPreset) {
      _params = SdmtParams(durationSec: math.max(1, GamePreset.num('duration', 60)), symbolCount: 9, targetHits: 0);
    }
    _keymap = const [];
    _stim = '';
    _hits = 0;
    _errors = 0;
    _elapsedMs = 0;
    _left = _duration.toDouble();
    _won = false;
    _countedWin = false;
    _boss = null;
    _phase = _Phase.ready;
  }

  void _restart({bool play = false, int? level}) {
    setState(() {
      if (level != null) _ladder.selectForSetup(level);
      LessonUsed.reset();
      _reset();
    });
    if (play || GamePreset.isWarmup || GamePreset.isTransit) _start();
  }

  void _next() {
    final newlyUnlocked = _countedWin && _ladder.lastUnlock?.from == _levelPlayed;
    _restart(play: true, level: newlyUnlocked ? null : _levelPlayed);
  }

  String _nextSymbol() {
    final task = authoredTaskId;
    final r = task == null ? _rng : createRng('$task/stimulus/${_hits + _errors}');
    return _keymap[(r() * _keymap.length).floor()].sym;
  }

  void _start({bool restoreTrail = false}) {
    if (_phase != _Phase.ready) return;
    _ladder.startIndependentAttempt();
    final task = authoredTaskId;
    var firstTick = 100;
    setState(() {
      // A fresh legend only after Start; no time to memorize this mapping
      // before the timed processing-speed task starts.
      _keymap = buildKeymap(
        _params.symbolCount, task == null ? _rng : createRng('$task/legend'),
      );
      if (restoreTrail && task != null) firstTick = _restoreTrail();
      _stim = _nextSymbol();
      _phase = _Phase.playing;
    });
    _armTick(firstTick);
    saveAuthoredAttempt();
  }

  void _armTick(int firstTick) {
    void tick() {
      if (!mounted || _phase != _Phase.playing) return;
      _elapsedMs += 100;
      setState(() => _left = math.max(0, _duration - _elapsedMs / 1000));
      if (_left <= 0) _finish();
    }
    const period = Duration(milliseconds: 100);
    if (firstTick == 100) {
      _tick = gameInterval(period, tick);
    } else {
      _tick = gameTimeout(Duration(milliseconds: firstTick), () {
        if (!mounted || _phase != _Phase.playing) return;
        tick();
        if (_phase == _Phase.playing) _tick = gameInterval(period, tick);
      });
    }
  }

  @override
  Map<String, Object?>? authoredSnapshot() => _phase != _Phase.playing ? null : {
    'v': 1,
    'level': _ladder.level,
    'hits': _hits,
    'errors': _errors,
    'elapsedMs': _elapsedMs,
    'tickMs': _tick?.remainingMs,
  };

  int _restoreTrail() {
    final saved = savedAuthoredAttempt;
    if (saved?['v'] != 1 || saved?['level'] != _ladder.level) return 100;
    final hits = saved?['hits'];
    final errors = saved?['errors'];
    final elapsed = saved?['elapsedMs'];
    final first = saved?['tickMs'];
    if (hits is! int || hits < 0 || errors is! int || errors < 0 ||
        elapsed is! int || elapsed < 0 || elapsed >= _duration * 1000 ||
        elapsed % 100 != 0 ||
        (first != null && (first is! int || first < 0 || first > 100))) {
      return 100;
    }
    _hits = hits;
    _errors = errors;
    _elapsedMs = elapsed;
    _left = _duration - elapsed / 1000;
    return first as int? ?? 100;
  }

  void _press(int digit) {
    if (_phase != _Phase.playing || isGameHeld()) return;
    final entry = _keymap.firstWhere((k) => k.sym == _stim);
    final right = entry.digit == digit;
    unawaited(_answerFeedback.show('answer', right ? 'answer' : null, right: right));
    setState(() {
      if (entry.digit == digit) {
        _hits += 1;
      } else {
        _errors += 1;
      }
      // Ступень тропы хранит свою легенду: её восстановление не должно
      // показать другой порядок знаков.
      final legendBlock = GamePreset.isPreset || GamePreset.isTransit || authoredTaskId != null
          ? null
          : sdmtLegendBlock(_ladder.level);
      if (legendBlock != null && (_hits + _errors) % legendBlock == 0) {
        _keymap = rearrangeSdmtLegend(_keymap, _rng);
      }
      _stim = _nextSymbol();
    });
    saveAuthoredAttempt();
  }

  /// 🔴 МЕТРИКА ДОМЕНА «ОЦЕНКИ» — те же поля, что `saveSession` веба (`sdmt.tsx:262`).
  /// «Оценка» (`assessment.ts`, `extractMetric`) читает из details `rate_per_min`;
  /// без него домен молча получал z = 0, то есть «средний» при любой партии.
  Map<String, Object?> _details(double accuracy) => {
        'level': _ladder.level,
        'rate_per_min': _duration > 0 ? (_hits / _duration * 60).round() : 0,
        'accuracy': (accuracy * 100).round(),
        'hits': _hits,
        'target_hits': _params.targetHits,
        'n_symbols': _params.symbolCount,
        if (hasAuthoredAttempt) 'fixed_trail': true,
      };

  Future<void> _finish() async {
    if (_phase != _Phase.playing) return;
    final attempt = _attempt;
    setState(() => _phase = _Phase.settling);
    clearAuthoredAttempt();
    _tick?.cancel();
    final total = _hits + _errors;
    final accuracy = total > 0 ? _hits / total : 0.0;
    final passed =
        _hits >= _params.targetHits && accuracy >= sdmtAccuracyToPass;
    final details = _details(accuracy);
    _levelPlayed = _ladder.level;
    // Веха как в вебе: каждый третий ЗАСЧИТАННЫЙ уровень — бой «сложи подсвеченные».
    bool? boss;
    var counted = false;
    if (passed) {
      final result = await BossRound.countedWinThenBoss(context, _ladder,
          type: BossType.counting,
          color: const Color(0xFF0F2027),
          win: () => _ladder.win(details: details, stars: LevelLadder.starsForErrors(_errors)));
      counted = result.counted;
      boss = result.boss;
    } else {
      await _ladder.fail(details: details);
    }
    if (!mounted || attempt != _attempt) return;
    setState(() {
      _won = passed;
      _countedWin = counted;
      _boss = boss;
      _phase = _Phase.result;
    });
  }

  /// РАЗБОР — ЛЕГЕНДА ТОЙ ЖЕ РАЗДАЧЕЙ И ОДИН СИМВОЛ С ВЕРНОЙ ЦИФРОЙ.
  ///
  /// Легенду строит `buildKeymap` — тот же, что в партии, со своим зерном
  /// разбора; значки те же `_icons`. Второй шаг показывает сам ход игры:
  /// символ → цифра по легенде. Правило — ключ словаря самой игры.
  List<DemoTrial> _demoTrials() {
    final map = buildKeymap(6, createRng('lesson'));
    final probe = map[2];
    Widget legend() => Wrap(spacing: 10, runSpacing: 8, children: [
          for (final k in map)
            Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(_icons[k.sym], size: 28),
              Text('${k.digit}', style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
        ]);
    return [
      DemoTrial(text: '', rule: L.t('sdmtDesc'), art: legend()),
      DemoTrial(
        text: '',
        rule: L.t('sdmtDesc'),
        answer: '${probe.digit}',
        art: Column(mainAxisSize: MainAxisSize.min, children: [
          legend(),
          const SizedBox(height: 16),
          Icon(_icons[probe.sym], size: 56),
        ]),
      ),
    ];
  }

  void _openLesson() => openDemoLesson(context, title: L.t('sdmt'), trials: _demoTrials());

  Widget _setupField() {
    final map = buildKeymap(_params.symbolCount, createRng('setup-field-${_ladder.level}'));
    return _Field(
      key: const Key('sdmt-setup-field'),
      keymap: map,
      stim: map.first.sym,
      layout: sdmtLayout(336, 490),
      height: 146,
      preview: true,
    );
  }

  Widget _setup() => GameShell(
    title: L.t('sdmt'),
    allowPause: false,
    startAction: GameStartAction(key: const Key('начать'), onTap: _start),
    onLesson: _openLesson,
    field: (context, h) => ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: [
        GameSetupLead.ranked(
          slug: 'sdmt',
          icon: Icons.pin_outlined,
          ladder: _ladder,
          preview: _setupField(),
          onPick: (level) => setState(() {
            _ladder.selectForSetup(level);
            _reset();
          }),
        ),
        Text(L.t('sdmtDesc'), style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: 8),
        Text('${L.t('time')}: $_duration ${L.t('secShort')}'),
        if (_params.targetHits > 0) Text('${L.t('goalLabel')}: ${_params.targetHits}'),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_phase == _Phase.ready) return _setup();
    final size = MediaQuery.sizeOf(context);
    final layout = sdmtLayout(size.width, size.height);
    return GameShell(
      title: L.t('sdmt'),
      onLesson: _openLesson,
      allowPause: _phase == _Phase.playing || GamePreset.isWarmup,
      playLevel: (level) async => _restart(level: level),
      hud: _phase != _Phase.result ? [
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
          label: L.t('time'),
          value: '${_left.ceil()}',
          icon: Icons.timer_outlined,
        ),
        HudItem(
          label: L.t('hud_correct'),
          value: _hitsText,
          icon: Icons.check_circle_outline,
        ),
        HudItem(label: L.t('hud_errors'), value: '$_errors', icon: Icons.error_outline),
      ] : const [],
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: _phase == _Phase.result
          ? SizedBox(height: h, child: _result())
          : _Field(
              keymap: _keymap,
              stim: _stim,
              layout: layout,
              height: h,
            ),
        ),
      toolbar: _phase == _Phase.playing ? _toolbar(context, layout) : null,
      pauseActions: [
        PauseAction(
          label: L.t('restart'),
          icon: Icons.refresh,
          onPressed: () => _restart(),
        ),
      ],
    );
  }

  /// Итог — общий каркаса ([LevelResult], задача e90a53d5): автопереход на следующий уровень.
  /// «Дальше» — новая раздача и сразу партия (раньше кнопка вела на «Начать»).
  Widget _result() {
    final total = _hits + _errors;
    final accuracy = total > 0 ? (_hits / total * 100).round() : 0;
    return LevelResult.rankedRound(
      passed: _won,
      countedWin: _countedWin,
      playedLevel: _levelPlayed,
      ladder: _ladder,
      score: _won
          ? '$_hitsText · $accuracy%'
          : '$_hitsText · $accuracy% < ${(sdmtAccuracyToPass * 100).round()}%',
      details: BossOutcomeLine(_boss),
      next: _next,
      settings: () => _restart(),
    );
  }

  Widget _toolbar(BuildContext context, SdmtLayout layout) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      // ⚠️ CENTER ОБЯЗАТЕЛЕН. Каркас отдаёт полосе ЖЁСТКУЮ ширину, и SizedBox внутри
      // неё её не сужает — пад получал всю полосу и укладывал ЧЕТЫРЕ клавиши в ряд
      // вместо трёх. Поймано пробой раскладки; ровно этот же дефект чинили в вебе.
      child: Center(
        child: SizedBox(
          key: const Key('пад'),
          width: layout.pad * 3 + 16 + 2,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (final d in [1, 2, 3, 4, 5, 6, 7, 8, 9])
                SizedBox(
                  width: layout.pad,
                  height: layout.pad,
                  child: FilledButton(
                    key: Key('цифра$d'),
                    style: _keyStyle(context),
                    onPressed: () => _press(d),
                    child: Text(
                      '$d',
                      style: TextStyle(fontSize: layout.pad * 0.38),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Поле: легенда во всю ширину и крупный значок-стимул под ней.
class _Field extends StatelessWidget {
  const _Field({
    super.key,
    required this.keymap,
    required this.stim,
    required this.layout,
    required this.height,
    this.preview = false,
  });

  static const _legendMark = 32.0, _legendRow = 62.0;

  final List<KeyMap> keymap;
  final String stim;
  final SdmtLayout layout;
  final double height;
  final bool preview;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Key key(String name) => Key('${preview ? 'setup-' : ''}$name');
    // Ключ читают весь раунд: значок не мельче 32 (GAME_STANDARDS, правило 23).
    // Не помещается в строку — вторая строка; место под неё отдаёт стимул.
    final fits = layout.fieldW ~/ (_legendMark + 6);
    final rows = (keymap.length / fits).ceil();
    final per = (keymap.length / rows).ceil();
    final gap = math.min(24.0, height * 0.08);
    final stimSide = preview
        ? layout.stim
        : math.min(layout.stim, math.max(64.0, height - rows * _legendRow - gap - 16));
    // Поле уменьшается целиком, если рамка игры заняла больше места (стандарт игрового экрана
    // 30.10, шапка и тулбар по рефу), — а не вылезает за край: размеры считаются от экрана.
    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Легенда ВИДНА всё время: прятать её — мерить память, а не скорость.
          Container(
            key: key('легенда'),
            width: layout.fieldW,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              children: [
                for (var from = 0; from < keymap.length; from += per)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = from; i < math.min(from + per, keymap.length); i += 1)
                        SizedBox(
                          key: key('легенда$i'),
                          width: layout.fieldW / per,
                          height: _legendRow,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(_icons[keymap[i].sym], size: _legendMark),
                              Text(
                                '${keymap[i].digit}',
                                style: const TextStyle(
                                  fontSize: 18,
                                  height: 1.1,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          SizedBox(height: gap),
          Container(
            key: key('стимул'),
            width: stimSide,
            height: stimSide,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: scheme.primary, width: 2),
            ),
            child: Icon(
              _icons[stim],
              size: stimSide * 0.55,
              color: scheme.primary,
            ),
          ),
        ],
      ),
      ),
    );
  }
}

/// «Аврора» (листы 24/27): клавиша — нейтральная плитка `cell`, цифра — `onCell`; акцентом остаётся
/// только главная кнопка. В Classic — `null`, то есть прежний цвет темы: Classic до ворот Г3/Г4 не
/// меняется (`flutter/DESIGN_SYSTEM.md`, правило 6).
ButtonStyle _keyStyle(BuildContext context) {
  final aurora = Theme.of(context).extension<UiTemplateTheme>()?.template == UiTemplate.aurora;
  final roles = GameColors.of(context);
  return FilledButton.styleFrom(
    padding: EdgeInsets.zero,
    backgroundColor: aurora ? roles.cell : null,
    foregroundColor: aurora ? roles.onCell : null,
    // В светлой «Авроре» клетка белая на белом — без обводки клавиши не видно (снимок 29.10).
    side: aurora ? BorderSide(color: roles.boardLine) : null,
  );
}
