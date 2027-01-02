import 'dart:convert';

import '../shared_state.dart';
import 'adaptive_trail_skip.dart';

/// Результат выбора следующего задания.
class AdaptivePick {
  const AdaptivePick({
    required this.index,
    required this.reason,
    this.replacementTaskId,
  });

  final int index;
  final String reason;
  final String? replacementTaskId;
}

/// Степень освоения игры в тропе.
enum GameMastery {
  /// Игрок ещё не встречал игру или пропускал до начала.
  newGame,

  /// Были попытки, но менее 2 самостоятельных побед.
  learning,

  /// 2+ победы и редкие броски посередине.
  confident,

  /// 5+ побед и высокий win-rate.
  mastered,
}

/// Метрики одной игры для адаптивного подбора.
extension type const GameStrength._(
  AdaptiveTrailSignal signal,
) {
  int get shows => signal.shows;
  int get selfWins => signal.selfWins;
  int get skipsBeforeStart => signal.skipsBeforeStart;
  int get skipsAfterAttempt => signal.skipsAfterAttempt;

  double get winRate => shows == 0 ? 0.0 : selfWins / shows;
  double get dropRate => shows == 0
      ? 0.0
      : skipsAfterAttempt / shows;
  double get hardRate => shows == 0
      ? 0.0
      : (signal.reasons['tooHard'] ?? 0) / shows;

  GameMastery get mastery {
    if (shows == 0 || (shows == skipsBeforeStart && selfWins == 0)) {
      return GameMastery.newGame;
    }
    if (selfWins >= 5 && winRate >= 0.7) return GameMastery.mastered;
    if (selfWins >= 2 && dropRate < 0.3) return GameMastery.confident;
    return GameMastery.learning;
  }
}

/// Управляет личной очередью тропы, пропусками и адаптивным подбором.
///
/// Не меняет опубликованную карту, зачёты и звёзды. Вся адаптивность — это
/// личная очередь `psygames_${hub}_adaptive_v2_$profile`: какие задания
/// показывались, пропускались, с какими причинами, и какой следующий шаг.
///
/// Правила в одном месте:
/// - Пропуск убирает всю игру из остатка текущего круга и откладывает её
///   до следующего круга.
/// - Пропущенное задание не засчитывается: нет очков, звёзд и победы.
/// - Состояние сохраняется между перезапусками.
/// - Уже зачтённые задания больше не предлагаются.
/// - «Слишком сложно» откладывает игру до следующего круга; облегчение
///   выбирается при возвращении игры, а не сразу после пропуска.
/// - Каждая игра начинается с мягкого входа (минимальный уровень).
/// - После успеха уровень растёт, после провала/пропуска — возвращается
///   к мягкому входу.
class AdaptiveTrailController {
  AdaptiveTrailController({
    required this.state,
    required this.profile,
    required this.hub,
    required this.taskIds,
    required this.gameOf,
    required this.earnedSteps,
    this.enabledGames,
    this.enabledTask,
    this.pilotThreshold = 5,
  });

  final SharedState state;
  final String profile;
  final String hub;
  List<String> taskIds;
  final String Function(String taskId) gameOf;

  /// Игры, включённые сейчас шестерёнкой. Маршрут хранит и начатые раньше ступени выключенных
  /// игр (порядок взятого не меняется) — личная очередь их больше не предлагает.
  /// Функцией: шестерёнку меняют, пока тропа открыта.
  final Set<String> Function()? enabledGames;

  /// То же по одной ступени: режим внутри включённой игры выключают отдельно.
  final bool Function(String taskId)? enabledTask;

  bool _enabled(String taskId) =>
      (enabledGames?.call().contains(gameOf(taskId)) ?? true) &&
      (enabledTask?.call(taskId) ?? true);

  /// Сколько первых ступеней уже позади по сохранённому личному уровню.
  ///
  /// 🔴 ОБЯЗАТЕЛЬНО, ЧТОБЫ НЕ ЗАБЫЛИ. Пока поле было необязательным, его дало только «Судоку»,
  /// а «Конфликт внимания» и «Объём памяти» после «Пропустить» отбрасывали человека к первым
  /// уровням (02.01.2027). Тропа без своей лестницы пишет [starsOnly] — осознанно.
  final int Function() earnedSteps;

  /// Своей лестницы у тропы нет: всё пройденное видно по звёздам заданий.
  static int starsOnly() => 0;

  /// Порог частоты показов для сводки разработчика.
  final int pilotThreshold;

  static String storageKey(String profile, String hub) =>
      'psygames_${hub}_adaptive_v2_$profile';

