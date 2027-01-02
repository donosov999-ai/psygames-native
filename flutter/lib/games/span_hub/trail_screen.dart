import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../hub_families.dart';
import '../../shell/game_shell.dart';
import '../../shell/hub_trail_setup.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_transition.dart';
import '../../shell/resume_store.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail/adaptive_trail_controller.dart';
import '../../shell/trail/hub_playlist.dart';
import '../../shell/trail/hub_roster.dart';
import '../../shell/trail/profile_schedule_controller.dart';
import '../../shell/trail/profile_schedule_store.dart';
import '../../shell/trail/settings_sheet.dart';
import '../../shell/trail_step_preview.dart';
import '../memory_matrix/screen.dart' show MatrixSetupPreview;
import '../picture_pairs/model.dart' show pairsResumeVersion;
import 'trail_checkpoint.dart';
import 'trail_credit.dart';
import 'trail_map.g.dart';
import 'trail_sources.dart';

final spanTrailSteps = spanTrailStepsFrom(spanTrailSources());

/// Match one checkbox per catalogue game, not per layout, delivery or seed.
String spanTrailRosterRoute(SpanTrailStep step) {
  final path = Uri.parse(step.route).path;
  return path == '/games/quick-count' ? '/games/corsi' : path;
}

/// Адрес режима без служебной пометки тропы.
String _playRoute(String route) {
  final uri = Uri.parse(route);
  final query = {...uri.queryParameters}..remove('spanTrail');
  return query.isEmpty
      ? uri.path
      : uri.replace(queryParameters: query).toString();
}

class _SpanLevelStore extends SharedLevelStore implements TrailJourneyStore {
  _SpanLevelStore(super.state, {required super.profile, required this.next});
  final int? Function(int from) next;

  @override
  int? nextJourneyPosition(int playedLevel) => next(playedLevel + 1);
}

class SpanTrailScreen extends StatefulWidget {
  const SpanTrailScreen({super.key, required this.state});
  final SharedState state;

  @override
  State<SpanTrailScreen> createState() => _SpanTrailScreenState();
}

class _SpanTrailScreenState extends State<SpanTrailScreen> {
  late final _profile = widget.state.activeProfile;
  late LevelLadder _ladder;
  late final _store = _SpanLevelStore(
    widget.state,
    profile: _profile,
    next: _nextPlayable,
  );
  TrailProfileScheduleController<SpanTrailStep>? _schedule;
  AdaptiveTrailController? _adaptive;
  List<SpanTrailStep> get _steps => _schedule?.route ?? spanTrailSteps;

