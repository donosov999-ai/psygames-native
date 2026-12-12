import 'model.dart';

enum IowaFeedbackPhase { ready, waiting, shown }

class IowaReplay {
  const IowaReplay({
    required this.phase,
    required this.remainingMs,
    required this.usedLesson,
  });

  final IowaFeedbackPhase phase;
  final int remainingMs;
  final bool usedLesson;

  Map<String, Object?> encode(IowaGame game) => {
    'level': game.level,
    'trials': game.trials,
    'phase': phase.name,
    'remainingMs': remainingMs,
    'usedLesson': usedLesson,
    'picks': [
      for (final p in game.picks)
        {'deck': p.deck.name, 'win': p.win, 'loss': p.loss},
    ],
  };

  static IowaReplay? restore(
    Map<String, Object?> raw,
    IowaGame game,
    int visibleMs,
  ) {
    final remaining = raw['remainingMs'];
    final lesson = raw['usedLesson'];
    final picks = raw['picks'];
    if (raw['level'] != game.level ||
        raw['trials'] != game.trials ||
        remaining is! int ||
        remaining < 0 ||
        lesson is! bool ||
        picks is! List ||
        picks.length > game.trials) {
      return null;
    }
    try {
      final phase = IowaFeedbackPhase.values.byName(raw['phase'] as String);
      final limit = switch (phase) {
        IowaFeedbackPhase.ready => 0,
        IowaFeedbackPhase.waiting => game.params.feedbackDelayMs,
        IowaFeedbackPhase.shown => visibleMs,
      };
      final locked = phase != IowaFeedbackPhase.ready;
      if (remaining > limit ||
          (locked && picks.isEmpty) ||
          (!locked && picks.length == game.trials)) {
        return null;
      }
      game.begin();
      for (var i = 0; i < picks.length; i++) {
        final row = picks[i] as Map;
        final deck = Deck.values.byName(row['deck'] as String);
        final win = row['win'] as int;
        final loss = row['loss'] as int;
        if (win < 0 || win > 10000 || loss > 0 || loss < -10000) return null;
        if (game.replayPick(IowaPick(deck: deck, win: win, loss: loss)) ==
            null) {
          return null;
        }
        final pending = i == picks.length - 1 && locked;
        if (!pending || phase == IowaFeedbackPhase.shown) game.revealPending();
        if (!pending) game.closeTrial();
      }
      return IowaReplay(
        phase: phase,
        remainingMs: remaining,
        usedLesson: lesson,
      );
    } on TypeError {
      return null;
    } on ArgumentError {
      return null;
    }
  }
}