  void useTaskIds(List<String> ids) {
    final queued = _roundQueue.toSet();
    final deferred = _deferred.toSet();
    final pending = _roundQueue.firstOrNull;
    final last = _events.lastOrNull;
    final active = last?.taskId == pending && last?.kind != AdaptiveTrailEventKind.passed &&
            last?.kind != AdaptiveTrailEventKind.skipped
        ? pending
        : null;
    taskIds = List.unmodifiable(ids);
    _roundQueue = [
      for (final id in taskIds)
        if (queued.contains(id)) id,
    ];
    _deferred = [
      for (final id in taskIds)
        if (deferred.contains(id)) id,
    ];
    // Settings may alter future task order, but an open attempt keeps its ID.
    if (active != null && _roundQueue.remove(active)) {
      _roundQueue.insert(0, active);
    }
  }

  List<AdaptiveTrailEvent> _events = [];
  List<String> _roundQueue = [];
  List<String> _deferred = [];
  int _round = 0;
  bool _loaded = false;
  String? _locomotive;

  /// Текущий локомотив тропы — игра, которая задаёт ритм.
  String? get locomotive => _locomotive;

  /// Агрегированные метрики по одной игре.
  GameStrength strength(String gameId) => GameStrength._(
    _signalFor(gameId),
  );

  /// Степень освоения игры.
  GameMastery mastery(String gameId) => strength(gameId).mastery;

  /// Выбрать локомотив из набора игр по наивысшей освоенности.
  ///
  /// [preferred] используется как tie-breaker при равных метриках
  /// (например, когда истории ещё нет). Без него сохраняется порядок
  /// опубликованной тропы, даже когда каталог разрастается.
  String? pickLocomotive(Set<String> games, {String? preferred}) {
    String? bestGame;
    GameStrength? bestStrength;
    for (final game in games) {
      final candidate = strength(game);
      final best = bestStrength;
      final rank = best == null
          ? 1
          : _compareLocomotiveStrength(candidate, best);
      if (rank > 0 || (rank == 0 && game == preferred)) {
        bestGame = game;
        bestStrength = candidate;
      }
    }
    return bestGame;
  }

  static int _compareLocomotiveStrength(GameStrength a, GameStrength b) {
    final mastery = a.mastery.index.compareTo(b.mastery.index);
    if (mastery != 0) return mastery;
    final wins = a.selfWins.compareTo(b.selfWins);
    if (wins != 0) return wins;
    return b.dropRate.compareTo(a.dropRate);
  }

  /// Запомнить выбранный локомотив.
  Future<void> selectLocomotive(Set<String> games, {String? preferred}) async {
    await load();
    _locomotive = pickLocomotive(games, preferred: preferred);
    await _save();
  }

  /// Рекомендуемый уровень для следующего показа игры.
  ///
  /// [publishedLevel] — уровень из опубликованного маршрута.
  /// [minLevel] и [maxLevel] — границы уровней игры в каталоге.
  int pickLevel(
    String gameId,
    int publishedLevel, {
    required int minLevel,
    required int maxLevel,
  }) {
    final m = mastery(gameId);
    final base = switch (m) {
      GameMastery.newGame || GameMastery.learning => minLevel,
      GameMastery.confident => (publishedLevel + 1).clamp(minLevel, maxLevel),
      GameMastery.mastered => (publishedLevel + 2).clamp(minLevel, maxLevel),
    };

    // Провал или явно отмеченная чрезмерная сложность может облегчить следующий
    // показ. Обычный пропуск оценку навыка и уровень не снижает.
    final last = _events.lastWhere(
      (e) =>
          gameOf(e.taskId) == gameId &&
          (e.kind == AdaptiveTrailEventKind.passed ||
              e.kind == AdaptiveTrailEventKind.failed ||
              e.kind == AdaptiveTrailEventKind.skipped),
      orElse: () => const AdaptiveTrailEvent(
        taskId: '',
        kind: AdaptiveTrailEventKind.shown,
      ),
    );
    if (last.taskId.isNotEmpty &&
        (last.kind == AdaptiveTrailEventKind.failed ||
            (last.kind == AdaptiveTrailEventKind.skipped &&
                last.reason == AdaptiveSkipReason.tooHard))) {
      return (base - 1).clamp(minLevel, maxLevel);
    }
    return base;
  }

