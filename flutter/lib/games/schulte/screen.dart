import 'dart:async';
import 'dart:math' show Random, min;

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/authored_attempt.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_preset.dart';
import '../../shell/aux_action.dart';
import '../../shell/boss_round.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/l10n.dart';
import '../../shell/leaderboard.dart';
import '../../shell/leaderboard_panel.dart';
import '../../shell/design_template.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_shell.dart';
import '../../shell/game_time_strip.dart';
import '../../shell/hub_mode_picker.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_map.dart';
import '../../shell/level_result.dart';
import '../../shell/level_rules.dart';
import '../../shell/preset_cap.dart';
import '../../shell/session_report.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import 'model.dart';
import 'progression.dart';
import 'progression_levels.dart';
import 'progression_store.dart';
import 'progression_text.dart';
import 'progression_widgets.dart';
import 'series_screen.dart';
import 'trail_table.dart';

/// «Таблица Шульте» на общем каркасе — первая перенесённая тап-игра раздела.
///
/// Жалоба Дениса, с которой начался переезд, ровно про этот класс игр: «везде,
/// где перетаскивание тапом или соединением, глюки сильнее всего». Здесь нажатие
/// идёт по клетке напрямую, без веб-слоя.
///
/// 🔴 ПОЛЕ БЕРЁТ ВЫСОТУ У КАРКАСА ЧИСЛОМ. Веб считал клетку от ОКНА
/// (`windowDimensions.height - 230`), и это число приходилось держать в голове
/// при каждой правке шапки: любой новый ряд счётчиков уводил нижний ряд клеток
/// за экран. Здесь высота приходит из `field: (context, h)`.
class SchulteScreen extends StatefulWidget {
  const SchulteScreen({super.key, required this.state, this.trailTable});

  final SharedState state;
  final SchulteTrailTable? trailTable;

  @override
  State<SchulteScreen> createState() => _SchulteScreenState();
}

/// РУЧНЫЕ НАСТРОЙКИ «СВОБОДНО» — все модификации веб-Шульте (`schulte.tsx`, блок `playMode == 'free'`):
/// размер, содержимое (цифры / буквы / Шульте–Горбов), письменность, направление (вперёд / назад / от
/// центра), разделённое внимание (2–4 группы), убегающая цель и цвет. Партия по ним лестницу НЕ двигает.
class SchulteFreeConfig {
  SchulteFreeConfig({required this.script});

  int size = 5;
  ContentMode content = ContentMode.numbers;
  String script;
  Direction direction = Direction.forward;
  int groups = 1;
  bool moving = false;
  bool color = false;

  /// Наименьшая сторона, при которой алфавит «букв» ещё годится (веб: фильтр `chars.length >= 25`).
  static const lettersMinGrid = 5;

  /// Правила веба, которые экран держит сам, чтобы нельзя было собрать то, что не играется:
  /// у Горбова порядок всегда вперёд; группы — только цифры; «от центра» — только цифры и без
  /// групп; бедный алфавит (греческий) для «букв» заменяется; сторона не больше, чем держит алфавит.
  void normalize({required String fallbackScript}) {
    if (content == ContentMode.mixed) direction = Direction.forward;
    if (content != ContentMode.numbers) {
      groups = 1;
      if (direction == Direction.centerOut) direction = Direction.forward;
    }
    if (groups > 1 && direction == Direction.centerOut) {
      direction = Direction.forward;
    }
    if (content == ContentMode.letters &&
        !schulteScriptById(script).fitsLetters(lettersMinGrid)) {
      script = fallbackScript;
    }
    final cap = maxGridFor(content, schulteScriptById(script).length);
    if (size > cap) size = cap;
    if (groups > 1) color = false; // цвет группы — её идентификатор, не помеха
  }

  int get maxSize => maxGridFor(content, schulteScriptById(script).length);

  LevelParams toParams() => LevelParams(
    gridSize: size,
    contentMode: content,
    direction: direction,
    colorMode: color,
    surpriseStart: false,
    moving: moving,
    groupCount: content == ContentMode.numbers ? groups : 1,
  );

  /// Метка режима партии для статистики — те же строки, что пишет веб (`schulte.tsx:550`).
  String get sessionMode {
    if (content == ContentMode.numbers && groups > 1) {
      return 'divided_attention_${groups}g';
    }
    final c = switch (content) {
      ContentMode.numbers => 'numbers',
      ContentMode.letters => 'letters',
      ContentMode.mixed => 'mixed',
    };
    final d = switch (direction) {
      Direction.forward => 'forward',
      Direction.backward => 'backward',
      Direction.centerOut => 'center-out',
    };
    return '${c}_${d}_${color ? 'color' : 'bw'}${moving ? '_moving' : ''}';
  }
}

enum _Phase { ready, playing, done }

enum _SchulteMode { levels, free, speed }

