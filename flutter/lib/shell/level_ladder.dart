import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:synapse_advisor/synapse_advisor.dart' show Outcome;

import 'game_preset.dart';
import 'lesson.dart';
import 'level_access.dart';
import 'session_report.dart';
import '../synapse/synapse_feed.dart';

/// Identity of one saved personal victory, distinct even on the same board.
final class SavedLevelWin {
  const SavedLevelWin({required this.level, required this.stars, this.errors});

  final int level;
  final int stars;
  final int? errors;
}

/// Лестница уровней игры — перенос хука usePersistentLevel из React-версии.
///
/// 🔴 ОДНО ОТЛИЧИЕ ОТ ОРИГИНАЛА, И ОНО НАМЕРЕННОЕ. В React-версии достигнутое
/// (`best`) хранилось тем же числом, что и текущий уровень, и падало вместе с ним
/// после трёх провалов подряд. Человек терял отметку «я дошёл до 31» за плохой вечер.
/// Здесь достигнутое только растёт: падает текущий уровень, достигнутое остаётся.
///
/// Правила, перенесённые как есть:
///   · победа поднимает текущий уровень на 1 и, если надо, достигнутое;
///   · три провала подряд опускают текущий на 1 (не ниже первого);
///   · выбор уровня человеком (`pick`) не срезает достигнутое.
class LevelLadder {
  LevelLadder({
    required this.gameId,
    required LevelStore store,
    this.failStreakThreshold = 3,
    this.persistFailStreak = false,
    this.maxLevel = 999,
    this.sessionType,
    this.sessionMode,
    this.onEarnedVictoryCue,
    this.lastLevel,
    this.sectors,
  }) : _store = store; // ignore: prefer_initializing_formals — поле приватное, а параметр именованный

  final String gameId;

  /*
   * 🔴 КЛЮЧ УРОВНЯ И ТИП ПАРТИИ — НЕ ОДНО И ТО ЖЕ, КОГДА У ИГРЫ МНОГО РЕЖИМОВ.
   * Головоломки держат уровень у каждого режима свой (`puzzles_mines`), «Лаборатория» —
   * у каждого упражнения (`spatial_lab_net`), и так же хранит их веб. А партию веб
   * пишет ОДНИМ типом с режимом рядом: `puzzles` + `Mines`, `spatial_lab` + `net`.
   * Натив отправлял партию под ключом уровня — и в статистике её не было нигде:
   * ни в «Балансе тренировок», ни в карточке игры (разбор жалобы Дениса «статистика
   * не доходит», задача 48298f5f, 30.09.2026). Не задано — партия идёт под [gameId],
   * как у всех игр с одним режимом.
   */
  final String? sessionType;
  final String? sessionMode;
  /// Optional physical/audio cue from the game feedback channel. A restored
  /// board or a demonstration never calls this as a fresh victory.
  final VoidCallback? onEarnedVictoryCue;

  final LevelStore _store;
  final int failStreakThreshold;
  /// Opt in for games whose web version persisted the streak across visits.
  final bool persistFailStreak;
  final int maxLevel;

  /// Последний узел карты уровней, если он не [maxLevel] («Судоку»: потолок — ступень ЗА последней).
  /// Не задан и лестница без потолка (999) — карта показывает пройденное и несколько закрытых узлов.
  final int? lastLevel;

  /// Секторы карты уровней — ДАННЫЕ игры (Денис 11.11: «название секторов могла задать каждая игра сама»):
  /// «Судоку» — по вариантам правил своей лестницы. Не задано — каркас режет по 10 уровней и
  /// подписывает общими названиями ([defaultLevelSectors] в `level_map.dart`).
  final List<LevelSector>? sectors;

  int _level = 1;
  int _best = 1;
  int _failStreak = 0;
  bool _training = false;
  bool _trainingWinRecorded = false;
  Map<String, String>? _trainingLaunch;
  Map<String, String> _launchParams = const {};
  SessionLaunch? _sessionLaunch;
  bool _solutionReview = false;
  String get _levelId => _training ? '${gameId}_warmup' : gameId;