  AdaptiveTrailSignal _signalFor(String gameId) {
    var shows = 0;
    var skipsBeforeStart = 0;
    var skipsAfterAttempt = 0;
    var selfWins = 0;
    final reasons = <String, int>{};
    for (final event in _events.where((e) => gameOf(e.taskId) == gameId)) {
      switch (event.kind) {
        case AdaptiveTrailEventKind.shown:
          shows++;
        case AdaptiveTrailEventKind.skipped:
          if (event.hasAttempt) {
            skipsAfterAttempt++;
          } else {
            skipsBeforeStart++;
          }
          if (event.reason != null) {
            final name = event.reason!.name;
            reasons[name] = (reasons[name] ?? 0) + 1;
          }
        case AdaptiveTrailEventKind.passed:
          if (event.outcome == 'self') selfWins++;
        default:
          break;
      }
    }
    return AdaptiveTrailSignal(
      profile: profile,
      hub: hub,
      taskId: '',
      gameId: gameId,
      shows: shows,
      skipsBeforeStart: skipsBeforeStart,
      skipsAfterAttempt: skipsAfterAttempt,
      reasons: reasons,
      selfWins: selfWins,
    );
  }

  Future<void> load() async {
    if (_loaded) return;
    final raw = state.get(storageKey(profile, hub));
    if (raw != null && raw.isNotEmpty) {
      try {
        final data = jsonDecode(raw) as Map<String, Object?>;
        final events = (data['events'] as List?)?.cast<Map<String, Object?>>();
        _events = events?.map(AdaptiveTrailEvent.fromJson).toList() ?? [];
        final queue = (data['queue'] as List?)?.cast<String>();
        _roundQueue = queue?.toList() ?? [];
        final deferred = (data['deferred'] as List?)?.cast<String>();
        _deferred = deferred?.toList() ?? [];
        _round = (data['round'] as num?)?.toInt() ?? 0;
        _locomotive = data['locomotive'] as String?;
      } on FormatException {
        _resetState();
      }
    }
    _loaded = true;
  }

  /// A launch is not implied by a slot's position before the skip target.
  bool hasOpenedTask(String id) => _events.any(
    (event) => event.taskId == id && event.kind == AdaptiveTrailEventKind.shown,
  );

  void _resetState() {
    _events = [];
    _roundQueue = [];
    _deferred = [];
    _round = 0;
    _locomotive = null;
  }

  Future<void> _save() async {
    await state.set(storageKey(profile, hub), jsonEncode({
      'events': _events.map((e) => e.toJson()).toList(),
      'queue': _roundQueue,
      'deferred': _deferred,
      'round': _round,
      if (_locomotive != null) 'locomotive': _locomotive,
    }));
  }

  /// Resume a personal route after a skip, without advancing the authored
  /// ladder. Before the first skip, the normal authored entry stays in charge.
  AdaptivePick? resumeAfterSkip({
    required Map<String, int> stars,
    required int nextIndex,
  }) {
    final visible = taskIds.toSet();
    if (visible.isEmpty || (_round == 0 && _deferred.isEmpty) || !_events.any((event) =>
        event.kind == AdaptiveTrailEventKind.skipped &&
        visible.contains(event.taskId))) {
      return null;
    }
    final pick = pickNext(stars: stars, nextIndex: nextIndex);
    return pick.reason == 'map-complete' ? null : pick;
  }

  /// Следующий шаг по личной очереди.
  ///
  /// [stars] — подтверждённые зачёты (taskId → звёзды).
  /// [nextIndex] — следующая позиция по опубликованной карте, если личная
  /// очередь пуста.
  AdaptivePick pickNext({
    required Map<String, int> stars,
    required int nextIndex,
  }) {
    _markBehind(earnedSteps());
    _pruneCompleted(stars);
    _ensureQueue(stars);

    if (_roundQueue.isEmpty) {
      final index = nextIndex.clamp(0, taskIds.length - 1);
      return AdaptivePick(index: index, reason: 'map-complete');
    }

    final last = _events.isEmpty ? null : _events.last;
    if (last != null && last.kind == AdaptiveTrailEventKind.skipped &&
        taskIds.contains(last.taskId)) {
      final queuedId = _roundQueue.first;
      final gameId = gameOf(queuedId);
      final level = _gameLevelOf(last.taskId);
      String? replacement;
      for (final id in taskIds) {
        if (gameOf(id) == gameId &&
            _gameLevelOf(id) == level &&
            !_done(id, stars)) {
          replacement = id;
          break;
        }
      }
      if (replacement != null && replacement != queuedId) {
        _roundQueue.removeAt(0);
        _roundQueue.remove(replacement);
        _roundQueue.insert(0, replacement);
      }
    }

    final taskId = _roundQueue.first;
    final index = taskIds.indexOf(taskId);
    if (index < 0) {
      _roundQueue.removeAt(0);
      return pickNext(stars: stars, nextIndex: nextIndex);
    }
    return AdaptivePick(index: index, reason: 'round:$_round:$taskId');
  }

