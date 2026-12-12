import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';

import 'game_clock.dart';
import 'lesson.dart';
import 'phased_trail_attempt.dart';
import 'trail_checkpoint.dart';

abstract interface class PhasedTrailGuest<T> {
  int get level;
  int get elapsedMs;
  int get responseMs;
  int get fixationMs;
  int get responseWindowMs;
  List<TrailPrompt<T>>? get schedule;
  bool get finished;
  bool nextTrial();
  void showStimulus({int elapsedMs = 0});
}

/// One pause-aware phase clock for fixation/response games. The guest still
/// owns the stimuli, score and shared result; this only restores the attempt.
class PhasedTrailFlow<T> with WidgetsBindingObserver {
  PhasedTrailFlow(
    this._checkpoint, {
    required this.now,
    required this.active,
    required this.render,
    required this.onVisibleStimulus,
    required this.onTimeout,
    required this.onFinish,
    required this.encodeTrial,
  }) {
    if (_checkpoint != null) WidgetsBinding.instance.addObserver(this);
  }

  final TrailCheckpoint? _checkpoint;
  final int Function() now;
  final bool Function() active;
  final VoidCallback render;
  final VoidCallback onVisibleStimulus;
  final void Function(int elapsedMs) onTimeout;
  final Future<void> Function() onFinish;
  final Map<String, Object?> Function(T) encodeTrial;

  final _answers = <TimedTrailAnswer>[];
  PhasedTrailGuest<T>? _game;
  var _phase = TrailTrialPhase.between;
  int _phaseAt = 0;
  bool _leaving = false;
  bool _finishing = false;
  GameTimer? _timer;

  bool get _inPlay => active() && !_leaving && !_finishing;
  bool get acceptsAnswer =>
      _inPlay &&
      !isGameHeld() &&
      _phase == TrailTrialPhase.stimulus &&
      _game?.finished == false;

  int? get seed => _checkpoint?.seed;
  Map<String, Object?>? read() => _checkpoint?.read();

  int get responseMs => seed == null
      ? _game!.responseMs
      : _game!.responseMs.clamp(0, _game!.responseWindowMs);

  void reset(PhasedTrailGuest<T> game) {
    _timer?.cancel();
    _game = game;
    _answers.clear();
    _phase = TrailTrialPhase.between;
    _finishing = false;
  }

  void resume(PhasedTrailAttempt<T> attempt) {
    _answers.addAll(attempt.answers);
    if (attempt.usedLesson) LessonUsed.mark();
    advance(phase: attempt.phase, elapsedMs: attempt.phaseMs);
  }

  void advance({
    TrailTrialPhase phase = TrailTrialPhase.between,
    int elapsedMs = 0,
  }) {
    if (!_inPlay) return;
    final game = _game!;
    _timer?.cancel();
    if (!game.nextTrial()) {
      _finishing = true;
      unawaited(onFinish());
      return;
    }
    if (phase == TrailTrialPhase.stimulus) {
      _show(elapsedMs);
    } else {
      _setPhase(TrailTrialPhase.fixation, elapsedMs);
      render();
      _timer = gameTimeout(
        Duration(milliseconds: game.fixationMs - elapsedMs),
        () {
          if (_inPlay) _show(0);
        },
      );
    }
  }

  void _show(int elapsedMs) {
    final game = _game!;
    game.showStimulus(elapsedMs: elapsedMs);
    _setPhase(TrailTrialPhase.stimulus, elapsedMs);
    render();
    onVisibleStimulus();
    final window = game.responseWindowMs;
    _timer = gameTimeout(Duration(milliseconds: window - elapsedMs), () {
      if (_inPlay) onTimeout(window);
    });
  }

  void completeTrial({
    required String? choice,
    required int elapsedMs,
    required int feedbackMs,
    required VoidCallback clearFeedback,
  }) {
    _timer?.cancel();
    if (_checkpoint != null) {
      _answers.add((choice: choice, elapsedMs: elapsedMs));
    }
    _setPhase(TrailTrialPhase.between, 0);
    _timer = gameTimeout(Duration(milliseconds: feedbackMs), () {
      if (!_inPlay) return;
      clearFeedback();
      advance();
    });
  }

  void _setPhase(TrailTrialPhase phase, int elapsedMs) {
    _phase = phase;
    _phaseAt = now() - elapsedMs;
    _flush();
  }

  void _flush() {
    final checkpoint = _checkpoint;
    final game = _game;
    final schedule = game?.schedule;
    if (checkpoint == null ||
        game == null ||
        schedule == null ||
        !_inPlay ||
        game.finished) {
      return;
    }
    final limit = switch (_phase) {
      TrailTrialPhase.between => 0,
      TrailTrialPhase.fixation => game.fixationMs,
      TrailTrialPhase.stimulus => game.responseWindowMs,
    };
    final elapsed = game.elapsedMs;
    final attempt = PhasedTrailAttempt(
      schedule: schedule,
      answers: _answers,
      phase: _phase,
      phaseMs: (now() - _phaseAt).clamp(0, min(limit, elapsed)),
      elapsedMs: elapsed,
      usedLesson: LessonUsed.inRound,
    );
    unawaited(
      checkpoint
          .save(attempt.encode(game.level, encodeTrial))
          .onError((Object _, StackTrace _) {}),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _flush();
  }

  Future<void> clear() async => _checkpoint?.clear();

  Widget withDepartureSave(Widget child) => _checkpoint == null
      ? child
      : PopScope<void>(
          onPopInvokedWithResult: (popped, _) {
            if (popped) _depart();
          },
          child: child,
        );

  void _depart() {
    _flush();
    _leaving = true;
    _timer?.cancel();
  }

  void dispose() {
    if (_checkpoint != null) WidgetsBinding.instance.removeObserver(this);
    _depart();
  }
}