  LevelLadder _makeLadder() => LevelLadder(
    gameId: 'span_grid_trail',
    store: _store,
    maxLevel: _steps.length + 1,
    lastLevel: _steps.length,
  );
  Map<int, int> _stars = const {};
  bool _ready = false;
  bool _opening = false;
  bool _editing = false;
  bool _settingsCoverageComplete = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final roster = await HubTrailRoster.forHub(
      state: widget.state,
      hubRoute: '/games/span',
      trailRoute: '/games/span-trail',
      suiteIds: const {'suite_positions'},
    );
    final added = await HubPlaylist.stepsFor(roster, [
      for (final step in spanTrailSteps)
        (
          game: spanTrailRosterRoute(step),
          route: _playRoute(step.route),
          level: step.level,
        ),
    ]);
    final addedRoutes = {for (final step in added) step.id: step.game};
    final catalog = [
      ...spanTrailSteps,
      for (final step in added)
        SpanTrailStep(
          step.id,
          '${step.route}${step.route.contains('?') ? '&' : '?'}spanTrail=1',
          step.level,
          step.label,
          null,
        ),
    ];
    String rosterRoute(SpanTrailStep step) =>
        addedRoutes[step.id] ?? spanTrailRosterRoute(step);
    final playable = roster.forPlayable(
      catalog,
      idOf: (step) => step.id,
      routeOf: rosterRoute,
      labelOf: (step) => step.name,
    );
    _settingsCoverageComplete = playable.complete;
    if (catalog.isNotEmpty) {
      _schedule = TrailProfileScheduleController(
        store: TrailProfileScheduleStore(widget.state, hub: spanCreditHub),
        profile: _profile,
        catalog: catalog,
        idOf: (step) => step.id,
        gameOf: playable.gameOf,
        games: playable.games,
        modes: playable.modes,
        modeOf: playable.modeOf,
        defaultGames: playable.defaultGames,
        positionalProgress: true,
        keepDisabledTask: (step, index) => (_stars[index + 1] ?? 0) > 0 ||
            spanCreditedTrailStars(widget.state, _profile).containsKey(step.id) ||
            _hasAttempt(step.id) ||
            (_adaptive?.hasOpenedTask(step.id) ?? false),
        legacyReached: () {
          int saved(String key) =>
              int.tryParse(
                widget.state.get(
                      '${SharedState.prefix}${spanCreditHub}_${key}_${SharedState.progressProfile(_profile)}',
                    ) ??
                    '',
              ) ??
              0;
          final stars = decodeLevelStars(
            widget.state.get(
              '${SharedState.prefix}${spanCreditHub}_stars_${SharedState.progressProfile(_profile)}',
            ),
          );
          final last = [
            saved('level'),
            saved('best'),
            ...stars.keys,
            for (final (index, step) in spanTrailSteps.indexed)
              if (_hasAttempt(step.id)) index + 1,
          ].reduce(math.max);
          return spanTrailMap.take(last.clamp(0, spanTrailMap.length)).toList();
        },
      );
      final schedule = _schedule!;
      final route = schedule.route;
      _adaptive = AdaptiveTrailController(
        state: widget.state,
        profile: _profile,
        hub: spanCreditHub,
        taskIds: route.map((step) => step.id).toList(),
        gameOf: playable.gameOfId,
        enabledGames: () => schedule.enabledGames,
        enabledTask: schedule.isEnabledTask,
        // Как в «Судоку»: пройденное ниже личного уровня очередь не предлагает.
        earnedSteps: () => _ladder.best - 1,
      );
      await _adaptive!.load();
      _stars = await _store.readStars(spanCreditHub);
      await schedule.reconcileReached();
      _adaptive!.useTaskIds(schedule.route.map((step) => step.id).toList());
    }
    _ladder = _makeLadder();
    await _ladder.load();
    try {
      await recoverSpanTrailCredits(widget.state, _profile);
    } catch (error) {
      debugPrint(
        '[SpanTrail] Could not recover source credit: ${error.runtimeType}',
      );
    }
    final stars = await _readStars();
    if (!mounted) return;
    setState(() {
      _stars = stars;
      _ready = true;
    });
  }

  bool _hasAttempt(String id) =>
      SpanTrailCheckpoint.has(widget.state, _profile, id) ||
      (id.startsWith('picture-pairs/') &&
          ResumeStore(
                widget.state,
                spanPairsResumeId(id),
                pairsResumeVersion,
                profile: _profile,
              ).peek() !=
              null);

  bool _canContinue(SpanTrailStep step) {
    final schedule = _schedule;
    return schedule == null ||
        schedule.isEnabledTask(step.id) ||
        _hasAttempt(step.id);
  }

  int? _nextPlayable(int from) {
    final steps = _steps;
    // Взятое по личной очереди впереди пропущенной ступени перешагиваем.
    final passed = _queueStars();
    for (var at = from - 1; at < steps.length; at++) {
      final id = steps[at].id;
      if (_canContinue(steps[at]) &&
          (!passed.containsKey(id) || _hasAttempt(id))) {
        return at + 1;
      }
    }
    return null;
  }

  int get _next => _nextPlayable(_ladder.level) ?? _steps.length + 1;

  Future<Map<int, int>> _readStars() async {
    final saved = Map<int, int>.of(await _ladder.stars());
    final credit = spanCreditedTrailStars(widget.state, _profile);
    for (final (index, step) in _steps.indexed) {
      final stars = credit[step.id] ?? 0;
      if (stars > (saved[index + 1] ?? 0)) saved[index + 1] = stars;
    }
    return saved;
  }

  /// Пройденное для личной очереди. Зачёт задания сдают только «Парные картинки», у остальных
  /// игр победа видна лишь по звезде уровня: по одному зачёту «Пропустить» возвращало тропу
  /// к первым уровням (проверка после отзыва 02.01.2027).
  Map<String, int> _queueStars() {
    final saved = _savedStars(), credited = spanCreditedTrailStars(widget.state, _profile);
    return {
      for (final (index, step) in _steps.indexed)
        step.id: ?(credited[step.id] ?? saved[index + 1]),
    };
  }

  Map<int, int> _savedStars() => decodeLevelStars(
    widget.state.get('${SharedState.prefix}${spanCreditHub}_stars_${SharedState.progressProfile(_profile)}'),
  );

  Future<void> _editSchedule() async {
    final schedule = _schedule;
    if (schedule == null ||
        _opening ||
        _editing ||
        widget.state.activeProfile != _profile) {
      return;
    }
    setState(() => _editing = true);
    try {
      final choice = await showTrailSettings(
        context,
        games: schedule.games,
        defaultGames: schedule.defaultGames,
        modes: schedule.modes,
        families: familiesOf('/games/span'),
        current: schedule.saved,
        defaultLevelsPerGame: schedule.defaultLevelsPerGame,
      );
      if (choice == null ||
          !mounted ||
          widget.state.activeProfile != _profile) {
        return;
      }
      if (await schedule.apply(choice) && mounted) {
        _adaptive?.useTaskIds(schedule.route.map((step) => step.id).toList());
        await _adaptive?.resetRound();
        _ladder = _makeLadder();
        await _ladder.load();
        final stars = await _readStars();
        if (mounted) setState(() => _stars = stars);
      }
    } on StateError {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(L.t('retry'))));
      }
    } finally {
      if (mounted) setState(() => _editing = false);
    }
  }

  Future<void> _skipCurrent() async {
    final adaptive = _adaptive;
    final next = _next;
    if (adaptive == null ||
        next > _steps.length ||
        _opening ||
        _editing ||
        widget.state.activeProfile != _profile) {
      return;
    }
    setState(() => _opening = true);
    try {
      await adaptive.recordSkipped(_steps[next - 1].id);
      if (!mounted || widget.state.activeProfile != _profile) return;
      final pick = adaptive.pickNext(
        stars: _queueStars(),
        nextIndex: next - 1,
      );
      _opening = false;
      await _open(pick.index + 1, allowQueued: true);
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  Future<void> _open(int position, {bool allowQueued = false}) async {
    if (_opening || _editing || widget.state.activeProfile != _profile) return;
    if (position < 1 || position > _steps.length) return;
    if (!_canContinue(_steps[position - 1]) && (_stars[position] ?? 0) == 0) {
      return;
    }
    setState(() => _opening = true);
    var ladder = _ladder;
    try {
      if (allowQueued) {
        ladder = _makeLadder();
        await ladder.load();
        ladder.restoreAttemptLevel(position);
      }
      final replay = !allowQueued && position < ladder.level;
      if (_schedule case final schedule?) {
        if (!await schedule.reach(_steps, position - 1) ||
            !mounted ||
            widget.state.activeProfile != _profile) {
          return;
        }
      }
      if (!allowQueued) {
        if (position > ladder.level && position == _next) {
          await ladder.setLevel(position);
        } else {
          ladder.selectForSetup(position);
        }
      }
      var played = position;
      while (mounted &&
          widget.state.activeProfile == _profile &&
          ModalRoute.of(context)?.isCurrent != false &&
          played <= _steps.length) {
        if (!mounted) return;
        final steps = _steps;
        final step = steps[played - 1];
        if (_schedule case final schedule?) {
          if (!await schedule.reach(steps, played - 1) ||
              !mounted ||
              widget.state.activeProfile != _profile) {
            return;
          }
        }
        await _adaptive?.recordShown(step.id);
        if (!mounted) return;
        final result = await LevelTransition.play(
          context,
          state: widget.state,
          host: ladder,
          step: LadderTransit(
            game:
                '${step.route}&spanTrailTask=${Uri.encodeQueryComponent(step.id)}',
            gameLevel: step.level,
            taskId: step.id,
          ),
          credit: spanGuestCredit(widget.state, step.id),
          skipAction: _adaptive == null ? null : () {},
        );
        if (!mounted || widget.state.activeProfile != _profile) return;
        if (result == TransitOutcome.skipped && _adaptive != null) {
          await _adaptive!.recordSkipped(step.id, hasAttempt: true);
          final pick = _adaptive!.pickNext(
            stars: _queueStars(),
            nextIndex: played - 1,
          );
          _opening = false;
          await _open(pick.index + 1, allowQueued: true);
          return;
        }
        if (result == TransitOutcome.passed) {
          await _adaptive?.recordOutcome(step.id, passed: true, self: true);
        }
        if (allowQueued &&
            result == TransitOutcome.passed &&
            _adaptive != null) {
          final adaptive = _adaptive!;
          final next = _next;
          if (next <= _steps.length) {
            final pick = adaptive.pickNext(
              stars: _queueStars(),
              nextIndex: next - 1,
            );
            _opening = false;
            await _open(pick.index + 1, allowQueued: true);
          }
          return;
        }
        if (!mounted) return;
        if (result == TransitOutcome.unavailable) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(L.t('retry'))));
        }
        if (!replay &&
            (result == TransitOutcome.passed ||
                result == TransitOutcome.passedAndPaused) &&
            _ladder.level == played + 1 &&
            _next <= _steps.length) {
          if (_schedule case final schedule?) {
            // A player can close the journey animation after winning. The
            // newly reached task still belongs to this route and screen.
            if (!await schedule.reach(_steps, _next - 1) ||
                !mounted ||
                widget.state.activeProfile != _profile) {
              return;
            }
          }
        }
        if (replay ||
            result != TransitOutcome.passed ||
            _ladder.level != played + 1) {
          break;
        }
        played = _next;
        if (played <= _steps.length && played > _ladder.level) {
          await _ladder.setLevel(played);
        }
      }
      final stars = await _readStars();
      if (mounted) setState(() => _stars = stars);
    } on StateError {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(L.t('retry'))));
      }
    } finally {
      _ladder.activateForCurrentScreen();
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = L.t('spanGroup');
    if (!_ready) {
      return GameShell(
        title: title,
        allowPause: false,
        field: (_, _) => const Center(child: CircularProgressIndicator()),
      );
    }
    final next = _next;
    return HubTrailSetup(
      title: title,
      startKey: const Key('span-trail-start'),
      last: _steps.length,
      current: next <= _steps.length ? next : null,
      stars: _stars,
      busy: _opening || _editing,
      onTrailSettings: _schedule == null || !_settingsCoverageComplete
          ? null
          : _editSchedule,
      skipAction: _adaptive == null || next > _steps.length
          ? null
          : _skipCurrent,
      canReplayAt: (step) => step <= _ladder.best,
      onStart: _open,
      previewAt: (number) {
        final step = _steps[number - 1];
        final route = Uri.parse(step.route);
        return TrailStepPreview(
          taskId: step.id,
          route: step.route,
          example: route.path == '/games/memory-matrix'
              ? MatrixSetupPreview.trail(
                  level: step.level,
                  mode: route.queryParameters['mode'] ?? 'static',
                  size: int.tryParse(route.queryParameters['size'] ?? '') ?? 3,
                )
              : null,
        );
      },
    );
  }
}
