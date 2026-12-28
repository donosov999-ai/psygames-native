import 'package:flutter/widgets.dart';

import '../../shell/game_clock.dart';
import '../../shell/game_preset.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/resume_store.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail_checkpoint.dart';

/// Common life cycle for the finite goals of the procedural sorting boards.
/// Rules, replay seeds and rendering still belong to each game.
class RankedSortingCourse {
  RankedSortingCourse(
    SharedState state,
    String id,
    int length, {
    String? sessionType,
    String? sessionMode,
  }) : this.withLadder(
         state,
         LevelLadder(
           gameId: id,
           store: SharedLevelStore(state),
           maxLevel: length,
           sessionType: sessionType,
           sessionMode: sessionMode,
         ),
       );

  RankedSortingCourse.withLadder(SharedState state, this.ladder)
    : _draft = ResumeStore(state, ladder.gameId, 1),
      _trail = TrailCheckpoint.current(
        state,
        host: GamePreset.str('ladderGame'),
      ),
      _guest = GamePreset.isTransit || GamePreset.isWarmup;

  final LevelLadder ladder;
  final ResumeStore _draft;
  final TrailCheckpoint? _trail;
  final bool _guest;
  int level = 1;
  bool? passed;
  bool counted = false, settled = false;
  Future<void> _writes = Future.value();
  int _startedAt = gameNow();

  Future<Map<String, Object?>?> load() async {
    await ladder.load();
    level = GamePreset.isPreset
        ? GamePreset.num(
            'lvl',
            GamePreset.num('level', ladder.level),
          ).clamp(1, ladder.maxLevel)
        : ladder.level;
    final snapshot = _guest ? _trail?.read() : _draft.peek();
    if ((snapshot?['level'] ?? 1) != level) return null;
    if (snapshot?['elapsedMs'] case final int ms when ms >= 0) {
      _startedAt = gameNow() - ms;
    }
    if (snapshot?['lesson'] == true) LessonUsed.mark();
    return snapshot;
  }

  void begin({bool next = false}) {
    if (next && counted && !_guest) {
      level = ladder.level;
    } else {
      ladder.restoreAttemptLevel(level);
    }
    ladder.startIndependentAttempt();
    LessonUsed.reset();
    _startedAt = gameNow();
    passed = null;
    counted = settled = false;
  }

  void pick(int level) {
    this.level = level.clamp(1, ladder.maxLevel);
    begin();
  }

  void save(Map<String, Object?> board, {Future<void> Function()? record}) {
    final snapshot = {
      ...board,
      'level': level,
      'elapsedMs': gameNow() - _startedAt,
      'lesson': LessonUsed.inRound,
    };
    _enqueue(() async {
      if (!_guest) {
        await _draft.save(snapshot);
        await record?.call();
      } else {
        await _trail?.save(snapshot);
      }
    });
  }

  void _enqueue(Future<void> Function() action) {
    _writes = _writes.then((_) => action()).catchError((Object error) {
      debugPrint('Sorting course storage: ${error.runtimeType}');
    });
  }

  Future<void> finish({required bool won, required int score}) async {
    if (passed != null) return;
    passed = won;
    await _writes;
    final timeSeconds = (gameNow() - _startedAt) ~/ 1000;
    try {
      if (won) {
        counted = await ladder.win(
          score: score,
          timeSeconds: timeSeconds,
          stars: 3,
        );
      } else {
        await ladder.fail(
          score: score,
          timeSeconds: timeSeconds,
          advance: false,
        );
      }
      if (!_guest) {
        _enqueue(_draft.clear);
      } else if (won) {
        _enqueue(() async {
          await _trail?.clear();
        });
      }
    } catch (error) {
      debugPrint('Sorting course outcome: ${error.runtimeType}');
    } finally {
      settled = true;
    }
  }

  Widget? result(int score, VoidCallback next, {Widget? details}) {
    final won = passed;
    if (won == null) return null;
    return LevelResult.rankedRound(
      layout: GameOutcomeLayout.inline,
      playedLevel: level,
      ladder: ladder,
      passed: won,
      countedWin: counted,
      settled: settled,
      score: '$score',
      details: details,
      next: next,
    );
  }
}