  int _gameLevelOf(String taskId) {
    final gameId = gameOf(taskId);
    var level = 0;
    for (final id in taskIds) {
      if (gameOf(id) == gameId) level++;
      if (id == taskId) return level;
    }
    return 0;
  }

  /// Пройденное без звезды: ступени ниже личного уровня (её тогда не давали) и свои победы.
  ///
  /// 🔴 ПРОПУСК ЭТОГО НЕ ОТМЕНЯЕТ. После «Пропустить» партии личной очереди уровень не двигают,
  /// он растёт только победой на своей ступени: пропущенная ступень всегда не ниже его. Раньше
  /// ступени игры с её первого пропуска считались непройденными, и «Пропустить», нажатое на
  /// старом уровне, держало человека с 92-го уровня на 2-м (отзыв 30.12.2026).
  Set<String> _behind = const {};

  void _markBehind(int earned) => _behind = {
    ...taskIds.take(earned),
    // Победы из собственного журнала: экран мог передать звёзды, снятые до начала серии.
    for (final event in _events)
      if (event.kind == AdaptiveTrailEventKind.passed && event.outcome == 'self') event.taskId,
  };

  bool _done(String id, Map<String, int> stars) =>
      (stars[id] ?? 0) > 0 || _behind.contains(id);

  /// Убрать зачтённые задания из текущего круга и отложенных.
  void _pruneCompleted(Map<String, int> stars) {
    // Settings can remove routes after the queue was saved. Prune before
    // gameOf resolves IDs against the current playlist, not the old one.
    final visible = taskIds.toSet();
    bool unavailable(String id) =>
        !visible.contains(id) || _done(id, stars) || !_enabled(id);
    _roundQueue.removeWhere(unavailable);
    _deferred.removeWhere(unavailable);
  }

  /// Если текущий круг закончился, начать новый.
  ///
  /// На первом круге отложенные задания не включаются: они пойдут на
  /// следующем круге. На последующих кругах отложенные идут первыми.
  /// Все задания игр, присутствующих в отложенных, исключаются из остатка
  /// текущего круга.
  void _ensureQueue(Map<String, int> stars) {
    if (_roundQueue.isNotEmpty) return;
    final deferredGames = _deferred.map(gameOf).toSet();
    final remaining = <String>[
      for (final id in taskIds)
        if (!_done(id, stars) &&
            _enabled(id) &&
            !_deferred.contains(id) &&
            !deferredGames.contains(gameOf(id))) id,
    ];
    if (_round == 0) {
      _roundQueue = remaining;
    } else {
      _roundQueue = <String>[
        for (final id in _deferred)
          if (!_done(id, stars) && taskIds.contains(id) && _enabled(id)) id,
        ...remaining,
      ];
      _deferred = [];
    }
    if (_roundQueue.isNotEmpty) _round++;
  }

  /// Записать показ задания.
  Future<void> recordShown(String taskId) async {
    await load();
    _events.add(AdaptiveTrailEvent(
      taskId: taskId,
      kind: AdaptiveTrailEventKind.shown,
      at: DateTime.now(),
    ));
    await _save();
  }

  /// Записать начало попытки.
  Future<void> recordStarted(String taskId) async {
    await load();
    _events.add(AdaptiveTrailEvent(
      taskId: taskId,
      kind: AdaptiveTrailEventKind.started,
      at: DateTime.now(),
    ));
    await _save();
  }

  /// Записать пропуск.
  ///
  /// [hasAttempt] — была ли начата попытка (хотя бы одно действие).
  /// [reason] — опциональная причина, указанная после перехода.
  ///
  /// Убирает всю игру [taskId] из остатка текущего круга и откладывает её
  /// до следующего круга. Задание не засчитывается.
  Future<void> recordSkipped(
    String taskId, {
    bool hasAttempt = false,
    AdaptiveSkipReason? reason,
  }) async {
    await load();
    _events.add(AdaptiveTrailEvent(
      taskId: taskId,
      kind: AdaptiveTrailEventKind.skipped,
      hasAttempt: hasAttempt,
      reason: reason,
      at: DateTime.now(),
    ));

    final gameId = gameOf(taskId);
    final toDefer = _roundQueue.where((id) => gameOf(id) == gameId).toList();
    _roundQueue.removeWhere((id) => gameOf(id) == gameId);
    for (final id in toDefer) {
      if (!_deferred.contains(id)) _deferred.add(id);
    }
    // Само пропущенное задание тоже откладываем, даже если его уже нет
    // в текущем круге.
    if (!_deferred.contains(taskId)) _deferred.add(taskId);

    await _save();
  }

