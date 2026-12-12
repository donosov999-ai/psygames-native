import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';

import 'game_clock.dart';
import 'trail_checkpoint.dart';

/// One pause-aware deadline whose stage is owned by the guest. The caller
/// stores only player actions and reconstructs its trial before arming it.
class TrailPhaseTimer<P extends Enum> with WidgetsBindingObserver {
  TrailPhaseTimer(
    this._checkpoint, {
    required this.active,
    required this.capture,
    required this.advance,
  }) {
    if (_checkpoint != null) WidgetsBinding.instance.addObserver(this);
  }

  final TrailCheckpoint? _checkpoint;
  final bool Function() active;
  final Map<String, Object?> Function(P phase, int remainingMs) capture;
  final void Function(P phase) advance;
  P? _phase;
  int _due = 0;
  GameTimer? _timer;
  bool _leaving = false;

  bool get tracking => _checkpoint != null;
  bool get _inPlay => !_leaving && active();
  /// Carry a fixed deadline across a cue without granting late frames extra time.
  int get latenessMs => max(0, gameNow() - _due);
  bool accepts(P phase) =>
      _inPlay && !isGameHeld() && _phase == phase && gameNow() <= _due;
  Map<String, Object?>? read() => _checkpoint?.read();

  void arm(P phase, int remainingMs) {
    reset();
    _phase = phase;
    _due = gameNow() + remainingMs;
    _timer = gameTimeout(Duration(milliseconds: remainingMs), () {
      if (_inPlay) advance(phase);
    });
    persist();
  }

  void reset() {
    _timer?.cancel();
    _phase = null;
  }

  void persist() {
    final checkpoint = _checkpoint;
    final phase = _phase;
    if (checkpoint == null || phase == null || !_inPlay) return;
    final state = capture(phase, max(0, _due - gameNow()));
    unawaited(checkpoint.save(state).onError((Object _, StackTrace _) {}));
  }

  Future<void> clear() async => _checkpoint?.clear();

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) persist();
  }

  Widget withDepartureSave(Widget child) => !tracking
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
    reset();
  }

  void dispose() {
    if (tracking) WidgetsBinding.instance.removeObserver(this);
    _depart();
  }
}