  /// Revealing a worked answer cannot finish an attempt or a workout step.
  /// The screen must start a fresh attempt before this ladder can award credit.
  void showSolutionForReview() => _solutionReview = true;

  void startIndependentAttempt() => _solutionReview = false;

  /// Уровень, на котором идёт партия: выбранный на переигровку ([pick] ниже достигнутого) или достигнутый.
  int get level => _picked ?? _level;
  int get best => _best;
  bool get isReplay => _picked != null;

  /// Newly unlocked personal level from the last recorded win on this screen.
  /// Replays and a win below the personal best do not create a transition.
  ({int from, int to, int stars})? _lastUnlock;
  ({int from, int to, int stars})? get lastUnlock =>
      _loadedOn == _screen ? _lastUnlock : null;
  SavedLevelWin? _lastSavedWin;
  SavedLevelWin? get lastSavedWin =>
      _loadedOn == _screen ? _lastSavedWin : null;
  SavedLevelWin? _lastGuestWin;
  SavedLevelWin? get lastGuestWin =>
      _loadedOn == _screen && _activeGuestLaunch ? _lastGuestWin : null;

  String? get _trailRun => _launchParams['ladderRun'];
  bool get _activeGuestLaunch =>
      (_launchParams['ladderGame'] ?? '').isNotEmpty &&
      (_trailRun == null
          ? identical(_launchParams, GamePreset.params)
          : _trailRun == GamePreset.str('ladderRun'));

  /*
   * 🔴 ПЕРЕИГРОВКА НЕ ПИШЕТ ЛИЧНЫЙ УРОВЕНЬ (задача c3f27cd6, 12.11.2026).
   * В вебе выбор пройденного уровня жил в памяти (`usePersistentLevel.pick`): раунд на нём, потом снова
   * достигнутое; провал на переигровке уровень не понижает. Натив писал выбранное в
   * `psygames_<игра>_level_<профиль>` — ключ, который зарядка берёт как освоенный. С 2.56.58 («Уровень
   * проще» в паузе) и 2.56.61 (карта уровней в паузе) одно нажатие навсегда опускало уровень во всех играх
   * с лестницей. Теперь выбор ниже достигнутого держится здесь, в памяти приложения по ключу игры: он
   * переживает перезапуск экрана («Заново» после выбора создаёт новую лестницу), но снимается на конце
   * раунда ([win]/[fail]), при открытии другой игры ([newScreen]) и при перезапуске приложения.
   */
  static final Map<String, int> _picks = {};
  int? _picked;

  void _endReplay() {
    _picked = null;
    _picks.remove(_levelId);
  }

  /*
   * 🔴 ЛЕСТНИЦА ОТКРЫТОЙ ИГРЫ — ДЛЯ ПАУЗЫ КАРКАСА («Уровень проще / сложнее», задача 654b5a60).
   * Веб показывает эти пункты с 10.09 (GameShell.tsx, `текущаяЛестница()`); натив их не знал —
   * жалоба 1be7fd33 «как уровни поменять — во всех играх». Лестница отмечается при [load];
   * оболочка, открывая новую игру, зовёт [newScreen] — лестница прошлой игры перестаёт быть текущей.
   */
  static LevelLadder? _active;
  static int _screen = 0;
  int _loadedOn = -1;

  /// Открыта новая игра: прежняя лестница больше не «текущая», выбор переигровки прежней снят.
  static void newScreen() {
    _screen++;
    _picks.clear();
    lastWin.value = null;
  }

  /// Лестница игры на экране; `null` — у игры нет лестницы или она ещё не загружена.
  static LevelLadder? get current => _active != null && _active!._loadedOn == _screen ? _active : null;

  /// Route the shared HUD and pause map to the selected mode without
  /// reloading it or resetting its progress and pending replay.
  void activateForCurrentScreen() {
    if (_loadedOn == _screen) _active = this;
  }
  int get failStreak => _failStreak;

