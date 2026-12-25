import 'package:flutter/material.dart';

import 'level_ladder.dart';
import 'ui_kit/game_result.dart';
import 'ui_kit/outcome_plate.dart';

export 'ui_kit/game_result.dart' show GameResultAction, GameResultStat;
export 'ui_kit/outcome_plate.dart' show OutcomeMetric;

enum GameOutcomeLayout { screen, inline }

/// The game supplies the outcome, its specialist details and callbacks.
/// The shell owns composition, theme, navigation and the victory countdown.
sealed class GameOutcomeAdapter {
  const GameOutcomeAdapter({
    this.score,
    this.metric,
    this.details,
    this.titleKey,
    this.layout = GameOutcomeLayout.screen,
    this.keepReviewControls = false,
  });

  final String? score;
  final OutcomeMetric? metric;

  /// Only game-specific content: metrics, replay or a series breakdown.
  final Widget? details;
  final Key? titleKey;
  final GameOutcomeLayout layout;

  /// Keep existing review controls (e.g. undo) reachable after defeat.
  final bool keepReviewControls;
}

typedef LevelResultUnavailable = ({String message, String? detail});

/// A confirmed unlock from an existing finite ladder with its own save format.
/// Only create it after recording both the stars and the newly opened step.
final class RecordedLevelJourney {
  const RecordedLevelJourney({
    required this.from,
    required this.to,
    required this.last,
    required this.earnedStars,
    required this.stars,
    this.starsKey,
    this.onPick,
  }) : assert(to == from + 1), assert(to <= last);

  final int from, to, last, earnedStars;
  final Map<int, int> stars;
  final Key? starsKey;
  final ValueChanged<int>? onPick;

  ({int from, int to, int stars}) get unlock =>
      (from: from, to: to, stars: earnedStars);
}

final class LevelOutcomeAdapter extends GameOutcomeAdapter {
  const LevelOutcomeAdapter({
    required this.passed,
    this.playedLevel,
    this.playNext,
    this.unavailable,
    this.nextLabel,
    this.nextKey,
    this.settings,
    this.leave,
    this.settingsKey,
    this.settingsLabel,
    this.auto = true,
    this.celebrate = true,
    this.waitForWin = false,
    this.advanceLadder,
    this.recordedJourney,
    this.earnedStars,
    this.starsKey,
    super.score,
    super.metric,
    super.details,
    super.titleKey,
    super.layout,
    super.keepReviewControls,
  }) : assert((playNext == null) != (unavailable == null));

  final bool passed;
  final int? playedLevel;
  final VoidCallback? playNext;
  final LevelResultUnavailable? unavailable;
  final String? nextLabel;
  final Key? nextKey;
  final VoidCallback? settings;
  final VoidCallback? leave;
  final Key? settingsKey;
  final String? settingsLabel;
  final bool auto;
  final bool celebrate;

  /// A provisional victory may render before the ladder confirms its write.
  final bool waitForWin;

  /// Keeps the result tied to its own ladder while another game (e.g. a boss)
  /// temporarily supplies the active ladder above this route.
  final LevelLadder? advanceLadder;
  final RecordedLevelJourney? recordedJourney;

  /// Stored stars from a finite ladder, including wins with no new unlock.
  final int? earnedStars;
  final Key? starsKey;
}

/// A completed session or report, not a victory on the level ladder.
/// It never auto-advances or opens the map.
final class ReportOutcomeAdapter extends GameOutcomeAdapter {
  const ReportOutcomeAdapter({
    required this.title,
    this.icon = Icons.assessment_outlined,
    this.action,
    this.exit,
    this.moreActions = const [],
    this.hideWhenCovered = false,
    this.awardStars,
    this.starsKey,
    this.stats = const [],
    this.goalMet,
    this.announceLoss = false,
    super.score,
    super.metric,
    super.details,
    super.titleKey,
    super.layout,
    super.keepReviewControls,
  });

  final String title;
  final IconData icon;
  final GameResultAction? action;
  final GameResultAction? exit;
  final List<GameResultAction> moreActions;
  final bool hideWhenCovered;

  /// Acknowledgement for completing a practice, not progress on a ladder.
  final int? awardStars;
  final Key? starsKey;
  final List<GameResultStat> stats;

  /// null is a completed exercise with no declared pass criterion.
  final bool? goalMet;

  /// Партия проиграна, но уровень не закрыт (ход можно отменить): голос говорит
  /// о проигрыше. В тропе такой итог к хозяину не уходит, поэтому говорит сам экран.
  final bool announceLoss;
}
