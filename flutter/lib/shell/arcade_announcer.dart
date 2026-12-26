import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:just_audio/just_audio.dart';

import 'audio_host.dart';
import 'coach_voice.dart';
import 'shared_state.dart';
import 'streak_calendar_model.dart' show computeStreak, dayOf;

const arcadeAnnouncerKey = '${SharedState.prefix}arcade_announcer_enabled';

/// Сила голоса при ползунке 100 %. Было 0,5 — Денис 26.12.2026: «раза в два
/// тише». На слух вдвое тише — это −10 дБ (×0,32), а не половина силы (−6 дБ).
const voiceGain = .16;

const voiceStyleKey = '${SharedState.prefix}voice_style';

/// Чей голос звучит на итогах (решение Дениса 25.12.2026: выбор в настройках).
/// Голос всегда один: тренер и аркадный диктор вместе не говорят.
enum VoiceStyle { coach, arcade, off }

/// Без выбора — тренер. Кто раньше выключил диктора ([arcadeAnnouncerKey]),
/// остаётся в тишине, пока не выберет голос сам; старый ключ только читаем.
VoiceStyle voiceStyle(SharedState state) {
  final saved = state.get(voiceStyleKey);
  for (final style in VoiceStyle.values) {
    if (style.name == saved) return style;
  }
  return state.get(arcadeAnnouncerKey) == 'false'
      ? VoiceStyle.off
      : VoiceStyle.coach;
}

enum ArcadeCue implements VoiceClip {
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
  @override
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
  Future<void> play(VoiceClip cue, double volume, bool Function() current);
  Future<void> stop();
  Future<void> dispose();
}

class _AssetVoicePlayer implements ArcadeVoicePlayer {
  AudioPlayer? _player;

  @override
  Future<void> play(
    VoiceClip cue,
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
  ArcadeAnnouncer(this.state, {ArcadeVoicePlayer? player, Random? random})
    : _player = player ?? _AssetVoicePlayer(),
      _coach = CoachPicker(random),
      _profile = state.activeProfile {
    state.writes.addListener(_settingsChanged);
  }

  final SharedState state;
  final ArcadeVoicePlayer _player;
  final CoachPicker _coach;
  String _profile;
  late VoiceStyle _style = voiceStyle(state);
  var _rounds = Expando<_Round>();
  bool _foreground = true, _disposed = false;
  int _generation = 0;
  int? _lastWorkoutResult;
  Future<void> _pending = Future.value();

  bool get _enabled =>
      _foreground && voiceStyle(state) != VoiceStyle.off && appSoundOn(state);

  bool get _isKid =>
      const {'preschool', 'kids'}.contains(state.activeProfile);

  void _settingsChanged() {
    final style = voiceStyle(state);
    final switched = style != _style;
    _style = style;
    if (_profile != state.activeProfile) {
      _profile = state.activeProfile;
      _rounds = Expando<_Round>();
      stop();
    } else if (switched ||
        !_enabled ||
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

  /// [trail] — открылся следующий шаг тропы.
  void win(
    Object route,
    int? level, {
    bool perfect = false,
    bool trail = false,
  }) {
    final round = _round(route);
    final comeback = level != null && round.retrying && round.level == level;
    round.retrying = false;
    round.attempt = 1;
    _say(
      comeback
          ? ArcadeCue.comeback
          : perfect
          ? ArcadeCue.flawlessVictory
          : ArcadeCue.playerWins,
      _isKid
          ? CoachMoment.winKids
          : comeback
          ? CoachMoment.comeback
          : perfect
          ? CoachMoment.flawless
          : trail
          ? CoachMoment.trailStep
          : CoachMoment.win,
    );
  }

  /// [route] — экран партии: третья неудача подряд на нём звучит иначе.
  void lose(String? gameId, {Object? route}) {
    if (_isKid) return;
    final attempt = route == null ? 1 : _round(route).attempt;
    _say(
      ArcadeCue.defeatFor(gameId),
      attempt >= 3 ? CoachMoment.struggle : CoachMoment.lose,
    );
  }

  void workoutResult(int run, {required bool record}) {
    if (run <= 0 || _lastWorkoutResult == run) return;
    _lastWorkoutResult = run;
    _say(
      record ? ArcadeCue.newRecord : ArcadeCue.playerWins,
      record ? CoachMoment.record : CoachMoment.workoutEnd,
    );
  }

  void stop() => _enqueue(null);

  /// A retry can open immediately while the previous defeat is still spoken.
  /// The caller may queue a new cue afterwards if its route is still current.
  Future<void> waitForCurrentCue() => _pending;

  void abandon(Object route) {
    _rounds[route] = null;
    stop();
  }

  void play(ArcadeCue cue) => _say(cue, null);

  /// Начало зарядки: у тренера приветствие, у диктора первый раунд.
  void workoutStart([DateTime? now]) =>
      _say(ArcadeCue.roundOne, _greeting(now ?? DateTime.now()));

  /// Перерыв от трёх дней — «с возвращением», серия от двух — про серию.
  CoachMoment _greeting(DateTime now) {
    List<Object?> history = const [];
    try {
      final saved = jsonDecode(state.get('psygames_warmup_history') ?? '[]');
      if (saved is List) history = saved;
    } on FormatException {
      // Повреждённая история не мешает поздороваться.
    }
    final today = DateTime.utc(now.year, now.month, now.day);
    final gaps = [
      for (final h in history)
        if (h is Map && h['date'] is String)
          if (DateTime.tryParse('${h['date']}T00:00:00Z') case final day?)
            today.difference(day).inDays,
    ];
    if (gaps.isNotEmpty && gaps.reduce(min) >= 3) {
      return CoachMoment.welcomeBack;
    }
    return computeStreak(history, dayOf(now)) >= 2
        ? CoachMoment.streak
        : CoachMoment.sessionStart;
  }

  /// Обучение озвучивает только тренер: у диктора таких слов нет.
  void lessonStart() => _say(null, CoachMoment.lessonStart);
  void lessonEnd() => _say(null, CoachMoment.lessonEnd);

  /// Одно событие — одна реплика выбранного голоса. Чего тренер не говорит
  /// (объявления раундов), на том он молчит, а не зовёт диктора.
  void _say(ArcadeCue? arcade, CoachMoment? coach) {
    if (!_enabled || _disposed) return;
    final clip = switch (voiceStyle(state)) {
      VoiceStyle.arcade => arcade,
      VoiceStyle.coach =>
        coach == null ? null : _coach.next(coach, state.language),
      VoiceStyle.off => null,
    };
    if (clip != null) _enqueue(clip);
  }

  void _enqueue(VoiceClip? cue) {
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
            100 *
            voiceGain;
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
