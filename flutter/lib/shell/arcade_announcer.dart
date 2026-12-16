import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:just_audio/just_audio.dart';

import 'audio_host.dart';
import 'shared_state.dart';

const arcadeAnnouncerKey = '${SharedState.prefix}arcade_announcer_enabled';

bool arcadeAnnouncerEnabled(SharedState state) =>
    state.get(arcadeAnnouncerKey) != 'false';

enum ArcadeCue {
  roundOne('01-round-one.wav'),
  roundTwo('02-round-two.wav'),
  roundThree('03-round-three.wav'),
  flawlessVictory('07-flawless-victory.wav'),
  playerWins('11-player-wins.wav'),
  comeback('12-comeback.wav'),
  newRecord('13-new-record.wav'),
  finalRound('14-final-round.wav'),
  sudokuWins('15-sudoku-wins.wav'),
  sokobanWins('16-sokoban-wins.wav'),
  nBackWins('17-n-back-wins.wav'),
  roundLost('18-round-lost.wav'),
  meowdokuWins('19-meowdoku-wins.wav'),
  schulteWins('20-schulte-wins.wav'),
  mathSprintWins('21-math-sprint-wins.wav'),
  numberRunWins('22-number-run-wins.wav'),
  mentalRotationWins('23-mental-rotation-wins.wav'),
  stroopWins('24-stroop-wins.wav'),
  goodsSortWins('25-goods-sort-wins.wav');

  const ArcadeCue(this.file);
  final String file;
  String get asset => 'assets/arcade_announcer/en/$file';

  /// Pilot roster keyed by the saved game identity, never by localized titles.
  /// Unknown games take the generic clip; adding a voice does not change rules.
  static ArcadeCue defeatFor(String? gameId) => switch (gameId) {
    'sudoku' || 'puzzles_solo' || 'puzzles_solo_sizes' => sudokuWins,
    'puzzles_sokoban' || 'puzzles_sokoban_sizes' => sokobanWins,
    'n_back' => nBackWins,
    'cats' || 'cats_sizes' => meowdokuWins,
    'schulte_table' || 'schulte_table_speed' => schulteWins,
    'math_sprint' => mathSprintWins,
    'number_run' => numberRunWins,
    'mental_rotation' => mentalRotationWins,
    'stroop' => stroopWins,
    'goods_sort' => goodsSortWins,
    _ => roundLost,
  };
}

abstract interface class ArcadeVoicePlayer {
  Future<void> play(ArcadeCue cue, double volume, bool Function() current);
  Future<void> stop();
  Future<void> dispose();
}

class _AssetVoicePlayer implements ArcadeVoicePlayer {
  AudioPlayer? _player;

  @override
  Future<void> play(
    ArcadeCue cue,
    double volume,
    bool Function() current,
  ) async {
    final player = _player ??= AudioPlayer();
    await player.setAsset(cue.asset);
    if (!current()) return;
    await player.setVolume(volume);
    if (current()) {
      unawaited(player.play().catchError((Object _) {}));
    }
  }

  @override
  Future<void> stop() async => await _player?.stop();

  @override
  Future<void> dispose() async => await _player?.dispose();
}

class _Round {
  int attempt = 1;
  int? level;
  bool opened = false;
  bool retrying = false;
}

/// One app-owned player; the latest event replaces the previous one.
/// Attempts are ephemeral: changing routes or profiles cannot produce a comeback.
class ArcadeAnnouncer {
  ArcadeAnnouncer(this.state, {ArcadeVoicePlayer? player})
    : _player = player ?? _AssetVoicePlayer(),
      _profile = state.activeProfile {
    state.writes.addListener(_settingsChanged);
  }

  final SharedState state;
  final ArcadeVoicePlayer _player;
  String _profile;
  var _rounds = Expando<_Round>();
  bool _foreground = true, _disposed = false;
  int _generation = 0;
  int? _lastWorkoutResult;
  Future<void> _pending = Future.value();

  bool get _enabled =>
      _foreground && arcadeAnnouncerEnabled(state) && appSoundOn(state);

