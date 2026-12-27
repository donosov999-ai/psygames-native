import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../shell/game_preset.dart';
import '../../shell/level_ladder.dart';
import '../../shell/resume_store.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import 'board_completion.dart';

/// One persisted ladder and one private attempt per board family. A hosted
/// board must never read, overwrite, or clear a personal board.
final class DiogenRankedBoard {
  DiogenRankedBoard(SharedState state, String id, int count)
    : ladder = LevelLadder(
        gameId: id,
        store: SharedLevelStore(state),
        maxLevel: count,
      ),
      _resume = ResumeStore(state, id, 1),
      personal = !GamePreset.isWarmup && !GamePreset.isTransit {
    completion = DiogenBoardCompletion(state, ladder);
  }

  final LevelLadder ladder;
  final ResumeStore _resume;
  final bool personal;
  late final DiogenBoardCompletion completion;

  int get level => completion.playingLevel;

  Object? restore(int level) {
    if (!personal) return null;
    final snapshot = _resume.peek();
    if (snapshot == null || snapshot['level'] != level) return null;
    return snapshot['board'];
  }

  void save(int level, Object? board) {
    if (!personal) return;
    unawaited(
      board == null
          ? _resume.clear()
          : _resume.save({'level': level, 'board': board}),
    );
  }

  Future<bool> win(BuildContext context) {
    if (personal) unawaited(_resume.clear());
    return completion.win(context);
  }

  void dispose() => completion.dispose();
}