  /// 🔴 ИСХОД ПАРТИИ — НАРУЖУ, ДЛЯ СТУПЕНИ-ПЕРЕХОДА (задача 4e3d3443).
  ///
  /// Ступень одной лестницы может играться в ДРУГОЙ игре («Кошки», сетки Тэтхэма, боссы
  /// в лестнице «Судоку»). Узнать, прошёл ли человек, можно только здесь: [win]/[fail] зовут
  /// все нативные игры, а `SessionReport` исхода не несёт. Слушателя ставит
  /// `LevelTransition` на время перехода и снимает после; обычной партии он не мешает.
  ///
  /// `lesson` — партия шла с подсмотренным разбором: такую не засчитывает ни своя
  /// лестница, ни чужая, ни победой, ни провалом.
  static void Function(bool passed, bool lesson)? onOutcome;
  static ({int? stars, String? gameId})? _reporting;

  /// Only available during the synchronous outcome callback. An award on the
  /// guest's screen is not proof of an equivalent stand-alone board.
  static ({int? stars, String? gameId})? get reportingOutcome => _reporting;

  /// Итог для экрана БЕЗ своей лестницы («Бездна»): иначе ступень-переход на нём не
  /// узнает, чем кончилась партия. Экраны с лестницей сюда не зовут — это делают [win]/[fail].
  static void reportOutcome(
    bool passed, {
    bool lesson = false,
    int? stars,
    String? gameId,
    String? trailRun,
  }) {
    if (trailRun != null && trailRun != GamePreset.str('ladderRun')) return;
    final previous = _reporting;
    _reporting = (
      stars: passed && !lesson ? stars?.clamp(1, 3) : null,
      gameId: gameId,
    );
    try {
      onOutcome?.call(passed, lesson);
    } finally {
      _reporting = previous;
    }
  }

  /// Фиксированный замер/пресет и чужая ступень не двигают лестницу.
  /// Полная тренировка `wu=1&progress=1` двигает отдельный ключ `_warmup`.
  bool get _frozen => (_launchParams['wu'] == '1' && _launchParams['progress'] != '1') ||
      (_launchParams['ladderGame'] ?? '').isNotEmpty;

  /// Генератор плейлистов узнаёт число уровней у самой игры, а не из списка.
  @visibleForTesting
  static void Function(LevelLadder ladder)? onLoad;

  /// A host ladder can load its own progress while a workout preset is active.
  Future<void> load({bool useGamePreset = true}) async {
    onLoad?.call(this);
    _lastUnlock = null;
    _lastGuestWin = null;
    _lastSavedWin = null;
    _active = this;
    _loadedOn = _screen;
    _launchParams = useGamePreset ? GamePreset.params : const {};
    _sessionLaunch = useGamePreset ? SessionLaunch.capture() : null;
    final preschoolWorkout = useGamePreset && GamePreset.isPreschoolWorkout;
    // Лестницу грузит экран на входе — началась новая партия, и отметка разбора,
    // оставшаяся от ДРУГОЙ игры, её не касается. Подробно — у [win].
    LessonUsed.reset();
    _training = useGamePreset && GamePreset.progressive;
    _trainingWinRecorded = false;
    _trainingLaunch = _training ? GamePreset.params : null;
    // First training round starts at L1; only its own ladder can raise it.
    _level = await _store.readInt('$_levelId.level') ?? 1;
    _best = await _store.readInt('$_levelId.best') ?? _level;
    if (persistFailStreak) {
      _failStreak = (await _store.readInt('$_levelId.failstreak') ?? 0).clamp(0, failStreakThreshold - 1);
    }
    if (_best < _level) _best = _level;
    // Ступень-переход открывает игру на ЗАДАННОМ уровне (`lvl`), не трогая сохранённый:
    // при переходе лестница не пишет ([win]/[fail]), поэтому уровень меняется только в памяти.
    final lvl = (_launchParams['ladderGame'] ?? '').isNotEmpty
        ? int.tryParse(_launchParams['lvl'] ?? '')
        : preschoolWorkout
            ? int.tryParse(_launchParams['level'] ?? '')
            : null;
    if (lvl != null && lvl >= 1) _level = lvl.clamp(1, maxLevel);
    // Выбор переигровки — только для обычной партии: у ступени-перехода и тренировки уровень задан снаружи.
    final picked = _picks[_levelId];
    _picked = lvl == null && !_training && picked != null && picked < _level ? picked : null;
    if (!preschoolWorkout && picked != null && picked >= _level) _picks.remove(_levelId);
    // An explicit replay from a mode home changes only this attempt.
    final replay = int.tryParse(_launchParams['menuReplayLevel'] ?? '');
    if (replay != null && _launchParams['wu'] != '1' && lvl == null) {
      selectForSetup(replay);
    }
  }