class _SchulteScreenState extends State<SchulteScreen>
    with WidgetsBindingObserver, AuthoredAttempt<SchulteScreen> {
  late final _answerFeedback = AnswerFeedback(
    widget.state,
    adapter: const ContinuousAnswerFeedbackAdapter(),
  );
  static const _levelErrorsAllowed =
      2; // ровно как в вебе: errsArg <= 2 — уровень взят
  static const _ruleRevealDelay = Duration(milliseconds: 1500);

  late final LevelLadder _mainLadder;
  late final LevelLadder _speedLadder;
  LevelLadder get _ladder => _isSpeed ? _speedLadder : _mainLadder;
  String _firstScript = 'latin';
  String _secondScript = 'cyrillic';
  final _previewRandom = Random(29);
  SchulteGame? _sample;
  late final SessionLaunch _sessionLaunch;
  SchulteGame? _game;
  final _trailMoves = <int>[];

  /// «Свободно» (веб `playMode == 'free'`): ручные настройки, лестница стоит. По умолчанию — «Уровни».
  _SchulteMode _mode = _SchulteMode.levels;
  late final SchulteFreeConfig _cfg;

  bool get _isFree => _mode == _SchulteMode.free && !GamePreset.isPreset;
  bool get _isSpeed => _mode == _SchulteMode.speed && !GamePreset.isPreset;
  int get _gameLevel =>
      _ladder.level + (_isSpeed ? progressionFirstLevel - 1 : 0);
  _Phase _phase = _Phase.ready;

  /// Ось 9: до объявления правило скрыто, а нажатия не считаются.
  bool _ruleRevealed = true;
  bool _won = false;
  bool _settled = false;
  bool _countedWin = false;

  /// Итог боя с боссом после этой партии; `null` — боя не было (веб: `bossWon`).
  bool? _boss;
  Duration _elapsed = Duration.zero;

  /// Лимит в режиме скорости, в секундах. В зарядке и обычных уровнях — `null`.
  double? _limitSec;

  /// Партия кончилась тем, что время вышло, — а не ошибками.
  bool _timedOut = false;

  GameTimer? _reveal;
  GameTimer? _ticker;

  /// Часы партии — на игровом времени каркаса (shell/game_clock.dart): пауза и разбор поверх
  /// игры время не съедают. До 02.10.2026 здесь стоял Stopwatch — настенные часы, и лимит
  /// времени засчитал бы чтение паузы как медленную игру.
  int? _startedAt;
  int _frozenMs = 0;
  int get _elapsedMs =>
      _startedAt == null ? _frozenMs : gameNow() - _startedAt!;
  void _clockStop() {
    _frozenMs = _elapsedMs;
    _startedAt = null;
  }

  @override
  void initState() {
    super.initState();
    final store = SharedLevelStore(widget.state);
    _mainLadder = LevelLadder(
      gameId: SchulteProgressionStore.gameId,
      store: GamePreset.isPreset ? store : SchulteProgressionStore(store),
      maxLevel: GamePreset.isPreset ? 999 : progressionLastLevel,
    );
    _speedLadder = LevelLadder(
      gameId: SchulteSpeedStore.gameId,
      store: SchulteSpeedStore(store),
      sessionType: SchulteProgressionStore.gameId,
      sessionMode: 'speed',
      maxLevel: 999 - progressionFirstLevel + 1,
    );
    _sessionLaunch = SessionLaunch.capture();
    if (widget.trailTable != null) watchAuthoredAttempt(widget.state);
    _cfg = SchulteFreeConfig(script: _langScript);
    _boot();
  }

  @override
  void dispose() {
    _reveal?.cancel();
    _ticker?.cancel();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    await SchulteProgressionText.load();
    if (!mounted) return;
    if (!GamePreset.isPreset) await _speedLadder.load();
    if (!mounted) return;
    await _mainLadder.load();
    if (!mounted) return;
    setState(_reset);
    // Шаг зарядки начинается сам — перенос веб-`useAutostartWhenReady` (отчёт Дениса 01.10.2026).
    if (!showPersonalGameHome(true)) _start(restoreTrail: true);
  }

  /// Письменность по умолчанию, как в вебе: у русского языка — кириллица, иначе латиница
  /// (`app/games/schulte.tsx:274`).
  String get _langScript {
    final lang =
        widget.state.get('${SharedState.prefix}language') ??
        widget.state.get('language') ??
        'ru';
    return lang.startsWith('ru') ? 'cyrillic' : 'latin';
  }

  /// Алфавит партии: по ступеням — по языку; в «Свободно» — выбранная письменность.
  String get _alphabet =>
      schulteScriptById(_isFree ? _cfg.script : _langScript).chars;

  void _reset() {
    // Новая партия — снова зачётная (договор shell/lesson.dart: отметку «разбор
    // смотрели» снимает новая раздача). Отметка общая на всё приложение, и без
    // сброса один открытый разбор выключал бы рост уровня во всех играх.
    LessonUsed.reset();
    _answerFeedback.clear();
    _reveal?.cancel();
    _ticker?.cancel();
    _startedAt = null;
    _frozenMs = 0;
    _elapsed = Duration.zero;
    final preset = _presetParams() ?? _freeParams();
    final level = _gameLevel;
    final definition = preset != null || _isSpeed
        ? null
        : progressionLevel(
            level,
            locale: L.locale,
            first: _firstScript,
            second: _secondScript,
          );
    LevelParams? parameters = preset;
    if (definition != null) {
      parameters = LevelParams(
        gridSize: definition.side,
        contentMode: ContentMode.numbers,
        direction: Direction.forward,
        colorMode: false,
        surpriseStart: false,
        moving: false,
      );
    }
    SchulteGame deal(Random random) => SchulteGame(
      level: level,
      alphabet: _alphabet,
      override: parameters,
      rnd: random,
      multi: definition == null ? null : SequenceBoard(definition, random),
    );
    _game = widget.trailTable?.deal() ?? deal(Random());
    _trailMoves.clear();
    _sample = !GamePreset.isPreset && widget.trailTable == null
        ? deal(Random(_previewRandom.nextInt(1 << 30)))
        : null;
    // Таблица шага — не таблица уровня: лимит времени уровня к ней не относится (у веба его нет).
    _limitSec = _isSpeed ? schulteTimeLimitSec(level) : null;
    _timedOut = false;
    _phase = _Phase.ready;
    _ruleRevealed = !_game!.params.surpriseStart;
    _won = false;
    _settled = false;
    _countedWin = false;
    _boss = null;
  }

  /// ШАГ ЗАРЯДКИ — СВОЯ ТАБЛИЦА: числа по порядку, сторона `?size=` шага (по умолчанию 5), но не
  /// больше освоенной больше чем на одну; с 7×7 по уровню — как просит шаг. Перенос веб-пресета
  /// (`schulte.tsx:470–479`, `capPresetByLevel`). Без этого натив молча играл таблицу уровня —
  /// с буквами, обратным порядком и цветом (сторож каркаса 44f7e4e0, задача 50139f1d).
  LevelParams? _presetParams() {
    if (!GamePreset.isPreset) return null;
    final atLevel = LevelParams.of(_ladder.level).gridSize;
    final size = capPresetByLevel(
      want: GamePreset.num('size', 5),
      atLevel: atLevel,
      atTop: atLevel >= 7,
    );
    return LevelParams(
      gridSize: size,
      contentMode: ContentMode.numbers,
      direction: Direction.forward,
      colorMode: false,
      surpriseStart: false,
      moving: false,
    );
  }

  /// «Свободно»: параметры из ручных настроек (после правил `normalize`).
  LevelParams? _freeParams() {
    if (!_isFree) return null;
    _cfg.normalize(fallbackScript: _langScript);
    return _cfg.toParams();
  }

  /// Любая правка настроек или режима пересобирает партию: экран настройки показывает ровно то, что
  /// будет сыграно (число клеток, правило). Идёт только на экране «Начать» — в партии настроек нет.
  void _setup(VoidCallback change) {
    if (_phase != _Phase.ready) return;
    setState(() {
      change();
      _reset();
    });
  }

  void _restart({bool play = false, int? level}) {
    setState(() {
      if (level != null) _ladder.selectForSetup(level);
      _reset();
    });
    if (play || GamePreset.isWarmup || GamePreset.isTransit) _start();
  }

  void _next() {
    if (_isFree || _isSpeed) {
      _restart(play: true);
      return;
    }
    final played = _game!.level;
    final newlyUnlocked = _countedWin && _ladder.lastUnlock?.from == played;
    final target = newlyUnlocked ? _ladder.level : played;
    _restart(
      play:
          target >= progressionFirstLevel ||
          !LevelRules.cardDue(widget.state, 'schulte_table', target),
      level: newlyUnlocked ? null : played,
    );
  }

  bool _introOpen = false;

  /// Мягкий старт: на первом уровне «Урок» предлагает пробный заход — две
  /// маленькие таблицы 3×3 и 4×4 в диалоге, без лестницы и сохранений.
  Future<void> _openLesson() async {
    final canPractice =
        _phase == _Phase.ready &&
        !GamePreset.isPreset &&
        _mode == _SchulteMode.levels &&
        _ladder.level == 1;
    if (!canPractice) {
      await openDemoLesson(context, title: _title, trials: _demoTrials());
      return;
    }
    if (_introOpen) return;
    _introOpen = true;
    final choice = await askDemoOrPractice(context, 'schulte');
    if (mounted && choice == 'demo') {
      await openDemoLesson(context, title: _title, trials: _demoTrials());
    } else if (mounted && choice == 'practice') {
      final begin = await showPracticeDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const _SchulteIntro(),
      );
      if (mounted && begin == true) _start();
    }
    _introOpen = false;
  }

  @override
  Map<String, Object?>? authoredSnapshot() {
    final table = widget.trailTable;
    if (table == null || _phase != _Phase.playing) return null;
    return {
      'rules': table.rules,
      'moves': List<int>.of(_trailMoves),
      'elapsedMs': _elapsedMs,
    };
  }

  void _start({bool restoreTrail = false}) {
    if (_phase != _Phase.ready) return;
    final restored = restoreTrail
        ? widget.trailTable?.restore(savedAuthoredAttempt)
        : null;
    if (restored != null) {
      _game = restored.board;
      _trailMoves.addAll(restored.moves);
    }
    final g = _game!;
    final elapsed = restored?.elapsedMs ?? 0;
    _ladder.startIndependentAttempt();
    setState(() {
      _phase = _Phase.playing;
      _elapsed = Duration(milliseconds: elapsed);
      _ruleRevealed =
          !g.params.surpriseStart || elapsed >= _ruleRevealDelay.inMilliseconds;
    });
    _startedAt = gameNow() - elapsed;
    _frozenMs = 0;
    _ticker = gameInterval(const Duration(milliseconds: 100), () {
      if (!mounted) return;
      setState(() => _elapsed = Duration(milliseconds: _elapsedMs));
      if (!_inTime) _timeUp();
    });
    saveAuthoredAttempt();
    if (_ruleRevealed) return;
    // Правило объявляется ПОСЛЕ показа поля: полторы секунды — столько, чтобы
    // взгляд успел пробежать таблицу и не успел построить план.
    _reveal = gameTimeout(
      _ruleRevealDelay - Duration(milliseconds: elapsed),
      () {
        if (!mounted) return;
        setState(() => _ruleRevealed = true);
      },
    );
  }

  void _tap(int cell) {
    final g = _game!;
    if (_phase != _Phase.playing) return;
    final res = g.press(cell, ruleRevealed: _ruleRevealed);
    if (res == PressResult.ignored) return;
    final right = res != PressResult.miss;
    unawaited(
      _answerFeedback.show('answer', right ? 'answer' : null, right: right),
    );
    setState(() {});
    if (res != PressResult.finished) {
      if (widget.trailTable != null) {
        _trailMoves.add(cell);
        saveAuthoredAttempt();
      }
      return;
    }
    _clockStop();
    _ticker?.cancel();
    if (_isFree) {
      _finishFree(g);
      return;
    }
    // Последнее нажатие могло прийти после лимита, но до тика часов: решают часы, а не тик.
    final inTime = _inTime;
    final ok = g.errors <= _levelErrorsAllowed && inTime;
    unawaited(_finishRanked(g, passed: ok, timedOut: !inTime));
  }

  Future<void> _finishRanked(
    SchulteGame g, {
    required bool passed,
    required bool timedOut,
  }) async {
    setState(() {
      _phase = _Phase.done;
      _won = passed;
      _timedOut = timedOut;
      _elapsed = Duration(milliseconds: _elapsedMs);
    });
    clearAuthoredAttempt();
    var counted = false;
    bool? boss;
    if (passed) {
      final result = await BossRound.countedWinThenBoss(
        context,
        _ladder,
        type: BossType.counting,
        color: const Color(0xFF667EEA),
        win: () => _ladder.win(
          timeSeconds: _isSpeed ? (_elapsedMs / 1000).round() : 0,
          errors: _isSpeed ? g.errors : null,
          stars: LevelLadder.starsForErrors(g.errors),
          mode: _isSpeed
              ? 'speed'
              : g.multi != null
              ? 'progression'
              : null,
          details: _isSpeed ? {'level': g.level} : null,
        ),
      );
      counted = result.counted;
      boss = result.boss;
    } else {
      await _ladder.fail(
        timeSeconds: _isSpeed ? (_elapsedMs / 1000).round() : 0,
        errors: _isSpeed ? g.errors : null,
        mode: _isSpeed
            ? 'speed'
            : g.multi != null
            ? 'progression'
            : null,
        details: _isSpeed ? {'level': g.level} : null,
      );
    }
    if (!mounted || !identical(g, _game)) return;
    if (counted) _recordTime(g);
    setState(() {
      _countedWin = counted;
      _boss = boss;
      _settled = true;
    });
  }

  /// Конец свободной партии. 🔴 Лестницу не двигает ни в какую сторону (веб: `passed = useLevelRef &&
  /// …`, у PRL «классика» так же): ни уровня, ни провала, ни босса. Но партия — партия: она уходит в
  /// статистику, токены и серию (`saveSession` веба) под своей меткой режима и размером поля.
  void _finishFree(SchulteGame g) {
    final ms = _elapsedMs;
    final cells = g.total;
    setState(() {
      _phase = _Phase.done;
      _won = true;
      _timedOut = false;
      _boss = null;
      _settled = true;
      _elapsed = Duration(milliseconds: ms);
    });
    final seconds = ms / 1000;
    final lesson = LessonUsed.inRound;
    LessonUsed.reset();
    if (!lesson) _recordTime(g);
    SessionReport.send(
      launch: _sessionLaunch,
      gameType: 'schulte_table',
      score: cells - g.errors,
      timeSeconds: seconds.round(),
      errors: g.errors,
      difficulty: '${g.size}x${g.size}',
      mode: _cfg.sessionMode,
      details: {
        'level': _ladder.level,
        'hits': cells - g.errors,
        'errors': g.errors,
        'total_cells': cells,
        'mean_rt_per_cell': cells > 0 ? seconds / cells : 0,
        if (lesson) 'lesson': true,
        if (_cfg.content != ContentMode.numbers && _cfg.groups <= 1)
          'script': _cfg.script,
        if (g.grouped) 'group_count': _cfg.groups,
      },
    );
  }

  /// В таблицу времени идёт одна и та же задача: 5×5, цифры, по порядку, без помех (`countsForRecord` веба).
  bool _comparable(SchulteGame g) {
    final p = g.params;
    return g.multi == null &&
        p.gridSize == 5 &&
        p.contentMode == ContentMode.numbers &&
        p.direction == Direction.forward &&
        !p.colorMode &&
        !p.surpriseStart &&
        !p.moving &&
        p.groupCount <= 1 &&
        !GamePreset.isPreset &&
        !GamePreset.isTransit;
  }

  void _recordTime(SchulteGame g) {
    if (!_comparable(g)) return;
    unawaited(Leaderboard.instance?.record(schulteTimeBoard, (_elapsed.inMilliseconds / 10).round() / 100));
  }

  /// Уложился ли человек в лимит уровня. Мерят часы партии, а не последний тик.
  bool get _inTime => schulteWithinLimit(_limitSec, _elapsedMs);

  /// Время вышло: таблица останавливается сразу, уровень не засчитан.
  void _timeUp() {
    if (_phase != _Phase.playing) return;
    _clockStop();
    _ticker?.cancel();
    _reveal?.cancel();
    unawaited(_finishRanked(_game!, passed: false, timedOut: true));
  }

  /// Лимит подписью: до десятых, а целые — без «,0».
  String _secText(double s) {
    final t = (s * 10).round() / 10;
    return '${t == t.roundToDouble() ? t.toStringAsFixed(0) : t.toStringAsFixed(1)} ${L.t('secShort')}';
  }

  String get _time {
    final s = _elapsed.inMilliseconds / 1000;
    return '${s.toStringAsFixed(1)} ${L.t('secShort')}';
  }

  /// Заголовок один на экран и на разбор: вторая такая строка — второй долг
  /// храповика подписей (`test/ui_text_debt_does_not_grow_test.dart`).
  String get _title => L.t('schulteTable');

  /// Разбор объясняет ПРИЁМ: верный ответ человек и так увидит по итогу раунда,
  /// а вот чем объём берётся — нет.
  List<DemoTrial> _demoTrials() => [
    DemoTrial(text: '', rule: L.t('teachSchulteCenter')),
  ];

  /// Подпись направления: диапазон ЗНАКОВ, которые реально лягут на поле (первые `n×n`), а не весь
  /// алфавит; у цифр — `1 → n×n`.
  String _dirLabel(bool forward) {
    final cells = _cfg.size * _cfg.size;
    String first, last;
    if (_cfg.content == ContentMode.numbers) {
      first = '1';
      last = '$cells';
    } else {
      final r = schulteScriptById(_cfg.script).chars.runes.toList();
      final used = cells < r.length ? cells : r.length;
      first = String.fromCharCode(r.first);
      last = String.fromCharCode(r[used - 1]);
    }
    return forward ? '$first → $last' : '$last → $first';
  }

  void _openModeSettings(BuildContext context, HubModeOption mode) {
    final ladder = switch (mode.route) {
      'speed' => _speedLadder,
      _ => _mainLadder,
    };
    _cfg.normalize(fallbackScript: _langScript);
    final freeGame = SchulteGame(
      level: _mainLadder.level,
      alphabet: schulteScriptById(_cfg.script).chars,
      override: _cfg.toParams(),
    );
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: StatefulBuilder(
          builder: (context, update) {
            void change(VoidCallback edit) {
              _setup(edit);
              update(() {});
            }

            return SingleChildScrollView(
              key: Key(
                mode.route == 'free'
                    ? 'schulte-free-settings'
                    : 'schulte-${mode.route}-settings',
              ),
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    mode.name,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 16),
                  if (mode.route == 'free')
                    ..._freeControls(freeGame, change)
                  else
                    LadderSetupTrail(
                      ladder: ladder,
                      current: ladder.level,
                      onPick: (level) =>
                          change(() => ladder.selectForSetup(level)),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  List<Widget> _freeControls(
    SchulteGame g,
    void Function(VoidCallback) change,
  ) {
    final text = Theme.of(context).textTheme;
    final cfg = _cfg;
    final small = text.bodySmall;
    return [
      Text(
        g.grouped ? L.t('schulteDividedHint') : _schulteRule(g.params),
        key: const Key('schulte-rule'),
        style: text.titleMedium,
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 14),
      SetupChoice<ContentMode>(
        label: L.t('label_type'),
        options: [
          (
            ContentMode.numbers,
            L.t('label_digits_numbers'),
            'schulte-content-numbers',
          ),
          (
            ContentMode.letters,
            L.t('label_letters'),
            'schulte-content-letters',
          ),
          (
            ContentMode.mixed,
            '${L.t('schulteGorbov')} ${L.t('label_mixed_1a2b')}',
            'schulte-content-mixed',
          ),
        ],
        value: cfg.content,
        onPick: (v) => change(() => cfg.content = v),
      ),
      if (cfg.content != ContentMode.numbers) ...[
        const SizedBox(height: 12),
        SetupChoice<String>(
          label: L.t('scriptLabel'),
          options: [
            for (final sc in schulteScripts)
              if (cfg.content == ContentMode.mixed ||
                  sc.fitsLetters(SchulteFreeConfig.lettersMinGrid))
                (sc.id, L.t(sc.labelKey), 'schulte-script-${sc.id}'),
          ],
          value: cfg.script,
          onPick: (v) => change(() => cfg.script = v),
        ),
      ],
      if (cfg.content != ContentMode.mixed && cfg.groups <= 1) ...[
        const SizedBox(height: 12),
        SetupChoice<Direction>(
          label: L.t('srsDirection'),
          options: [
            (Direction.forward, _dirLabel(true), 'schulte-dir-forward'),
            (Direction.backward, _dirLabel(false), 'schulte-dir-backward'),
            if (cfg.content == ContentMode.numbers)
              (
                Direction.centerOut,
                L.t('schulteCenterOut'),
                'schulte-dir-center',
              ),
          ],
          value: cfg.direction,
          onPick: (v) => change(() => cfg.direction = v),
        ),
        const SizedBox(height: 4),
        Text(
          L.t('hint_backward_harder'),
          style: small,
          textAlign: TextAlign.center,
        ),
      ],
      if (cfg.content == ContentMode.numbers) ...[
        const SizedBox(height: 12),
        SetupChoice<int>(
          label: L.t('schulteDivided'),
          options: [
            for (final n in const [1, 2, 3, 4])
              (n, n == 1 ? L.t('classicLabel') : '$n', 'schulte-groups-$n'),
          ],
          value: cfg.groups,
          onPick: (v) => change(() => cfg.groups = v),
        ),
        const SizedBox(height: 4),
        Text(
          L.t('schulteDividedHint'),
          style: small,
          textAlign: TextAlign.center,
        ),
      ],
      const SizedBox(height: 12),
      SetupChoice<bool>(
        label: L.t('schulteMoving'),
        options: [
          (false, L.t('label_off'), 'schulte-moving-off'),
          (true, L.t('label_on'), 'schulte-moving-on'),
        ],
        value: cfg.moving,
        onPick: (v) => change(() => cfg.moving = v),
      ),
      const SizedBox(height: 4),
      Text(L.t('schulteMovingHint'), style: small, textAlign: TextAlign.center),
      const SizedBox(height: 12),
      SetupChoice<int>(
        label: L.t('size'),
        options: [
          for (var n = 5; n <= 10; n += 1)
            if (n <= cfg.maxSize) (n, '$n×$n', 'schulte-size-$n'),
        ],
        value: cfg.size,
        onPick: (v) => change(() => cfg.size = v),
      ),
      if (cfg.groups <= 1) ...[
        const SizedBox(height: 12),
        SetupChoice<bool>(
          label: L.t('mode'),
          options: [
            (false, L.t('bwMode'), 'schulte-color-off'),
            (true, L.t('colorMode'), 'schulte-color-on'),
          ],
          value: cfg.color,
          onPick: (v) => change(() => cfg.color = v),
        ),
      ],
    ];
  }

  /// «Уровни / Свободно / Скорость» используют общие карточки режимов.
  /// «Уровни» — правило ступени и дверь серии. «Свободно» — все ручные
  /// модификации веба, каждая подписью, а не номером ступени.
  Widget _setupPanel(double height, SchulteGame g, bool personalSetup) {
    final text = Theme.of(context).textTheme;
    final small = text.bodySmall;
    return SetupScroll(
      height: height,
      onStart: _start,
      shellOwnsStart: personalSetup,
      children: [
        if (personalSetup)
          GameSetupLead(
            slug: 'schulte',
            icon: Icons.grid_on,
            preview: Semantics(
              key: ValueKey('schulte-setup-${g.level}'),
              label: L.f('schulteGridSize', {'n': '${g.size}'}),
              excludeSemantics: true,
              child: _SchulteBoard(game: _sample ?? g, preview: true),
            ),
            trail: _isFree
                ? null
                : LadderSetupTrail(
                    ladder: _ladder,
                    current: _ladder.level,
                    onPick: (level) =>
                        _setup(() => _ladder.selectForSetup(level)),
                  ),
          ),
        GameModeList(
          key: const Key('schulte-mode-list'),
          options: [
            (
              route: 'levels',
              name: L.t('sudokuModeLevels'),
              description: '',
              art: null,
              icon: Icons.route_outlined,
              level: _mainLadder.level,
              levelKey: SchulteProgressionStore.gameId,
            ),
            (
              route: 'free',
              name: L.t('sudokuModeFree'),
              description: '',
              art: null,
              icon: Icons.tune_outlined,
              level: null,
              levelKey: null,
            ),
            (
              route: 'speed',
              name: schulteText(SchulteText.speed),
              description: '',
              art: null,
              icon: Icons.speed_outlined,
              level: _speedLadder.level,
              levelKey: SchulteSpeedStore.gameId,
            ),
          ],
          selectedRoute: _mode.name,
          onSelect: (mode) => _setup(() {
            _mode = _SchulteMode.values.byName(mode.route);
            _ladder.activateForCurrentScreen();
          }),
          settingsFor: (mode) =>
              () => _openModeSettings(context, mode),
        ),
        const SizedBox(height: 12),
        Text(L.t('btn_rules'), style: text.titleMedium),
        const SizedBox(height: 4),
        if (!_isFree) ...[
          Text(
            g.multi == null
                ? _schulteRule(g.params)
                : schulteText(
                    g.multi!.level.rows.length == 1
                        ? SchulteText.sequence
                        : SchulteText.rows,
                  ),
            key: const Key('schulte-rule'),
            style: text.titleMedium,
            textAlign: TextAlign.center,
          ),
          if (g.multi case final board?) SequenceOverview(board: board),
          if (g.multi != null &&
              (g.level == 51 || g.level == 54 || g.level == 55)) ...[
            _scriptPicker(
              3,
              _firstScript,
              (v) => _setup(() => _firstScript = v),
            ),
            _scriptPicker(
              4,
              _secondScript,
              (v) => _setup(() => _secondScript = v),
            ),
          ],
          const SizedBox(height: 6),
          Text(L.f('schulteGridSize', {'n': '${g.size}'}), style: small),
          if (_limitSec != null)
            Text(
              '${L.t('time')}: ${_secText(_limitSec!)}',
              key: const Key('schulte-limit-info'),
              style: small,
            ),
          if (g.params.surpriseStart)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                L.t('schulteSurpriseStart'),
                style: small,
                textAlign: TextAlign.center,
              ),
            ),
          const SizedBox(height: 16),
          if (!_isSpeed)
            SchulteSeriesDoor(
              state: widget.state,
              ladderSize: LevelParams.of(_mainLadder.level).gridSize,
            ),
        ] else
          ..._freeControls(g, _setup),
      ],
    );
  }

  Widget _scriptPicker(int row, String selected, ValueChanged<String> onPick) =>
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${schulteText(SchulteText.row)} $row'),
            DropdownButton<String>(
              value: selected,
              isExpanded: true,
              key: Key('schulte-row-script-$row'),
              items: [
                for (final id in progressionScripts)
                  DropdownMenuItem(value: id, child: Text(scriptLabel(id))),
              ],
              onChanged: (id) {
                if (id != null) onPick(id);
              },
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final g = _game;
    if (g == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final personalSetup =
        _phase == _Phase.ready && !GamePreset.isWarmup && !GamePreset.isTransit;
    final showLiveHud = !personalSetup && _phase != _Phase.done;
    final limit = _limitSec;
    return GameShell(
      allowPause: showLiveHud || GamePreset.isWarmup,
      startAction: personalSetup ? GameStartAction(onTap: _start) : null,
      title: _title,
      timeProgress: _phase == _Phase.playing && limit != null
          ? GameTimeProgress(
              elapsedMs: _elapsed.inMilliseconds,
              totalMs: (limit * 1000).round(),
            )
          : null,
      // «Свободно» — партия не по лестнице: ни карты уровней, ни «проще / сложнее» в паузе (каркас сам
      // убирает их при `levelMap: false`) — выбор двигал бы лестницу, по которой эта партия не идёт.
      levelMap: !_isFree && !_isSpeed && widget.trailTable == null,
      playLevel: _isFree || _isSpeed || widget.trailTable != null
          ? null
          : (level) async => _restart(level: level),
      // …и карточки правил уровня там не к месту.
      levelRule: _isFree || _isSpeed || g.multi != null
          ? null
          : LevelRuleSpot(
              gameId: 'schulte_table',
              level: _ladder.level,
              state: widget.state,
              calm: personalSetup,
            ),
      onLesson: _openLesson,
      hudTrailing: showLiveHud
          ? AnswerFeedbackHudCue(feedback: _answerFeedback)
          : null,
      hud: [
        if (showLiveHud) ...[
          if (!_isFree)
            HudItem(
              label: L.t('level'),
              value: '${g.level}',
              icon: Icons.flag_outlined,
            ),
          if (!_isFree)
            HudItem(
              label: L.t('personalBest'),
              value:
                  '${_ladder.best + (_isSpeed ? progressionFirstLevel - 1 : 0)}',
              icon: Icons.emoji_events_outlined,
            ),
          HudItem(
            label: L.t('errors'),
            value: '${g.errors}',
            icon: Icons.close,
          ),
          HudItem(
            label: L.t('time'),
            value: _limitSec == null
                ? _time
                : '$_time / ${_secText(_limitSec!)}',
            icon: Icons.timer_outlined,
          ),
        ],
      ],
      field: (context, h) {
        if (_phase != _Phase.done) {
          return AnswerMark(
            feedback: _answerFeedback,
            value: 'answer',
            child: _Field(
              game: g,
              phase: _phase,
              ruleRevealed: _ruleRevealed,
              won: _won,
              height: h,
              onStart: _start,
              onTap: _tap,
              // Серия блоков — дверь уровней; в «Свободно» её нет (веб: она в блоке уровней).
              door: GamePreset.isPreset || _isFree || _isSpeed
                  ? null
                  : SchulteSeriesDoor(
                      state: widget.state,
                      ladderSize: g.params.gridSize,
                    ),
              setup: GamePreset.isPreset
                  ? null
                  : (h) => _setupPanel(h, g, personalSetup),
            ),
          );
        }
        // Итог — общий каркаса ([LevelResult], задача e90a53d5): автопереход на следующий уровень. Таблица,
        // как её оставила партия (сколько собрано до лимита), и итог боя с боссом — в подробностях.
        final board = (h * 0.3).clamp(0.0, 220.0);
        return SizedBox(
          height: h,
          child: LevelResult.rankedRound(
            passed: _won,
            countedWin: _countedWin,
            playedLevel: _isSpeed
                ? g.level - progressionFirstLevel + 1
                : g.level,
            ladder: _ladder,
            personal: !_isFree,
            settled: _settled,
            score: _won
                ? L.f('schulteResultWin', {'t': _time, 'errors': '${g.errors}'})
                : _timedOut
                ? L.f('schulteResultTimeUp', {'limit': _secText(_limitSec!)})
                : L.f('schulteResultFail', {
                    'errors': '${g.errors}',
                    'max': '$_levelErrorsAllowed',
                  }),
            details: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                BossOutcomeLine(_boss),
                if (_isFree && _comparable(g))
                  const RankValueResultCard(gameId: SchulteProgressionStore.gameId),
                // Нажатия по вставшей таблице не считаются и не уводят с итога (тап по итогу — «дальше»).
                GestureDetector(
                  onTap: () {},
                  child: SizedBox(
                    height: board,
                    child: _Field(
                      game: g,
                      phase: _phase,
                      ruleRevealed: _ruleRevealed,
                      won: _won,
                      height: board,
                      onStart: _start,
                      onTap: _tap,
                    ),
                  ),
                ),
              ],
            ),
            // Автопереход сразу в следующую таблицу (задача e90a53d5), а не на экран «Начать».
            next: _next,
            // «Настройки» — экран настройки: «Уровни / Свободно», размер и модификации.
            settings: () => _restart(),
          ),
        );
      },
      auxRow: _phase != _Phase.playing
          ? null
          : AuxBar(
              children: [
                AuxAction(
                  // Тот же обработчик, что «Заново» в паузе — под «Авророй» только в паузе.
                  inPause: true,
                  icon: Icons.refresh,
                  label: L.t('restart'),
                  onPressed: () => setState(_reset),
                ),
                AuxAction(
                  icon: Icons.grid_view,
                  label: L.f('schulteGridSize', {'n': '${g.size}'}),
                  onPressed: null,
                ),
              ],
            ),
      pauseActions: [
        PauseAction(
          label: L.t('restart'),
          icon: Icons.refresh,
          onPressed: () => setState(_reset),
        ),
      ],
    );
  }
}

