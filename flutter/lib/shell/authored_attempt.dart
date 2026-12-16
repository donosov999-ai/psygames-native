import 'dart:async';

import 'package:flutter/widgets.dart';

import 'game_preset.dart';
import 'shared_state.dart';
import 'trail_checkpoint.dart';

/// Attaches an authored attempt to the shared per-profile, per-task slot.
/// The game validates and interprets its own snapshot.
mixin AuthoredAttempt<T extends StatefulWidget> on State<T>, WidgetsBindingObserver {
  TrailCheckpoint? _checkpoint;
  String? _authoredTaskId;

  bool get hasAuthoredAttempt => _checkpoint != null;
  String? get authoredTaskId => _authoredTaskId;

  void watchAuthoredAttempt(SharedState state) {
    final host = GamePreset.str('ladderGame');
    if (!host.endsWith('_hub_trail')) return;
    _checkpoint = TrailCheckpoint.current(state, host: host);
    if (_checkpoint != null) {
      _authoredTaskId = GamePreset.str('trailTask');
      WidgetsBinding.instance.addObserver(this);
    }
  }

  Map<String, Object?>? get savedAuthoredAttempt => _checkpoint?.read();
  Map<String, Object?>? authoredSnapshot();

  void saveAuthoredAttempt() {
    final checkpoint = _checkpoint;
    if (checkpoint == null) return;
    final snapshot = authoredSnapshot();
    if (snapshot != null) {
      unawaited(checkpoint.save(snapshot).catchError((Object _) {}));
    }
  }

  void clearAuthoredAttempt() {
    final checkpoint = _checkpoint;
    if (checkpoint != null) {
      unawaited(checkpoint.clear().catchError((Object _) {}));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) saveAuthoredAttempt();
  }

  @override
  void dispose() {
    closeAuthoredAttempt();
    super.dispose();
  }

  void closeAuthoredAttempt() {
    saveAuthoredAttempt();
    if (_checkpoint != null) WidgetsBinding.instance.removeObserver(this);
    _checkpoint = null;
    _authoredTaskId = null;
  }
}
