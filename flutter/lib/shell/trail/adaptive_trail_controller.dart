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
class AdaptiveTrailController {
  AdaptiveTrailController({
    required this.state,
    required this.profile,
    required this.hub,
    required this.taskIds,
    required this.gameOf,
    this.pilotThreshold = 5,
  });

  final SharedState state;
  final String profile;
  final String hub;
  final List<String> taskIds;
  final String Function(String taskId) gameOf;

  /// Порог частоты показов для сводки разработчика.
  final int pilotThreshold;

  static String storageKey(String profile, String hub) =>
      'psygames_${hub}_adaptive_v2_$profile';

  List<AdaptiveTrailEvent> _events = [];
  List<String> _roundQueue = [];
  List<String> _deferred = [];
  int _round = 0;
  bool _loaded = false;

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
      } on FormatException {
        _resetState();
      }
    }
    _loaded = true;
  }

  void _resetState() {
    _events = [];
    _roundQueue = [];
    _deferred = [];
    _round = 0;
  }

  Future<void> _save() async {
    await state.set(storageKey(profile, hub), jsonEncode({
      'events': _events.map((e) => e.toJson()).toList(),
      'queue': _roundQueue,
      'deferred': _deferred,
      'round': _round,
    }));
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
    _pruneCompleted(stars);
    _ensureQueue(stars);

    if (_roundQueue.isEmpty) {
      final index = nextIndex.clamp(0, taskIds.length - 1);
      return AdaptivePick(index: index, reason: 'map-complete');
    }

    final taskId = _roundQueue.first;
    final index = taskIds.indexOf(taskId);
    if (index < 0) {
      _roundQueue.removeAt(0);
      return pickNext(stars: stars, nextIndex: nextIndex);
    }
    return AdaptivePick(index: index, reason: 'round:$_round:$taskId');
  }

  /// Убрать зачтённые задания из текущего круга и отложенных.
  void _pruneCompleted(Map<String, int> stars) {
    _roundQueue.removeWhere((id) => (stars[id] ?? 0) > 0);
    _deferred.removeWhere((id) => (stars[id] ?? 0) > 0);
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
        if ((stars[id] ?? 0) == 0 &&
            !_deferred.contains(id) &&
            !deferredGames.contains(gameOf(id))) id,
    ];
    if (_round == 0) {
      _roundQueue = remaining;
    } else {
      _roundQueue = <String>[
        for (final id in _deferred)
          if ((stars[id] ?? 0) == 0 && taskIds.contains(id)) id,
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

  /// Сводка для разработчика: JSON, читаемый человеком.
  Map<String, Object?> report() => {
    'profile': profile,
    'hub': hub,
    'generated_at': DateTime.now().toUtc().toIso8601String(),
    'event_count': _events.length,
    'round': _round,
    'queue_length': _roundQueue.length,
    'deferred_length': _deferred.length,
    'signals': _signalsJson(),
  };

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