  /// Победа: следующий уровень, достигнутое подтягивается.
  ///
  /// 🔴 И ЗДЕСЬ ЖЕ ПАРТИЯ УХОДИТ В ВЕБ-ПОЛОВИНУ. Лестница — единственное место,
  /// которое зовёт КАЖДАЯ перенесённая игра в конце круга, поэтому отчёт стоит
  /// тут, а не в тридцати шести экранах по отдельности. Без него зарядка не
  /// двигает шаг, а статистика не видит нативных партий вовсе — см.
  /// [SessionReport].
  ///
  /// `score` и `timeSeconds` экран передаёт сам: лестница их не знает и не должна.
  /// Не передал — уедут нули, и это ЧЕСТНЕЕ выдуманного числа: ноль в статистике
  /// виден, а придуманный счёт неотличим от настоящего.
  /*
   * 🔴 ПАРТИЯ-ПРЕСЕТ ЛЕСТНИЦУ НЕ ДВИГАЕТ. Нашёл раздел «Пространство» 23.09.2026:
   * в вебе это правило стоит в 53 экранах (`passed = !isPreset && …`), а нативно не
   * было НИ В ОДНОМ — все 14 перенесённых звали `win()/fail()` безусловно. Значит шаг
   * зарядки молча менял личный уровень игрока: вверх при удаче, вниз при провале.
   *
   * Правило поставлено ЗДЕСЬ, а не в экранах: это свойство запуска, а не игры.
   * Записанное в каждом экране, оно будет забыто в следующем.
   *
   * ⚠️ Партия при этом всё равно уходит в статистику — она была, и прятать её
   * нельзя. Не двигается только лестница.
   *
   * 🔴 ОТМЕТКУ РАЗБОРА СЪЕДАЕТ ПАРТИЯ, КОТОРУЮ ОНА НЕ ЗАСЧИТАЛА. Нашёл раздел
   * «Объём памяти» 30.09.2026: [LessonUsed] — одна отметка на всё приложение, а
   * снимали её только экраны, где сброс вписали руками, — сначала один из 49 с
   * разбором. Замер поведением: разбор открыт в Корси → победа в «Матрице памяти»
   * дважды, разбора там не было — уровень стоит. Один взгляд на разбор в любой
   * игре, и лестница ни одной игры не росла до перезапуска, а человек не видел
   * почему. Сброс стоит здесь по той же причине, что и само правило. Партия с
   * разбором по-прежнему не засчитывается — зачётной становится следующая.
   */
  ///
  /// `difficulty` и `details` — для игр, у которых партия несёт больше, чем уровень:
  /// словарь SRS пишет пару языков, число смен языка и точность, как веб-версия.
  /// Не передали — уходит прежнее (`difficulty` = уровень, без `details`), поэтому
  /// остальные экраны это не задевает.
  ///
  /// Возвращает, ЗАСЧИТАНА ли победа лестницей (не пресет и не партия с разбором). По
  /// этому признаку экран решает, пора ли боя с боссом ([BossRound.due]): веха — свойство
  /// засчитанного уровня. Узнать это после вызова иначе нельзя — отметку разбора этот же
  /// вызов и снимает.
  /// 🔴 МЕТКА ШАГА ДОЕЗЖАЕТ В ПАРТИЮ, КАК У ВЕБА (задача 177a13df).
  ///
  /// «Оценка» узнаёт партию своего шага дословно: `sessionFitsStep` (`assessment.ts`)
  /// сверяет `difficulty` и `mode` партии с шагом. Шаг кладёт их в настройки как `diff` и
  /// `mode` (`stepToParams`, `warmup.ts`), а нативная партия уходила с `difficulty` =
  /// уровень и без `mode` — замер 30.09.2026: digit_span и sdmt шаг не опознавал, домен
  /// молча становился «средним, z = 0». Экран, передавший метку сам, — главнее.
  String? _stepLabel(String key) {
    if (_launchParams['wu'] != '1' || _launchParams['progress'] == '1') return null;
    final v = _launchParams[key];
    return v == null || v.isEmpty ? null : v;
  }

