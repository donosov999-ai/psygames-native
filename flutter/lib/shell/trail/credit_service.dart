import '../shared_state.dart';
import 'progress.dart';

class TrailGuestCredit {
  const TrailGuestCredit(this.task, this.record);

  final TrailTask task;
  final Future<void> Function(ConfirmedTrailVictory) record;
}

/// One credit and projection controller per app store. Sections supply only
/// tasks, source identities and the writer for their own ordinary progression.
class TrailCreditService {
  TrailCreditService._(this.state) {
    _ledger = TrailCreditLedger(
      read: state.get,
      write: state.set,
      applySourceCredit: (profile, source, stars) async {
        final writer = _writers[source];
        if (writer == null) throw StateError('No ordinary writer for $source');
        await writer(profile, source, stars);
      },
    );
  }

  static final _instances = Expando<TrailCreditService>();

  static TrailCreditService of(SharedState state) =>
      _instances[state] ??= TrailCreditService._(state);

  final SharedState state;
  late final TrailCreditLedger _ledger;
  final _tasks = <String, Map<String, TrailTask>>{};
  final _writers = <TrailSourceKey, ApplySourceCredit>{};

  void register({
    required String hub,
    required Iterable<TrailTask> tasks,
    required ApplySourceCredit applySourceCredit,
  }) {
    final byId = <String, TrailTask>{};
    for (final task in tasks) {
      if (task.id.isEmpty || byId.containsKey(task.id)) {
        throw StateError('Duplicate task in $hub: ${task.id}');
      }
      byId[task.id] = task;
    }
    _tasks[hub] = Map.unmodifiable(byId);
    for (final task in byId.values) {
      if (task.source case final source?) {
        // A source may occur in more than one trail. Its ordinary record is
        // not owned by any of those hubs and must only be written once.
        _writers.putIfAbsent(source, () => applySourceCredit);
      }
    }
  }

  TrailGuestCredit? guest(String hub, String id) {
    final task = _tasks[hub]?[id];
    if (task == null || task.source == null) return null;
    return TrailGuestCredit(task, (victory) async {
      if (victory.origin != TrailVictoryOrigin.trail ||
          victory.source != task.source ||
          victory.taskId != task.id) {
        return;
      }
      await _ledger.record(hub: hub, task: task, victory: victory);
      await recordSourceVictory(
        profile: victory.profile,
        source: task.source!,
        stars: victory.stars,
        exceptHub: hub,
      );
    });
  }

  Future<void> recordSourceVictory({
    required String profile,
    required TrailSourceKey source,
    required int stars,
    String? exceptHub,
  }) async {
    final event = ConfirmedTrailVictory(
      profile: profile,
      origin: TrailVictoryOrigin.ordinaryGame,
      stars: stars,
      source: source,
    );
    for (final entry in _tasks.entries) {
      if (entry.key == exceptHub) continue;
      for (final task in entry.value.values) {
        if (task.source == source) {
          await _ledger.record(hub: entry.key, task: task, victory: event);
        }
      }
    }
  }

  Future<void> recover(String hub, String profile) =>
      _ledger.recover(profile, hub);

  Map<String, int> stars(String hub, String profile) =>
      _ledger.stars(profile, hub);

  /// Find the next position without rewriting the published map or skipping
  /// a protected position, a live attempt, or any unproved result.
  int nextTrailPosition({
    required String hub,
    required String profile,
    required int from,
    required int last,
    required String? Function(int position) taskIdAt,
    bool Function(int position)? protected,
  }) {
    final recorded = stars(hub, profile);
    var position = from;
    // The last win still goes through the host, which owns completion.
    while (position < last &&
        !(protected?.call(position) ?? false) &&
        (recorded[taskIdAt(position)] ?? 0) > 0) {
      position++;
    }
    return position;
  }

  /// Walk only a contiguous run of proven wins. A later credited board never
  /// unlocks over an unfinished earlier board of the ordinary game.
  int nextSourceLevel({
    required String hub,
    required String profile,
    required int from,
    required TrailSourceKey? Function(int level) sourceAt,
  }) {
    final starsById = stars(hub, profile);
    final credited = {
      for (final task in _tasks[hub]?.values ?? <TrailTask>[])
        if ((starsById[task.id] ?? 0) > 0) ?task.source,
    };
    var level = from;
    while (credited.contains(sourceAt(level))) {
      level++;
    }
    return level;
  }

  TrailProjection project(
    String hub,
    String profile, {
    int fromIndex = 0,
    bool Function(TrailTask)? hasUnfinishedAttempt,
  }) => TrailProjection(
    tasks: _tasks[hub]?.values.toList() ?? const [],
    stars: stars(hub, profile),
    fromIndex: fromIndex,
    hasUnfinishedAttempt: hasUnfinishedAttempt,
  );
}