  void _settingsChanged() {
    if (_profile != state.activeProfile) {
      _profile = state.activeProfile;
      _rounds = Expando<_Round>();
      stop();
    } else if (!_enabled ||
        (int.tryParse(state.get('${SharedState.prefix}volume') ?? '') ?? 80) <=
            0) {
      stop();
    }
  }

  void foreground(bool value) {
    _foreground = value;
    if (!value) stop();
  }

  _Round _round(Object route) => _rounds[route] ??= _Round();

  void start(Object route) {
    final round = _round(route);
    if (round.opened) return;
    round.opened = true;
    play(ArcadeCue.roundOne);
  }

  void retry(Object route, int? level) {
    final round = _round(route);
    if (!round.retrying || round.level != level) round.attempt = 1;
    round.opened = true;
    round.retrying = true;
    round.level = level;
    switch (++round.attempt) {
      case 2:
        play(ArcadeCue.roundTwo);
      case 3:
        play(ArcadeCue.roundThree);
    }
  }

  void win(Object route, int? level, {bool perfect = false}) {
    final round = _round(route);
    final comeback = level != null && round.retrying && round.level == level;
    round.retrying = false;
    round.attempt = 1;
    play(
      comeback
          ? ArcadeCue.comeback
          : perfect
          ? ArcadeCue.flawlessVictory
          : ArcadeCue.playerWins,
    );
  }

  void lose(String? gameId) {
    if (const {'preschool', 'kids'}.contains(state.activeProfile)) return;
    play(ArcadeCue.defeatFor(gameId));
  }

  void workoutResult(int run, {required bool record}) {
    if (run <= 0 || _lastWorkoutResult == run) return;
    _lastWorkoutResult = run;
    play(record ? ArcadeCue.newRecord : ArcadeCue.playerWins);
  }

  void stop() => _enqueue(null);

  /// A retry can open immediately while the previous defeat is still spoken.
  /// The caller may queue a new cue afterwards if its route is still current.
  Future<void> waitForCurrentCue() => _pending;

  void abandon(Object route) {
    _rounds[route] = null;
    stop();
  }

  void play(ArcadeCue cue) {
    if (!_enabled || _disposed) return;
    _enqueue(cue);
  }

  void _enqueue(ArcadeCue? cue) {
    if (_disposed) return;
    final token = ++_generation;
    _pending = _pending.then((_) async {
      if (token != _generation) return;
      try {
        await _player.stop();
        bool current() => token == _generation && !_disposed && _enabled;
        if (cue == null || !current()) return;
        final volume =
            (int.tryParse(state.get('${SharedState.prefix}volume') ?? '') ?? 80)
                .clamp(0, 100) /
            100;
        if (volume > 0) await _player.play(cue, volume, current);
      } catch (_) {
        // Audio failure never blocks or changes the result or navigation.
      }
    });
  }

  Future<void> get settled => _pending;

  Future<void> dispose() async {
    state.writes.removeListener(_settingsChanged);
    _disposed = true;
    ++_generation;
    try {
      await _pending;
      await _player.dispose();
    } catch (_) {}
  }
}

class ArcadeAnnouncerHost extends StatefulWidget {
  const ArcadeAnnouncerHost({
    super.key,
    required this.state,
    required this.child,
    this.player,
  });

  final SharedState state;
  final Widget child;
  final ArcadeVoicePlayer? player;

  static ArcadeAnnouncer? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_ArcadeScope>()?.announcer;

  @override
  State<ArcadeAnnouncerHost> createState() => _ArcadeAnnouncerHostState();
}

class _ArcadeAnnouncerHostState extends State<ArcadeAnnouncerHost> {
  late final ArcadeAnnouncer _announcer = ArcadeAnnouncer(
    widget.state,
    player: widget.player,
  );
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) =>
          _announcer.foreground(state == AppLifecycleState.resumed),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    unawaited(_announcer.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _ArcadeScope(announcer: _announcer, child: widget.child);
}

class _ArcadeScope extends InheritedWidget {
  const _ArcadeScope({required this.announcer, required super.child});
  final ArcadeAnnouncer announcer;

  @override
  bool updateShouldNotify(_ArcadeScope oldWidget) =>
      announcer != oldWidget.announcer;
}
