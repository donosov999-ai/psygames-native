import 'dart:convert';

import '../shared_state.dart';

/// A source adapter must prove that all fields describe the same playable task.
/// A matching route or level number by itself is never proof.
typedef TrailSourceKey = ({
  String gameId,
  String modeId,
  String sourceLevelId,
  String difficultyVersion,
  String variantKey,
});

typedef TrailTask = ({String id, TrailSourceKey? source});

/// A projection leaves the original numbering and task IDs intact.
class TrailProjection {
  TrailProjection({
    required List<TrailTask> tasks,
    required Map<String, int> stars,
    String? activeTaskId,
    int fromIndex = 0,
    bool Function(TrailTask)? hasUnfinishedAttempt,
  }) : tasks = List.unmodifiable(tasks),
       stars = Map.unmodifiable(stars),
       nextIndex = _next(
         tasks,
         stars,
         activeTaskId,
         fromIndex,
         hasUnfinishedAttempt,
       );

  final List<TrailTask> tasks;
  final Map<String, int> stars;
  final int? nextIndex;
  TrailTask? get nextTask => nextIndex == null ? null : tasks[nextIndex!];

  static int? _next(
    List<TrailTask> tasks,
    Map<String, int> stars,
    String? activeTaskId,
    int fromIndex,
    bool Function(TrailTask)? hasUnfinishedAttempt,
  ) {
    final active = tasks.indexWhere((task) => task.id == activeTaskId);
    if (active >= 0) return active;
    final first = tasks.indexWhere(
      (task) =>
          (stars[task.id] ?? 0) == 0 ||
          (hasUnfinishedAttempt?.call(task) ?? false),
      fromIndex,
    );
    return first < 0 ? null : first;
  }
}

enum TrailVictoryOrigin { ordinaryGame, trail }

/// Emitted only for an authoritative, eligible saved victory. Loss, exit,
/// demonstration and workout never construct this event.
class ConfirmedTrailVictory {
  ConfirmedTrailVictory({
    required this.profile,
    required this.origin,
    required this.stars,
    this.taskId,
    this.source,
  }) {
    if (profile.isEmpty ||
        stars < 1 ||
        stars > 3 ||
        (origin == TrailVictoryOrigin.trail && (taskId ?? '').isEmpty) ||
        (origin == TrailVictoryOrigin.ordinaryGame && source == null)) {
      throw ArgumentError('Invalid confirmed trail victory');
    }
  }

  final String profile;
  final TrailVictoryOrigin origin;
  final int stars;
  final String? taskId;
  final TrailSourceKey? source;
}

/// The adapter writes max(existing, stars) to precisely this source level,
/// without advancing across gaps, touching resume state or granting rewards.
/// Reapplying the same credit after a restart must have the same effect.
typedef ApplySourceCredit = Future<void> Function(
  String profile,
  TrailSourceKey source,
  int stars,
);

/// Use a single instance per storage namespace. A pending write is saved
/// together with the trail stars, then removed after the source acknowledges.
class TrailCreditLedger {
  TrailCreditLedger({
    required this.read,
    required this.write,
    required this.applySourceCredit,
    this.keys,
  });

  final String? Function(String key) read;
  final Future<void> Function(String key, String value) write;
  final ApplySourceCredit applySourceCredit;

  /// Все ключи хранилища. Нужен, чтобы при едином прогрессе читать ещё и
  /// старые записи, разложенные по профилям, до их естественного перезаписывания.
  final Iterable<String> Function()? keys;

  Future<void>? _tail;

  static String storageKey(String profile, String hub) =>
      'psygames_trail_credit_v1_${base64Url.encode(utf8.encode(jsonEncode([SharedState.sharedProgressProfile, hub])))}';

  Map<String, int> stars(String profile, String hub) =>
      Map.unmodifiable(_loadMerged(profile, hub).stars);

  bool hasSourceVictory(String profile, TrailSourceKey source) =>
      (_loadSourceStarsMerged(profile, source)[_sourceTaskId(source)] ?? 0) > 0;