  /// `report: false` — лестница-хозяин ступени-перехода: партию уже записала чужая игра
  /// под своим типом, вторая (нулевая) партия «Судоку» исказила бы статистику.
  ///
  /// `advance: false` — партию доиграли купленной второй жизнью (задача 576405e7): она уходит
  /// в статистику как была, а лестница стоит, как в «Мишенях» (`ladderFrozenRef`). Иначе за
  /// штуку из магазина покупалась бы ступень, которую человек не взял.
  Future<bool> win({
    int score = 0,
    int timeSeconds = 0,
    int? errors,
    String? mode,
    String? difficulty,
    Map<String, Object?>? details,
    bool report = true,
    bool emitOutcome = true,
    bool advance = true,
    int? stars,
    FutureOr<void> Function(SavedLevelWin)? onConfirmedVictory,
  }) async {
    if (_solutionReview) return false;
    if (_launchParams['wu'] == '1' && !identical(_launchParams, GamePreset.params)) return false;
    // A playlist step may report completion twice while the host changes routes.
    if (_training &&
        (_trainingWinRecorded ||
            !identical(_trainingLaunch, GamePreset.params))) {
      return false;
    }
    // Mark before awaits, including lessons: a duplicated lesson completion
    // must not become a clean win after LessonUsed.reset().
    if (_training) _trainingWinRecorded = true;
    if (!persistFailStreak) _failStreak = 0;
    final winScreen = _loadedOn;
    final before = level;
    final bestBefore = _best;
    _lastUnlock = null;
    _lastSavedWin = null;
    _lastGuestWin = null;
    // Переигровка пройденного: звёзды за сыгранный уровень пишутся, достигнутое не двигается — следующая
    // ступень после выбранной всё равно не выше достигнутой. Раунд кончился — выбор снимается.
    final replay = _picked != null;
    _endReplay();
    // Пресет — шаг зарядки, разбор — партия с показанным решением. В обоих
    // случаях лестница меряла бы не человека, поэтому не двигается.
    final lesson = LessonUsed.inRound;
    // Переход тоже не засчитывает: уровень чужой ступени — не уровень этой игры, и босса
    // на «вехе» внутри чужой партии быть не должно ([BossRound.due] смотрит сюда).
    final counted = advance && !_frozen && !lesson;
    final guestVictory = advance && !lesson && !_training &&
        _launchParams['wu'] != '1' && _activeGuestLaunch;
    final earned = stars ?? starsForErrors(errors);
    final result = SavedLevelWin(level: before, stars: earned.clamp(1, 3), errors: errors);
    LessonUsed.reset();
    if (counted && !replay) {
      _failStreak = 0;
      if (_level < maxLevel) _level += 1;
      if (_level > _best) _best = _level;
      await _save();
    }
    final unlocked = counted &&
        !replay &&
        !_training &&
        _level == before + 1 &&
        _level > bestBefore &&
        _level <= (lastLevel ?? maxLevel)
        ? _level
        : null;
    if (report) {
      // Синапсу (852e4b4a): исход и уровень до/после — их знает только лестница.
      SynapseFeed.expect(
        outcome: lesson ? Outcome.lesson : Outcome.won,
        level: _level,
        levelBefore: before,
      );
      await SessionReport.send(
        launch: _sessionLaunch,
        gameType: sessionType ?? gameId,
        score: score,
        timeSeconds: timeSeconds,
        errors: errors,
        mode: mode ?? _stepLabel('mode') ?? sessionMode,
        difficulty: difficulty ?? _stepLabel('diff') ?? '${replay ? before : _level}',
        details: _withLesson(
          _training
              ? {...?details, 'warmup_progress': true, 'level': before, 'outcome_goal_met': true}
              : _sessionLaunch?.isWarmup == true ? {...?details, 'outcome_goal_met': true} : details,
          lesson,
        ),
      );
    }
    Future<void> confirm() async {
      try {
        await onConfirmedVictory?.call(result);
      } catch (error) {
        // A separate credit write must not suppress the original game result.
        debugPrint('[LevelLadder] Could not deliver source victory ($gameId): ${error.runtimeType}');
      }
    }
    if (guestVictory && onConfirmedVictory != null) await confirm();
    if (guestVictory && _activeGuestLaunch) _lastGuestWin = result;
    if (emitOutcome) {
      reportOutcome(
        true, lesson: lesson, stars: guestVictory ? result.stars : null,
        gameId: gameId, trailRun: _trailRun,
      );
    }
    // Keep transit reporting in its existing order, but don't publish a
    // personal victory or walk until both the level and stars are saved.
    bool stillHere() => _loadedOn == winScreen && _screen == winScreen;
    if (stillHere()) lastWin.value = null;
    if (counted && !_training) {
      try {
        await _saveStars(before, earned);
      } catch (error) {
        debugPrint('[LevelLadder] Stars were not saved ($gameId): ${error.runtimeType}');
        return false;
      }
      if (onConfirmedVictory != null) await confirm();
      if (stillHere()) {
        final saved = result;
        _lastSavedWin = saved;
        final store = _store;
        final destination = !replay && !_training && before >= bestBefore &&
                store is TrailJourneyStore
            ? (store as TrailJourneyStore).nextJourneyPosition(before)
            : unlocked;
        if (destination != null && destination != before &&
            destination >= 1 && destination <= (lastLevel ?? maxLevel)) {
          _lastUnlock = (from: before, to: destination, stars: saved.stars);
        }
        lastWin.value = (gameId: gameId, level: saved.level, stars: saved.stars);
      }
    }
    if (stillHere() && (counted || guestVictory)) onEarnedVictoryCue?.call();
    return counted;
  }

