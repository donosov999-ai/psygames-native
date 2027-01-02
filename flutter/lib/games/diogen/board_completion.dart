import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../shell/answer_feedback.dart';
import '../../shell/game_preset.dart';
import '../../shell/game_sound_family.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_result.dart';
import '../../shell/shared_state.dart';

/// Shared feedback and finish flow for Diogen boards. Non-final edits use
/// the same cue; a solved board uses the separate victory cue once.
final class DiogenBoardCompletion {
  DiogenBoardCompletion(SharedState state, this.ladder, {this.playVictorySound = true})
    : _haptics = GameCues(state),
      _answer = AnswerFeedback(state);

  final LevelLadder ladder;
  final bool playVictorySound;
  final GameCues _haptics;
  final AnswerFeedback _answer;

  void _victoryCue() {
    if (playVictorySound) {
      _answer.victory();
    } else {
      _answer.victory(sound: false);
    }
  }
  bool _completed = false;
  bool _disposed = false;
  int _attempt = 0;
  int? _inlinePlayed;
  int _inlineStars = 0;

  bool get checking => _answer.busy;

  /// Workout snapshots may request an exact authored board without touching
  /// the player's personal ladder. Trail board selection is handled by load().
  int get playingLevel => GamePreset.isPreset
      ? GamePreset.num('lvl', ladder.level).clamp(1, ladder.maxLevel)
      : ladder.level.clamp(1, ladder.maxLevel);

  void reset() {
    _attempt++;
    _completed = false;
    _inlinePlayed = null;
    _inlineStars = 0;
    _answer.clear();
    ladder.startIndependentAttempt();
  }

  void editAccepted() {
    // A fresh edit makes a previous full-board check obsolete.
    _answer.clear();
    unawaited(_haptics.hit());
  }

  /// Display a previously saved completion without awarding progress again.
  void restoreInlineWin(int level, int stars) {
    _completed = true;
    _inlinePlayed = level;
    _inlineStars = stars.clamp(1, 3);
  }

  Future<void> rejectBoard() async {
    if (_completed || _disposed || checking) return;
    await _answer.show(null, null, right: false);
  }

  /// Checked and instantly solved boards can present the shared result
  /// in the game shell toolbar without putting a Next button on the field.
  Future<void> saveInlineWin({required int stars}) async {
    if (_disposed || _completed) return;
    _completed = true;
    final attempt = _attempt;
    final level = ladder.level;
    _victoryCue();
    final counted = await ladder.win(stars: stars);
    if (_disposed || attempt != _attempt) return;
    if (!counted && !GamePreset.isTransit && !GamePreset.isWarmup) return;
    _inlinePlayed = level;
    _inlineStars = stars;
  }

  Widget? inlineResult(
    BuildContext context, {
    required VoidCallback playNext,
    Key? titleKey,
    bool hosted = true,
  }) {
    final level = _inlinePlayed;
    if (level == null) return null;
    if (hosted && (GamePreset.isTransit || GamePreset.isWarmup)) {
      return guestResult(context);
    }
    final finalLevel = ladder.lastLevel ?? ladder.maxLevel;
    return LevelResult.adapt(
      LevelOutcomeAdapter(
        passed: true,
        playedLevel: level,
        earnedStars: _inlineStars,
        titleKey: titleKey,
        auto: level < finalLevel,
        layout: GameOutcomeLayout.inline,
        advanceLadder: ladder,
        playNext: playNext,
        nextLabel: level >= finalLevel ? L.t('retry') : null,
      ),
    );
  }

  /// Report exactly once, then let the shell or the active trail own the
  /// result. No advance into a personal board from a guest or workout slot.
  Future<bool> win(BuildContext context) async {
    if (_disposed || _completed) return false;
    _completed = true;
    final attempt = _attempt;
    final inHost = GamePreset.isTransit || GamePreset.isWarmup;
    _victoryCue();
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