/// The same table renderer as gameplay; no input and no timer on the trail map.
class SchulteTrailPreview extends StatelessWidget {
  const SchulteTrailPreview({super.key, required this.table});

  final SchulteTrailTable table;

  @override
  Widget build(BuildContext context) =>
      _SchulteBoard(game: table.deal(), preview: true);
}

/// Фраза целиком на каждое сочетание «что ищем × в каком порядке»: склейка
/// «Ищи $что $куда» не переводится — в других языках другой порядок слов.
String _schulteRule(LevelParams p) => switch ((p.contentMode, p.direction)) {
  (ContentMode.numbers, Direction.forward) => L.t('schulteRuleNumFwd'),
  (ContentMode.numbers, Direction.backward) => L.t('schulteRuleNumBack'),
  (ContentMode.numbers, Direction.centerOut) => L.t('schulteRuleNumCenter'),
  (ContentMode.letters, Direction.forward) => L.t('schulteRuleLetFwd'),
  (ContentMode.letters, Direction.backward) => L.t('schulteRuleLetBack'),
  (ContentMode.letters, Direction.centerOut) => L.t('schulteRuleLetCenter'),
  (ContentMode.mixed, Direction.forward) => L.t('schulteRuleMixFwd'),
  (ContentMode.mixed, Direction.backward) => L.t('schulteRuleMixBack'),
  (ContentMode.mixed, Direction.centerOut) => L.t('schulteRuleMixCenter'),
};