  /*
   * 🔴 ПАРТИЯ С РАЗБОРОМ НЕСЁТ `lesson: true` — ОДНИМ МЕСТОМ ДЛЯ ВСЕХ НАТИВНЫХ ЭКРАНОВ
   * (задача 9660186d, 30.09.2026). Уровень такая партия не двигала и раньше, а монеты и
   * серия «чисто» считаются в `saveSession` веба — и флага там не было: итог писал
   * «не засчитывается» и тут же «+100 ×2 · чисто». Читатель — `api.ts` (без ×2, серия не
   * тикается). Экрану ничего делать не нужно: признак берётся из `LessonUsed`.
   */
  static Map<String, Object?>? _withLesson(
    Map<String, Object?>? details,
    bool lesson,
  ) => lesson ? {...?details, 'lesson': true} : details;

  /// Провал. Опускает уровень только на третий подряд — один промах ничего не стоит.
  ///
  /// ⚠️ Проигранная партия — ТОЖЕ партия: она идёт в статистику и двигает шаг
  /// зарядки так же, как выигранная. Иначе человек, проваливший шаг серии,
  /// застрял бы на нём навсегда.
  ///
  /// `difficulty`, `details` и `advance` — как у [win]: не переданы — уходит прежнее.
  Future<void> fail({
    int score = 0,
    int timeSeconds = 0,
    int? errors,
    String? mode,
    String? difficulty,
    Map<String, Object?>? details,
    bool report = true,
    bool emitOutcome = true,
    bool advance = true,
  }) async {
    if (_solutionReview) return;
    if (_launchParams['wu'] == '1' && !identical(_launchParams, GamePreset.params)) return;
    if (_training && !identical(_trainingLaunch, GamePreset.params)) return;
    final lesson = LessonUsed.inRound;
    final before = level;
    LessonUsed.reset(); // см. [win]: отметку съедает партия, которую она не засчитала
    // Переигровка пройденного провалов не копит (как веб): человек сам полез в лёгкое — это не показатель.
    final replay = _picked != null;
    _endReplay();
    // `advance: false` — как у [win]: партия с купленной жизнью провалов тоже не копит.
    if (!advance || _frozen || _training || lesson || replay) {
      // Ни пресет, ни переход, ни партия с разбором не копят провалов: иначе три шага зарядки
      // подряд (или три подсмотренных решения) опустили бы личный уровень, который
      // человек в этих партиях и не защищал.
      if (report) {
        SynapseFeed.expect(
          outcome: lesson ? Outcome.lesson : Outcome.finished,
          level: _level,
          levelBefore: before,
        );
        await SessionReport.send(
          launch: _sessionLaunch,
          gameType: sessionType ?? gameId,
          score: score,
          timeSeconds: timeSeconds,
          errors: errors,
          mode: mode ?? _stepLabel('mode') ?? sessionMode,
          difficulty: difficulty ?? _stepLabel('diff') ?? '$before',
          details: _withLesson(
            _training
                ? {...?details, 'warmup_progress': true, 'level': before, 'outcome_goal_met': false}
                : _sessionLaunch?.isWarmup == true ? {...?details, 'outcome_goal_met': false} : details,
            lesson,
          ),
        );
      }
      if (emitOutcome) {
        reportOutcome(false, lesson: lesson, gameId: gameId, trailRun: _trailRun);
      }
      return;
    }
    _failStreak += 1;
    if (_failStreak >= failStreakThreshold) {
      _failStreak = 0;
      if (_level > 1) _level -= 1;
    }
    await _save();
    if (report) {
      SynapseFeed.expect(
        outcome: Outcome.finished,
        level: _level,
        levelBefore: before,
      );
      await SessionReport.send(
        launch: _sessionLaunch,
        gameType: sessionType ?? gameId,
        score: score,
        timeSeconds: timeSeconds,
        errors: errors,
        mode: mode ?? _stepLabel('mode') ?? sessionMode,
        difficulty: difficulty ?? _stepLabel('diff') ?? '$_level',
        details: details,
      );
    }
    if (emitOutcome) reportOutcome(false, gameId: gameId, trailRun: _trailRun);
  }