  /// Exact source victories outlive the set of loaded hub screens. A hub
  /// registered tomorrow can project a victory already confirmed today.
  Map<String, int> sourceStarsByTask(
    String profile,
    Iterable<TrailTask> tasks,
  ) {
    final byMode = <(String, String), Map<String, int>>{};
    final result = <String, int>{};
    for (final task in tasks) {
      final source = task.source;
      if (source == null) continue;
      final stars = byMode.putIfAbsent((
        source.gameId,
        source.modeId,
      ), () => _loadSourceStarsMerged(profile, source))[_sourceTaskId(source)];
      if (stars != null) result[task.id] = stars;
    }
    return result;
  }

  Future<void> recordSourceVictory(ConfirmedTrailVictory victory) {
    if (victory.origin != TrailVictoryOrigin.ordinaryGame) {
      throw ArgumentError('Only an ordinary game can submit a source victory');
    }
    return _serialized(
      () => _saveSourceStars(victory.profile, victory.source!, victory.stars),
    );
  }

  Future<void> record({
    required String hub,
    required TrailTask task,
    required ConfirmedTrailVictory victory,
  }) => _serialized(() async {
    final fromTrail = victory.origin == TrailVictoryOrigin.trail;
    if (fromTrail
        ? victory.taskId != task.id || victory.source != task.source
        : task.source == null || victory.source != task.source) {
      return;
    }
    final key = storageKey(victory.profile, hub);
    final data = _load(key);
    final old = data.stars[task.id] ?? 0;
    if (victory.stars > old) {
      data.stars[task.id] = victory.stars;
    }
    final source = task.source;
    if (fromTrail &&
        source != null &&
        victory.stars > (data.delivered[task.id] ?? 0)) {
      final pending = data.pending[task.id];
      if (pending == null || victory.stars > pending.stars) {
        data.pending[task.id] = (source: source, stars: victory.stars);
      }
    }
    await _save(key, data);
    await _deliver(victory.profile, key, data);
  });

  Future<void> recover(String profile, String hub) => _serialized(() {
    final key = storageKey(profile, hub);
    return _deliver(profile, key, _load(key));
  });

  Future<void> _serialized(Future<void> Function() operation) {
    final previous = _tail;
    final result = previous == null
        ? Future<void>.sync(operation)
        : previous.then((_) => operation());
    late final Future<void> pending;
    void release() {
      if (identical(_tail, pending)) _tail = null;
    }
    // Serialize active writes without retaining a completed Future from the
    // async context that originally loaded the game.
    pending = result.then<void>(
      (_) => release(),
      onError: (Object _, StackTrace _) => release(),
    );
    _tail = pending;
    return result;
  }

  Future<void> _deliver(String profile, String key, _Ledger data) async {
    for (final id in data.pending.keys.toList()) {
      final entry = data.pending[id]!;
      await applySourceCredit(SharedState.sharedProgressProfile, entry.source, entry.stars);
      await _saveSourceStars(profile, entry.source, entry.stars);
      data.pending.remove(id);
      data.delivered[id] = entry.stars;
      await _save(key, data);
    }
  }

  static String _sourceStorageKey(String profile, TrailSourceKey source) =>
      'psygames_trail_source_credit_v1_${base64Url.encode(utf8.encode(jsonEncode([SharedState.sharedProgressProfile, source.gameId, source.modeId])))}';

  static String _sourceTaskId(TrailSourceKey source) => jsonEncode([
    source.sourceLevelId,
    source.difficultyVersion,
    source.variantKey,
  ]);

