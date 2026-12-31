import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import '../../shell/direction_pad.dart';
import '../../shell/board_tile_style.dart';
import 'package:flutter/material.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/aux_action.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_clock.dart';
import '../../shell/game_rules.dart';
import '../../shell/generator/contract.dart';
import '../../shell/generator/engine.dart';
import '../../shell/generator/ladder_pool.dart';
import '../../shell/generator/shadow.dart';
import '../../shell/generator/store.dart';
import '../../shell/game_shell.dart';
import '../../shell/game_colors.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/l10n.dart';
import '../../shell/level_result.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_transition.dart';
import '../../shell/puzzle_solution_preview.dart';
import '../../shell/resume_store.dart';
import '../../shell/session_report.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import 'mine_variants/screen.dart';
import '../../shell/trail/progress.dart';
import '../../shell/lesson.dart';
import '../../shell/lesson_player.dart';
import '../chess_diogen/board.dart';
import '../chess_diogen/screen.dart';
import '../diogen/entry_lessons.dart' show diogenGardenLesson;
import '../sudoku/trail_credit.dart';
import '../sudoku/trail_sources.dart';
import 'domino_sums/screen.dart';
import 'engine.dart';
import 'fixed_task.dart';
import 'gardens.dart';
import 'frame.dart';
import 'recovery.dart';
import 'lesson.dart';
import 'mistakes.dart';
import 'ladder.dart';
import 'map_boundaries/screen.dart';
import 'one_map.dart';
import 'same_game_goal.dart';
import 'shikaku.dart';
import 'shikaku_board.dart';
import 'shikaku_legacy.dart';
import 'size_ladder.dart';
import 'soft_entry.dart';
import 'soft_entry_demo.dart';
import 'slide_fixed_boards.dart';
import 'solution_playback.dart';
import 'step_title.dart';
import 'sprite_atlas.dart';
import 'undead_glyph.dart';
import 'zoom.dart';
import 'board_surface.dart';

// These engines draw a decorative apron beyond a fixed playing area.
// Keep this opt-in: in other puzzles the outer area may contain live controls
// or pieces that have not yet appeared in the first frame.
const _tightBoardModes = {
  'Map', 'Inertia', 'Flip', 'Fifteen', 'Net', 'Slant',
  'Pearl', 'Loopy', 'Galaxies', 'Slide', 'Solo', 'Keen',
};

/// ГОЛОВОЛОМКИ ТЭТХЭМА на общем каркасе: один экран на все режимы.
///
/// 🔴 ДВИЖОК ЧУЖОЙ И ОСТАЁТСЯ ЧУЖИМ. Доску считает C-движок автора (`engine.dart`,
/// dart:ffi), рисунок приходит потоком примитивов и кладётся на холст (`frame.dart`),
/// ввод уходит обратно в движок. Экран не знает правил игры — и не должен: правил
/// сорок две штуки, и все они уже написаны.
///
/// Прогресс лежит под тем же ключом, что у веб-версии:
/// `psygames_puzzles_<режим строчными>_level_<профиль>`.
class PuzzlesScreen extends StatefulWidget {
  const PuzzlesScreen({
    super.key,
    required this.state,
    required this.mode,
    this.libraryPath,
    this.seed,
    this.fixedTask,
    this.gardens,
  }) : assert(gardens == null || (mode == 'Rectangles' && fixedTask == null));

  final SharedState state;

  /// Имя режима из `puzzleModes` — «Solo», «Towers» и так далее.
  final String mode;

  /// Где лежит библиотека движка — ТОЛЬКО для настольных сборок и проб.
  ///
  /// На телефоне пути нет и быть не может: на iOS движок влинкован в само
  /// приложение, на Android лежит в APK и открывается по имени. Поэтому здесь
  /// `null`, а выбор делает [TathamEngine.openPlatform].
  final String? libraryPath;

  /// Зерно раздачи — ТОЛЬКО для проб. Без него код «Угадай кода» случаен, и проба хода
  /// 1-2-3 на ступени 4 цвета × 3 места выигрывала партию в одном прогоне из 64 (плавающая
  /// guess_input_test, 08.10.2026). В игре — `null`, зерно от часов.
  final int? seed;
  final FixedPuzzleTask? fixedTask;
  final GardensBoard? gardens;

  @override
  State<PuzzlesScreen> createState() => _PuzzlesScreenState();

  /// Движок открытого экрана — ТОЛЬКО для проб: ход надёжно виден лишь по позиции в истории
  /// (`statePos`), а кадр движок отдаёт чуть разным и без ввода (замер 01.10.2026: два
  /// draw() подряд у «Куба», «Инерции», «Сети» не совпадают).
  @visibleForTesting
  static TathamEngine? debugEngine;

  /// Режимы, где второе действие — заметки в клетке (карандаш автора):
  /// подпись «Пометки» и значок карандаша на всех путях, механика не меняется
  /// (отзыв 21.12.2026, эталон — множественное, как в Судоку). У «Карты» тот же
  /// ключ второго действия, но жест штрихует целую область — она осознанно
  /// остаётся «Карандашом».
  static const pencilNotesModes = {'Solo', 'Towers', 'Unequal', 'Keen', 'Undead'};

  /// Второе действие режима — заметки в клетке, а не штриховка области («Карта»).
  static bool pencilNotes(PuzzleMode mode) =>
      mode.secondKey == 'puzzleSecondPencil' &&
      pencilNotesModes.contains(mode.engineName);

  /// Подпись второго действия в панели под доской; `null` — действия нет.
  static String? auxSecondLabelKey(PuzzleMode mode) =>
      pencilNotes(mode) ? 'sudokuPencilMode' : mode.touchSecondKey;

  /// Подпись второй кнопки курсорного пульта.
  static String padSecondLabelKey(PuzzleMode mode) => pencilNotes(mode)
      ? 'sudokuPencilMode'
      : (mode.secondPickKey ?? mode.secondKey ?? 'puzzleSecondAction');
}

class _PuzzlesScreenState extends State<PuzzlesScreen> with WidgetsBindingObserver {
  /// ⚠️ Карточка режима приходит ИЗ АССЕТА, а первый кадр рисуется раньше. Поле
  /// было `late` — и экран падал LateInitializationError на первом же кадре.
  /// Пусто значит «ещё грузится», и это честное состояние, а не сбой.
  PuzzleMode? _modeOrNull;
  PuzzleMode get _mode => _modeOrNull!;
  late String _progressKey;

  /// Единая карта: лёгкие поля и обычные уровни одним списком. Пусто — у режима
  /// одна дорожка, либо это тропа или зарядка со своими номерами.
  PuzzleMapStore? _map;
  String _mapScope = 'level:1';

  /// Идёт уровень из дорожки размеров.
  bool get _onSizeStep => _map?.at(_ladder.level).size ?? false;
  late LevelLadder _ladder;
  late final _feedback = AnswerFeedback(widget.state);
  TathamEngine? _engine;
  int _gameIndex = -1;

  /// Ступени ЭТОГО режима: своя лестница из `modes.json` либо меню движка.
  /// Заполняется в [_boot] после открытия игры — до этого числа ступеней не знает
  /// никто, потому что у 28 режимов оно живёт внутри движка (см. [resolveSteps]).
  List<PuzzleStep> _steps = const [];

  /// Клетки решения нынешней раздачи — для подсветки ошибки сразу (`mistakes.dart`).
  /// Пусто — режим без мгновенной ошибки или решить не вышло.
  Map<String, int> _solution = const {};

  PuzzleFrame _frame = const PuzzleFrame([], []);
  Map<PuzzlePiece, ui.Image> _sprites = const {};
  Map<int, PuzzleSpriteStamp> _spriteStamps = const {};
  Rect? _viewport;
  SlideArt? _slideArt;
  SokobanArt? _sokobanArt;
  List<List<int>> _palette = const [];
  ({int w, int h}) _size = (w: 0, h: 0);
  String _status = '';
  bool _won = false;

  /// Осталось плиток — только у ступеней с целью ([PuzzleStep.goal]).
  int? _left;
  int? _goal;

  /// Цель доски, которая лежит на столе. Подготовительная доска мягкого входа меньше доски
  /// уровня, поэтому ступень сверяется по параметрам, а не только по номеру.
  int? _goalOf(String params) {
    if (_mode.engineName != 'Same Game') return null;
    final own = _mode.steps.elementAtOrNull(_dealLevel - 1);
    if (own?.params == params) return own!.goal;
    return _mode.steps.where((s) => s.params == params).firstOrNull?.goal;
  }

  bool? _countedWin;
  String? _failure;

  /// Нужна панель восстановления: явный статус −1 («Заливка», «Угадай код»)
  /// либо обратимый тупик с нулевым статусом («Сапёр», «Инерция», «Снос групп»).
  /// В статистику идут только исходы движка; тупик сам по себе не выдуманный fail.
  bool _lost = false;
  // Undo remains useful after a defeat, but it must not award a second result for
  // the same attempt. Only a fresh deal starts a competitive attempt again.
  bool _resultRecorded = false;
  bool _reviewAfterLoss = false;

  /// Нажато «Показать решение». Решённая решателем доска — не победа, а РАЗБОР (веб,
  /// puzzles.tsx: ступень не растёт и не падает). До 30.09.2026 нативный экран считал её
  /// победой и поднимал ступень — отчёты 8a1b20d6 и 67561a7f были про тот же исход в вебе.
  bool _solverUsed = false;

  /// Показ решения ходами: кадры пути и номер показанного. Движок уже на решённой доске.
  List<List<String>> _solutionFrames = const [];
  int _solutionAt = 0;
  GameTimer? _solutionTimer;

  /// Ступень, на которой розданы доска и партия: после победы лестница уже шагнула.
  int _dealLevel = 1;
  TrailSourceKey? _introSource;
  final _attemptTime = GameAttemptTime();
  late final String _profile;
  ResumeStore? _resume;
  ShikakuRound? _shikaku;
  Future<void> _shikakuWrites = Future.value();
  bool _shikakuSaveFailed = false;
  int? _lastSavedPos;
  bool _lastSavedLesson = false;
  bool _lastSavedSecond = false;

  /*
   * 🔴 МЯГКИЙ ВХОД — ОДИН ШАГ ТРОПЫ ИЗ ФАЗ (контракт от 21.12.2026).
   *
   * Новая механика открывается фазами одного шага: показ одного хода на
   * учебном фрагменте → самостоятельная тренировка → зачётная доска. Пока идёт
   * подготовка, лестница, звёзды, отчёт о партии, генератор исходов и номер
   * шага о ней не узнают; ровно один исход даёт самостоятельная зачётная доска.
   * Фаза и раздача сохраняются своей версией в [_softResume] — старые записи
   * `puzzles_native_*` не читаются и не перепривязываются, а доказанно
   * освоивших отметка [SoftEntryPlan.doneKey] назад не возвращает.
   */
  SoftEntryPlan? _softEntry;
  int _softPhase = 0;
  ResumeStore? _softResume;

  /// Подготовительная доска решена — ждём «Дальше» без исхода и без звёзд.
  bool _softPhaseDone = false;

  /// Доска, реально розданная сейчас: у фазы подготовки она мельче первой
  /// ступени лестницы, и подпись/HUD обязаны показывать честный размер.
  PuzzleStep? _liveStep;