  /// Restore an unfinished attempt without changing personal progress.
  void restoreAttemptLevel(int level) {
    final n = level.clamp(1, maxLevel);
    if (n == this.level) return;
    _picked = n;
  }

  /// Select an already unlocked start level in memory only. Returning to the
  /// actual personal level cancels the replay so the next win can advance it.
  void selectForSetup(int level) {
    if (_training || _frozen ||
        !LevelAccess.unlocked(level, best: _best, last: maxLevel)) {
      return;
    }
    _picked = level == _level ? null : level;
    _picks.remove(_levelId);
  }

  /// Человек сам выбрал уровень (карта, «Уровень проще / сложнее»).
  ///
  /// Ниже достигнутого — переигровка: только в памяти, на один раунд (см. [_picks]); личный уровень и
  /// достигнутое не трогаются. На достигнутом и выше — как [setLevel]: выбор снимается, уровень пишется
  /// («сложнее» до достигнутого раньше, «Мишени» записывают взятую ступень).
  Future<void> pick(int level) async {
    final n = level.clamp(1, maxLevel);
    if (n < _level && !_training && !_frozen) {
      _picked = n;
      _picks[_levelId] = n;
      return;
    }
    await setLevel(n);
  }

  /// Записать уровень как личный (веб `setLevel`): «↺ 1» — начать лестницу с первого уровня, взятая
  /// ступень в игре со своим счётом ступеней. Достигнутое не срезается.
  Future<void> setLevel(int level) async {
    _endReplay();
    _level = level.clamp(1, maxLevel);
    _failStreak = 0;
    if (_level > _best) _best = _level;
    await _save();
  }

