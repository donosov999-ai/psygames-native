/// «Корректура» — восемнадцатый, последний экран раздела «Конфликт внимания».
///
/// 🔴 ПОЛЕ ДОЛЖНО ВЛЕЗАТЬ ЦЕЛИКОМ. На верхних уровнях это 16×12 = 192 клетки, и
/// прокрутка тут не годится: корректурная проба меряет ОБХОД поля глазами, а
/// прокручиваемое поле превращает её в другую задачу — «успеть пролистать».
/// Поэтому размер клетки считается от высоты, которую дал каркас, и от ширины
/// экрана, а не задан числом.
///
/// ДВА ЗАДАНИЯ ПОД ОДНИМ game_type, как у веба: «буквы/цифры» (проба Бурдона) и ФИЛВОРДЫ
/// (задача caaa1596, на ядре «Слов» `games/fillwords/core`). Задача у них одна — сканирование
/// буквенного поля, разное только то, что считается целью; лестница, лимит и бухгалтерия
/// партии общие. ⚠️ В шаге зарядки (`wu=1`) филворды не запускаются — как у веба: у зарядки
/// свой сценарий и хронометраж (`fillwordsRound = !isPreset && …`).
///
/// 07.10.2026 — сверка с вебом по живому пути: письменность по языку и из адреса (`mode`) и
/// выбор её на настройке; шаг зарядки — размер из шага и без лимита времени; подсказка
/// (3 на партию); поля партии в `details`. До этого английский игрок видел кириллицу.
library;

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/authored_attempt.dart';
import '../../shell/boss_round.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_preset.dart';
import '../../shell/demo_lesson.dart';
import '../../shell/game_shell.dart';
import '../../shell/game_time_strip.dart';
import '../../shell/hud_time.dart';
import '../../shell/l10n.dart';
import '../../shell/level_result.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_map.dart';
import '../../shell/setup_scroll.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail/seeded_random.dart';
import '../../shell/tap_latency.dart';
import '../anagrams/mode_thumbs.dart' show profileThumbStyle;
import '../fillwords/core/fillwords.dart';
import '../languages/lang_names.dart';
import 'fillwords_field.dart';
import 'fillwords_round.dart';
import 'model.dart';
import 'series/series_blocks.dart';
import 'series/series_data.dart';
import 'series/series_play.dart';

enum ProofPhase { ready, playing, done }

/// Партия начинается сама: касания в нативный слой панель симулятора не доставляет.
///   flutter run --dart-define=AUTOSTART=true
const bool proofAutostart = bool.fromEnvironment('AUTOSTART');

/// Сколько держится вспышка ошибки, мс. Из веб-версии.
const int proofWrongFlashMs = 350;

/// Задания экрана — как у веба (`TaskMode`).
const String proofTaskLetters = 'letters';
const String proofTaskFillwords = 'fillwords';

/// «Показывать слова рядом с полем» — ключ веба (`СПИСОК_КЛЮЧ`). Это выбор ВИДА упражнения
/// (порождение против узнавания), а не тумблер удобства, поэтому он переживает выход.
const String proofWordListKey = 'psygames_fillwords_wordlist';

/// Картинка задания на выборе (`превьюРежимаКорректуры` веба): карта стиля профиля — общая
/// с анаграммами ([profileThumbStyle], «Слова»), картинки — копией из веба,
/// `assets/proofreading_modes/<задание>__<стиль>.webp`.
String proofModeThumb(String task, String? profileId) =>
    'assets/proofreading_modes/${task}__${profileThumbStyle(profileId)}.webp';

/// Подпись письменности на выборе — словом веба (`SCRIPTS[id].labelKey`, `scriptDigits`).
/// Ключи написаны целиком: составленный из кусков ключ сборщик словаря не находит.
String proofScriptLabel(String id) => switch (id) {
      'latin' => L.t('scriptLatin'),
      'cyrillic' => L.t('scriptCyrillic'),
      'greek' => L.t('scriptGreek'),
      'devanagari' => L.t('scriptDevanagari'),
      'hiragana' => L.t('scriptHiragana'),
      'hanzi' => L.t('scriptHanzi'),
      proofDigits => L.t('scriptDigits'),
      _ => id,
    };

class ProofreadingScreen extends StatefulWidget {
  const ProofreadingScreen({
    super.key,
    required this.state,
    this.script,
    this.digits = false,
    this.clock,
    this.rnd,
    this.fwSeed,
  });

  final SharedState state;

  /// Письменность поля. Не задана — из адреса (`mode`), а без него — по языку, как у веба.
  final String? script;

  /// Цифровое поле вместо письменности.
  final bool digits;
  final int Function()? clock;

  /// Розыгрыши партии. Не задан — настоящие; пробам нужен сид, иначе они плавают.
  final Random? rnd;

  /// Зерно поля филвордов. Не задано — случайное; пробам нужно своё.
  final int? fwSeed;

  @override
  State<ProofreadingScreen> createState() => _ProofreadingScreenState();
}

