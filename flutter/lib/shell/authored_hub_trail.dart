import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../games/hub_families.dart';
import 'game_shell.dart';
import 'hub_screen.dart' show HubCard, HubModeGroup;
import 'hub_trail_setup.dart';
import 'l10n.dart';
import 'level_access.dart';
import 'level_ladder.dart';
import 'level_transition.dart';
import 'shared_state.dart';
import 'trail/credit_service.dart';
import 'trail/hub_playlist.dart';
import 'trail/hub_roster.dart';
import 'trail/profile_schedule.dart';
import 'trail/profile_schedule_controller.dart';
import 'trail/adaptive_trail_controller.dart';
import 'trail/adaptive_trail_scope.dart';
import 'trail/profile_schedule_store.dart';
import 'trail/settings_sheet.dart';
import 'trail_checkpoint.dart';
import 'trail_step_preview.dart';

typedef AuthoredTrailPlay = Future<TransitOutcome> Function(
  BuildContext context,
  SharedState state,
  LevelLadder host, {
  VoidCallback? skipAction,
});

class AuthoredTrailStep {
  const AuthoredTrailStep(
    this.id,
    this.label,
    this.play, {
    this.preview,
    this.rosterRoute,
    this.level,
  });

  /// Шаг, который тропа построила сама по плейлисту хаба ([HubPlaylist]).
  factory AuthoredTrailStep.fromPlaylist(PlaylistStep step) {
    final (:id, :game, :route, :level, :label) = step;
    return AuthoredTrailStep(
      id,
      label,
      (context, state, host, {skipAction}) => LevelTransition.play(
        context,
        state: state,
        host: host,
        step: LadderTransit(game: route, gameLevel: level, taskId: id),
        skipAction: skipAction,
      ),
      preview: TrailStepPreview(taskId: id, route: route),
      rosterRoute: game,
      level: level,
    );
  }

  final String id;
  final String label;
  final AuthoredTrailPlay play;
  final TrailStepPreview? preview;

  /// Адрес карточки в хабе, когда он известен точно; иначе его выводит состав тропы.
  final String? rosterRoute;

  /// Уровень игры, который занимает задание. По нему генератор плейлиста видит, каких
  /// уровней в тропе не хватает; без номера игра новых уровней сама не получит.
  final int? level;
}

/// A hub declares playable games and defaults, not its navigation algorithm.
class AuthoredTrailComposition {
  const AuthoredTrailComposition({
    required this.hubRoute,
    required this.trailRoute,
    this.sourceRoute,
    this.displayGroups = const {},
    this.additionalCards = const [],
    this.modeGroups = const [],
    this.preferredFirst,
    this.defaultLevelsPerGame = TrailProfileSchedule.defaultLevelsPerGame,
    this.rosterFromPlayable = false,
    this.nonDefaultGames = const {},
    this.only,
  });

  final String hubRoute;
  final String trailRoute;
  final String Function(AuthoredTrailStep)? sourceRoute;
  final Map<String, TrailSettingsGame> displayGroups;
  final List<HubCard> additionalCards;
  final List<HubModeGroup> modeGroups;
  final String? preferredFirst;
  final int? defaultLevelsPerGame;
  final bool rosterFromPlayable;
  final Set<String> nonDefaultGames;

  /// Тропа берёт не весь раздел, а эти его игры, в этом порядке.
  final Set<String>? only;

  String routeOf(AuthoredTrailStep step) =>
      step.rosterRoute ?? sourceRoute?.call(step) ?? step.preview!.route;
}