/// Цвета клеток: у режима «цвет» — помеха по значению, у «разделённого внимания» — идентификатор
/// группы (цвет номер `g`). Четыре цвета на четыре группы — больше групп веб не даёт.
const _cellPalette = [
  Color(0xFFEF4444),
  Color(0xFF2563EB),
  Color(0xFF16A34A),
  Color(0xFFB45309),
];

/// Поле: квадратная сетка внутри высоты, которую дал каркас, и строка цели над ней.
class _Field extends StatelessWidget {
  const _Field({
    required this.game,
    required this.phase,
    required this.ruleRevealed,
    required this.won,
    required this.height,
    required this.onStart,
    required this.onTap,
    this.door,
    this.setup,
  });

  final SchulteGame game;
  final _Phase phase;
  final bool ruleRevealed;
  final bool won;
  final double height;
  final VoidCallback onStart;
  final void Function(int) onTap;

  /// Дверь серии блоков под «Начать» (веб `schulte.tsx:888`); в шаге зарядки её нет.
  final Widget? door;

  /// Экран настройки «Уровни / Свободно»; `null` — шаг зарядки: таблицу задаёт сам шаг.
  final Widget Function(double height)? setup;

  String get _rule => _schulteRule(game.params);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    if (phase == _Phase.ready && setup != null) return setup!(height);
    if (phase == _Phase.ready) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_rule, style: text.titleMedium, textAlign: TextAlign.center),
            if (game.params.surpriseStart)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  L.t('schulteSurpriseStart'),
                  style: text.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ),
            const SizedBox(height: 12),
            FilledButton(onPressed: onStart, child: Text(L.t('start'))),
            if (door != null) ...[const SizedBox(height: 16), door!],
          ],
        ),
      );
    }

    final target = ruleRevealed ? '${game.target}' : '?';
    // Как в «Поиске глазами» и «Корректуре»: цель всегда над сеткой.
    final aurora =
        Theme.of(context).extension<UiTemplateTheme>()?.template ==
        UiTemplate.aurora;
    // В группах число окрашено цветом активной группы: без этого «найди 4» не говорит, в какой из раскрасок.
    final accent = game.grouped
        ? _cellPalette[game.activeGroup % _cellPalette.length]
        : null;
    final goal = phase == _Phase.done
        ? Text(
            won ? L.t('storyDone') : L.t('schulteCollected'),
            key: const Key('цель'),
            style: text.titleMedium,
          )
        : game.multi != null
        ? SequenceGoal(board: game.multi!)
        : aurora
        ? _auroraGoal(context, target, accent: accent)
        : accent != null
        ? _groupGoal(context, target, accent)
        : Text(
            L.f('schulteFind', {'x': target}),
            key: const Key('цель'),
            style: text.titleMedium,
          );
    return Column(
      children: [
        Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: goal),
        if (game.multi case final board?)
          if (board.level.rows[board.active].signs.any(
            (sign) => sign.picture != null,
          ))
            SequenceChain(board: board, row: board.active),
        Expanded(
          child: _SchulteBoard(
            game: game,
            onTap: phase == _Phase.playing && ruleRevealed ? onTap : null,
          ),
        ),
      ],
    );
  }
}

