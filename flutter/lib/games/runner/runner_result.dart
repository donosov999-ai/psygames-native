import 'dart:async';

import 'package:flutter/material.dart';

import '../../shell/game_preset.dart';
import '../../shell/level_ladder.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import 'pilot_run.dart';

/// Итог забега уходит наружу здесь: сам экран не знает, под каким адресом он открыт.
class RunnerResultScope extends InheritedWidget {
  const RunnerResultScope({
    super.key,
    required this.onPassed,
    this.onMissed,
    this.onNext,
    this.onPick,
    this.ladder,
    this.playedLevel = 1,
    required super.child,
  });
  final FutureOr<void> Function(int stars) onPassed;
  final FutureOr<void> Function()? onMissed;

  /// Следующий забег раздела и выбор уровня; пусто — забег открыт сам по себе.
  final VoidCallback? onNext;
  final ValueChanged<int>? onPick;
  final LevelLadder? ladder;
  final int playedLevel;

  static RunnerResultScope? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<RunnerResultScope>();

  static Future<void> report(
    BuildContext context,
    PilotRun run, {
    int? stars,
  }) async {
    if (run.phase == RunnerPhase.passed) {
      await of(context)?.onPassed(stars ?? runnerStars(run));
    } else if (run.phase == RunnerPhase.missed) {
      await of(context)?.onMissed?.call();
    }
  }

  @override
  bool updateShouldNotify(RunnerResultScope oldWidget) => false;
}

/// Uses the same progress keys as older builds: route ID + stars for level 1.
/// The current hub position is always derived from those stars, not a second
/// stored cursor that could become stale after replay or a profile change.
class RunnerProgressStore implements LevelStore, PlayedStarsStore {
  RunnerProgressStore(this.state, this.gameIds);

  final SharedState state;
  final List<String> gameIds;
  SharedLevelStore get _store => SharedLevelStore(state);

  @override
  Future<int?> readInt(String key) async {
    if (key.endsWith('.best')) return gameIds.length;
    if (!key.endsWith('.level')) return null;
    final stars = await readStars('');
    for (var level = 1; level <= gameIds.length; level++) {
      if (!stars.containsKey(level)) return level;
    }
    return gameIds.length;
  }

  @override
  // The legacy per-scenario stars are the only persisted progress. The
  // ladder's transient cursor and best never replace them.
  Future<void> writeInt(String key, int value) async {}

  @override
  Future<Map<int, int>> readStars(String gameId) async {
    final store = _store;
    final byGame = await Future.wait(gameIds.map(store.readStars));
    return {
      for (final (index, stars) in byGame.indexed)
        if ((stars[1] ?? 0) > 0) index + 1: stars[1]!,
    };
  }

  @override
  Future<void> writeStars(String gameId, Map<int, int> stars) async {
    for (final entry in stars.entries) {
      await savePlayedStars(entry.key, entry.value);
    }
  }

  @override
  Future<void> savePlayedStars(int level, int earnedStars) async {
    if (level < 1 || level > gameIds.length) return;
    final gameId = gameIds[level - 1];
    final store = _store;
    final saved = await store.readStars(gameId);
    if ((saved[1] ?? 0) >= earnedStars) return;
    await store.writeStars(gameId, {...saved, 1: earnedStars});
  }
}

/// Keep one shell ladder for the currently mounted scenario. The standalone
/// route presents one step; the hub route presents its existing ordered list.
class RunnerProgress extends StatefulWidget {
  const RunnerProgress({
    super.key,
    required this.state,
    required this.gameId,
    required this.gameIds,
    required this.level,
    required this.child,
    this.onNext,
    this.onPick,
  });

  final SharedState state;
  final String gameId;
  final List<String> gameIds;
  final int level;
  final Widget child;
  final VoidCallback? onNext;
  final ValueChanged<int>? onPick;

  @override
  State<RunnerProgress> createState() => _RunnerProgressState();
}

class _RunnerProgressState extends State<RunnerProgress> {
  late final LevelLadder _ladder;
  late final Future<void> _loaded;

  @override
  void initState() {
    super.initState();
    _ladder = LevelLadder(
      gameId: widget.gameId,
      store: RunnerProgressStore(widget.state, widget.gameIds),
      maxLevel: widget.gameIds.length,
      lastLevel: widget.gameIds.length,
    );
    _loaded = _ladder.load().then((_) {
      if (mounted) _restorePickedScenario();
    });
  }

  void _restorePickedScenario() {
    if (!GamePreset.isWarmup && !GamePreset.isTransit) {
      _ladder.restoreAttemptLevel(widget.level);
    }
  }

  Future<void> _credit(int stars) async {
    await _loaded;
    if (!mounted) return;
    // A replay at another hub position must write the played scenario, never
    // whichever scenario the hub suggests after a previous win or retry.
    _restorePickedScenario();
    await _ladder.win(stars: stars, report: false);
    if (mounted) _restorePickedScenario();
  }

  Future<void> _miss() async {
    await _loaded;
    if (!mounted) return;
    // Missing the goal neither locks an already available scenario nor
    // changes which unplayed scenario the hub suggests on the next visit.
    await _ladder.fail(report: false, advance: false);
    if (mounted) _restorePickedScenario();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: _loaded,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      return RunnerResultScope(
        ladder: _ladder,
        playedLevel: widget.level,
        onPassed: _credit,
        onMissed: _miss,
        onNext: widget.onNext,
        onPick: widget.onPick,
        child: widget.child,
      );
    },
  );
}

/// Одна звезда — взял порог, три — без потерь, две — не меньше середины между ними.
int runnerStars(PilotRun run) {
  if (run.score >= run.possible) return 3;
  return run.score * 2 >= run.goal + run.possible ? 2 : 1;
}