/// The visible number is a projection of a generated list, not a save key.
/// Only a confirmed win writes stars; a loss or exit can't move the cursor.
class AuthoredTrailProgress
    implements LevelStore, PlayedStarsStore, TrailJourneyStore {
  AuthoredTrailProgress(
    this.state,
    this.profile,
    this.host,
    this.ids,
    this.played, {
    this.sourceStars,
    this.hasUnfinishedAttempt,
    this.isEnabled,
    this.adaptiveNext,
  }) : assert(played >= 1 && played <= ids.length);

  final SharedState state;
  final String profile;
  final String host;
  final List<String> ids;
  final int played;
  final Map<String, int> Function()? sourceStars;
  final bool Function(String)? hasUnfinishedAttempt;
  final bool Function(String)? isEnabled;

  /// Единое решение адаптивной тропы о следующем шаге: считается один раз
  /// в [nextJourneyPosition] и доезжает до продолжения без второго выбора.
  final int Function(Map<String, int> stars, int mapNextIndex)? adaptiveNext;

  int? _adaptiveNextIndex;

  /// Выбранный адаптивный индекс (0-based); null — решения ещё не было
  /// или тропа не адаптивная.
  int? get adaptiveNextIndex => _adaptiveNextIndex;

  static String key(String profile, String host) =>
      'psygames_${host}_tasks_v1_$profile';

  static Map<String, int> read(SharedState state, String profile, String host) {
    final raw = state.get(key(profile, host));
    if (raw == null) return {};
    try {
      final value = jsonDecode(raw);
      if (value is Map) {
        return {
          for (final e in value.entries)
            if (e.key is String &&
                e.value is int &&
                (e.value as int) >= 1 &&
                (e.value as int) <= 3)
              e.key as String: e.value as int,
        };
      }
    } on FormatException {
      // A damaged record must not prevent opening the hub.
    }
    return {};
  }

  static int firstUnfinished(List<String> ids, Map<String, int> stars) =>
      TrailStepAccess.nextIndex(ids, stars);

  static Map<String, int> combine(
    Map<String, int> own,
    Map<String, int> source,
  ) => {
    ...own,
    for (final entry in source.entries)
      entry.key: math.max(own[entry.key] ?? 0, entry.value),
  };

  Map<String, int> _project(Map<String, int> own) =>
      combine(own, sourceStars?.call() ?? const {});

  int _next(Map<String, int> stars) => TrailStepAccess.nextIndex(
    ids,
    stars,
    wonHere: read(state, profile, host),
    hasUnfinishedAttempt: hasUnfinishedAttempt,
    isEnabled: isEnabled,
  );

  @override
  int? nextJourneyPosition(int playedLevel) {
    final cached = _adaptiveNextIndex;
    if (cached != null) return cached + 1;
    final stars = _project(read(state, profile, host));
    final next = _next(stars);
    if (next < 0) return null;
    final adaptive = adaptiveNext;
    if (adaptive == null) return next + 1;
    final picked = adaptive(stars, next);
    _adaptiveNextIndex = picked;
    return picked + 1;
  }

  @override
  Future<int?> readInt(String key) async =>
      key.endsWith('.best') &&
          read(state, profile, host).containsKey(ids[played - 1])
      ? played + 1
      : played;

  @override
  Future<void> writeInt(String key, int value) async {}

  @override
  Future<Map<int, int>> readStars(String gameId) async {
    final stars = _project(read(state, profile, host));
    return {for (final (index, id) in ids.indexed) index + 1: ?stars[id]};
  }

  @override
  Future<void> writeStars(String gameId, Map<int, int> stars) async {
    final earned = stars[played];
    if (earned == null) return;
    await savePlayedStars(played, earned);
  }

  @override
  Future<void> savePlayedStars(int level, int earnedStars) async {
    if (level != played || state.activeProfile != profile) return;
    final id = ids[played - 1];
    final saved = read(state, profile, host);
    if (earnedStars > (saved[id] ?? 0)) saved[id] = earnedStars;
    await state.set(key(profile, host), jsonEncode(saved));
    if (state.activeProfile != profile) return;
    final next = _next(_project(saved));
    await state.set(
      SharedState.levelKey(host, profile),
      '${next < 0 ? ids.length : next + 1}',
    );
  }
}

/// One card, one map and one continuation path for an authored trail.
/// Guests emit their normal result; LevelTransition owns reporting and effects.
class AuthoredHubTrail extends StatefulWidget {
  const AuthoredHubTrail({
    super.key,
    required this.state,
    required this.host,
    required this.title,
    required this.load,
    this.loadCredit,
    this.composition,
    this.startKey = const Key('authored-trail-start'),
    this.setupOptions,
    this.hasResume,
    this.adaptive = false,
    this.workout,
  });