  /// Общий прогресс плюс все старые записи этой же тропы по профилям.
  /// При равенстве побеждает большее число звёзд; pending/delivered не мигрируют,
  /// потому что новые записи уже идут в общий ключ.
  _Ledger _loadMerged(String profile, String hub) {
    final shared = _load(storageKey(profile, hub));
    final listKeys = keys;
    if (listKeys == null) return shared;
    final merged = _Ledger({...shared.stars}, {...shared.delivered}, {...shared.pending});
    for (final key in listKeys()) {
      if (!key.startsWith('psygames_trail_credit_v1_')) continue;
      final parts = _decodeKey(key);
      if (parts == null || parts.length != 2 || parts[1] != hub) continue;
      if (parts[0] == SharedState.sharedProgressProfile) continue;
      final old = _load(key);
      for (final entry in old.stars.entries) {
        if ((merged.stars[entry.key] ?? 0) < entry.value) merged.stars[entry.key] = entry.value;
      }
      for (final entry in old.delivered.entries) {
        if ((merged.delivered[entry.key] ?? 0) < entry.value) merged.delivered[entry.key] = entry.value;
      }
    }
    return merged;
  }

  Map<String, int> _loadSourceStarsMerged(String profile, TrailSourceKey source) {
    final shared = _loadSourceStars(profile, source);
    final listKeys = keys;
    if (listKeys == null) return shared;
    final merged = <String, int>{...shared};
    for (final key in listKeys()) {
      if (!key.startsWith('psygames_trail_source_credit_v1_')) continue;
      final parts = _decodeKey(key);
      if (parts == null || parts.length != 3) continue;
      if (parts[0] == SharedState.sharedProgressProfile) continue;
      if (parts[1] != source.gameId || parts[2] != source.modeId) continue;
      final raw = read(key);
      if (raw == null) continue;
      final old = Map<String, int>.from(jsonDecode(raw) as Map);
      for (final entry in old.entries) {
        if ((merged[entry.key] ?? 0) < entry.value) merged[entry.key] = entry.value;
      }
    }
    return merged;
  }

  static List<String>? _decodeKey(String key) {
    try {
      final encoded = key.substring(key.indexOf('_v1_') + 4);
      return (jsonDecode(utf8.decode(base64Url.decode(encoded))) as List).cast<String>();
    } catch (_) {
      return null;
    }
  }

  Map<String, int> _loadSourceStars(String profile, TrailSourceKey source) {
    final raw = read(_sourceStorageKey(profile, source));
    return raw == null ? {} : Map<String, int>.from(jsonDecode(raw) as Map);
  }

  Future<void> _saveSourceStars(
    String profile,
    TrailSourceKey source,
    int stars,
  ) async {
    final known = _loadSourceStars(profile, source);
    final task = _sourceTaskId(source);
    if ((known[task] ?? 0) >= stars) return;
    known[task] = stars;
    await write(_sourceStorageKey(profile, source), jsonEncode(known));
  }

  _Ledger _load(String key) {
    final raw = read(key);
    if (raw == null) return _Ledger({}, {}, {});
    final value = jsonDecode(raw) as Map<String, dynamic>;
    return _Ledger(
      Map<String, int>.from(value['stars'] as Map),
      Map<String, int>.from(value['delivered'] as Map),
      {
        for (final entry in (value['pending'] as Map<String, dynamic>).entries)
          entry.key: _decodeCredit(entry.value as List),
      },
    );
  }

  Future<void> _save(String key, _Ledger data) => write(
    key,
    jsonEncode({
      'stars': data.stars,
      'delivered': data.delivered,
      'pending': {
        for (final entry in data.pending.entries)
          entry.key: [
            entry.value.source.gameId,
            entry.value.source.modeId,
            entry.value.source.sourceLevelId,
            entry.value.source.difficultyVersion,
            entry.value.source.variantKey,
            entry.value.stars,
          ],
      },
    }),
  );

  static _Credit _decodeCredit(List value) => (
    source: (
      gameId: value[0] as String,
      modeId: value[1] as String,
      sourceLevelId: value[2] as String,
      difficultyVersion: value[3] as String,
      variantKey: value[4] as String,
    ),
    stars: value[5] as int,
  );
}

typedef _Credit = ({TrailSourceKey source, int stars});

class _Ledger {
  _Ledger(this.stars, this.delivered, this.pending);

  final Map<String, int> stars;
  final Map<String, int> delivered;
  final Map<String, _Credit> pending;
}