class _ProofreadingScreenState extends State<ProofreadingScreen>
    with WidgetsBindingObserver, AuthoredAttempt<ProofreadingScreen> {
  late final _answerFeedback = AnswerFeedback(widget.state);
  late LevelLadder _ladder;
  ProofGame? _game;
  ProofPhase _phase = ProofPhase.ready;
  int? _wrongFlash;
  bool? _boss; // итог боя на вехе; null — боя не было
  bool _outcomeReady = false;
  bool _countedWin = false;
  GameTimer? _tick;
  Timer? _flash;

  /// Письменность партии или [proofDigits]; выбирается на настройке.
  String _script = 'latin';

  /// Время сыгранной партии — замирает на итоге, а не растёт дальше в шапке.
  double _doneSec = 0;

  /// Задание: буквы или филворды.
  String _task = proofTaskLetters;

  /// Линия гнётся (змейка) или идёт прямо — ось сложности, а не украшение (веб: поиск путей
  /// без диагоналей меньше в 225 раз на слове из восьми букв).
  bool _diagonals = true;
  bool _showWords = false;
  int _fwSeed = 1;
  FillwordsPool? _pool;
  FillwordsStrings? _fwStrings;
  LangNames _langNames = LangNames.empty;

  /// Идущая партия филвордов; `null` — партия букв (или ещё не начата).
  FwRound? _fw;

  FillwordsPuzzle? _puzzle;
  String _puzzleKey = '';

  /// Серия из трёх блоков (задача f4bb47dc): данные, прогресс для двери, идёт ли серия.
  ProofSeriesData? _serData;
  ProofSeriesProgress _serProgress = emptyProofProgress;
  bool _seriesOn = false;
  int _serSeed = 1;

  bool get _fwAvailable => isFillwordsLocale(L.locale);

  @override
  void initState() {
    super.initState();
    watchAuthoredAttempt(widget.state);
    _ladder = LevelLadder(gameId: 'proofreading', store: SharedLevelStore(widget.state), maxLevel: proofMaxLevel);
    _boot();
  }

  @override
  void dispose() {
    _tick?.cancel();
    _flash?.cancel();
    unawaited(_answerFeedback.dispose());
    super.dispose();
  }

  Future<void> _boot() async {
    // Алфавиты — материал пробы, лежат ассетом: грузим до первой партии.
    await ProofScripts.load();
    await _ladder.load();
    // Подписи модуля филвордов — малый ассет; нужны уже настройке (имя задания, отказ).
    final strings = await loadFillwordsStrings(L.locale);
    final series = await ProofSeriesData.load();
    if (!mounted) return;
    _fwStrings = strings;
    _serData = series;
    _serProgress = parseProofProgress(widget.state.get(proofSeriesKey(widget.state)));
    _serSeed = (widget.fwSeed ?? Random().nextInt(1000000000)) + 1;
    _showWords = widget.state.get(proofWordListKey) == '1';
    _fwSeed = widget.fwSeed ?? Random().nextInt(1000000000) + 1;
    _script = widget.digits
        ? proofDigits
        : (widget.script ??
            proofScriptFor(param: GamePreset.str('mode'), locale: L.locale, known: ProofScripts.current.byId.keys));
    // 🔴 Вид задания читается из адреса, а не только ставится кнопкой (веб `str('taskMode')`) —
    // там, где словарь есть. В шаге зарядки партия всё равно пойдёт буквами (см. шапку).
    if (GamePreset.str('taskMode', proofTaskLetters) == proofTaskFillwords && _fwAvailable) {
      _task = proofTaskFillwords;
      await _ensurePool();
      if (!mounted) return;
    }
    if (!_fwAvailable) {
      unawaited(LangNames.load().then((n) {
        if (mounted) setState(() => _langNames = n);
      }));
    }
    setState(_reset);
    // Шаг зарядки начинается сам — перенос веб-`useAutostartWhenReady` (отчёт Дениса 01.10.2026).
    // Вход «Блоки корректуры» (`auto=1&series=1`) начинает СЕРИЮ, а не партию — как веб
    // (`seriesPreset ? beginSeries() : startGame()`).
    if (proofAutostart || GamePreset.autostart) {
      if (GamePreset.flag('series') && _senseAvailable) {
        await _openSeries();
      } else {
        _start(restoreTrail: true);
      }
    }
  }

  bool get _senseAvailable => _serData?.isSenseLocale(L.locale) ?? false;

  /// Серия из трёх блоков — отдельная партия по одному полю (`ProofSeriesPlay`).
  Future<void> _openSeries() async {
    if (!_senseAvailable || _phase != ProofPhase.ready) return;
    await _ensurePool();
    if (!mounted || _pool == null) return;
    setState(() => _seriesOn = true);
  }

  void _closeSeries() {
    setState(() {
      _seriesOn = false;
      _serSeed += 1000;
      _serProgress = parseProofProgress(widget.state.get(proofSeriesKey(widget.state)));
    });
  }

  /// Словарь языка — только когда нужны филворды: ~400 КБ разбора не на каждый вход.
  Future<void> _ensurePool() async {
    if (_pool != null || !_fwAvailable) return;
    final p = await loadWordPool(L.locale);
    if (!mounted) return;
    setState(() => _pool = p);
  }

  /// Поле филвордов этого уровня. Собирается заранее, на настройке: она показывает ЧИСЛО
  /// СЛОВ, а узнать его можно только собрав раскладку (веб, `fwPuzzle`).
  FillwordsPuzzle? get _fwPuzzle {
    final pool = _pool;
    if (pool == null) return null;
    final cfg = fillwordsLevel(_ladder.level);
    final key = '${_ladder.level}|$_fwSeed|$_diagonals|${pool.locale}';
    if (key != _puzzleKey) {
      _puzzle = _makeFillwords(pool, cfg, _fwSeed);
      _puzzleKey = key;
    }
    return _puzzle;
  }

  FillwordsPuzzle _makeFillwords(
    FillwordsPool pool,
    FillwordsLevelCfg cfg,
    int seed,
  ) =>
      generateFillwords(
        FillwordsRequest(
          rows: cfg.rows,
          cols: cfg.cols,
          locale: pool.locale,
          seed: seed,
          maxWordLen: cfg.maxWordLen,
          minWordLen: cfg.minWordLen,
          diagonals: _diagonals,
        ),
        pool,
      );

  static const _setupPreviewHeight = 218.0;
  ((int, bool, String), FillwordsPuzzle)? _setupFillwords;

  Widget? _setupField(ProofGame game, {required bool fillwords}) {
    final level = _ladder.level;
    if (fillwords) {
      final pool = _pool;
      if (pool == null) return null;
      final choice = (level, _diagonals, pool.locale);
      var sample = _setupFillwords;
      if (sample == null || sample.$1 != choice) {
        sample = _setupFillwords = (
          choice, _makeFillwords(pool, fillwordsLevel(level), 19785 + level),
        );
      }
      final puzzle = sample.$2;
      return LayoutBuilder(
        key: const Key('proof-setup-fillwords'),
        builder: (_, box) => FwGrid(
          rows: puzzle.rows,
          cols: puzzle.cols,
          cell: min((box.maxWidth - 8) / puzzle.cols, (box.maxHeight - 8) / puzzle.rows),
          letters: puzzle.letters,
          look: (_) => (bg: null, ink: null, bold: false),
          keyPrefix: 'proof-setup-fw',
        ),
      );
    }
    return KeyedSubtree(
      key: const Key('proof-setup-letters'),
      child: _proofBoard(
        buildGrid(
          rows: game.params.rows,
          cols: game.params.cols,
          alphabet: game.alphabet,
          rnd: Random(19785 + level).nextDouble,
        ),
        game.params,
        height: _setupPreviewHeight,
        keyPrefix: 'proof-setup',
      ),
    );
  }

  void _reset() {
    _tick?.cancel();
    _flash?.cancel();
    final preset = GamePreset.isPreset;
    final task = authoredTaskId;
    _game = ProofGame(
      level: _ladder.level,
      script: _script == proofDigits ? 'latin' : _script,
      digits: _script == proofDigits,
      preset: preset,
      params: preset
          ? ProofLevel.preset(_ladder.level,
              wantRows: GamePreset.num('rows', 14), wantCols: GamePreset.num('cols', 12))
          : null,
      rnd: task == null ? widget.rnd : TrailSeededRandom(task),
      fixedAlphabet: task == null ? null : 'ABCDEFGHIJKLMNOPQRSTUVWXYZ',
      nowMs: widget.clock ?? gameNow,
    );
    _fw = null;
    _phase = ProofPhase.ready;
    _wrongFlash = null;
    _doneSec = 0;
    _boss = null;
    _outcomeReady = false;
    _countedWin = false;
  }

  /// Выбор письменности — только до начала партии.
  void _pickScript(String s) {
    if (_phase != ProofPhase.ready || s == _script) return;
    setState(() {
      _script = s;
      _reset();
    });
  }

  void _pickTask(String t) {
    if (_phase != ProofPhase.ready || t == _task) return;
    setState(() {
      _task = t;
      _reset();
    });
    if (t == proofTaskFillwords) unawaited(_ensurePool());
  }

  void _pickDiagonals(bool d) {
    if (_phase != ProofPhase.ready || d == _diagonals) return;
    setState(() => _diagonals = d);
  }

  void _pickShowWords(bool v) {
    setState(() => _showWords = v);
    unawaited(widget.state.set(proofWordListKey, v ? '1' : '0'));
  }

  @override
  Map<String, Object?>? authoredSnapshot() {
    final game = _game;
    if (_phase != ProofPhase.playing || game == null || game.finished || _fw != null) return null;
    return {
      'v': 1,
      'level': game.level,
      'found': game.found.toList(),
      'errors': game.errors,
      'hints': game.hints,
      'hintCell': game.hintCell,
      'elapsedMs': (game.elapsedSec * 1000).round(),
    };
  }

  void _start({bool restoreTrail = false}) {
    // Филворды — только в личной игре и только там, где собрано поле (веб, `startGame`).
    final puzzle = !GamePreset.isPreset && _task == proofTaskFillwords ? _fwPuzzle : null;
    if (puzzle != null) {
      final cfg = fillwordsLevel(_ladder.level);
      // Строгий порядок сдачи — только при показанном списке: требовать «следующее по
      // списку» у того, кто списка не видит, — угадайка, а не трудность.
      _fw = FwRound(
        level: _ladder.level,
        puzzle: puzzle,
        order: orderForGame(cfg.order, _showWords),
        hintsAllowed: cfg.hints,
        timeLimitSec: cfg.timeLimitSec,
        nowMs: widget.clock ?? gameNow,
      )..begin();
    } else {
      _fw = null;
      _game!.begin();
      if (restoreTrail && hasAuthoredAttempt) {
        _game!.restoreTrail(savedAuthoredAttempt);
      }
    }
    setState(() {
      _phase = ProofPhase.playing;
      _wrongFlash = null;
    });
    // Часы партии тикают раз в секунду: на экране остаток времени (или прошедшее — у шага).
    _tick = gameInterval(const Duration(seconds: 1), () {
      if (!mounted || _phase != ProofPhase.playing) return;
      final fw = _fw;
      if (fw != null ? fw.timeUp : _game!.timeUp) {
        if (fw != null) {
          fw.stopByTime();
        } else {
          _game!.stopByTime();
        }
        _finish();
        return;
      }
      setState(() {});
    });
    saveAuthoredAttempt();
  }

  void _tap(int index) {
    if (_phase != ProofPhase.playing || isGameHeld()) return;
    final g = _game!;
    final out = g.tap(index);
    if (out == ProofTap.ignored) return;
    final right = out != ProofTap.wrong;
    unawaited(_answerFeedback.show('answer', right ? 'answer' : null, right: right));
    setState(() {
      // Вспышка на ошибке — оформление, а не партия: гасится обычным таймером.
      _wrongFlash = out == ProofTap.wrong ? index : null;
    });
    if (out == ProofTap.wrong) {
      _flash?.cancel();
      _flash = Timer(const Duration(milliseconds: proofWrongFlashMs), () {
        if (!mounted) return;
        setState(() => _wrongFlash = null);
      });
    }
    if (g.finished) {
      _finish();
    } else {
      saveAuthoredAttempt();
    }
  }

  /// Жест по полю филвордов: правило — в [FwRound], экран только перерисовывает и сдаёт.
  void _fwInput(FwOutcome Function(FwRound r) act) {
    final fw = _fw;
    if (fw == null || _phase != ProofPhase.playing || isGameHeld()) return;
    final out = act(fw);
    if (out != FwOutcome.none) {
      final right = out == FwOutcome.hit;
      unawaited(_answerFeedback.show('answer', right ? 'answer' : null, right: right));
    }
    setState(() {});
    if (fw.finished && fw.cleared) _finish();
  }

  void _hint() {
    if (_phase != ProofPhase.playing || isGameHeld()) return;
    final fw = _fw;
    final taken = fw != null ? fw.takeHintNow() : _game!.takeHint() != null;
    if (taken) {
      setState(() {});
      saveAuthoredAttempt();
    }
  }

  Future<void> _finish() async {
    _tick?.cancel();
    _flash?.cancel();
    final fw = _fw;
    final g = _game!;
    clearAuthoredAttempt();
    // Веха как в вебе: каждый третий ЗАСЧИТАННЫЙ уровень — бой «тапни гласную», потом итог. Веб
    // зовёт его из общего `finish` — и для букв, и для филвордов. Повторной сдачи партии нет:
    // сданная партия нажатия не берёт, часы остановлены строками выше.
    bool? boss;
    var counted = false;
    if (fw != null) {
      fw.finished = true;
      _doneSec = fw.finalSec;
      setState(() => _phase = ProofPhase.done);
      // Проход — поле разобрано ЦЕЛИКОМ: допуска «≥N %» у филвордов нет (веб `isCleared`).
      final details = fillwordsSessionDetails(fw, levelCondition: ProofLevel.of(fw.level).condition);
      final difficulty = '${fw.puzzle.rows}x${fw.puzzle.cols}';
      final mode = 'lvl${fw.level}';
      // Следующее поле — с новым зерном: повтор уровня той же раскладкой проверял бы память.
      _fwSeed = widget.fwSeed != null ? _fwSeed + 1 : Random().nextInt(1000000000) + 1;
      if (fw.cleared) {
        final win = await BossRound.countedWinThenBoss(context, _ladder,
            type: BossType.oddletter,
            color: const Color(0xFFA8EDEA),
            win: () => _ladder.win(
                score: fw.found,
                timeSeconds: _doneSec.round(),
                errors: fw.mistakes,
                difficulty: difficulty,
                mode: mode,
                details: details));
        counted = win.counted;
        boss = win.boss;
      } else {
        await _ladder.fail(
            score: fw.found,
            timeSeconds: _doneSec.round(),
            errors: fw.mistakes,
            difficulty: difficulty,
            mode: mode,
            details: details);
      }
    } else {
      _doneSec = g.finalSec;
      setState(() => _phase = ProofPhase.done);
      // Метки партии — как у веба: размер поля и уровень (у шага зарядки уровня нет).
      final difficulty = '${g.params.rows}x${g.params.cols}';
      final mode = g.preset ? null : 'lvl${g.level}';
      final details = proofSessionDetails(g);
      if (g.passed) {
        final win = await BossRound.countedWinThenBoss(context, _ladder,
            type: BossType.oddletter,
            color: const Color(0xFFA8EDEA),
            win: () => _ladder.win(
                score: g.found.length,
                timeSeconds: _doneSec.round(),
                errors: g.errors,
                difficulty: difficulty,
                mode: mode,
                details: details));
        counted = win.counted;
        boss = win.boss;
      } else {
        await _ladder.fail(
            score: g.found.length,
            timeSeconds: _doneSec.round(),
            errors: g.errors,
            difficulty: difficulty,
            mode: mode,
            details: details);
      }
    }
    if (!mounted || !identical(_game, g)) return;
    setState(() {
      _boss = boss;
      _countedWin = counted;
      _outcomeReady = true;
    });
  }

  Widget _outcome(ProofGame game, FwRound? fw) {
    final played = fw?.level ?? game.level;
    final passed = fw?.cleared ?? game.passed;
    return LevelResult.rankedRound(
      passed: passed,
      countedWin: _countedWin,
      settled: _outcomeReady,
      playedLevel: played,
      ladder: _ladder,
      reportTitle: GamePreset.isWarmup ? L.t('done') : null,
      titleKey: const Key('proof-verdict'),
      next: () {
        if (passed && _ladder.lastUnlock?.from != played) {
          _ladder.selectForSetup(played);
        }
        setState(_reset);
        _start();
      },
      settings: () => setState(_reset),
      details: Column(mainAxisSize: MainAxisSize.min, children: [
        if (fw != null)
          Text('${L.t('label_words')}: ${fw.found}/${fw.total} · ${L.t('hud_errors')}: ${fw.mistakes}',
              key: const Key('proof-fw-result'))
        else ...[
          Text('${L.t('label_found')}: ${game.found.length}/${game.grid.total} · '
              '${L.t('hud_errors')}: ${game.errors}'),
          Text('${L.t('hud_missed')}: ${game.omissionPct}%', key: const Key('proof-omission')),
        ],
        BossOutcomeLine(_boss),
      ]),
    );
  }

  /// Примеры разбора: клетка С искомой буквой и клетка без неё.
  ///
  /// ⚠️ Буквы берутся из ЭТОЙ партии (`grid.targets` и её же алфавит), а не
  /// придуманные: на высоких уровнях целей две, и разбор с одной показывал бы
  /// задачу легче настоящей.
  List<DemoTrial> _demoTrials() {
    final g = _game;
    if (g == null) return const [];
    // 🔴 ДО НАЧАЛА ПАРТИИ ПОЛЯ ЕЩЁ НЕТ: `grid` заполняется в `begin()`, а разбор
    // нужен ИМЕННО ДО — объяснять правило после старта поздно, время уже идёт.
    // Поэтому, если поля нет, оно собирается тем же `buildGrid` и теми же
    // параметрами уровня: буквы будут настоящие, а не придуманные.
    final grid = g.grid.targets.isNotEmpty
        ? g.grid
        : buildGrid(
            rows: g.params.rows,
            cols: g.params.cols,
            alphabet: g.alphabet,
            rnd: Random(_ladder.level).nextDouble,
          );
    final targets = grid.targets;
    if (targets.isEmpty) return const [];
    final other = grid.letters.firstWhere(
      (l) => !targets.contains(l),
      orElse: () => '·',
    );
    final rule = '${L.t('proofreadingDesc')}: ${targets.join(', ')}';
    return [
      for (final t in targets)
        DemoTrial(text: t, answer: L.t('demoPress'), rule: rule),
      DemoTrial(text: other, answer: L.t('demoHold'), rule: rule),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final g = _game;
    if (g == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_seriesOn && _serData != null && _pool != null) {
      return ProofSeriesPlay(
        key: ValueKey('series-$_serSeed'),
        state: widget.state,
        data: _serData!,
        words: _pool!,
        ladderLevel: _ladder.level,
        seed: _serSeed,
        clock: widget.clock,
        onExit: _closeSeries,
      );
    }
    final fw = _fw;
    // До начала часы не идут, на итоге — замирают: `elapsedSec` до `begin()` и после конца
    // считал бы от нуля эпохи или дальше.
    final elapsed = switch (_phase) {
      ProofPhase.ready => 0.0,
      ProofPhase.playing => fw?.elapsedSec ?? g.elapsedSec,
      ProofPhase.done => _doneSec,
    };
    // Разбор — про буквы: у филвордов он показал бы не то задание.
    final letters = _task == proofTaskLetters || GamePreset.isPreset;
    // На настройке шапка — про ВЫБРАННОЕ задание: иначе при филвордах она называла бы лимит и
    // цели букв, а строка уровня под ней — свои (замер кадром 07.10: «64» и «0/0» против «75 с»).
    final readyFw = _phase == ProofPhase.ready && !letters;
    final limit = fw?.timeLimitSec ?? (readyFw ? fillwordsLevel(_ladder.level).timeLimitSec : g.params.timeLimitSec);
    final left = (limit - elapsed).clamp(0, limit.toDouble());
    final personalSetup = _phase == ProofPhase.ready && !GamePreset.autostart && !GamePreset.isTransit;
    final canStart = !readyFw || _fwPuzzle != null;
    return GameShell(
      title: L.t('proofreading'),
      timeProgress: _phase == ProofPhase.playing && limit > 0
          ? GameTimeProgress(
              elapsedMs: (elapsed * 1000).round(),
              totalMs: limit * 1000,
            )
          : null,
      allowPause: !personalSetup,
      startAction: personalSetup ? GameStartAction(onTap: canStart ? _start : null) : null,
      hud: [
        HudItem(label: L.t('level'), value: '${_ladder.level}', icon: Icons.flag_outlined),
        // Шаг зарядки идёт без лимита — в шапке прошедшее время, как у веба.
        limit > 0
            ? HudItem(label: L.t('timeLeftLabel'), value: '${left.round()}', icon: Icons.timer_outlined)
            : HudItem(label: L.t('time'), value: hudTime(elapsed, L.t('secShort')), icon: Icons.timer_outlined),
        // У филвордов главный счётчик — СЛОВА (отчёт Дениса 23.08: «непонятно, сколько слов ждёт»).
        fw != null
            ? HudItem(label: L.t('label_words'), value: '${fw.found}/${fw.total}', icon: Icons.check)
            : readyFw
                ? HudItem(label: L.t('label_words'), value: '0/${_fwPuzzle?.words.length ?? 0}', icon: Icons.check)
                : HudItem(label: L.t('label_found'), value: '${g.found.length}/${g.grid.total}', icon: Icons.check),
        HudItem(label: L.t('hud_errors'), value: '${fw?.mistakes ?? g.errors}', icon: Icons.close),
      ],
      onLesson: !letters || _demoTrials().isEmpty
          ? null
          : () => openDemoLesson(context, title: L.t('proofreading'), trials: _demoTrials()),
      field: (context, h) => AnswerMark(
        feedback: _answerFeedback,
        value: 'answer',
        child: _phase == ProofPhase.playing && fw != null
          ? FwField(
              round: fw,
              showWords: _showWords,
              taskLine: _fwStrings?.task ?? '',
              height: h,
              onTouch: (c) => _fwInput((r) => r.touch(c)),
              onDrag: (c) => _fwInput((r) => r.drag(c)),
              onRelease: () => _fwInput((r) => r.release()),
            )
          : _Field(
              game: g,
              phase: _phase,
              wrongFlash: _wrongFlash,
              outcome: _phase == ProofPhase.done ? _outcome(g, fw) : null,
              height: h,
              script: _script,
              setupLead: !personalSetup ? null : GameSetupLead(
                slug: 'proofreading',
                art: proofModeThumb(_task, widget.state.activeProfile),
                icon: Icons.manage_search,
                preview: _setupField(g, fillwords: readyFw),
                previewHeight: _setupPreviewHeight,
                trail: LadderSetupTrail(
                  ladder: _ladder,
                  current: _ladder.level,
                  onPick: (level) => setState(() {
                    _ladder.selectForSetup(level);
                    _reset();
                  }),
                ),
              ),
              setup: _SetupChoice(
                task: _task,
                fwAvailable: _fwAvailable,
                fwStrings: _fwStrings,
                fwPuzzle: _task == proofTaskFillwords ? _fwPuzzle : null,
                fwLevel: fillwordsLevel(_ladder.level),
                diagonals: _diagonals,
                showWords: _showWords,
                langNames: _langNames,
                onTask: _pickTask,
                onDiagonals: _pickDiagonals,
                onShowWords: _pickShowWords,
                seriesStrings: _serData?.strings(L.locale),
                senseAvailable: _senseAvailable,
                senseLocales: _serData?.locales ?? const [],
                seriesEntry: proofSeriesEntry(_serProgress, fillwordsLevel(_ladder.level).rows),
                onSeries: () => unawaited(_openSeries()),
                profileId: widget.state.activeProfile,
              ),
              onScript: _pickScript,
              onStart: _start,
              onTap: _tap,
            ),
        ),
      // Подсказка — служебное действие, значком под полем (у веба — в шапке, `GameAuxBar`).
      auxRow: _phase == ProofPhase.playing
          ? AuxBar(children: [
              fw != null
                  ? AuxAction(
                      key: const Key('proof-hint'),
                      icon: Icons.lightbulb_outline,
                      label: L.t('btn_hint'),
                      tint: const Color(0xFFB45309),
                      count: fw.hintsLeft,
                      onPressed: fw.hintsLeft > 0 && !fw.finished ? _hint : null,
                    )
                  : AuxAction(
                      key: const Key('proof-hint'),
                      icon: Icons.lightbulb_outline,
                      label: L.t('btn_hint'),
                      tint: const Color(0xFFB45309),
                      count: ProofGame.maxHints - g.hints,
                      onPressed: g.hints < ProofGame.maxHints && g.found.length < g.grid.total ? _hint : null,
                    ),
            ])
          : null,
    );
  }
}

/// Выбор задания и его настроек на экране настройки — одним пакетом, чтобы поле не тащило
/// десяток параметров по одному.
class _SetupChoice {
  const _SetupChoice({
    required this.task,
    required this.fwAvailable,
    required this.fwStrings,
    required this.fwPuzzle,
    required this.fwLevel,
    required this.diagonals,
    required this.showWords,
    required this.langNames,
    required this.onTask,
    required this.onDiagonals,
    required this.onShowWords,
    required this.seriesStrings,
    required this.senseAvailable,
    required this.senseLocales,
    required this.seriesEntry,
    required this.onSeries,
    required this.profileId,
  });

  final String task;
  final bool fwAvailable;
  final FillwordsStrings? fwStrings;

  /// Собранное поле филвордов — для строки уровня (число слов); `null` — словарь ещё грузится.
  final FillwordsPuzzle? fwPuzzle;
  final FillwordsLevelCfg fwLevel;
  final bool diagonals;
  final bool showWords;
  final LangNames langNames;
  final ValueChanged<String> onTask;
  final ValueChanged<bool> onDiagonals;
  final ValueChanged<bool> onShowWords;

  /// Дверь серии: подписи, есть ли категории на языке, где они есть, вход и поля блоков.
  final ProofSeriesStrings? seriesStrings;
  final bool senseAvailable;
  final List<String> senseLocales;
  final ({int level, Map<String, int> perBlock}) seriesEntry;
  final VoidCallback onSeries;
  /// Профиль — для стиля картинок режима.
  final String profileId;

  bool get fillwords => task == proofTaskFillwords;
}

class _Field extends StatelessWidget {
  const _Field({
    required this.game,
    required this.phase,
    required this.wrongFlash,
    required this.outcome,
    required this.height,
    required this.script,
    required this.setupLead,
    required this.setup,
    required this.onScript,
    required this.onStart,
    required this.onTap,
  });

  final ProofGame game;

  final ProofPhase phase;
  final int? wrongFlash;
  final Widget? outcome;

  /// Высота поля приходит числом от каркаса — доска не считается от окна.
  final double height;
  final String script;
  final Widget? setupLead;
  final _SetupChoice setup;
  final ValueChanged<String> onScript;
  final VoidCallback onStart;
  final void Function(int) onTap;

  @override
  Widget build(BuildContext context) {
    switch (phase) {
      case ProofPhase.ready:
        return _ready(context);
      case ProofPhase.done:
        return SizedBox(height: height, child: outcome);
      case ProofPhase.playing:
        return _proofBoard(
          game.grid,
          game.params,
          height: height,
          found: game.found,
          wrongFlash: wrongFlash,
          hintCell: game.hintCell,
          onTap: onTap,
        );
    }
  }

  Widget _ready(BuildContext context) {
    final p = game.params;
    final text = Theme.of(context).textTheme;
    final s = setup;
    final fws = s.fwStrings;
    // В шаге зарядки партия всегда буквами — и настройка показывает буквы.
    final fillwords = s.fillwords && !game.preset;
    Widget chips<T>(List<(T, String, String)> options, T value, ValueChanged<T> onPick) => Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (v, label, key) in options)
              ChoiceChip(key: Key(key), label: Text(label), selected: v == value, onSelected: (_) => onPick(v)),
          ],
        );
    final cfg = s.fwLevel;
    return SizedBox(
      height: height,
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ?setupLead,
                    Text('${L.t('level')} ${game.level}', style: text.titleLarge),
                    const SizedBox(height: 8),
                    Text(fillwords && fws != null ? fws.rules : L.t('proofreadingDesc'),
                        key: const Key('proof-rules'), textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    // Задание: искать знак (корректура) или слово (филворды).
                    if (fws != null && !game.preset) ...[
                      if (s.fwAvailable) ...[
                        Text(L.t('mode'), style: text.labelLarge),
                        const SizedBox(height: 6),
                        // Картинка режима — чтобы выбор читался глазом (веб `превьюРежимаКорректуры`):
                        // филворды — змейка по полю букв, корректура — поиск знака; стиль — по профилю.
                        Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
                          for (final (v, label, key) in [
                            (proofTaskLetters, L.t('proofreading'), 'proof-task-letters'),
                            (proofTaskFillwords, fws.modeName, 'proof-task-fillwords'),
                          ])
                            ChoiceChip(
                              key: Key(key),
                              avatar: ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: Image.asset(
                                  proofModeThumb(v, s.profileId),
                                  key: Key('$key-thumb'),
                                  width: 28,
                                  height: 28,
                                  fit: BoxFit.cover,
                                  excludeFromSemantics: true,
                                ),
                              ),
                              label: Text(label),
                              selected: v == s.task,
                              onSelected: (_) => s.onTask(v),
                            ),
                        ]),
                      ] else
                        // 🔴 Честный отказ вместо пустого экрана: словаря на этом языке нет —
                        // пишем прямо, где режим уже работает.
                        Text(
                          interpolate(fws.noDictionary,
                              {'langs': fillwordsLocales.map(s.langNames.name).join(', ')}),
                          key: const Key('proof-fw-nodict'),
                          style: text.bodySmall,
                          textAlign: TextAlign.center,
                        ),
                      const SizedBox(height: 12),
                    ],
                    if (fillwords) ...[
                      // Как ведётся линия — виден только у филвордов: у букв линии нет вовсе.
                      Text(L.t('fwLineLabel'), style: text.labelLarge),
                      const SizedBox(height: 6),
                      chips<bool>([
                        (true, L.t('fwDiagonals'), 'proof-fw-diag'),
                        (false, L.t('fwStraight'), 'proof-fw-straight'),
                      ], s.diagonals, s.onDiagonals),
                      const SizedBox(height: 8),
                      // Список слов — ДРУГОЙ вид упражнения (узнавание вместо порождения),
                      // просьба Дениса 06.09.2026.
                      Material(
                        type: MaterialType.transparency,
                        child: CheckboxListTile(
                          key: const Key('proof-fw-words'),
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          dense: true,
                          value: s.showWords,
                          onChanged: (v) => s.onShowWords(v ?? false),
                          title: Text(L.t('fwShowWords'), style: text.labelLarge),
                          subtitle: Text(L.t('fwShowWordsHint')),
                        ),
                      ),
                    ] else ...[
                      // Письменность — выпадающим списком, как у веба (задача 6552ffb5: семь
                      // плашек вставали в четыре ряда).
                      Text(L.t('scriptLabel'), style: text.labelLarge),
                      DropdownButton<String>(
                        key: const Key('proof-script'),
                        value: script,
                        items: [
                          for (final id in [...ProofScripts.current.byId.keys, proofDigits])
                            DropdownMenuItem(value: id, key: Key('proof-script-$id'), child: Text(proofScriptLabel(id))),
                        ],
                        onChanged: (v) {
                          if (v != null) onScript(v);
                        },
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      fillwords
                          ? (s.fwPuzzle == null || fws == null
                              ? ''
                              : interpolate(fws.levelLine, {
                                  'rows': s.fwPuzzle!.rows,
                                  'cols': s.fwPuzzle!.cols,
                                  'words': s.fwPuzzle!.words.length,
                                  'sec': cfg.timeLimitSec,
                                }))
                          // У шага зарядки лимита нет — строка без него, а не «лимит 0 с».
                          : (p.timeLimitSec > 0
                              ? L.t('proofLvlParams')
                                  .replaceAll('{r}', '${p.rows}')
                                  .replaceAll('{c}', '${p.cols}')
                                  .replaceAll('{w}', '${p.timeLimitSec}')
                              : '${p.rows}×${p.cols}'),
                      key: const Key('proof-params'),
                      style: text.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                    if (!game.preset) ...[
                      const SizedBox(height: 6),
                      Text(
                          fillwords && fws != null
                              ? fws.pass
                              : L.t('proofPass').replaceAll('{p}', '${(p.minFoundPct * 100).round()}'),
                          style: text.bodySmall,
                          textAlign: TextAlign.center),
                    ],
                    // СЕРИЯ ИЗ ТРЁХ БЛОКОВ — отдельная дверь, а не третья кнопка задания: она меняет
                    // саму партию — три задания подряд по одному полю и один общий разбор.
                    if (!game.preset && s.seriesStrings != null) ...[
                      const SizedBox(height: 16),
                      if (s.senseAvailable) ...[
                        FilledButton.tonalIcon(
                          key: const Key('proof-series-door'),
                          onPressed: s.onSeries,
                          icon: const Icon(Icons.layers_outlined),
                          label: Text(s.seriesStrings!.entry),
                        ),
                        const SizedBox(height: 6),
                        Text(interpolate(s.seriesStrings!.startsAt, {'size': s.seriesEntry.level}),
                            key: const Key('proof-series-starts'), style: text.bodySmall, textAlign: TextAlign.center),
                        // Прежние поля блоков названы ЯВНО: старт с минимума иначе читается как откат.
                        Text(
                            interpolate(s.seriesStrings!.yourLevels, {
                              for (final k in proofSeriesPlan) k: '${s.seriesEntry.perBlock[k]}×${s.seriesEntry.perBlock[k]}',
                            }),
                            style: text.bodySmall,
                            textAlign: TextAlign.center),
                      ] else
                        // 🔴 Честный отказ вместо спрятанной кнопки: «Смысл» живёт на словаре с
                        // категориями, а он есть не на всех языках.
                        Text(
                          interpolate(s.seriesStrings!.noSense, {'langs': s.senseLocales.map(s.langNames.name).join(', ')}),
                          key: const Key('proof-series-nosense'),
                          style: text.bodySmall,
                          textAlign: TextAlign.center,
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (setupLead == null) Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
            // Филворды ждут словаря: «Начать» раньше него дало бы буквы вместо слов.
            child: FilledButton(
                onPressed: fillwords && s.fwPuzzle == null ? null : onStart, child: Text(L.t('start'))),
          ),
        ],
      ),
    );
  }
}