  /// Хранилище незаконченной попытки: у мягкого входа своё, версионированное.
  ResumeStore? get _activeResume => _softEntry != null ? _softResume : _resume;

  /*
   * 🔴 ТЕНЬ ГЕНЕРАТОРА НА ВСЕ 42 РЕЖИМА (звено 2 цепочки генератора, задача 543d853c).
   * Человек играет прежнюю лестницу, а генератор рядом пишет, какую ступень выбрал бы,
   * и учит рейтинг игрока на настоящих исходах — ровно так, как эталон «Судоку» (§10
   * шаг 2). Прописанные ключи уровня не трогаются: у генератора свои
   * (`psygames_puzzles_<движок>_adaptive_*`), проба `puzzles_generator_test.dart`.
   */
  List<Template> _genPool = const [];
  GeneratorShadow? _shadow;
  Template? _given;
  String _eventId = '';

  @override
  void initState() {
    super.initState();
    _profile = widget.state.activeProfile;
    WidgetsBinding.instance.addObserver(this);
    _boot();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _saveResume(forceClock: true);
  }

  /// ⚠️ Карточки режимов теперь ГРУЗЯТСЯ (ассет, собранный из веб-моста), а не
  /// лежат в коде — значит режим нельзя взять синхронно в initState. Раньше
  /// `puzzleModes[widget.mode]!` падал бы восклицательным знаком на незнакомом
  /// имени; теперь незнакомое имя — это честная надпись на экране, а не сбой.
  Future<void> _prepareMode() async {
    await PuzzleModes.load();
    final mode = PuzzleModes.all[widget.mode];
    if (mode == null) {
      if (mounted) setState(() => _failure = L.f('puzzleErrUnknownMode', {'mode': widget.mode}));
      return;
    }
    _modeOrNull = mode;
  }

  Future<void> _boot() async {
    await _prepareMode();
    if (!mounted || _failure != null) return;
    if (const {'Tents', 'Undead', 'Slide', 'Sokoban'}.contains(_mode.engineName)) {
      unawaited(_loadSprites());
    }
    try {
      final engine = TathamEngine.openPlatform(path: widget.libraryPath);
      final index = engine.indexOf(_mode.engineName);
      if (index < 0) {
        setState(() => _failure = L.f('puzzleErrNoGame', {'game': _mode.engineName}));
        return;
      }
      // ⚠️ ПОРЯДОК ВАЖЕН: ступени известны только после открытия игры, а потолок
      // лестницы обязан быть настоящим. Прежде лестница строилась ДО движка и у
      // 28 режимов получала выдуманный потолок 999 — уровень рос в пустоту.
      final garden = widget.gardens;
      final map = garden != null || GamePreset.isWarmup || GamePreset.isTransit || widget.fixedTask != null ||
              puzzleSizeLadder(_mode.engineName).isEmpty
          ? const <PuzzleMapStep>[]
          : puzzleOneMap(_mode.engineName, resolveSteps(_mode, engine, index));
      final fixed = widget.fixedTask;
      final trailSteps = garden != null
          ? [for (final board in _gardenCourse) PuzzleStep('', board.params, const [])]
          : fixed != null
          ? [PuzzleStep('', fixed.params, const [], fixed.seed)]
          : GamePreset.sudokuTrailIntro
          ? puzzleSizeLadder(_mode.engineName)
          : GamePreset.isTransit && GamePreset.flag('sudokuCountingTrail')
              ? sudokuCountingTrailSteps(_mode.engineName)
              : const <PuzzleStep>[];
      await _loadLadder(engine, index, map: map, trailSteps: trailSteps);
      if (!mounted) return;
      PuzzlesScreen.debugEngine = engine;
      setState(() {
        _engine = engine;
        _gameIndex = index;
        _canSolve = garden == null && engine.canSolve(index);
      });
      _deal(restore: true);
    } catch (e) {
      // ⚠️ Библиотеки может не быть (сборка под платформу — отдельная задача).
      // Тогда экран честно говорит об этом, а не показывает вечную загрузку.
      if (mounted) setState(() => _failure = L.f('puzzleErrEngineLoad', {'error': '$e'}));
    }
  }

  Future<void> _loadLadder(TathamEngine engine, int index, {
    List<PuzzleMapStep> map = const [],
    List<PuzzleStep> trailSteps = const [],
  }) async {
    final one = _map = map.isEmpty
        ? null
        : PuzzleMapStore(widget.state, _mode, map, profile: _profile);
    _steps = trailSteps.isNotEmpty
        ? trailSteps
        : one != null
        ? [for (final entry in map) entry.step]
        : resolveSteps(_mode, engine, index);
    _progressKey = widget.gardens == null ? _mode.levelKey : gardensGameId;
    final fixed = widget.fixedTask;
    if (fixed != null && GamePreset.isTransit) {
      final id = base64Url.encode(utf8.encode(fixed.id)).replaceAll('=', '');
      final storageScope = switch (GamePreset.str('ladderGame')) {
        'search_hub_trail' => 'search',
        'counting_hub_trail' => 'counting',
        'chess_hub_trail' => 'chess',
        'sorting_hub_trail' => 'sorting',
        _ => 'spatial',
      };
      _resume = ResumeStore(
        widget.state, 'puzzles_${storageScope}_$id', 1, profile: _profile,
      );
    } else if (!GamePreset.isWarmup && !GamePreset.isTransit && widget.seed == null) {
      _resume = ResumeStore(widget.state, 'puzzles_native_$_progressKey', 1, profile: _profile);
    } else {
      _resume = null;
    }
    _genPool = trailSteps.isEmpty
        ? ladderPool(gameId: _progressKey, stepKeys: [for (final s in _steps) s.templateKey])
        : const [];
    _shadow = trailSteps.isEmpty
        ? GeneratorShadow(GeneratorStore(widget.state, gameId: _progressKey))
        : null;
    final levelStore = SharedLevelStore(widget.state, profile: _profile);
    if (!GamePreset.isTransit && widget.gardens == null) {
      await migrateLegacyLevel(_mode, levelStore);
    }
    _ladder = LevelLadder(
      onEarnedVictoryCue: _mode.engineName == 'Rectangles' ? _feedback.victory : null,
      gameId: _progressKey,
      store: one ?? levelStore,
      maxLevel: _steps.length,
      // Партию веб пишет типом `puzzles` с режимом рядом (puzzles.tsx) — так же и здесь,
      // иначе в статистике её нет нигде. Уровень — по-прежнему у каждого режима свой.
      sessionType: 'puzzles',
      sessionMode: widget.gardens == null ? _mode.engineName : 'Gardens',
    );
    await _ladder.load();
    _bindResume(_ladder.level);
    if (_onSizeStep && _readResume() == null && widget.seed == null &&
        !_ladder.isReplay && !GamePreset.isWarmup && !GamePreset.isTransit) {
      try {
        final credit = await sudokuCreditService(widget.state);
        await credit.recover(sudokuCreditHub, _profile);
        if (!mounted || widget.state.activeProfile != _profile) return;
        final next = credit.nextSourceLevel(
          hub: sudokuCreditHub,
          profile: _profile,
          from: _ladder.level,
          sourceAt: (level) {
            if (level < 1 || level > _steps.length) return null;
            final step = _steps[level - 1];
            return tathamIntroSource(_mode, step.params, step.seed);
          },
        ).clamp(1, _steps.length);
        if (next > _ladder.level) {
          await _ladder.setLevel(next);
          _bindResume(next);
        }
      } catch (error) {
        debugPrint('[Puzzles] Could not recover trail credit: ${error.runtimeType}');
      }
    }
    final ordinaryStars = await levelStore.readStars(_mode.levelKey);
    final introStars = one == null
        ? ordinaryStars
        : await one.readStars(_progressKey);
    _activateSoftEntry(alreadyWon: ordinaryStars.values.any((n) => n > 0) ||
        introStars.values.any((n) => n > 0));
  }

  /// Незаконченная доска лежит в записи своей дорожки: сохранённая до единой
  /// карты партия продолжается, а не раздаётся заново.
  void _bindResume(int level) {
    final map = _map;
    if (map == null || _resume == null) return;
    ResumeStore store(String key) =>
        ResumeStore(widget.state, 'puzzles_native_$key', 1, profile: _profile);
    final entry = map.at(level);
    if (entry.step case final ShikakuStep shape) {
      _resume = store('${_mode.levelKey}_${shape.puzzle.id}');
      _mapScope = shape.puzzle.id;
      return;
    }
    var scope = 'level:${entry.level}';
    var resume = store(map.trackKey(level));
    if (entry.twin case final twin? when resume.peek()?['scope'] != scope) {
      // Та же доска, начатая на обычной дорожке.
      final other = store(_mode.levelKey);
      if (other.peek()?['scope'] == 'level:$twin') {
        resume = other;
        scope = 'level:$twin';
      }
    }
    _resume = resume;
    _mapScope = scope;
  }

  String _levelScope(int level) => _map == null ? 'level:$level' : _mapScope;

  Future<void> _loadSprites() async {
    final images = await loadPuzzleSprites(_mode.engineName);
    if (!mounted) {
      for (final image in images.values) {
        image.dispose();
      }
      return;
    }
    setState(() => _sprites = images);
  }

  /// Умеет ли движок решать ЭТУ игру — флаг берётся у автора, а не из нашего списка.
  bool _canSolve = false;
  bool _solutionAvailable = false;
  int _dealRevision = 0;

  /// Шаги разбора ЭТОЙ раздачи. Пусто — разбора нет, и кнопки тоже.
  List<LessonStep> _lessonSteps = const [];

  /// Урок раскрывает ходы решения (иначе это только карточка правила).
  bool _lessonRevealsMoves = false;

