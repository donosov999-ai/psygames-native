import 'dart:convert';

import '../shared_state.dart';
import 'adaptive_trail_skip.dart';

/// Результат выбора следующего задания.
class AdaptivePick {
  const AdaptivePick({
    required this.index,
    required this.reason,
    this.shortSetRounds,
    this.replacementTaskId,
  });

  final int index;
  final String reason;
  final int? shortSetRounds;
  final String? replacementTaskId;
}

/// Управляет личной очередью тропы, пропусками и адаптивным подбором.
///
/// Не меняет опубликованную карту, зачёты и звёзды. Вся адаптивность — это
/// личная очередь `psygames_${hub}_adaptive_v1_$profile`: какие задания
/// показывались, пропускались, с какими причинами, и какой следующий шаг.
class AdaptiveTrailController {
  AdaptiveTrailController({
    required this.state,
    required this.profile,
    required this.hub,
    required this.taskIds,
    required this.gameOf,
    this.pilotShortSetRounds = 12,
    this.pilotShortSetGameId = 'set-game',
    this.pilotThreshold = 5,
  });

  final SharedState state;
  final String profile;
  final String hub;
  final List<String> taskIds;
  final String Function(String taskId) gameOf;
  final int pilotShortSetRounds;
  final String pilotShortSetGameId;
  final int pilotThreshold;

  static String storageKey(String profile, String hub) =>
      'psygames_${hub}_adaptive_v1_$profile';

  List<AdaptiveTrailEvent> _events = [];
  List<String> _queue = [];
  int _queueCursor = 0;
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
        _queue = queue?.toList() ?? [];
        _queueCursor = (data['cursor'] as num?)?.toInt() ?? 0;
      } on FormatException {
        _events = [];
        _queue = [];
        _queueCursor = 0;
      }
    }
    _loaded = true;
  }

  Future<void> _save() async {
    await state.set(storageKey(profile, hub), jsonEncode({
      'events': _events.map((e) => e.toJson()).toList(),
      'queue': _queue,
      'cursor': _queueCursor,
    }));
  }

  /// Следующий шаг по личной очереди.
  int? nextInQueue() {
    if (_queueCursor >= _queue.length) return null;
    final id = _queue[_queueCursor];
    final index = taskIds.indexOf(id);
    if (index < 0) {
      // Задание исчезло из каталога — пропускаем.
      _queueCursor++;
      return nextInQueue();
    }
    return index;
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
    // Пропущенное задание не удаляем из очереди, но курсор двигается.
    _advanceCursor();
    await _save();
  }

  /// Записать подтверждённый исход.
  Future<void> recordOutcome(
    String taskId, {
    required bool passed,
    required bool self,
    int? seconds,
  }) async {
    await load();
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

  void _advanceCursor() => _queueCursor++;

  /// Построить/восстановить личную очередь на основе каталога и зачётов.
  ///
  /// [stars] — taskId → звёзды (только подтверждённые зачёты).
  /// [nextIndex] — следующая позиция по опубликованной карте.
  void rebuildQueue({
    required Map<String, int> stars,
    required int nextIndex,
  }) {
    // Очередь начинается с текущей позиции и идёт по каталогу.
    final queue = <String>[];
    for (var i = nextIndex; i < taskIds.length; i++) {
      final id = taskIds[i];
      if ((stars[id] ?? 0) > 0) continue;
      queue.add(id);
    }
    _queue = queue;
    // Сохраняем уже совершённые пропуски, но не выходим за пределы очереди.
    _queueCursor = _queueCursor.clamp(0, _queue.length);
  }

  /// Выбрать следующее задание.
  ///
  /// [stars] — подтверждённые зачёты.
  /// [nextIndex] — следующая позиция по опубликованной карте (на случай,
  /// если личная очередь пуста или устарела).
  /// [canBuildShortSet] — может ли контроллер создать короткую серию SET.
  AdaptivePick pickNext({
    required Map<String, int> stars,
    required int nextIndex,
    required bool canBuildShortSet,
  }) {
    // Если в личной очереди есть непройденное задание — берём его.
    final queued = nextInQueue();
    if (queued != null) {
      return AdaptivePick(
        index: queued,
        reason: 'queue:${_queue[_queueCursor]}',
      );
    }

    // Иначе строим очередь заново от текущей позиции карты.
    rebuildQueue(stars: stars, nextIndex: nextIndex);
    final fresh = nextInQueue();

    // Пилот: после серии пропусков SET предлагаем короткую серию.
    if (canBuildShortSet && _shouldOfferShortSet(stars)) {
      for (var i = nextIndex; i < taskIds.length; i++) {
        final id = taskIds[i];
        if (gameOf(id) == pilotShortSetGameId && (stars[id] ?? 0) == 0) {
          return AdaptivePick(
            index: i,
            reason: 'set-short-set',
            shortSetRounds: pilotShortSetRounds,
          );
        }
      }
    }

    if (fresh == null) {
      return AdaptivePick(index: nextIndex, reason: 'map-complete');
    }

    return AdaptivePick(
      index: fresh,
      reason: 'map:${_queue[_queueCursor]}',
    );
  }

  /// Пилотное правило: 5 разных показов SET с пропусками → короткая серия.
  bool _shouldOfferShortSet(Map<String, int> stars) {
    final setIds = taskIds.where((id) => gameOf(id) == pilotShortSetGameId);
    var differentShows = 0;
    final shown = <String>{};
    for (final event in _events.reversed) {
      if (!setIds.contains(event.taskId)) continue;
      if (event.kind == AdaptiveTrailEventKind.shown) {
        if (shown.add(event.taskId) && (stars[event.taskId] ?? 0) == 0) {
          differentShows++;
        }
      }
      if (differentShows >= pilotThreshold) return true;
    }
    return false;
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
    'queue_cursor': _queueCursor,
    'queue_length': _queue.length,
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