class _SchulteBoard extends StatelessWidget {
  const _SchulteBoard({required this.game, this.onTap, this.preview = false});

  final SchulteGame game;
  final void Function(int)? onTap;
  final bool preview;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) {
      // The board fits the space left by the shell, not the full window.
      final side = (min(box.maxHeight, box.maxWidth) - 12).clamp(
        0.0,
        double.infinity,
      );
      final n = game.size;
      final cell = side / n;
      return Align(
        alignment: preview ? Alignment.center : Alignment.topCenter,
        child: SizedBox.square(
          dimension: side,
          child: Column(
            children: [
              for (var row = 0; row < n; row++)
                SizedBox(
                  height: cell,
                  child: Row(
                    children: [
                      for (var col = 0; col < n; col++)
                        _Cell(
                          index: row * n + col,
                          size: cell,
                          game: game,
                          onTap: onTap,
                          preview: preview,
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.index,
    required this.size,
    required this.game,
    required this.onTap,
    required this.preview,
  });

  final int index;
  final double size;
  final SchulteGame game;
  final void Function(int)? onTap;
  final bool preview;

  /// Цвет клетки — помеха, а не правило (ось «двойная задача»). Он закреплён за
  /// ЗНАЧЕНИЕМ, а не за местом: на убегающей цели клетки меняются местами, и
  /// цвет, привязанный к месту, мигал бы на каждом ходу.
  Color? _tint(ColorScheme scheme) {
    if (game.grouped) {
      return _cellPalette[game.cellGroup[index] % _cellPalette.length];
    }
    if (!game.params.colorMode) return null;
    return _cellPalette[game.items[index].hashCode.abs() % _cellPalette.length];
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final value = game.items[index];
    final puzzleCell = game.multi?.cells[index];
    final tint = _tint(scheme);
    final label = Text(
      '$value',
      style: TextStyle(
        fontSize: size * 0.42,
        fontWeight: FontWeight.w700,
        // Найденное в группах гаснет, чтобы глаз шёл по оставшимся.
        color: game.isFound(index)
            ? (tint ?? scheme.onSurface).withValues(alpha: 0.3)
            : (tint ?? scheme.onSurface),
      ),
    );
    return SizedBox(
      width: size,
      height: size,
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Material(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            key: Key(preview ? 'schulte-preview-cell-$index' : 'клетка$index'),
            borderRadius: BorderRadius.circular(8),
            onTap: onTap == null ? null : () => onTap!(index),
            child: Center(
              child: puzzleCell != null
                  ? SequenceTile(
                      cell: puzzleCell,
                      board: game.multi!,
                      size: size,
                    )
                  : preview
                  ? FittedBox(fit: BoxFit.scaleDown, child: label)
                  : label,
            ),
          ),
        ),
      ),
    );
  }
}

/// Пробный заход: таблица 3×3, затем 4×4, числа по порядку. Только своя
/// модель на время диалога — лестница, отчёт и сохранения не трогаются.
class _SchulteIntro extends StatefulWidget {
  const _SchulteIntro();
  @override
  State<_SchulteIntro> createState() => _SchulteIntroState();
}

class _SchulteIntroState extends State<_SchulteIntro> {
  int _step = 0;
  late SchulteGame _game = _deal();

  SchulteGame _deal() => SchulteGame(
    level: 1,
    alphabet: '',
    override: LevelParams(
      gridSize: 3 + _step,
      contentMode: ContentMode.numbers,
      direction: Direction.forward,
      colorMode: false,
      surpriseStart: false,
      moving: false,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final last = _step == 1;
    return AlertDialog(
      title: Text(L.t('abName_practice_run')),
      content: SizedBox(
        width: 300,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(L.t('schulteRuleNumFwd'), textAlign: TextAlign.center),
            Text(
              L.f('schulteGridSize', {'n': '${_game.size}'}),
              key: const Key('schulte-intro-size'),
            ),
            const SizedBox(height: 8),
            if (_game.done)
              Text(L.t('done'), key: const Key('schulte-intro-done'))
            else
              Text(
                L.f('schulteFind', {'x': '${_game.target}'}),
                key: const Key('schulte-intro-target'),
              ),
            const SizedBox(height: 8),
            SizedBox(
              height: 260,
              child: _SchulteBoard(
                game: _game,
                onTap: _game.done
                    ? null
                    : (cell) => setState(() => _game.press(cell)),
              ),
            ),
          ],
        ),
      ),
      actions: !_game.done
          ? null
          : last
          ? practiceFinishActions(
              context,
              'schulte',
              onRepeat: () => setState(() {
                _step = 0;
                _game = _deal();
              }),
            )
          : [
              FilledButton(
                key: const Key('schulte-intro-next'),
                onPressed: () => setState(() {
                  _step = 1;
                  _game = _deal();
                }),
                child: Text(L.t('eyeStereoNext')),
              ),
            ],
    );
  }
}

/// «Аврора» (лист 11): карточка цели под полем — «Ищи: 12», число выделено `highlight`.
/// Подпись берётся из словаря целиком и режется по `{x}`: в других языках другой порядок слов.
Widget _auroraGoal(BuildContext context, String target, {Color? accent}) {
  final roles = GameColors.of(context);
  final style = Theme.of(context).textTheme.titleLarge
      ?.copyWith(color: roles.onCell, fontWeight: FontWeight.w600);
  final parts = L.t('schulteFind').split('{x}');
  return Container(
    height: 60,
    width: double.infinity,
    alignment: Alignment.center,
    padding: const EdgeInsets.symmetric(horizontal: 16),
    decoration: BoxDecoration(
      color: roles.cellAlt,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: roles.boardLine),
    ),
    child: Text.rich(
      TextSpan(
        children: [
          TextSpan(text: parts.first),
          TextSpan(
            text: target,
            style: TextStyle(
              color: accent ?? roles.highlight,
              fontWeight: FontWeight.w800,
              fontSize: 26,
            ),
          ),
          if (parts.length > 1) TextSpan(text: parts.sublist(1).join('{x}')),
        ],
      ),
      key: const Key('цель'),
      style: style,
    ),
  );
}

/// Строка цели в группах под Classic: число — цветом активной группы, остальное прежнее.
Widget _groupGoal(BuildContext context, String target, Color accent) {
  final style = Theme.of(context).textTheme.titleMedium;
  final parts = L.t('schulteFind').split('{x}');
  return Text.rich(
    TextSpan(
      children: [
        TextSpan(text: parts.first),
        TextSpan(
          text: target,
          style: TextStyle(color: accent, fontWeight: FontWeight.w800),
        ),
        if (parts.length > 1) TextSpan(text: parts.sublist(1).join('{x}')),
      ],
    ),
    key: const Key('цель'),
    style: style,
  );
}