  /*
   * 🔴 РАЗБОР БЕРЁТСЯ У РЕШАТЕЛЯ ДВИЖКА И НИЧЕГО НЕ ЗНАЕТ ПРО ИГРУ.
   *
   * Шаги строит общий генератор (`TathamLesson`): он просит движок решить, снимает
   * разность кадров и возвращает доску обратно. Здесь остаётся только нарисовать
   * доску с раскрытыми шагами — это единственное, что знает про эту игру.
   *
   * ⚠️ Партия после разбора в уровень не засчитывается (`LessonUsed.mark`): решение
   * было показано, и мерить по нему человека нечестно.
   */
  Future<void> _openLesson() async {
    final engine = _engine;
    if (engine == null) return;
    final steps = _lessonSteps;
    if (steps.isEmpty) return;
    if (_lessonRevealsMoves) {
      LessonUsed.mark();
      _saveResume();
    }
    final base = engine.draw();
    final surface = _surfaceColours(context);
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => LessonPlayerScreen(
        title: _title,
        steps: steps,
        onNewBoard: _deal,
        board: (context, side, shown) {
          // Доска игрока плюс то, что разбор уже раскрыл. Кадр собирается заново
          // из тех же строк движка — второго рисователя тут не заводим.
          final lines = <String>[
            ...base,
            // Ход виден вместе со своим шагом: первый шаг — правило, и со сдвигом второй
            // говорил «Следующий шаг» над той же пустой доской.
            for (var i = 0; i <= shown && i < steps.length; i++)
              ...(steps[i].payload as List<String>),
          ];
          final frame = PuzzleFrame.parse(lines);
          return CustomPaint(
            size: Size(side, side),
            painter: PuzzlePainter(
              frame: puzzleStyledFrame(context, _mode.engineName, frame),
              sprites: _sprites,
              spriteStamps: puzzleSpriteStamps(frame, _mode.engineName),
              palette: _palette,
              surfaceColours: surface,
              numberedTileMode: _numberedTileMode,
              numberedTiles: _numberedTileMode == null ? null : BoardTileStyle.of(context),
              engineSize: _size,
              background: Theme.of(context).colorScheme.surface,
              fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
            ),
          );
        },
      ),
    ));
    if (mounted) _refresh();
  }

  String get _resumeScope => _softEntry != null
      ? 'soft:$_softPhase'
      : widget.fixedTask?.id ?? _levelScope(_dealLevel);

  Map<String, Object?>? _readResume() =>
      widget.state.activeProfile == _profile ? _activeResume?.peek() : null;

  void _saveResume({bool forceClock = false}) {
    if (_shikaku case final round?) {
      if (forceClock && round.canUndo && !round.solved) {
        unawaited(_saveShikaku().catchError((Object _) {}));
      }
      return;
    }
    final engine = _engine;
    final resume = _activeResume;
    if (engine == null || resume == null ||
        widget.state.activeProfile != _profile || _pointer != null ||
        _resultRecorded || _solverUsed) {
      return;
    }
    final pos = engine.statePos;
    final lesson = LessonUsed.inRound;
    if ((pos <= _dealPos && _lastSavedPos == null && !lesson) ||
        (!forceClock && pos == _lastSavedPos && lesson == _lastSavedLesson && _second == _lastSavedSecond)) {
      return;
    }
    final native = engine.saveGame();
    if (native == null) return;
    _writeResume(resume, native, pos, lesson);
  }

  void _writeResume(ResumeStore resume, String native, int pos, bool lesson) {
    _lastSavedPos = pos;
    _lastSavedLesson = lesson;
    _lastSavedSecond = _second;
    unawaited(resume.save({
      'scope': _resumeScope,
      'snapshot': native,
      'elapsedMs': _attemptTime.elapsedMs,
      'lesson': lesson,
      'second': _second,
      'introProof': ?_introSource?.variantKey,
    }).onError((Object _, StackTrace _) {}));
  }

  void _clearResume() {
    final resume = _activeResume;
    if (resume != null && _readResume()?['scope'] == _resumeScope) {
      unawaited(resume.clear().onError((Object _, StackTrace _) {}));
    }
  }

  Future<void> _writeShikaku(Future<void> Function() write) {
    final pending = _shikakuWrites.then((_) => write());
    _shikakuWrites = pending.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return pending;
  }

  Future<void> _saveShikaku() {
    final round = _shikaku, resume = _resume;
    if (round == null || resume == null || widget.state.activeProfile != _profile) {
      return Future.value();
    }
    final data = <String, Object?>{
      'scope': round.puzzle.id,
      'moves': round.toJson(),
      'elapsedMs': _attemptTime.elapsedMs,
      'second': _second,
    };
    return _writeShikaku(() => resume.save(data));
  }

  void _placeShikaku(ShikakuRect rect, bool erase) {
    final round = _shikaku!;
    if (widget.state.activeProfile != _profile || !round.apply(rect, erase: erase)) return;
    setState(() => _won = round.solved);
    if (_won) _attemptTime.stop();
    unawaited(_commitShikaku());
  }

  Future<void> _commitShikaku() async {
    final attempt = _eventId;
    final won = _won;
    try {
      await _saveShikaku();
      if (!mounted || attempt != _eventId || widget.state.activeProfile != _profile) return;
      if (_shikakuSaveFailed) setState(() => _shikakuSaveFailed = false);
      if (won && !_resultRecorded) {
        _resultRecorded = true;
        _finish(won: true);
      }
    } catch (_) {
      if (mounted && attempt == _eventId) setState(() => _shikakuSaveFailed = true);
    }
  }

  void _retryShikakuVictory() {
    // The star write can fail after the active level has advanced.
    _ladder.restoreAttemptLevel(_dealLevel);
    setState(() {
      _resultRecorded = false;
      _shikakuSaveFailed = true;
    });
  }

  Future<void> _restoreShikakuVictory(ResumeStore? resume) async {
    final attempt = _eventId;
    final stars = await _ladder.stars();
    if (!mounted || _eventId != attempt || widget.state.activeProfile != _profile) return;
    if (stars.containsKey(_dealLevel)) {
      setState(() => _countedWin = true);
      if (resume != null) await _writeShikaku(resume.clear);
    } else {
      await _commitShikaku();
    }
  }

  void _dealShikaku(ShikakuPuzzle puzzle, Map<String, Object?>? saved) {
    final time = saved?['elapsedMs'];
    final restored = saved?['scope'] == puzzle.id && time is int && time >= 0
        ? ShikakuRound.restore(puzzle, saved?['moves'])
        : null;
    final round = restored ?? ShikakuRound(puzzle);
    _attemptTime.restart(elapsedMs: restored == null ? 0 : time as int);
    if (round.solved) _attemptTime.stop();
    setState(() {
      _shikaku = round;
      _won = round.solved;
      _second = restored != null && saved?['second'] == true;
      _failure = null;
    });
    if (round.solved) {
      unawaited(_restoreShikakuVictory(_resume).catchError((Object _) {
        if (mounted) setState(() => _shikakuSaveFailed = true);
      }));
    }
  }

  /// Вход в новую механику идёт фазами одного шага: показ хода → тренировка →
  /// зачёт. Условия — именно ПЕРВЫЙ контакт: зачётная ступень ещё впереди,
  /// переигровки нет, доказанного освоения нет. Пробы с явным зерном мягкий
  /// вход не включают: им нужна предсказуемая доска, а не фазы.
  void _activateSoftEntry({required bool alreadyWon}) {
    _softEntry = null;
    _softResume = null;
    _softPhase = 0;
    _softPhaseDone = false;
    if (widget.gardens != null) return;
    final plan = tathamSoftEntry(_mode.engineName);
    final fixed = widget.fixedTask;
    // A published first guest board remains the scored phase verbatim. Later
    // published boards are not relabelled as starters or replaced by a seed.
    final fixedOpening = GamePreset.isTransit && fixed?.level == 1;
    final personal = int.tryParse(widget.state.get(SharedState.levelKey(_mode.levelKey, _profile)) ?? '');
    // У режимов без лестницы размеров мягкий вход живёт первой ступенью их
    // обычного трека: каталог — единственный список таких механик, поэтому
    // отдельных веток по хабам машине не нужно.
    final introTrack = _onSizeStep ||
        GamePreset.sudokuTrailIntro ||
        fixedOpening ||
        puzzleSizeLadder(_mode.engineName).isEmpty;
    if (plan == null ||
        alreadyWon ||
        GamePreset.isWarmup ||
        (fixed != null && !fixedOpening) ||
        (GamePreset.isTransit && (personal ?? 1) > 1) ||
        widget.seed != null ||
        !introTrack ||
        _ladder.level != plan.scoredLadderLevel ||
        _ladder.isReplay ||
        _resume?.peek()?['scope'] == (fixed?.id ?? _levelScope(_ladder.level)) ||
        widget.state.get(plan.doneKey(_profile)) == '1') {
      return;
    }
    _softEntry = fixedOpening && fixed != null
        ? SoftEntryPlan(mode: plan.mode, phases: [
            ...plan.phases.take(plan.phases.length - 1),
            SoftEntryPhase.playable(
              kind: SoftEntryPhaseKind.scored,
              params: fixed.params,
              seed: fixed.seed,
              ruleKey: plan.scored.ruleKey,
              title: fixed.params,
            ),
          ])
        : plan;
    final resumeId = fixed == null
        ? plan.resumeId
        : '${plan.resumeId}_guest_${base64Url.encode(utf8.encode(fixed.id))}';
    _softResume = ResumeStore(
      widget.state, resumeId, tathamSoftEntryVersion, profile: _profile,
    );
    // Фаза и раздача переживают выход и холодный перезапуск: читаем свою
    // версионированную запись. Битая/чужая — вход с начала, запись не трогаем.
    final saved = _softResume!.peek();
    final scope = saved?['scope'];
    if (scope is String && scope.startsWith('soft:')) {
      final phase = int.tryParse(scope.substring(5));
      if (phase != null &&
          phase > 0 &&
          phase < plan.phases.length &&
          saved!['snapshot'] is String) {
        _softPhase = phase;
      }
    }
  }

  /// «Дальше» между фазами одного шага: без исхода, звёзд и смены игры.
  void _advanceSoftPhase() {
    final plan = _softEntry;
    if (plan == null || _softPhase >= plan.phases.length - 1) return;
    setState(() {
      _softPhaseDone = false;
      _softPhase++;
    });
    _deal();
    _saveSoftDeal();
  }

  /// Провести новую фазу в сохранение сразу: выход до первого хода
  /// восстанавливает ту же фазу и ту же раздачу, а не предыдущую.
  void _saveSoftDeal() {
    final engine = _engine;
    final resume = _softResume;
    if (engine == null ||
        resume == null ||
        widget.state.activeProfile != _profile) {
      return;
    }
    final native = engine.saveGame();
    if (native == null) return;
    _writeResume(resume, native, engine.statePos, false);
  }

  /// Идёт подготовительная фаза (показ или тренировка): никаких исходов.
  bool get _softPrepActive =>
      _softEntry != null && _softPhase < _softEntry!.phases.length - 1;

  List<GardensBoard> get _gardenCourse => identical(widget.gardens, gardensBoard)
      ? gardensCourse
      : [widget.gardens!];

  GardensBoard? get _gardenLevel => widget.gardens == null
      ? null
      : _gardenCourse[(_dealLevel - 1).clamp(0, _gardenCourse.length - 1)];

  void _deal({bool restore = false}) {
    final engine = _engine;
    if (engine == null) return;
    // Показ одного хода — фаза без доски движка: фрагмент рисует экран.
    if (_softEntry != null && _softPhase == 0) {
      _liveStep = null;
      setState(() {});
      return;
    }
    _feedback.clear();
    LessonUsed.reset();   // новая доска — партия снова зачётная
    final at = (_ladder.level - 1).clamp(0, _steps.length - 1);
    var step = _steps[at];
    // Фаза мягкого входа раздаёт доску СВОЕГО каталога: тренировка мельче
    // первой ступени, зачёт — проверенная раздача первой ступени. Номер
    // шага, лестница и остальные ступени при этом не трогаются.
    final soft = _softEntry;
    if (soft != null) step = soft.stepOf(soft.phases[_softPhase]);
    _liveStep = step;
    _dealRevision++;
    _solutionAvailable = false;
    _lessonSteps = const [];
    _solverUsed = false;
    _stopSolutionPlayback();
    _countedWin = null;
    _ladder.startIndependentAttempt();
    _lost = false;
    _resultRecorded = false;
    _reviewAfterLoss = false;
    _dealLevel = widget.fixedTask?.level ?? _ladder.level;
    _goal = _goalOf(step.params);
    _bindResume(_dealLevel);
    _lastSavedPos = null;
    _shikaku = null;
    _shikakuSaveFailed = false;
    if (!restore && step is! ShikakuStep) _clearResume();
    // Подготовительные фазы не учат генератор исходов: это не партия человека.
    // Зачётная доска — обычная партия первой ступени, ей прежний учёт и нужен.
    final softScored = soft != null && _softPhase == soft.phases.length - 1;
    _given = step is! ShikakuStep && (soft == null || softScored) && at < _genPool.length
        ? _genPool[at]
        : null;
    _eventId = '$_progressKey-${DateTime.now().microsecondsSinceEpoch}';
    // Шаг зарядки — не личная лестница человека: рейтинг на нём не учим (как и уровень).
    if (_given != null && !GamePreset.isPreset) {
      _shadow?.recordDeal(level: _dealLevel, given: _given!, pool: _genPool, mode: Leniency.normal);
    }
    final saved = restore ? _readResume() : null;
    if (step is ShikakuStep) {
      _introSource = null;
      _pointer = null;
      if (_resume case final resume? when !restore) {
        unawaited(_writeShikaku(resume.clear).catchError((Object _) {}));
      }
      _dealShikaku(step.puzzle, saved);
      return;
    }
    final payload = saved?['snapshot'];
    final time = saved?['elapsedMs'];
    final garden = _gardenLevel;
    final resumed = saved?['scope'] == _resumeScope &&
        payload is String && time is int && time >= 0 &&
        (garden == null || garden.matchesSnapshot(payload)) &&
        engine.restoreGame(_gameIndex, payload);
    final seed = widget.seed ?? step.seed;
    final baked = _mode.engineName == 'Slide' && seed != null
        ? authoredSlideSnapshot(step.params, seed)
        : null;
    final ok = resumed || (garden != null ? engine.restoreGame(_gameIndex, garden.snapshot) :
        (baked != null && engine.restoreGame(_gameIndex, baked)) || engine.start(
      _gameIndex,
      step.params,
      seed ?? DateTime.now().millisecondsSinceEpoch % 100000,
    ));
    final eligibleIntro = widget.fixedTask == null &&
        (_onSizeStep || GamePreset.sudokuTrailIntro ||
            (GamePreset.isTransit && GamePreset.flag('sudokuCountingTrail')));
    final proof = ok && eligibleIntro ? tathamIntroSource(_mode, step.params, seed) : null;
    // Older snapshots identified only the level number. Restore those intact,
    // but don't infer that they were dealt with today's params and seed.
    _introSource = resumed && saved?['introProof'] != proof?.variantKey ? null : proof;
    if (ok) _attemptTime.restart(elapsedMs: resumed ? time : 0);
    if (resumed) {
      _lastSavedPos = engine.statePos;
      _lastSavedLesson = saved?['lesson'] == true;
      _lastSavedSecond = saved?['second'] == true;
      _second = _lastSavedSecond;
      if (_lastSavedLesson) LessonUsed.mark();
    }
    _solution = ok && instantMistakeModes.contains(_mode.engineName)
        ? patternCells(solvedFrame(engine) ?? const [])
        : const {};
    // Новая доска — незаконченный жест прошлой не держит ввод: иначе следующее нажатие
    // отбрасывалось бы (`_press` ждёт `_pointer == null`).
    _pointer = null;
    _dealPos = resumed ? 1 : engine.statePos;
    setState(() {
      _failure = ok ? null : L.f('puzzleErrBuild', {'params': step.params});
      _won = false;
      if (ok) {
        _palette = engine.colours;
        _size = engine.size;
        _viewport = null;
        _zoom.reset();   // новая доска — другого размера: вид с начала
      }
    });
    _refresh();
    if (ok) _prepareLesson();
  }

  /// Полное правило режима — из того же реестра, что пауза и каталог. До 25.12.2026 «Правила» и урок
  /// читали здесь подпись карточки («Числа уже расставлены: вычеркни повторы…»), хотя полный текст
  /// был написан и переведён: отзывы 47bacde6 («Мозаика») и 32e471b0 («Лишние числа»).
  String get _title => widget.gardens == null ? _mode.title : L.t('diogenGardens');
  String? get _rulesKey => widget.gardens != null ? 'diogenGardensRule' :
      GameRules.fullKeyFor('/games/puzzles?mode=${_mode.engineName}') ?? _mode.rulesKey;

  /// Посчитать разбор для нынешней раздачи.
  ///
  /// ⚠️ Генератор просит движок решить и возвращает доску обратно отменой — то
  /// есть после этого вызова доска обязана остаться прежней. Это сторожит проба
  /// `lesson_from_solver_test.dart`; без неё «Разбор» однажды стал бы «Сдаться».
  Future<void> _prepareLesson() async {
    final engine = _engine;
    if (engine == null || _gameIndex < 0) return;
    final revision = _dealRevision;
    final lesson = TathamLesson(engine, canSolve: _canSolve, gameName: _mode.engineName);
    final moves = await lesson.steps();
    // 🔴 РАЗБОР НАЧИНАЕТСЯ С ПРАВИЛА, ЕСЛИ У РЕЖИМА ЕСТЬ ПОЛНАЯ СПРАВКА (отзыв ab1e8434, 10.10:
    // «в учителе непонятно ничего, что за игра»). Решатель движка про игру не знает ничего и
    // показывал ходы без единого слова о правилах. Первый шаг — сама справка, доска ещё пустая.
    final rules = _rulesKey;
    // 🔴 РЕЖИМ БЕЗ РЕШАТЕЛЯ ТОЖЕ ОТКРЫВАЕТ УРОК (стандарт трёх снимков, 06.12.2026). У Pegs,
    // Sokoban, Cube, Same Game и Mines автор решателя не дал (`can_solve=false`), и шапочка
    // вела только в «Правила». Теперь урок — карточка с правилом игры, без ходов: решения
    // она не раскрывает, поэтому партию как разобранную не помечает.
    final steps = moves.isEmpty
        ? (rules == null ? const <LessonStep>[] : [LessonStep(text: L.t(rules), payload: const <String>[])])
        : rules == null
            ? moves
            : [LessonStep(text: L.t(rules), payload: const <String>[]), ...moves];
    _lessonRevealsMoves = moves.isNotEmpty;
    if (mounted && revision == _dealRevision) {
      setState(() {
        _lessonSteps = steps;
        _solutionAvailable = lesson.solutionAvailable;
      });
    }
  }

  void _showAnswer(bool right) {
    unawaited(_feedback.show('board', right ? 'board' : null, right: right));
  }

  /// Снять кадр у движка. Дёргается после КАЖДОГО действия: промежуточные кадры нам
  /// не нужны, нужен последний.
  void _refresh() {
    final engine = _engine;
    if (engine == null) return;
    final frame = PuzzleFrame.parse(markMistakes(
        _solutionFrames.isEmpty ? engine.draw() : _solutionFrames[_solutionAt], _solution));
    var status = engine.status;
    final garden = _gardenLevel;
    final notAllSquares = garden != null && status == 1 &&
        !garden.acceptsFinished(engine.saveGame());
    if (notAllSquares) status = 0;
    final goal = _goal;
    _left = goal == null ? null : sameGameLeft(engine.saveGame());
    // Ходов больше нет, а цель уровня взята — это победа, хотя движок ждёт пустого поля.
    if (_left case final left? when status == 0 && left <= goal! &&
        puzzleNeedsRecovery(_mode.engineName, status, engine.statusText)) {
      status = 1;
    }
    final finished = status != 0 && !_resultRecorded && !_solverUsed;
    // Решённая подготовительная доска — не исход: лестница, звёзды, отчёт и
    // переход ждут самостоятельной зачётной доски этого же шага.
    final softPrep = finished && _softPrepActive;
    setState(() {
      _frame = frame;
      _spriteStamps = puzzleSpriteStamps(frame, _mode.engineName);
      final mode = _mode.engineName;
      // Lock the viewport for the deal, not each move. Painting, pointer
      // coordinates, zoom and the solved preview use the same transform.
      if (mode == 'Slide') {
        _slideArt = SlideArt.parse(frame, _size);
        // The native gesture transform and the custom paint use one crop.
        _viewport = _slideArt?.viewport ?? _viewport ??
            puzzleInkBounds(frame, _size, padding: 1);
      } else if (mode == 'Sokoban') {
        _sokobanArt = SokobanArt.parse(frame, _size);
        _viewport = _sokobanArt?.viewport ?? _viewport;
      } else if (_tightBoardModes.contains(mode)) {
        _viewport ??= puzzleInkBounds(frame, _size, padding: 1);
      } else if (const {'Undead', 'Dominosa', 'Rectangles'}.contains(mode)) {
        _viewport ??= puzzleInkBounds(frame, _size);
      }
      _status = notAllSquares ? L.t('diogenOnlySquares') : _left == null
          ? engine.statusText
          : L.f('puzzleSameGameLeft', {'left': '$_left', 'goal': '$goal'});
      _won = status == 1;
      // Some Tatham games intentionally keep status 0 after a dead end, to
      // allow undo. Show recovery without fabricating a failed SessionReport.
      _lost = status == -1 || puzzleNeedsRecovery(_mode.engineName, status, engine.statusText);
      if (finished && !softPrep) _resultRecorded = true;
      if (softPrep) _softPhaseDone = status == 1;
    });
    if (finished && !softPrep) {
      _showAnswer(status == 1);
      _finish(won: status == 1);
    }
  }

  /// Конец партии: одна запись на исход — с тем, что в вебе (`puzzles.tsx`): тип
  /// `puzzles`, режим, трудность `<режим>-<ступень>`, решатель в подробностях.
  void _finish({required bool won}) {
    if (widget.state.activeProfile != _profile) return;
    // Зачётная доска мягкого входа — единственный исход шага. Только она
    // пишет отметку освоения: ни показ хода, ни тренировка её не дают.
    final assisted = LessonUsed.inRound;
    final softWin = won && !assisted &&
        _softEntry != null &&
        _softPhase == _softEntry!.phases.length - 1;
    if (softWin) {
      unawaited(widget.state.set(_softEntry!.doneKey(_profile), '1'));
    }
    _attemptTime.stop();
    final shapeResume = _shikaku == null ? null : _resume;
    if (_shikaku == null) _clearResume();
    // Шаг закрыт — дальше обычные ступени без фаз; сохранение фаз уже очищено.
    if (softWin) _softEntry = null;
    final timeSeconds = _attemptTime.seconds;
    // Плеер разбора и полный показ решения не один сценарий: полный показ
    // останавливает попытку до этой точки.
    final details = <String, Object?>{
      'level': _dealLevel,
      'mode': _mode.engineName,
      'solver_used': false,
      if (_shikaku case final round?) 'board': round.puzzle.id,
      if (widget.fixedTask case final task?) 'trail_task': task.id,
    };
    final difficulty = '${_mode.engineName}-$_dealLevel';
    if (won) {
      final attempt = _eventId;
      final guest = LevelTransition.guestWinOf(context);
      final proof = _introSource;
      final map = _map;
      final goal = _goal;
      unawaited(_ladder.win(
        stars: goal == null || _left == null ? null : sameGameStars(_left!, goal),
        timeSeconds: timeSeconds, difficulty: difficulty, details: details,
        onConfirmedVictory: proof == null ? null : (result) async {
          if (widget.state.activeProfile != _profile || attempt != _eventId) return;
          if (guest != null) {
            guest(proof, result);
          } else if (map != null && map.at(result.level).size &&
              '${map.at(result.level).level}' == proof.sourceLevelId) {
            await recordSudokuSourceVictory(widget.state, _profile, proof, result.stars);
          }
        },
      ).then((counted) async {
        if (attempt != _eventId) return;
        if (shapeResume != null && !counted) {
          if (mounted) _retryShikakuVictory();
          return;
        }
        if (mounted) setState(() => _countedWin = counted);
        if (shapeResume != null) {
          await _writeShikaku(shapeResume.clear).catchError((Object _) {});
        }
      }, onError: (Object error, StackTrace trace) {
        if (shapeResume == null) Error.throwWithStackTrace(error, trace);
        if (mounted && attempt == _eventId) _retryShikakuVictory();
      }));
    } else {
      unawaited(_ladder.fail(timeSeconds: timeSeconds, difficulty: difficulty, details: details));
    }
    final given = _given;
    if (given != null && !GamePreset.isPreset) {
      _shadow?.recordOutcome(
        given: given,
        outcome: assisted ? Outcome.assisted : (won ? Outcome.passed : Outcome.failed),
        eventId: _eventId,
      );
    }
  }

  /*
   * 🔴 ВВОД — ЖЕСТОМ ЦЕЛИКОМ: НАЖАЛ, ВЕДЁТ, ОТПУСТИЛ. Как мышь у автора.
   *
   * 📍 ПОВОД, 01.10.2026, релиз 2.56.1 на эмуляторе: «Колышки» не делали ни одного хода —
   * ни протяжкой, ни двумя касаниями. Здесь стоял `onTapDown` → `engine.tap`, то есть
   * «нажал и отпустил в одной точке». У Тэтхэма ход «Колышек», «Указателей», «Раскраски
   * карты» и «Распутай» — ТОЛЬКО протяжка (веб мерил: 0 тычков из 297/360/663), а у
   * «Мостов», «Клоцек», «Рельсов» и «Прямоугольников» протяжка — основной ход. Веб
   * отдаёт движку весь жест (LEFT_BUTTON → LEFT_DRAG → LEFT_RELEASE), и до 24.09 эти игры
   * на телефоне открывались в вебе; с перехватом всех 42 нативным экраном они встали.
   * Касание при этом — тот же жест без движения: нажатие и отпускание в одной точке,
   * ровно то, что раньше делал `engine.tap`.
   *
   * Второе действие (правая кнопка у автора) — переключателем под полем, как в вебе:
   * пока он включён, тот же жест уходит правой кнопкой. Мышь на настольной сборке
   * даёт правую кнопку сама.
   */
  int? _pointer;

  /// Позиция истории движка сразу после раздачи: ход сделан, когда `statePos` ушёл дальше.
  int _dealPos = 0;
  int _gesturePos = 0;
  String _gestureFrame = '';
  ({int x, int y})? _gestureStart;
  int _button = 0;
  ({int x, int y})? _last;

  /// Включено второе действие — жест уходит правой кнопкой.
  bool _second = false;

  /*
   * 🔴 ДВА ПАЛЬЦА — МАСШТАБ, ОДИН — ХОД (задача a504c68b, решение Дениса 08.10.2026).
   *
   * Касание пальцем уходит движку не сразу: нажатие придержано до первого сдвига дальше
   * [_holdSlop], до отпускания или до [_holdTime]. Если за это время лёг второй палец —
   * нажатие выбрасывается, и жест целиком становится щипком: движок не видит ничего, и
   * случайного хода под первым пальцем нет. Ход, который уже начался, второй палец не
   * прерывает — щипок посреди протяжки отменил бы её на полпути.
   * Мышь (настольная сборка) идёт как раньше, сразу: щипка у неё нет.
   */
  static const _holdTime = Duration(milliseconds: 120);
  static const _holdSlop = 3.0;
  final BoardZoom _zoom = BoardZoom();
  final Map<int, Offset> _touches = {};
  bool _pinching = false;
  ({int pointer, Offset at, Size box})? _held;
  GameTimer? _holdTimer;
  Size _boardBox = Size.zero;
  bool _sokobanPortrait = false;

  Rect? get _displayViewport =>
      _sokobanPortrait ? _sokobanArt?.portraitViewport ?? _viewport : _viewport;

  @override
  void dispose() {
    _solutionTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _saveResume(forceClock: true);
    _holdTimer?.cancel();
    unawaited(_feedback.dispose());
    for (final image in _sprites.values) {
      image.dispose();
    }
    super.dispose();
  }

  void _down(PointerDownEvent e, Size box) {
    if (e.kind == PointerDeviceKind.mouse) return _press(e.pointer, e.localPosition, box, mouseButtons: e.buttons);
    _touches[e.pointer] = e.localPosition;
    if (_touches.length == 2 && _pointer == null) {
      _holdTimer?.cancel();
      _held = null;
      _pinching = true;
      final ps = _touches.values.toList();
      _zoom.pinchStart(ps[0], ps[1]);
      return;
    }
    if (_touches.length != 1 || _pinching) return;
    _held = (pointer: e.pointer, at: e.localPosition, box: box);
    _holdTimer?.cancel();
    _holdTimer = gameTimeout(_holdTime, _flushHeld);
  }

  /// Придержанное нажатие уходит движку — палец остался один.
  void _flushHeld() {
    final h = _held;
    if (h == null) return;
    _held = null;
    _holdTimer?.cancel();
    _press(h.pointer, h.at, h.box);
  }

  void _moved(PointerMoveEvent e, Size box) {
    if (_touches.containsKey(e.pointer)) _touches[e.pointer] = e.localPosition;
    if (_pinching) {
      if (_touches.length == 2) {
        final ps = _touches.values.toList();
        setState(() => _zoom.pinchUpdate(ps[0], ps[1], box));
      }
      return;
    }
    final h = _held;
    if (h != null && h.pointer == e.pointer) {
      if ((e.localPosition - h.at).distance < _holdSlop) return;
      _flushHeld();
    }
    _move(e.pointer, e.localPosition, box);
  }

  void _up(int pointer, Offset? at, Size box) {
    final wasTouch = _touches.remove(pointer) != null;
    if (_pinching) {
      if (_touches.isEmpty) _pinching = false;
      return;
    }
    if (wasTouch && _held?.pointer == pointer) {
      if (at == null) {
        // Жест отобран до того, как стал ходом: движку нечего отпускать.
        _held = null;
        _holdTimer?.cancel();
        return;
      }
      _flushHeld();
    }
    _release(at, pointer, box);
  }

  /// «Крупнее»: вдвое вокруг середины доски; увеличенная — обратно к целой доске.
  void _toggleZoom() {
    setState(() {
      if (_zoom.zoomed) {
        _zoom.reset();
      } else {
        _zoom.zoomAt(_boardBox.center(Offset.zero), 2, _boardBox);
      }
    });
  }

  /// Точка касания в коробке → точка холста движка, через масштаб вида.
  ({int x, int y}) _at(Offset local, Size box) {
    final point = toEngine(
      _zoom.toBoard(local), box, _size, viewport: _displayViewport,
    );
    return _sokobanPortrait ? _sokobanArt?.fromPortrait(point) ?? point : point;
  }

  void _press(int pointer, Offset at, Size widgetSize, {int mouseButtons = 0}) {
    final engine = _engine;
    if (engine == null || _won || _lost || _pointer != null) return;
    _pointer = pointer;
    _gesturePos = engine.statePos;
    _gestureFrame = engine.draw().join('\n');
    final right = _second || (mouseButtons & kSecondaryMouseButton) != 0;
    _button = right ? 3 : 0;
    final p = _at(at, widgetSize);
    _last = p;
    _gestureStart = p;
    engine.pointer(p.x, p.y, _button);
    _refresh();
  }

  void _move(int pointer, Offset at, Size widgetSize) {
    final engine = _engine;
    if (engine == null || pointer != _pointer) return;
    final p = _at(at, widgetSize);
    // Кадр снимаем, только когда точка ДВИЖКА сменилась: событий касания десятки в
    // секунду, а движку нужен лишь новый пиксель его холста.
    if (p == _last) return;
    _last = p;
    engine.pointer(p.x, p.y, _button + 1);
    _refresh();
  }

  void _release(Offset? at, int pointer, Size widgetSize) {
    final engine = _engine;
    if (engine == null || pointer != _pointer) return;
    _pointer = null;
    final p = at == null ? _last : _at(at, widgetSize);
    if (p == null) return;
    final wrongBefore = _wrongCells(_gestureFrame.split('\n'));
    engine.pointer(p.x, p.y, _button + 2);
    /*
     * 🔴 Ответ — реальный ход (история движка) или итог партии, а не смена кадра
     * (отзыв 21.12.2026: зелёная галочка за простое ВЫДЕЛЕНИЕ клетки). Выделение
     * и выбор пометки — UI-апдейт движка (MOVE_UI_UPDATE), их не оцениваем.
     * Исключение — ПРОТЯЖКА, изменившая кадр: «Угадай код» складывает ответ в
     * `game_ui` (set_peg), без записи в историю, но это настоящий ввод цвета,
     * а не навигация. Полностью отклонённый жест (ничего не изменилось) —
     * красный, как раньше: видно, что ввод не принят.
     */
    final moved = engine.statePos != _gesturePos || engine.status != 0;
    final frameAfter = engine.draw().join('\n');
    final dragged = p != _gestureStart;
    final input = moved || (dragged && frameAfter != _gestureFrame);
    final rejected = !input && frameAfter == _gestureFrame;
    _refresh();
    // Итог партии уже дал свой сигнал в `_refresh` — повторный не нужен.
    if (input && engine.status == 0 && !_won) {
      _showAnswer(_moveRight(true, wrongBefore));
    } else if (rejected) {
      _showAnswer(false);
    }
    _saveResume();
  }

  void _answerAction(void Function(TathamEngine engine) action) {
    final engine = _engine;
    if (engine == null || _won || _lost) return;
    final before = engine.statePos;
    final frameBefore = engine.draw();
    final wrongBefore = _wrongCells(frameBefore);
    action(engine);
    // Тот же разбор, что у жеста: ход/итог — сигнал, UI-апдейт без хода —
    // молчание (стрелки курсора — навигация), отклонённый ввод — красный.
    final moved = engine.statePos != before || engine.status != 0;
    final rejected = !moved && engine.draw().join('\n') == frameBefore.join('\n');
    _refresh();
    if (moved && engine.status == 0 && !_won) {
      _showAnswer(_moveRight(true, wrongBefore));
    } else if (rejected) {
      _showAnswer(false);
    }
    _saveResume();
  }

  /// Сколько клеток сейчас неверны — только у режимов с мгновенной ошибкой (`mistakes.dart`).
  int _wrongCells(List<String> ops) => _solution.isEmpty ? 0 : mistakeCount(ops, _solution);

  /// Режимы, где второе действие — заметки в клетке (карандаш автора):
  /// подпись «Пометки» и значок карандаша, механика не меняется.
  bool get _pencilNotes => PuzzlesScreen.pencilNotes(_mode);

  /// Отклик на ход — стандартный шаг каркаса: галочка за верный, крестик за неверный.
  /// 🔴 Решение Дениса 07.12.2026: у японского кроссворда ход, ПРИНЯТЫЙ движком, ещё не
  /// верный — неверная клетка тоже принимается. Верно = принят и новых ошибок не прибавилось.
  bool _moveRight(bool accepted, int wrongBefore) {
    if (!accepted || _solution.isEmpty) return accepted;
    return _wrongCells(_engine!.draw()) <= wrongBefore;
  }

  void _digit(int v) {
    _answerAction((engine) => engine.key('0'.codeUnitAt(0) + v));
  }

  /// Стрелка курсора: 0 вверх · 1 вниз · 2 влево · 3 вправо.
  void _arrow(int side) {
    // The portrait board is turned clockwise, so map screen arrows back.
    final engineSide = _sokobanPortrait ? const [2, 3, 1, 0][side] : side;
    _answerAction((engine) => engine.cursor(engineSide));
  }

  /// Диагональ «Инерции»: '7' ↖ · '9' ↗ · '1' ↙ · '3' ↘ (цифровой блок, как у автора).
  void _diagonal(String digit) {
    _answerAction((engine) => engine.diagonal(digit));
  }

  /// «Взять» под курсором — CURSOR_SELECT, второй выбор — CURSOR_SELECT2.
  void _pick({bool second = false}) {
    _answerAction((engine) => engine.select(second: second));
  }

  void _undo() {
    if (_shikaku case final round?) {
      setState(round.undo);
      unawaited(_commitShikaku());
      return;
    }
    final engine = _engine;
    if (engine == null) return;
    if (_lost && _resultRecorded) _reviewAfterLoss = true;
    engine.undo();
    _refresh();
    _saveResume();
  }

  void _stopSolutionPlayback() {
    _solutionTimer?.cancel();
    _solutionTimer = null;
    _solutionFrames = const [];
    _solutionAt = 0;
  }

  /// Движок отдал путь, а не готовую доску — показываем его ход за ходом до конца.
  void _startSolutionPlayback(TathamEngine engine) {
    _stopSolutionPlayback();
    final frames = playSolutionPath(engine, _mode.engineName);
    if (frames.isEmpty) return;
    _solutionFrames = frames;
    if (MediaQuery.disableAnimationsOf(context)) {
      _solutionAt = frames.length - 1;
      return;
    }
    _scheduleSolutionStep();
  }

  void _scheduleSolutionStep() {
    if (_solutionAt >= _solutionFrames.length - 1) return;
    _solutionTimer = gameTimeout(solutionStepPause(_solutionFrames.length), () {
      if (!mounted || _solutionFrames.isEmpty) return;
      _solutionAt++;
      _refresh();
      _scheduleSolutionStep();
    });
  }

  void _solve() {
    final engine = _engine;
    if (engine == null || !_solutionAvailable || _won || _lost || _solverUsed) return;
    final resume = widget.state.activeProfile == _profile ? _activeResume : null;
    final before = resume == null ? null : engine.saveGame();
    final beforePos = engine.statePos;
    if (!engine.solve()) {
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(L.t('puzzleSolutionUnavailable'))));
      return;
    }
    _solverUsed = true;
    _ladder.showSolutionForReview();
    if (resume != null && before != null) {
      // Reopening never resumes at the solver's solved position, nor silently
      // turns this same assisted attempt into a newly scoreable one.
      _writeResume(resume, before, beforePos, true);
    }
    _startSolutionPlayback(engine);
    _refresh();
    // Keep standalone analysis history but don't send a workout completion or
    // a transit outcome. In those modes the user can still play this step.
    final launch = SessionLaunch.capture();
    if (_softPrepActive || launch.isWarmup || launch.isTransit) return;
    unawaited(SessionReport.send(
      launch: launch,
      gameType: 'puzzles',
      score: 0,
      timeSeconds: 0,
      difficulty: '${_mode.engineName}-$_dealLevel',
      mode: _mode.engineName,
      details: {
        'level': _dealLevel,
        'mode': _mode.engineName,
        'solver_used': true,
        'passed': false,
        'lesson': true,
      },
    ));
    final given = _given;
    if (given != null && !GamePreset.isPreset) {
      _shadow?.recordOutcome(given: given, outcome: Outcome.assisted, eventId: _eventId);
    }
  }

  /// Клетка ступени на экране мельче [smallCellPt]: ширина доски на число столбцов.
  bool _smallCells(PuzzleStep step) {
    final art = _sokobanArt;
    final cols = _sokobanPortrait && art != null
        ? (art.portraitViewport.width / art.tile).round()
        : puzzleColumns(_mode.engineName, step.params);
    if (cols == null || cols <= 0) return true;
    return _boardBox.width > 0 && _boardBox.width / cols < smallCellPt;
  }

  NumberedTileMode? get _numberedTileMode =>
      puzzleNumberedTiles(_mode.engineName);

  Map<int, Color> _surfaceColours(BuildContext context) =>
      widget.gardens == null
          ? puzzleSurfaceColours(context, _mode.engineName)
          : gardensSurfaceColours(context);

  @override
  Widget build(BuildContext context) {
    if (_failure != null) {
      return Scaffold(body: Center(child: Text(_failure!)));
    }
    if (_modeOrNull == null || _engine == null || _steps.isEmpty) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    // Ступень РАЗДАЧИ, а не лестницы: победа поднимает лестницу сразу, и шапка с выбором масштаба
    // брали бы следующую доску над решённой (тот же дефект, что [_endLevel] у соседей, 21.10).
    // У фазы подготовки доска мельче первой ступени — показываем честный размер [_liveStep].
    final step = _liveStep ?? _steps[(_dealLevel - 1).clamp(0, _steps.length - 1)];
    final sokoban = _sokobanArt;
    final displayViewport = _displayViewport;
    final boardTitle = sokoban != null && displayViewport != null
        ? '${(displayViewport.width / sokoban.tile).round()}×${(displayViewport.height / sokoban.tile).round()}'
        : stepTitle(step);
    final softDemo = _softEntry != null && _softPhase == 0;
    final shape = _shikaku;
    final region = _mode.engineName == 'Palisade'
        ? RegExp(r'^([0-9]+)x([0-9]+)n([0-9]+)$').firstMatch(step.params)
        : null;
    final directions = _mode.arrows
        ? DirectionControlsPreference(widget.state, _mode.levelKey, defaultVisible: _mode.directionControlsDefault)
        : null;
    final secondKey = _mode.touchSecondKey;
    final rotateUnderBoard = _mode.engineName == 'Twiddle' && secondKey != null;
    const rotationRowHeight = 56.0;
    final legacyRectangles = _mode.engineName == 'Rectangles' &&
        widget.gardens == null && shape == null;
    final gardenPalette = widget.gardens == null
        ? null
        : GamePlaySurface.boardOf(context);
    final gardenGreen = gardenPalette == null
        ? null
        : Color.lerp(StonePuzzlePalette.target, gardenPalette.correct, .22);
    final artwork = legacyRectangles || gardenPalette != null
        ? tintLegacyRectangles(
            _frame,
            {
              ...gardensSurfaceColours(context),
              if (gardenPalette != null)
                0: Color.lerp(gardenPalette.cell, gardenGreen, .13)!,
            },
            dark: Theme.of(context).brightness == Brightness.dark,
            garden: gardenGreen,
          )
        : (frame: _frame, colours: _surfaceColours(context));

    Widget toolbar(bool shown) => _Toolbar(
          mode: _mode,
          params: step.params,
          reviewAfterLoss: _reviewAfterLoss,
          status: _status,
          showRectangleArea: legacyRectangles,
          moved: (_engine?.statePos ?? 0) > _dealPos,
          palette: _palette,
          sprites: _sprites,
          onDigit: _digit,
          onArrow: _arrow,
          onDiagonal: _diagonal,
          onPick: _pick,
          showDirections: shown,
        );

    final shell = GameShell(
      title: _title,
      directionControls: directions,
      profilePlaySurface: true,
      /*
       * 🔴 КНОПКА ЕСТЬ ТОЛЬКО ТАМ, ГДЕ РАЗБОР ДЕЙСТВИТЕЛЬНО ПОЛУЧИЛСЯ.
       *
       * Сначала условие стояло по флагу `game.can_solve` — и проба показала, что
       * флаг врёт в нашу сторону: у «Сапёра» он поднят (решатель нужен движку для
       * РАЗДАЧИ), а `psy_solve` с позиции игрока решения не даёт. Кнопка была бы
       * живой и не делала ничего.
       * Поэтому спрашиваем не флаг, а результат: шаги считаются один раз на раздачу.
       */
      onLesson: widget.gardens != null
          ? () => diogenGardenLesson().open(
              context,
              title: _title,
              rule: L.t('diogenGardensRule'),
            )
          : _lessonSteps.isEmpty || _softPrepActive ? null : _openLesson,
      // Правило игры — из словаря: полная справка, если владелец режима её завёл (`справка`),
      // иначе описание карточки. Нет ключа — нет и кнопки: пустое окно справки хуже её отсутствия.
      onRules: _modeOrNull == null || _rulesKey == null
          ? null
          : () => showGameRules(context, title: _title, ruleKey: _rulesKey!),
      hud: [
        HudItem(
          label: L.t('puzzleHudLevel'),
          value: widget.fixedTask == null ? '$_dealLevel/${_steps.length}' : '$_dealLevel',
          widthSample: '88/88',
          icon: Icons.trending_up,
          priority: HudPriority.essential,
        ),
        HudItem(
          label: L.t('puzzleHudBoard'),
          value: region == null ? boardTitle : L.f('puzzlePalisadeBoardHud', {
            'w': region[1]!, 'h': region[2]!, 'size': region[3]!,
          }),
          displayValue: region == null ? null : '${region[1]}×${region[2]} · ${region[3]}',
          widthSample: region == null ? boardTitle : null,
          icon: Icons.grid_on,
        ),
      ],
      field: (context, height) {
        if (_failure != null) return Center(child: Text(_failure!));
        if (shape != null) {
          return ShikakuBoardView(
            key: ValueKey(_eventId),
            round: shape,
            erase: _second,
            onMove: _won ? null : _placeShikaku,
          );
        }
        // Показ одного хода — учебный фрагмент 2×2, доска движка ещё не раздана.
        if (softDemo) {
          return SoftEntryDemoPanel(
            demo: _softEntry!.phases[0].demo!,
            onContinue: _advanceSoftPhase,
          );
        }
        if (_engine == null || _frame.ops.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        final board = LayoutBuilder(
          builder: (context, c) {
            /*
             * 🔴 КОРОБКА ПО ФОРМЕ ДОСКИ, А НЕ КВАДРАТ (решение Дениса 25.09.2026).
             *
             * Здесь стояло `side = min(высота, ширина)` и `Size(side, side)`. Для
             * квадратных сеток — а их у Тэтхэма большинство — это ровно то, что
             * нужно, и после этой правки для них НИЧЕГО не меняется: у квадратного
             * холста обе стороны дают один и тот же множитель.
             *
             * 📍 ЗАМЕР 25.09.2026 на телефоне 390×844, «Снос групп» после
             * переворота лестницы (холст движка 190×350): коробка выходила
             * 382×382, доска в ней рисовалась 207×382 — по высоте впритык, а
             * 183 точки ширины из 390 оставались пустыми. Множитель брался как
             * `min(382/190, 382/350)`, то есть по ВЫСОТЕ КВАДРАТА, хотя высоты на
             * экране было больше, чем ширины.
             *
             * `PuzzlePainter` и `toEngine` и без того вписывают холст с
             * сохранением пропорций и центруют — поэтому квадратная коробка не
             * искажала доску, а просто отнимала у неё место. Теперь коробка
             * СОВПАДАЕТ с вписанным холстом, и пустых полей нет ни с одной
             * стороны.
             */
            final sideInset = _slideArt == null && _sokobanArt == null ? 4.0 : 2.0;
            final boxW = c.maxWidth - 2 * sideInset;
            final availableHeight = c.hasBoundedHeight && c.maxHeight < height
                ? c.maxHeight
                : height;
            final boxH = availableHeight - 8 - (rotateUnderBoard ? rotationRowHeight : 0);
            final ew = _size.w, eh = _size.h;
            final compactClues = _mode.engineName == 'Pattern';
            final fontFamily = Theme.of(context).textTheme.bodyMedium?.fontFamily;
            if (compactClues || rotateUnderBoard) {
              _viewport ??= puzzleInkBounds(
                _frame, _size, compactRowClues: compactClues, fontFamily: fontFamily,
              );
            }
            final available = Size(boxW, boxH);
            final art = _sokobanArt;
            final portrait = art != null &&
                art.viewport.width > art.viewport.height &&
                MediaQuery.orientationOf(context) == Orientation.portrait &&
                PuzzleViewport.fit(available, _size, art.portraitViewport).scale >
                    PuzzleViewport.fit(available, _size, art.viewport).scale;
            final orientationChanged = portrait != _sokobanPortrait;
            if (orientationChanged) {
              _sokobanPortrait = portrait;
              _zoom.reset();
            }
            final Size size;
            if (boxW <= 0 || boxH <= 0) {
              size = Size.zero;
            } else if (ew <= 0 || eh <= 0) {
              // Холст ещё неизвестен — прежнее поведение, квадрат по меньшей стороне.
              final side = boxW < boxH ? boxW : boxH;
              size = Size(side, side);
            } else {
              size = PuzzleViewport.fit(available, _size, _displayViewport).visibleSize;
            }
            if (size != _boardBox || orientationChanged) {
              _boardBox = size;
              // Кнопка «Крупнее» под полем строится раньше коробки — перестроить с размером.
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) setState(() {});
              });
            }
            final board = AnswerMark(
                feedback: _feedback,
                value: 'board',
                radius: 8,
                child: Listener(
                  key: const Key('board'),
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (e) => _down(e, size),
                  onPointerMove: (e) => _moved(e, size),
                  onPointerUp: (e) => _up(e.pointer, e.localPosition, size),
                  // Жест отобрали (системный жест) — отпускаем там, где был последний кадр,
                  // чтобы движок не остался с «нажатой» кнопкой.
                  onPointerCancel: (e) => _up(e.pointer, null, size),
                  // Увеличенная доска режется по коробке: соседние кнопки она не накрывает.
                  child: ClipRect(
                    child: SizedBox.fromSize(
                      size: size,
                      child: Transform(
                        key: const Key('board-zoom'),
                        transform: Matrix4.translationValues(_zoom.offset.dx, _zoom.offset.dy, 0)
                          ..scaleByDouble(_zoom.scale, _zoom.scale, 1.0, 1.0),
                        child: CustomPaint(
                          size: size,
                          painter: PuzzlePainter(
                            frame: puzzleStyledFrame(context, _mode.engineName, artwork.frame),
                            palette: _palette,
                            sprites: _sprites,
                            spriteStamps: _spriteStamps,
                            slideArt: _slideArt,
                            sokobanArt: _sokobanArt,
                            sokobanPortrait: _sokobanPortrait,
                            surfaceColours: artwork.colours,
                            numberedTileMode: _numberedTileMode,
                            numberedTiles: _numberedTileMode == null ? null : BoardTileStyle.of(context),
                            engineSize: _size,
                            viewport: _displayViewport,
                            compactRowClues: compactClues,
                            background: Theme.of(context).colorScheme.surface,
                            fontFamily: fontFamily,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            );
            return Center(
              child: _solverUsed ? IgnorePointer(child: board) : rotateUnderBoard
                  ? Column(mainAxisSize: MainAxisSize.min, children: [
                      board,
                      const SizedBox(height: 6),
                      SizedBox(
                        height: rotationRowHeight - 6,
                        child: SegmentedButton<bool>(
                          key: const Key('twiddle-rotation-choice'),
                          showSelectedIcon: false,
                          segments: [
                            ButtonSegment(value: false, label: Text(L.t('a11yLeft')), icon: const Icon(Icons.rotate_left)),
                            ButtonSegment(value: true, label: Text(L.t('a11yRight')), icon: const Icon(Icons.rotate_right)),
                          ],
                          selected: {_second},
                          onSelectionChanged: _won || _lost ? null : (value) => setState(() => _second = value.single),
                        ),
                      ),
                    ])
                  : board,
            );
          },
        );
        if (_softPrepActive) {
          // Тренировка — без зачёта: номер шага, звёзды и интервал не меняются.
          return Column(children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              child: Text(L.t('softEntryPracticeCaption'),
                key: const Key('soft-entry-practice-caption'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            Expanded(child: board),
          ]);
        }
        if (_map == null || !puzzleUsesJigsaw(_mode.engineName, step.params)) return board;
        return Column(children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: Text(L.t('sudokuGrowthIrregularRegions'),
              key: const Key('puzzle-size-geometry'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          Expanded(child: board),
        ]);
      },
      auxRow: softDemo
          // Фазы показа доски ещё нет — действия по доске не показываем.
          ? const AuxBar(children: [])
          : AuxBar(children: [
        if (_mode.engineName == 'Map' &&
            !GamePreset.isWarmup &&
            !GamePreset.isTransit &&
            widget.fixedTask == null &&
            !_softPrepActive)
          AuxAction(
            icon: Icons.map_outlined,
            label: L.t('diogenUiPuzzlesOtherModes'),
            onPressed: () => MapBoundariesScreen.choose(context),
          ),
        if (_mode.engineName == 'Dominosa' &&
            !GamePreset.isWarmup &&
            !GamePreset.isTransit &&
            widget.fixedTask == null &&
            !_softPrepActive)
          AuxAction(
            icon: Icons.balance,
            label: L.t('diogenUiPuzzlesOtherModes'),
            onPressed: () => DominoSumsScreen.choose(context),
          ),
        AuxAction(
          key: const Key('puzzle-undo'),
          icon: Icons.undo, label: L.t('btn_undo'),
          onPressed: _won || shape?.canUndo == false ? null : _undo,
        ),
        AuxAction(inPause: true, icon: Icons.refresh, label: L.t('restart'), onPressed: _deal),
        // «Крупнее» — где клетка мельче пальца (или доска уже увеличена). Щипок работает везде.
        if (shape == null && (_zoom.zoomed || _smallCells(step)))
          AuxAction(
            key: const Key('puzzle-zoom'),
            icon: _zoom.zoomed ? Icons.zoom_out_map : Icons.zoom_in,
            label: L.t('sdkZoomCloser'),
            active: _zoom.zoomed,
            onPressed: _toggleZoom,
          ),
        if (_mode.engineName == 'Mines' &&
            !GamePreset.isWarmup &&
            !GamePreset.isTransit &&
            widget.fixedTask == null &&
            !_softPrepActive)
          AuxAction(
            icon: Icons.grid_view,
            label: L.t('diogenUiPuzzlesOtherModes'),
            onPressed: () => MineVariantScreen.choose(context),
          ),
        // Второе действие — у 30 режимов из 42 (флажок, крестик, пометки…). Подпись —
        // что кнопка делает В ЭТОЙ игре, ключ из карточки режима (как в вебе).
        // Заметки в клетке у судоку-подобных режимов — «Пометки» (общий ключ с
        // Судоку, отзыв 21.12.2026), а не «Карандаш»; у «Карты» второй жест —
        // штриховка целой области, её подпись остаётся.
        if (secondKey != null && !rotateUnderBoard)
          AuxAction(
            key: const Key('puzzle-second-action'),
            icon: shape != null ? Icons.backspace_outlined :
                _pencilNotes ? Icons.edit_outlined :
                isPuzzleLoop(_mode.engineName) ? Icons.close : Icons.swap_horiz,
            label: L.t(PuzzlesScreen.auxSecondLabelKey(_mode)!),
            active: _second,
            onPressed: _won ? null : () => setState(() => _second = !_second),
          ),
        // Loopy and Pearl also allow a non-scoring solution preview on their
        // small training board. The demo phase still has no game actions.
        if (_solutionAvailable && (!_softPrepActive || isPuzzleLoop(_mode.engineName)))
          AuxAction(
            key: const Key('puzzle-show-solution'),
            icon: Icons.lightbulb_outline,
            label: L.t('puzzleShowSolution'),
            tint: GameColors.of(context).hint,
            onPressed: _won || _lost || _solverUsed ? null : _solve,
          ),
      ]),
      toolbar: shape != null && _shikakuSaveFailed
          ? TextButton(onPressed: _commitShikaku, child: Text(L.t('diogenSaveError')))
          : shape != null && !_won
          ? null
          : softDemo
          ? const SizedBox.shrink()
          : _solverUsed
              ? PuzzleSolutionRetry(onRetry: _deal)
              : (_won || _lost ? _outcomeBar() : (directions?.watch(toolbar) ?? toolbar(false))),
      pauseActions: [
        if (widget.mode == 'Signpost' && widget.fixedTask == null &&
            !GamePreset.isWarmup && !GamePreset.isTransit)
          PauseAction(
            label: chessDiogenTitle(ChessDiogen.arrows),
            icon: Icons.north_east,
            coverId: '111',
            onPressed: () => openChessDiogen(context, widget.state, ChessDiogen.arrows),
          ),
        PauseAction(label: L.t('restart'), icon: Icons.refresh, onPressed: _deal),
      ],
    );
    final lesson = shell.onLesson;
    // Keep both Gardens help actions in the shared menu so that the title
    // and the remaining actions fit on a narrow phone.
    return widget.gardens != null && lesson != null
        ? GameLessonScope(open: lesson, child: shell)
        : shell;
  }

  Widget _outcomeBar() {
    final owned = GamePreset.isWarmup || GamePreset.isTransit;
    // Подготовительная доска решена: «Дальше» без исхода, звёзд и анимации.
    if (_softPhaseDone && _softEntry != null) {
      return LevelResult.adapt(ReportOutcomeAdapter(
        layout: GameOutcomeLayout.inline,
        title: L.t('done'),
        action: GameResultAction(
          key: const Key('soft-entry-next-phase'),
          label: L.t('softEntryContinue'),
          icon: Icons.arrow_forward,
          onTap: _advanceSoftPhase,
        ),
      ));
    }
    if (_lost) {
      final moves = RegExp(r'(\d+)\s*/\s*(\d+)').firstMatch(_status);
      final summary = _mode.engineName == 'Flood' && moves != null
          ? L.f('puzzleFloodLimit', {'moves': moves.group(1)!, 'limit': moves.group(2)!})
          : _left != null
              ? L.f('puzzleSameGameStuck', {'left': '$_left', 'goal': '$_goal'})
              : L.t('puzzleRoundLost');
      if (!owned && !_softPrepActive) {
        return LevelResult.adapt(
          key: const Key('puzzle-loss'),
          LevelOutcomeAdapter(
            passed: false,
            playedLevel: _dealLevel,
            advanceLadder: _ladder,
            layout: GameOutcomeLayout.inline,
            keepReviewControls: true,
            score: summary,
            nextKey: const Key('puzzle-retry'),
            playNext: _deal,
          ),
        );
      }
      return LevelResult.adapt(
        key: const Key('puzzle-loss'),
        ReportOutcomeAdapter(
          layout: GameOutcomeLayout.inline,
          title: summary,
          action: GameResultAction(
            key: const Key('puzzle-retry'),
            label: L.t('retry'),
            icon: Icons.refresh,
            onTap: _deal,
          ),
        ),
      );
    }
    if (_reviewAfterLoss || owned || _countedWin == false) {
      final retry = _reviewAfterLoss || !owned;
      return LevelResult.adapt(ReportOutcomeAdapter(
        layout: GameOutcomeLayout.inline,
        title: _reviewAfterLoss ? L.t('puzzleLossReview') : L.t('done'),
        action: GameResultAction(
          key: const Key('next'),
          label: retry ? L.t('retry') : L.t('puzzleNextLevel'),
          icon: Icons.arrow_forward,
          onTap: _deal,
        ),
      ));
    }
    if (_countedWin == null) return const SizedBox.shrink();
    final advanced = _ladder.lastUnlock?.from == _dealLevel;
    return LevelResult.adapt(LevelOutcomeAdapter(
      layout: GameOutcomeLayout.inline,
      passed: true,
      playedLevel: _dealLevel,
      advanceLadder: _ladder,
      nextKey: const Key('next'),
      playNext: _deal,
      nextLabel: advanced ? L.t('puzzleNextLevel') : null,
      auto: advanced,
    ));
  }
}

/// Сколько клавиш цифр у ступени: размер поля читается из её параметров («6dh» → 6,
/// «5x5de» → 5, «3x3db» → 9 клеток у Solo), у «Угадай код» — число цветов.
///
/// 🔴 ДВА ДЕФЕКТА, ИСПРАВЛЕННЫХ 30.09.2026 (задача f5034811, замер по исходнику):
/// · ряд клавиш считался по ПЕРВОЙ ступени лестницы на всех уровнях — у головоломок,
///   где поле растёт (Keen, Towers, Unequal, Filling), на верхних ступенях цифр не
///   хватало бы. Теперь параметры приходят от текущей ступени;
/// · у «Угадай код» параметры не «сторона поля», а `c6p4g10Bm`, и общий разбор
///   отдавал девять клавиш на шестицветный код — три лишние, мёртвые. Теперь цветов
///   столько, сколько у ступени (`c<N>`), как и в веб-версии (`names.ts`).
int puzzleKeyCount(PuzzleMode mode, String params) {
  final p = params;
  if (mode.engineName == 'Guess') {
    final c = RegExp(r'c(\d+)').firstMatch(p);
    return c == null ? 6 : int.parse(c.group(1)!).clamp(2, 10);
  }
  final m = RegExp(r'^(\d+)x(\d+)').firstMatch(p);
  if (mode.engineName == 'Solo' && m != null) {
    return int.parse(m.group(1)!) * int.parse(m.group(2)!);
  }
  if (mode.digitLabels.isNotEmpty) return mode.digitLabels.length;
  if (m != null) return int.parse(m.group(1)!);
  // ⚠️ БЕЗ «!» НА КОНЦЕ. Параметры ступени приходят и из меню движка, где первым
  // символом бывает буква. Восклицательный знак здесь уронил бы ряд клавиш прямо в
  // руках у игрока; девять — привычный ряд судоку и честное «не смог разобрать».
  final first = RegExp(r'^(\d+)').firstMatch(p);
  return first == null ? 9 : int.parse(first.group(1)!);
}

/// Липкий низ: ряд клавиш режима (у «Нежити» они подписаны чудовищами).
class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.mode,
    required this.params,
    required this.reviewAfterLoss,
    required this.status,
    this.moved = true,
    this.showRectangleArea = false,
    this.palette = const [],
    this.sprites = const {},
    required this.onDigit,
    required this.onArrow,
    required this.onDiagonal,
    required this.onPick,
    required this.showDirections,
  });

  final PuzzleMode mode;

  /// Параметры ТЕКУЩЕЙ ступени — по ним считается ряд клавиш.
  final String params;
  final bool reviewAfterLoss;
  final String status;

  /// На этой доске уже был ход — подсказка «тяни» больше не нужна.
  final bool moved;
  final bool showRectangleArea;

  /// Палитра движка — клавиши «Нежити» рисуют чудовищ теми же цветами, что доска.
  final List<List<int>> palette;
  final Map<PuzzlePiece, ui.Image> sprites;
  final void Function(int) onDigit;
  final void Function(int side) onArrow;
  final void Function(String digit) onDiagonal;
  final void Function({bool second}) onPick;
  final bool showDirections;

  int get _keys => puzzleKeyCount(mode, params);

  // Cursor actions are an alternate way to play. Hiding the pad hides its
  // cursor-only commands, not the direct-touch actions in the game toolbar.
  @override
  Widget build(BuildContext context) {
    final panel = _main(context);
    final main = reviewAfterLoss
        ? Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(L.t('puzzleLossReview'), textAlign: TextAlign.center)),
            panel,
          ])
        : panel;
    if (!showDirections && (mode.arrows || !mode.pick)) return main;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _CursorPad(mode: mode, onArrow: onArrow, onDiagonal: onDiagonal, onPick: onPick),
        main,
      ],
    );
  }

  Widget _main(BuildContext context) {
    if (!mode.digits) {
      // Singles: ввод только тычками, ряд клавиш был бы обманом.
      // Там, где касание не делает ничего, — подсказка «тяни» (веб, `ТОЛЬКО_ПРОТЯЖКА`):
      // без неё доска выглядит сломанной — жмёшь, и ничего.
      // Своя подпись тычка у режима, где общая «отмечает клетку» ничего не объясняет (`тычок`).
      final tap = mode.tapKey;
      final idle = isPuzzleLoop(mode.engineName) ? '' :
          mode.dragOnly ? L.t('puzzleDragHint') : tap != null ? L.t(tap) : L.t('puzzleTapHint');
      // 🔴 «Тяни» — до первого хода, даже если движок уже пишет статус. У «Клоцек» строка
      // всегда непустая («Moves: 0»), и подсказку не видел никто: жалоба d8d32a1a «блок не
      // перетаскивается, ничего не работает» — тычок у Slide хода не даёт по замыслу автора.
      final untouched = mode.dragOnly && !moved;
      final area = showRectangleArea ? RegExp(r'^(\d+)x(\d+)').firstMatch(status) : null;
      final label = area == null
          ? (status.isEmpty || untouched ? idle : status)
          : L.f('shikakuArea', {'n': '${int.parse(area[1]!) * int.parse(area[2]!)}'});
      if (label.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        child: Text(label,
            textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
      );
    }
    final labels = mode.digitLabels;
    return LayoutBuilder(
      builder: (context, c) {
        const gap = 6.0;
        final keys = _keys;
        final wide = labels.isNotEmpty;
        final keyWidth = wide ? 96.0 : 48.0;
        final fit = ((c.maxWidth - 8 + gap) / (keyWidth + gap)).floor().clamp(1, keys);
        final rows = (keys / fit).ceil();
        final perRow = (keys / rows).ceil();
        final width = perRow * keyWidth + (perRow - 1) * gap;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Center(
            child: SizedBox(
              width: width,
              child: Wrap(
                spacing: gap,
                runSpacing: gap,
                alignment: WrapAlignment.center,
                children: [
                  for (var v = 1; v <= keys; v++)
                    SizedBox(
                      width: keyWidth,
                      height: 48,
                      child: FilledButton(
                        key: Key('digit$v'),
                        onPressed: () => onDigit(v),
                        style: FilledButton.styleFrom(padding: EdgeInsets.zero),
                        // «Нежить»: на клавише то же чудовище, что движок рисует на доске (отзыв 91967288);
                        // имя для чтеца — из digitNames, как было у эмодзи.
                        child: mode.engineName == 'Undead' && undeadMonsterForKey(v) != 0
                            ? Semantics(
                                label: v <= mode.digitNames.length ? L.t(mode.digitNames[v - 1]) : null,
                                child: ExcludeSemantics(
                                  child: UndeadMonsterGlyph(
                                    key: Key('undead-glyph-$v'),
                                    monster: undeadMonsterForKey(v),
                                    palette: palette,
                                    sprite: sprites[undeadPiece(undeadMonsterForKey(v))],
                                  ),
                                ),
                              )
                            : Text(
                                labels.isNotEmpty && v <= labels.length ? labels[v - 1] : '$v',
                                style: TextStyle(fontSize: wide ? 13 : 20),
                              ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Крестовина курсора и команды выбора под полем головоломки.
class _CursorPad extends StatelessWidget {
  const _CursorPad({
    required this.mode,
    required this.onArrow,
    required this.onDiagonal,
    required this.onPick,
  });

  final PuzzleMode mode;
  final void Function(int side) onArrow;
  final void Function(String digit) onDiagonal;
  final void Function({bool second}) onPick;

  DirectionPadAction _btn(String key, VoidCallback onTap) => DirectionPadAction(
        key: Key(key),
        onPressed: onTap,
      );

  @override
  Widget build(BuildContext context) {
    final cross = mode.arrows ? DirectionPad(slots: {
      PadDirection.up: _btn('cursor-up', () => onArrow(0)),
      PadDirection.down: _btn('cursor-down', () => onArrow(1)),
      PadDirection.left: _btn('cursor-left', () => onArrow(2)),
      PadDirection.right: _btn('cursor-right', () => onArrow(3)),
      if (mode.eightWays)
        for (final (direction, id, digit) in const [
          (PadDirection.upLeft, 'up-left', '7'),
          (PadDirection.upRight, 'up-right', '9'),
          (PadDirection.downLeft, 'down-left', '1'),
          (PadDirection.downRight, 'down-right', '3'),
        ])
          direction: _btn('cursor-$id', () => onDiagonal(digit)),
    }) : null;
    final secondLabel = PuzzlesScreen.padSecondLabelKey(mode);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 10,
        runSpacing: 6,
        children: [
          ?cross,
          if (mode.pick)
            FilledButton.tonal(
              key: const Key('cursor-select'),
              onPressed: () => onPick(),
              child: Text(L.t('puzzleSelect')),
            ),
          if (mode.pickSecond)
            if (PuzzlesScreen.pencilNotes(mode))
              OutlinedButton.icon(
                key: const Key('cursor-select-second'),
                onPressed: () => onPick(second: true),
                icon: const Icon(Icons.edit_outlined),
                label: Text(L.t(secondLabel)),
              )
            else
              OutlinedButton(
                key: const Key('cursor-select-second'),
                onPressed: () => onPick(second: true),
                child: Text(L.t(secondLabel)),
              ),
        ],
      ),
    );
  }
}