Widget _proofBoard(
  ProofGrid grid,
  ProofLevel params, {
  required double height,
  Set<int> found = const {},
  int? wrongFlash,
  int? hintCell,
  ValueChanged<int>? onTap,
  String keyPrefix = 'proof',
}) => SizedBox(
  height: height,
  child: LayoutBuilder(builder: (context, box) {
    const headerH = 44.0;
    final byWidth = (box.maxWidth - 8) / params.cols;
    final byHeight = (box.maxHeight - headerH - 8) / params.rows;
    final cell = min(byWidth, byHeight).floorToDouble();
    return Column(
      children: [
        SizedBox(
          height: headerH,
          child: Center(
            child: Text(
              '${L.t('find')}: ${grid.targets.join('  ')}',
              key: Key('$keyPrefix-targets'),
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
          ),
        ),
        SizedBox(
          width: cell * params.cols,
          height: cell * params.rows,
          child: GridView.builder(
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: params.cols,
            ),
            itemCount: grid.letters.length,
            itemBuilder: (_, i) => _Cell(
              letter: grid.letters[i],
              index: i,
              found: found.contains(i),
              wrong: wrongFlash == i,
              hinted: hintCell == i && !found.contains(i),
              size: cell,
              keyPrefix: keyPrefix,
              onTap: onTap == null ? null : () => onTap(i),
            ),
          ),
        ),
      ],
    );
  }),
);

/// Цвет подсказанной клетки — веба (`#fbbf24`): тот же, что у плиток задания в шапке.
const Color proofHintColor = Color(0xFFFBBF24);

class _Cell extends StatelessWidget {
  const _Cell({
    required this.letter,
    required this.index,
    required this.found,
    required this.wrong,
    required this.hinted,
    required this.size,
    required this.onTap,
    required this.keyPrefix,
  });

  final String letter;
  final int index;
  final bool found;
  final bool wrong;
  final bool hinted;
  final double size;
  final VoidCallback? onTap;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) => TapLatency(
        where: 'Flutter/Proofreading',
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            key: Key('$keyPrefix-cell-$index'),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: found
                  ? const Color(0x3322C55E)
                  : (hinted ? proofHintColor : (wrong ? const Color(0x33EF4444) : Colors.transparent)),
              border: Border.all(width: 0.5, color: Theme.of(context).dividerColor),
            ),
            child: FittedBox(
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: Text(
                  letter,
                  style: TextStyle(
                    fontWeight: found ? FontWeight.w900 : FontWeight.w500,
                    color: found ? const Color(0xFF22C55E) : (hinted ? Colors.black : null),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}