  /// Записать подтверждённый исход.
  ///
  /// Засчитывается только самостоятельная победа ([passed] && [self]).
  Future<void> recordOutcome(
    String taskId, {
    required bool passed,
    required bool self,
    int? seconds,
  }) async {
    await load();
    if (passed && self) {
      _roundQueue.removeWhere((id) => id == taskId);
      _deferred.removeWhere((id) => id == taskId);
    }
    _events.add(AdaptiveTrailEvent(
      taskId: taskId,
      kind: passed
          ? AdaptiveTrailEventKind.passed
          : AdaptiveTrailEventKind.failed,
      hasAttempt: true,
      outcome: passed ? (self ? 'self' : 'assisted') : 'failed',
      seconds: seconds,
      at: DateTime.now(),
    ));
    await _save();
  }

  /// Агрегированный сигнал по тропе/игре/заданию.
  AdaptiveTrailSignal signal({
    required String taskId,
    required String gameId,
  }) {
    var shows = 0;
    var skipsBeforeStart = 0;
    var skipsAfterAttempt = 0;
    var selfWins = 0;
    final reasons = <String, int>{};
    for (final event in _events.where((e) => e.taskId == taskId)) {
      switch (event.kind) {
        case AdaptiveTrailEventKind.shown:
          shows++;
        case AdaptiveTrailEventKind.skipped:
          if (event.hasAttempt) {
            skipsAfterAttempt++;
          } else {
            skipsBeforeStart++;
          }
          if (event.reason != null) {
            final name = event.reason!.name;
            reasons[name] = (reasons[name] ?? 0) + 1;
          }
        case AdaptiveTrailEventKind.passed:
          if (event.outcome == 'self') selfWins++;
        default:
          break;
      }
    }
    return AdaptiveTrailSignal(
      profile: profile,
      hub: hub,
      taskId: taskId,
      gameId: gameId,
      shows: shows,
      skipsBeforeStart: skipsBeforeStart,
      skipsAfterAttempt: skipsAfterAttempt,
      reasons: reasons,
      selfWins: selfWins,
    );
  }

  /// Все игры, которые встречались в событиях.
  Set<String> get _gameIds =>
      _events.map((e) => gameOf(e.taskId)).toSet();

  /// Сбросить текущий круг: пересчитать очередь заново при следующем выборе.
  /// События и метрики не трогаются.
  Future<void> resetRound() async {
    await load();
    _roundQueue = [];
    _deferred = [];
    _round = 0;
    await _save();
  }

  /// Сводка для разработчика: JSON, читаемый человеком.
  Map<String, Object?> report() {
    final games = _gameIds.toList()..sort();
    return {
      'profile': profile,
      'hub': hub,
      'generated_at': DateTime.now().toUtc().toIso8601String(),
      'event_count': _events.length,
      'round': _round,
      'queue_length': _roundQueue.length,
      'deferred_length': _deferred.length,
      'locomotive': _locomotive,
      'masteries': {
        for (final game in games)
          game: {
            'mastery': mastery(game).name,
            ...strength(game).signal.toJson(),
          },
      },
      'signals': _signalsJson(),
    };
  }

  List<Map<String, Object?>> _signalsJson() => [
    for (final s in allSignals())
      if (s.shows > 0 || s.skipsBeforeStart > 0 || s.skipsAfterAttempt > 0 || s.selfWins > 0)
        s.toJson(),
  ];

  /// Все сигналы для сводки разработчика.
  List<AdaptiveTrailSignal> allSignals() => [
    for (final id in taskIds)
      AdaptiveTrailSignal(
        profile: profile,
        hub: hub,
        taskId: id,
        gameId: gameOf(id),
        shows: _events.where((e) => e.taskId == id && e.kind == AdaptiveTrailEventKind.shown).length,
        skipsBeforeStart: _events.where((e) => e.taskId == id && e.kind == AdaptiveTrailEventKind.skipped && !e.hasAttempt).length,
        skipsAfterAttempt: _events.where((e) => e.taskId == id && e.kind == AdaptiveTrailEventKind.skipped && e.hasAttempt).length,
        reasons: {},
        selfWins: _events.where((e) => e.taskId == id && e.kind == AdaptiveTrailEventKind.passed && e.outcome == 'self').length,
      ),
  ];
}