  final SharedState state;
  final String host;
  final String title;
  final Future<List<AuthoredTrailStep>> Function() load;
  final Future<TrailCreditService> Function(SharedState)? loadCredit;
  final AuthoredTrailComposition? composition;
  final Key startKey;
  final Widget? setupOptions;
  final bool Function(String taskId)? hasResume;
  final bool adaptive;
  final AuthoredTrailWorkout? workout;

  @override
  State<AuthoredHubTrail> createState() => _AuthoredHubTrailState();
}

typedef AuthoredTrailWorkout = ({
  String route,
  Widget fallback,
  Future<void> Function(TransitOutcome) finish,
});

class _AuthoredHubTrailState extends State<AuthoredHubTrail> {
  late final _profile = widget.state.activeProfile;
  late Future<List<AuthoredTrailStep>> _loading;
  TrailCreditService? _credit;
  TrailProfileScheduleController<AuthoredTrailStep>? _schedule;
  AdaptiveTrailController? _adaptive;
  bool _running = false;
  bool _editing = false;
  bool _settingsCoverageComplete = true;
  bool _workoutFallback = false;
  HubTrailRoster? _roster;

  @override
  void initState() {
    super.initState();
    _loading = _readMap();
    if (widget.workout != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _runWorkoutStep());
    }
  }

  Future<void> _runWorkoutStep() async {
    final workout = widget.workout!;
    void fallback() {
      if (mounted) setState(() => _workoutFallback = true);
    }

    try {
      await _loading;
      if (!mounted || !_ownsRoute) return;
      final schedule = _schedule;
      final game = _roster?.gameOf(workout.route);
      if (schedule == null || game == null) {
        await workout.finish(TransitOutcome.skipped);
        return;
      }
      // A protected task can remain displayed on the map after its game
      // is disabled. The live selection still gates its workout launch.
      final selected = schedule.saved.selectedGames ?? schedule.enabledGames;
      if (!selected.contains(game) ||
          schedule.saved.offModes.contains(workout.route)) {
        await workout.finish(TransitOutcome.skipped);
        return;
      }

      final route = schedule.route;
      final ids = route.map((step) => step.id).toList();
      final index = _setupNext(ids, _stars());
      if (index < 0 || schedule.gameOf(route[index]) != game ||
          Uri.parse(widget.composition!.routeOf(route[index])).path !=
              Uri.parse(workout.route).path) {
        fallback();
        return;
      }
      if (!await schedule.reach(route, index) || !mounted || !_ownsRoute) return;
      final host = LevelLadder(
        gameId: widget.host,
        store: AuthoredTrailProgress(
          widget.state, _profile, widget.host, ids, index + 1,
          sourceStars: _credited,
          hasUnfinishedAttempt: _hasAttempt,
          isEnabled: schedule.isEnabledTask,
        ),
        maxLevel: route.length + 1,
        lastLevel: route.length,
      );
      await host.load(useGamePreset: false);
      if (!mounted || !_ownsRoute) return;
      final outcome = await route[index].play(
        context, widget.state, host, skipAction: () {},
      );
      if (!mounted || !_ownsRoute) return;
      if (outcome == TransitOutcome.unavailable) {
        fallback();
      } else {
        await workout.finish(outcome);
      }
    } catch (error) {
      debugPrint('Workout trail step failed: ${error.runtimeType}');
      if (mounted && _ownsRoute) await workout.finish(TransitOutcome.skipped);
    }
  }

  Future<List<AuthoredTrailStep>> _readMap() async {
    var steps = await widget.load();
    if (steps.isEmpty ||
        steps.map((s) => s.id).toSet().length != steps.length) {
      throw const FormatException('Empty or duplicate authored trail');
    }
    if (widget.loadCredit case final register?) {
      try {
        _credit = await register(widget.state);
        await _credit!.recover(widget.host, _profile);
      } catch (error) {
        debugPrint('Trail credit not ready: ${error.runtimeType}');
      }
    }
    if (widget.composition case final composition?) {
      final roster = composition.rosterFromPlayable
          ? HubTrailRoster(
              steps.map(
                (step) => HubCard(
                  route: composition.routeOf(step),
                  icon: 'apps',
                  nameKey: step.label,
                  descKey: '',
                  type: null,
                ),
              ),
              trailRoute: composition.trailRoute,
              includeRunners: true,
            )
          : await HubTrailRoster.forHub(
              state: widget.state,
              hubRoute: composition.hubRoute,
              trailRoute: composition.trailRoute,
              displayGroups: composition.displayGroups,
              additional: composition.additionalCards,
              modeGroups: composition.modeGroups,
              only: composition.only,
            );
      steps = [
        ...steps,
        for (final step in await HubPlaylist.stepsFor(roster, [
          for (final step in steps)
            (
              game: composition.routeOf(step),
              route: composition.routeOf(step),
              // Сборная тропа берёт по одному заданию из чужих хабов, а не всю лестницу.
              level: composition.rosterFromPlayable ? null : step.level,
            ),
        ]))
          AuthoredTrailStep.fromPlaylist(step),
      ];
      final playable = roster.forPlayable(
        steps,
        idOf: (step) => step.id,
        routeOf: composition.routeOf,
        labelOf: (step) => step.label,
      );
      _settingsCoverageComplete = playable.complete;
      if (!_settingsCoverageComplete) {
        // Missing adapters are still a catalogue error. Do not let an
        // unfinished catalogue edit disable Skip or reset the live route to
        // its first board. Keep the published tasks and the saved preferences;
        // only the editor is unavailable until its roster is complete.
        debugPrint('Trail settings cover a different roster: ${widget.host}');
      }
      // For equal mastery, the first published task wins the tie. The
      // catalogue's card order belongs only to the settings editor.
      final activeGames = {for (final step in steps) playable.gameOf(step)};
      final defaultGames = activeGames.difference(composition.nonDefaultGames);
      _roster = roster;
      if (widget.adaptive) {
        _adaptive = AdaptiveTrailController(
          state: widget.state,
          profile: _profile,
          hub: widget.host,
          taskIds: steps.map((s) => s.id).toList(),
          gameOf: playable.gameOfId,
          earnedSteps: AdaptiveTrailController.starsOnly,
          enabledGames: () => _schedule?.enabledGames ?? defaultGames,
          enabledTask: (id) => _schedule?.isEnabledTask(id) ?? true,
        );
        await _adaptive!.load();
        await _adaptive!.selectLocomotive(
          activeGames,
          preferred: composition.preferredFirst,
        );
      }
      _schedule = TrailProfileScheduleController(
        store: TrailProfileScheduleStore(widget.state, hub: widget.host),
        profile: _profile,
        catalog: steps,
        idOf: (step) => step.id,
        gameOf: playable.gameOf,
        games: playable.games,
        modes: playable.modes,
        modeOf: playable.modeOf,
        defaultGames: defaultGames,
        preferredFirst: composition.preferredFirst,
        defaultLevelsPerGame: composition.defaultLevelsPerGame,
        legacyReached: () => _legacyReached(steps),
        mastery: _adaptive?.mastery,
        locomotive: _adaptive?.locomotive,
        keepDisabledTask: (step, _) =>
            _stars().containsKey(step.id) || _savedAttempt(step.id) ||
            (_adaptive?.hasOpenedTask(step.id) ?? false),
      );
      await _schedule!.reconcileReached();
      _adaptive?.useTaskIds(_schedule!.route.map((step) => step.id).toList());
    }
    return steps;
  }

  List<String> _legacyReached(List<AuthoredTrailStep> steps) {
    final ids = steps.map((step) => step.id).toList();
    final lastSaved =
        int.tryParse(
          widget.state.get(SharedState.levelKey(widget.host, _profile)) ?? '',
        ) ??
        0;
    final stars = _ownStars();
    var length = lastSaved.clamp(0, ids.length);
    for (final (index, id) in ids.indexed) {
      if (stars.containsKey(id) || _savedAttempt(id)) {
        length = math.max(length, index + 1);
      }
    }
    if (length > 0) {
      final current = _next(ids, _stars());
      if (current >= 0) length = math.max(length, current + 1);
    }
    return ids.take(length).toList();
  }

  Map<String, int> _credited() =>
      _credit?.stars(widget.host, _profile) ?? const {};

  Map<String, int> _ownStars() =>
      AuthoredTrailProgress.read(widget.state, _profile, widget.host);

  Map<String, int> _stars() =>
      AuthoredTrailProgress.combine(_ownStars(), _credited());

  bool _savedAttempt(String id) =>
      (widget.hasResume?.call(id) ?? false) ||
      TrailCheckpoint.forTask(
            widget.state,
            profile: _profile,
            host: widget.host,
            id: id,
          ).read() !=
          null;

  bool _hasAttempt(String id) =>
      (_credit != null || _schedule != null) && _savedAttempt(id);

  int _next(List<String> ids, Map<String, int> stars) =>
      TrailStepAccess.nextIndex(
        ids, stars,
        wonHere: _ownStars(),
        hasUnfinishedAttempt: _hasAttempt,
        isEnabled: _schedule?.isEnabledTask,
      );

  int _setupNext(List<String> ids, Map<String, int> stars) {
    final authored = _next(ids, stars);
    if (authored < 0) return authored;
    final resumed = _adaptive?.resumeAfterSkip(
      stars: stars,
      nextIndex: authored,
    );
    return resumed?.index ?? authored;
  }

  bool get _ownsRoute =>
      mounted &&
      widget.state.activeProfile == _profile &&
      (ModalRoute.of(context)?.isCurrent ?? true);

  void _retryMessage() =>
      ScaffoldMessenger.maybeOf(context)
          ?.showSnackBar(SnackBar(content: Text(L.t('retry'))));

  Future<void> _skipCurrent(
    List<AuthoredTrailStep> steps,
    int currentIndex,
  ) async {
    final adaptive = _adaptive;
    if (adaptive == null || _running || _editing || !_ownsRoute) return;
    final ids = steps.map((s) => s.id).toList();
    final taskId = ids[currentIndex];
    setState(() => _running = true);
    try {
      await adaptive.recordSkipped(taskId, hasAttempt: false);
      if (!mounted || !_ownsRoute) return;
      final pick = adaptive.pickNext(
        stars: _stars(),
        nextIndex: _next(ids, _stars()),
      );
      _running = false;
      await _openAtPick(steps, pick);
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  Future<void> _openAtPick(
    List<AuthoredTrailStep> steps,
    AdaptivePick pick,
  ) async {
    final index = pick.index;
    if (index < 0 || index >= steps.length) return;
    await _open(steps, index, allowQueued: true);
  }

  Future<void> _editSchedule() async {
    final schedule = _schedule;
    if (schedule == null || _running || _editing || !_ownsRoute) return;
    setState(() => _editing = true);
    try {
      final picked = await showTrailSettings(
        context,
        games: schedule.games,
        defaultGames: schedule.defaultGames,
        modes: schedule.modes,
        families: familiesOf(widget.composition?.hubRoute),
        current: schedule.saved,
        defaultLevelsPerGame: schedule.defaultLevelsPerGame,
      );
      if (picked != null && _ownsRoute) {
        await schedule.apply(picked);
        if (_adaptive != null && _ownsRoute) {
          _adaptive!.useTaskIds(schedule.route.map((step) => step.id).toList());
          await _adaptive!.resetRound();
        }
      }
    } on StateError {
      if (_ownsRoute) _retryMessage();
    } finally {
      if (mounted) setState(() => _editing = false);
    }
  }

  Future<void> _open(
    List<AuthoredTrailStep> steps,
    int position, {
    AuthoredTrailStep? overrideStep,
    bool allowQueued = false,
  }) async {
    if (_running || _editing || !_ownsRoute) return;
    final ids = steps.map((s) => s.id).toList(growable: false);
    final stars = _stars();
    if (!(_schedule?.isEnabledTask(ids[position]) ?? true) &&
        !_hasAttempt(ids[position]) && !stars.containsKey(ids[position])) {
      return;
    }
    final next = _setupNext(ids, stars);
    if (!allowQueued &&
        !TrailStepAccess.canOpen(
          ids[position],
          nextId: next < 0 ? null : ids[next],
          stars: stars,
        )) {
      return;
    }
    setState(() => _running = true);
    final replay =
        stars.containsKey(ids[position]) && !_hasAttempt(ids[position]);
    try {
      var at = position;
      while (at >= 0 && _ownsRoute) {
        if (_schedule case final schedule?) {
          try {
            if (!await schedule.reach(steps, at) || !_ownsRoute) return;
          } on StateError {
            if (_ownsRoute) _retryMessage();
            return;
          }
        }
        final adaptive = _adaptive;
        final progress = AuthoredTrailProgress(
          widget.state,
          _profile,
          widget.host,
          ids,
          at + 1,
          sourceStars: _credited,
          hasUnfinishedAttempt: _hasAttempt,
          isEnabled: _schedule?.isEnabledTask,
          adaptiveNext: adaptive == null
              ? null
              : (stars, mapNext) =>
                    adaptive.pickNext(stars: stars, nextIndex: mapNext).index,
        );
        final host = LevelLadder(
          gameId: widget.host,
          store: progress,
          maxLevel: steps.length + 1,
          lastLevel: steps.length,
        );
        await host.load();
        if (!mounted || !_ownsRoute) return;
        final step = overrideStep ?? steps[at];
        if (adaptive != null) await adaptive.recordShown(ids[at]);
        final skipAction = adaptive != null && _ownsRoute ? () {} : null;
        if (!mounted) return;
        final outcome = await step.play(
          context,
          widget.state,
          host,
          skipAction: skipAction,
        );
        if (!mounted || !_ownsRoute) return;
        if (outcome == TransitOutcome.unavailable) {
          _retryMessage();
        }
        if (outcome == TransitOutcome.skipped) {
          if (adaptive != null) {
            await adaptive.recordSkipped(ids[at], hasAttempt: true);
            if (!mounted || !_ownsRoute) return;
            final pick = adaptive.pickNext(
              stars: _stars(),
              nextIndex: _next(ids, _stars()),
            );
            _running = false;
            await _openAtPick(steps, pick);
          }
          break;
        }
        if (replay ||
            outcome != TransitOutcome.passed ||
            !_ownStars().containsKey(ids[at])) {
          if (adaptive != null && outcome == TransitOutcome.passed) {
            await adaptive.recordOutcome(ids[at], passed: true, self: true);
          } else if (adaptive != null &&
              (outcome == TransitOutcome.failed ||
                  outcome == TransitOutcome.left)) {
            await adaptive.recordOutcome(ids[at], passed: false, self: false);
          }
          break;
        }
        if (adaptive != null) {
          await adaptive.recordOutcome(ids[at], passed: true, self: true);
        }
        overrideStep = null;
        final next = _next(ids, _stars());
        if (next < 0) break;
        at =
            progress.adaptiveNextIndex ??
            adaptive?.pickNext(stars: _stars(), nextIndex: next).index ??
            next;
      }
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.workout case final workout?) {
      return _workoutFallback ? workout.fallback : const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    return _buildTrail();
  }

  Widget _buildTrail() => FutureBuilder<List<AuthoredTrailStep>>(
    future: _loading,
    builder: (context, snapshot) {
      final steps = snapshot.data == null
          ? null
          : _schedule?.route ?? snapshot.data;
      final stars = _stars();
      final next = steps == null
          ? -1
          : _setupNext(steps.map((s) => s.id).toList(), stars);
      if (steps != null) {
        final setup = HubTrailSetup(
          title: widget.title,
          startKey: widget.startKey,
          last: steps.length,
          current: next < 0 ? null : next + 1,
          stars: {
            for (final (index, step) in steps.indexed)
              index + 1: ?stars[step.id],
          },
          busy: _running || _editing,
          onTrailSettings: _schedule == null || !_settingsCoverageComplete
              ? null
              : _editSchedule,
          skipAction: _adaptive == null || _running || _editing || next < 0
              ? null
              : () => _skipCurrent(steps, next),
          settings: widget.setupOptions,
          onStart: (number) => _open(steps, number - 1),
          previewAt: (number) => steps[number - 1].preview,
        );
        return _adaptive == null
            ? setup
            : AdaptiveTrailScope(controller: _adaptive!, child: setup);
      }
      return GameShell(
        title: widget.title,
        allowPause: false,
        levelMap: false,
        field: (_, _) => snapshot.hasError
            ? Center(
                child: TextButton(
                  onPressed: () => setState(() => _loading = _readMap()),
                  child: Text(L.t('retry')),
                ),
              )
            : const Center(child: CircularProgressIndicator()),
      );
    },
  );
}
