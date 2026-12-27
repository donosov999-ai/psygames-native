import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/app_haptics.dart';
import '../../shell/game_preset.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/shared_state.dart';

/// Shared feedback and finish flow for checked Diogen boards. A legal edit
/// always feels the same; only an explicit board check can reveal correctness.
final class DiogenBoardCompletion {
  DiogenBoardCompletion(SharedState state, this.ladder)
    : _haptics = AppHaptics(state),
      _answer = AnswerFeedback(state);

  final LevelLadder ladder;
  final AppHaptics _haptics;
  final AnswerFeedback _answer;
  bool _completed = false;
  bool _disposed = false;
  int _attempt = 0;

  bool get checking => _answer.busy;

  /// Workout snapshots may request an exact authored board without touching
  /// the player's personal ladder. Trail board selection is handled by load().
  int get playingLevel => GamePreset.isPreset
      ? GamePreset.num('lvl', ladder.level).clamp(1, ladder.maxLevel)
      : ladder.level.clamp(1, ladder.maxLevel);

  void reset() {
    _attempt++;
    _completed = false;
    _answer.clear();
    ladder.startIndependentAttempt();
  }

  void editAccepted() {
    // A fresh edit makes a previous full-board check obsolete.
    _answer.clear();
    unawaited(_haptics.hit());
  }

  Future<void> rejectBoard() async {
    if (_completed || _disposed || checking) return;
    await _answer.show(null, null, right: false);
  }

  /// Report exactly once, then let the shell or the active trail own the
  /// result. No advance into a personal board from a guest or workout slot.
  Future<bool> win(BuildContext context) async {
    if (_disposed || _completed) return false;
    _completed = true;
    final attempt = _attempt;
    final inHost = GamePreset.isTransit || GamePreset.isWarmup;
    unawaited(_haptics.win());
    final counted = await ladder.win(stars: 3);
    if (_disposed || attempt != _attempt || !context.mounted) return false;
    final next = await LevelResult.presentSavedBoardWin(
      context,
      ladder,
      counted: counted,
    );
    return !_disposed && attempt == _attempt && counted && !inHost && next;
  }

  Widget? guestResult(BuildContext context) {
    final win = LevelResult.authoredBoardWin(context, ladder);
    return win == null ? null : LevelResult.pendingBoard(authoredWin: win);
  }

  void dispose() {
    _disposed = true;
    unawaited(_answer.dispose());
  }
}