  /*
   * 🔴 ЗВЁЗДЫ ЗА УРОВЕНЬ — ЗДЕСЬ, ОДНИМ МЕСТОМ ДЛЯ ВСЕХ ИГР С ЛЕСТНИЦЕЙ (задача a5fe49c9, 11.11.2026).
   * В вебе их писал `LevelCleared` у каждой игры (`levelStars.ts`, ключ `psygames_<игра>_stars_<профиль>`),
   * при переезде на Flutter запись осталась у 3 игр из ~70 — тропинке уровней нечего было показывать,
   * а счётчик «пройдено уровней» в каталоге стоял на нуле. Засчитанная победа пишет лучшее за уровень;
   * своя формула игры — аргументом `stars`, иначе по ошибкам, как в вебе по умолчанию (без ошибок — 3).
   */
  /// Звёзды по числу ошибок: 0 → 3, до двух → 2, больше → 1; ошибок игра не знает → 3 (как `LevelCleared`).
  /// Записанные звёзды последней засчитанной победы на экране. Одна на экран, а не на
  /// лестницу: у «Шульте» лестниц несколько (обычная и три «Серии»), и [current] — последняя загруженная,
  /// а не та, что выиграла. Итог уровня ([LevelResult]) открывается раньше записи и подписан на это.
  static final lastWin = ValueNotifier<({String gameId, int level, int stars})?>(null);

  static int starsForErrors(int? errors) => errors == null || errors == 0 ? 3 : errors <= 2 ? 2 : 1;

  /// Лучшие звёзды по уровням (`{уровень: звёзды}`); пусто — побед со звёздами не было.
  Future<Map<int, int>> stars() async {
    final s = _store;
    return s is StarsStore ? (s as StarsStore).readStars(gameId) : const {};
  }

  Future<void> _saveStars(int level, int stars) async {
    if (_store case final PlayedStarsStore s) {
      await s.savePlayedStars(level, stars.clamp(1, 3));
    } else if (_store case final StarsStore s) {
      await _writeBest(s, level, stars);
    }
  }

  Future<void> _writeBest(StarsStore s, int level, int stars) async {
    final map = Map<int, int>.of(await s.readStars(gameId));
    if ((map[level] ?? 0) >= stars) return;
    map[level] = stars.clamp(1, 3);
    await s.writeStars(gameId, map);
  }

  Future<void> _save() async {
    await _store.writeInt('$_levelId.level', _level);
    await _store.writeInt('$_levelId.best', _best);
    if (persistFailStreak) await _store.writeInt('$_levelId.failstreak', _failStreak);
  }
}

/// Сектор карты уровней: уровни [from]…[to] (включительно) под одним названием.
class LevelSector {
  const LevelSector({
    required this.from,
    required this.to,
    required this.name,
    this.landmark,
  });
  final int from, to;
  final String name;
  final LevelSectorLandmark? landmark;
}

/// Optional visual marker only. Neither exploration nor arrival changes saves.
class LevelSectorLandmark {
  const LevelSectorLandmark({
    required this.towerAsset,
    required this.guideAsset,
    required this.destination,
  });

  final String towerAsset, guideAsset, destination;
}

/// Хранилище уровня. Отдельным интерфейсом, чтобы пробы шли без файлов и без
/// настоящего устройства, а приложение подставляло своё хранилище.
abstract class LevelStore {
  Future<int?> readInt(String key);
  Future<void> writeInt(String key, int value);
}

/// Хранилище, умеющее звёзды по уровням (общая запись с вебом). Лестница пишет их, только если
/// её хранилище это умеет: у «Судоку» своё хранилище дороги и свои звёзды.
abstract class StarsStore {
  Future<Map<int, int>> readStars(String gameId);
  Future<void> writeStars(String gameId, Map<int, int> stars);
}

/// A projected best can include an already credited source win. It must not
/// stand in for saving the win that was just played on the host trail.
abstract interface class PlayedStarsStore implements StarsStore {
  Future<void> savePlayedStars(int level, int earnedStars);
}

/// If a trail has a saved or already credited step, its legal continuation
/// can differ from the temporary ladder's arithmetic next level.
abstract class TrailJourneyStore {
  int? nextJourneyPosition(int playedLevel);
}

class MemoryLevelStore implements LevelStore, StarsStore {
  final Map<String, int> _data = {};
  final Map<String, Map<int, int>> _stars = {};

  @override
  Future<Map<int, int>> readStars(String gameId) async => _stars[gameId] ?? const {};

  @override
  Future<void> writeStars(String gameId, Map<int, int> stars) async => _stars[gameId] = Map.of(stars);

  @override
  Future<int?> readInt(String key) async => _data[key];

  @override
  Future<void> writeInt(String key, int value) async => _data[key] = value;
}
