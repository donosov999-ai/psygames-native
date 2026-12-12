import 'dart:async';

import 'package:flutter/widgets.dart';

import 'game_clock.dart';
import 'trail_checkpoint.dart';

enum DelayedTrialStage { ready, waiting, shown }

/// Delay before feedback and time to read that feedback are distinct. A
/// resumed visible result never re-applies or re-announces its payout.
class DelayedTrialFlow with WidgetsBindingObserver {
  DelayedTrialFlow(
    this._checkpoint, {
    required this.active,
    required this.reveal,
    required this.close,
    required this.capture,
    required this.visibleMs,
  }) {
    if (_checkpoint != null) WidgetsBinding.instance.addObserver(this);
  }

  final TrailCheckpoint? _checkpoint;
  final bool Function() active;
  final VoidCallback reveal;
  final VoidCallback close;
  final Map<String, Object?> Function(DelayedTrialStage, int) capture;
  final int visibleMs;

  GameTimer? _timer;
  int? _due;
  bool _leaving = false;
  var _stage = DelayedTrialStage.ready;

  bool get _inPlay => active() && !_leaving;
  bool get accepts =>
      _inPlay && !isGameHeld() && _stage == DelayedTrialStage.ready;
  int? get seed => _checkpoint?.seed;
  Map<String, Object?>? read() => _checkpoint?.read();

  void reset() {
    _timer?.cancel();
    _due = null;
    _stage = DelayedTrialStage.ready;
  }

  void waitForPayout(int ms) => resume(DelayedTrialStage.waiting, ms);

  void resume(DelayedTrialStage stage, int remainingMs) {
    _timer?.cancel();
    _stage = stage;
    if (stage == DelayedTrialStage.ready) {
      _due = null;
      persist();
      return;
    }
    _due = gameNow() + remainingMs;
    _timer = gameTimeout(Duration(milliseconds: remainingMs), () {
      if (!_inPlay) return;
      if (stage == DelayedTrialStage.waiting) {
        reveal();
        resume(DelayedTrialStage.shown, visibleMs);
      } else {
        reset();
        close();
        persist();
      }
    });
    persist();
  }

  void persist() {
    final checkpoint = _checkpoint;
    if (checkpoint == null || !_inPlay) return;
    final now = gameNow();
    final elapsed = (_due ?? now) - now;
    unawaited(
      checkpoint
          .save(capture(_stage, elapsed < 0 ? 0 : elapsed))
          .onError((Object _, StackTrace _) {}),
    );
  }

  Future<void> clear() async => _checkpoint?.clear();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) persist();
  }

  Widget withDepartureSave(Widget child) => _checkpoint == null
      ? child
      : PopScope<void>(
          onPopInvokedWithResult: (popped, _) {
            if (popped) _depart();
          },
          child: child,
        );

  void _depart() {
    if (_leaving) return;
    persist();
    _leaving = true;
    _timer?.cancel();
  }

  void dispose() {
    if (_checkpoint != null) WidgetsBinding.instance.removeObserver(this);
    _depart();
  }
}
