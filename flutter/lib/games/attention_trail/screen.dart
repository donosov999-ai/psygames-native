import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../hub_families.dart';
import '../../shell/hub_trail_setup.dart';
import '../../shell/l10n.dart';
import '../../shell/level_ladder.dart';
import '../../shell/level_transition.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../../shell/trail_checkpoint.dart';
import '../../shell/trail/adaptive_trail_controller.dart';
import '../../shell/trail/hub_playlist.dart';
import '../../shell/trail/hub_roster.dart';
import '../../shell/trail/profile_schedule_controller.dart';
import '../../shell/trail/profile_schedule_store.dart';
import '../../shell/trail/settings_sheet.dart';
import '../../shell/trail_step_preview.dart';
import '../stroop/screen.dart' show StroopSetupPreview;
import 'inventory.dart';
import 'plan.dart';

String attentionTrailOrderKey(String profile) =>
    SharedState.gamePreferenceKey('attention_trail_order');

/// The host is separate from all personal mode ladders.
class AttentionTrailScreen extends StatefulWidget {
  const AttentionTrailScreen({super.key, required this.state, this.plan});
  final SharedState state;

  /// An explicitly supplied authored plan keeps its exact order. The standard
  /// hub route loads its full catalogue and allows per-profile scheduling.
  final AttentionPlan? plan;
  @override
  State<AttentionTrailScreen> createState() => _AttentionTrailScreenState();
}

class _AttentionTrailScreenState extends State<AttentionTrailScreen> {
  LevelLadder? _ladder;
  List<AttentionStep>? _order;
  String? _saved;
  String? _profile;
  Object? _error;
  bool _busy = false;
  bool _editing = false;
  bool _settingsCoverageComplete = false;
  bool _advanceCompletedTail = false;
  bool _completedLegacyTail = false;
  Map<int, int> _stars = const {};
  TrailProfileScheduleController<AttentionStep>? _schedule;
  AdaptiveTrailController? _adaptive;

  static const _host = 'attention_trail';
  bool get _ownsRoute =>
      mounted &&
      widget.state.activeProfile == _profile &&
      ModalRoute.of(context)?.isCurrent != false;

  Future<LevelLadder> _loadLadder(String profile, int length) async {
    final ladder = LevelLadder(
      gameId: _host,
      store: SharedLevelStore(widget.state, profile: profile),
      maxLevel: length + 1,
      lastLevel: length,
    );
    await ladder.load();
    return ladder;
  }

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    try {
      final state = widget.state;
      final profile = state.activeProfile;
      final plan =
          widget.plan ??
          AttentionPlan.decode(
            await rootBundle.loadString(AttentionPlan.asset),
          );
      var ladder = await _loadLadder(profile, plan.steps.length);
      final raw = state.get(attentionTrailOrderKey(profile));
      final previous = raw == null
          ? plan.steps
          : [
              for (final row in jsonDecode(raw) as List)
                AttentionStep.fromJson((row as Map).cast<String, dynamic>()),
            ];
      final reached = ladder.best > ladder.level ? ladder.best : ladder.level;
      final legacyOrder = plan.orderForProfile(previous, reached);
      final stars = await ladder.stars();
      final schedule = widget.plan != null
          ? null
          : await _loadSchedule(
              plan,
              profile,
              legacyReached: raw != null || reached > 1 || stars.isNotEmpty
                  ? previous.take(reached).map((step) => step.key).toList()
                  : const [],
            );
      var order = schedule?.route ?? legacyOrder;
      final adaptive = schedule == null
          ? null
          : AdaptiveTrailController(
              state: state,
              profile: profile,
              hub: _host,
              taskIds: order.map((step) => step.key).toList(),
              gameOf: (id) =>
                  schedule.catalog
                      .where((step) => step.key == id)
                      .map(schedule.gameOf)
                      .firstOrNull ??
                  'unavailable-trail-task',
              enabledGames: () => schedule.enabledGames,
              enabledTask: schedule.isEnabledTask,
              // Как в «Судоку»: пройденное ниже личного уровня очередь не предлагает.
              earnedSteps: () => ladder.best - 1,
            );
      await adaptive?.load();
      _stars = stars;
      _adaptive = adaptive;
      await schedule?.reconcileReached();
      order = schedule?.route ?? legacyOrder;
      adaptive?.useTaskIds(order.map((step) => step.key).toList());
      if (order.length != plan.steps.length) {
        ladder = await _loadLadder(profile, order.length);
      }
      final atFinishedTail = raw != null &&
          ladder.level == previous.length &&
          (stars[ladder.level] ?? 0) > 0;
      final advanceCompletedTail = atFinishedTail && previous.length < order.length;
      final completedLegacyTail = atFinishedTail && previous.length == order.length;
      if (!mounted || state.activeProfile != profile) return;
      setState(() {
        _ladder = ladder;
        _order = order;
        _saved = raw;
        _profile = profile;
        _schedule = schedule;
        _adaptive = adaptive;
        _advanceCompletedTail = advanceCompletedTail;
        _completedLegacyTail = completedLegacyTail;
        _stars = stars;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<TrailProfileScheduleController<AttentionStep>?> _loadSchedule(
    AttentionPlan plan,
    String profile, {
    required List<String> legacyReached,
  }) async {
    final roster = await HubTrailRoster.forHub(
      state: widget.state,
      hubRoute: '/games/attention-conflict',
      trailRoute: '/games/attention-trail',
      suiteIds: attentionHubModeSuites,
    );
    String route(AttentionStep step) => roster.gameOf(step.route) != null
        ? step.route
        : Uri.parse(step.route).path;
    final catalog = [
      ...plan.steps,
      for (final step in await HubPlaylist.stepsFor(roster, [
        for (final step in plan.steps)
          (game: route(step), route: step.route, level: step.level),
      ]))
        AttentionStep(step.route, step.level),
    ];
    final playable = roster.forPlayable(
      catalog,
      idOf: (step) => step.key,
      routeOf: route,
      labelOf: (step) => roster.labelOf(route(step)) ?? route(step),
    );
    _settingsCoverageComplete = playable.complete;
    return TrailProfileScheduleController(
      store: TrailProfileScheduleStore(widget.state, hub: _host),
      profile: profile,
      catalog: catalog,
      idOf: (step) => step.key,
      gameOf: playable.gameOf,
      games: playable.games,
      modes: playable.modes,
      modeOf: playable.modeOf,
      defaultGames: playable.defaultGames,
      preferredFirst: roster.gameOf('/games/stroop'),
      legacyReached: () => legacyReached,
      positionalProgress: true,
      keepDisabledTask: (step, index) => (_stars[index + 1] ?? 0) > 0 ||
          _hasAttempt(step, profile) ||
          (_adaptive?.hasOpenedTask(step.key) ?? false),
    );
  }

  bool _hasAttempt(AttentionStep step, String profile) =>
      TrailCheckpoint.forTask(widget.state, profile: profile, host: _host,
        id: step.key).read() != null;

  /// Первая ступень не раньше [from], которую ещё надо пройти. Взятые по личной очереди впереди
  /// пропущенной перешагиваем; [replay] — ступень выбрана очередью, её звезда ни при чём.
  int? _nextEnabled(List<AttentionStep> order, int from, {bool replay = false}) {
    final schedule = _schedule;
    final profile = _profile;
    final stars = replay || schedule == null ? const <int, int>{} : _savedStars();
    for (var position = from; position >= 1 && position <= order.length; position++) {
      final step = order[position - 1];
      final attempt = profile != null && _hasAttempt(step, profile);
      if (attempt ||
          ((schedule == null || schedule.isEnabledTask(step.key)) && (stars[position] ?? 0) == 0)) {
        return position;
      }
    }
    return null;
  }

  Future<void> _editSchedule() async {
    final schedule = _schedule;
    final profile = _profile;
    if (schedule == null ||
        profile == null ||
        _busy ||
        _editing ||
        !_ownsRoute) {
      return;
    }
    setState(() => _editing = true);
    try {
      final choices = await showTrailSettings(
        context,
        games: schedule.games,
        defaultGames: schedule.defaultGames,
        modes: schedule.modes,
        families: familiesOf('/games/attention-conflict'),
        current: schedule.saved,
        defaultLevelsPerGame: schedule.defaultLevelsPerGame,
      );
      if (choices == null || !_ownsRoute) return;
      _stars = await _ladder!.stars();
      if (!_ownsRoute || !await schedule.apply(choices)) {
        return;
      }
      final order = schedule.route;
      _adaptive?.useTaskIds(order.map((step) => step.key).toList());
      await _adaptive?.resetRound();
      final ladder = await _loadLadder(profile, order.length);
      if (!_ownsRoute) return;
      final oldTail = _order!.length;
      if (_completedLegacyTail && order.length > oldTail) {
        _advanceCompletedTail = true;
        _completedLegacyTail = false;
      }
      setState(() {
        _order = order;
        _ladder = ladder;
      });
    } on StateError {
      if (mounted && _ownsRoute) {
        ScaffoldMessenger.maybeOf(context)
            ?.showSnackBar(SnackBar(content: Text(L.t('retry'))));
      }
    } finally {
      if (mounted) setState(() => _editing = false);
    }
  }

  /// Звёзды из памяти, а не из [_stars]: тот снимок обновляется лишь по возвращении на карту,
  /// и «Пропустить» посреди серии не видел её побед: тропа начиналась с первого уровня
  /// (проверка после отзыва 02.01.2027).
  Map<int, int> _savedStars() => decodeLevelStars(
    widget.state.get('${SharedState.prefix}${_host}_stars_${SharedState.progressProfile(widget.state.activeProfile)}'),
  );

  Map<String, int> _queueStars(List<AttentionStep> order) => {
    for (final entry in _savedStars().entries)
      if (entry.key <= order.length) order[entry.key - 1].key: entry.value,
  };

  Future<void> _skipCurrent() async {
    final ladder = _ladder;
    final order = _order;
    final adaptive = _adaptive;
    if (ladder == null ||
        order == null ||
        adaptive == null ||
        _busy ||
        _editing ||
        _completedLegacyTail ||
        !_ownsRoute) {
      return;
    }
    final current = _nextEnabled(order, ladder.level + (_advanceCompletedTail ? 1 : 0));
    if (current == null) return;
    setState(() => _busy = true);
    try {
      await adaptive.recordSkipped(order[current - 1].key);
      if (!_ownsRoute) return;
      final stars = _queueStars(order);
      final pick = adaptive.pickNext(stars: stars, nextIndex: current - 1);
      _busy = false;
      await _play(queuedPosition: pick.index + 1);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _play({int? queuedPosition}) async {
    final ladder = _ladder;
    final order = _order;
    final profile = _profile;
    if (_busy ||
        _editing ||
        ladder == null ||
        order == null ||
        profile == null ||
        (_completedLegacyTail && queuedPosition == null) ||
        ladder.level > order.length ||
        widget.state.activeProfile != profile) {
      return;
    }
    setState(() => _busy = true);
    try {
      var active = ladder;
      if (queuedPosition != null) {
        active = await _loadLadder(profile, order.length);
        active.restoreAttemptLevel(queuedPosition);
      }
      final key = attentionTrailOrderKey(profile);
      if (widget.state.get(key) != _saved) {
        setState(() => _error = StateError('Trail changed'));
        return;
      }
      final saved = jsonEncode([for (final step in order) step.toJson()]);
      await widget.state.set(key, saved);
      if (!mounted || widget.state.activeProfile != profile) return;
      _saved = saved;
      if (_advanceCompletedTail && queuedPosition == null) {
        final store = SharedLevelStore(widget.state, profile: profile);
        final next = ladder.level + 1;
        await store.writeInt('$_host.level', next);
        await store.writeInt('$_host.best', next);
        await ladder.load();
        if (!mounted || widget.state.activeProfile != profile) return;
        _advanceCompletedTail = false;
      }
      while (mounted &&
          widget.state.activeProfile == profile &&
          ModalRoute.of(context)?.isCurrent != false &&
          active.level <= order.length) {
        final played = _nextEnabled(order, active.level, replay: queuedPosition != null);
        if (played == null) break;
        if (played != active.level) {
          if (queuedPosition == null) {
            await active.setLevel(played);
          } else {
            active.restoreAttemptLevel(played);
          }
          if (!_ownsRoute) break;
        }
        final step = order[played - 1];
        if (_schedule case final schedule?) {
          if (!await schedule.reach(order, played - 1) || !_ownsRoute) break;
        }
        if (!mounted) break;
        await _adaptive?.recordShown(step.key);
        if (!mounted) return;
        final outcome = await LevelTransition.play(
          context,
          state: widget.state,
          host: active,
          step: LadderTransit(
            game: step.route,
            gameLevel: step.level,
            taskId: step.key,
          ),
          skipAction: _adaptive == null ? null : () {},
        );
        if (outcome == TransitOutcome.skipped && _adaptive != null) {
          await _adaptive!.recordSkipped(step.key, hasAttempt: true);
          if (!_ownsRoute) return;
          final stars = _queueStars(order);
          final pick = _adaptive!.pickNext(stars: stars, nextIndex: played - 1);
          _busy = false;
          await _play(queuedPosition: pick.index + 1);
          return;
        }
        if (outcome == TransitOutcome.passed) {
          await _adaptive?.recordOutcome(step.key, passed: true, self: true);
        }
        if (queuedPosition != null &&
            outcome == TransitOutcome.passed &&
            _adaptive != null) {
          final adaptive = _adaptive!;
          final stars = _queueStars(order);
          if (stars.length < order.length) {
            final pick = adaptive.pickNext(stars: stars, nextIndex: played);
            _busy = false;
            await _play(queuedPosition: pick.index + 1);
          }
          return;
        }
        if (outcome != TransitOutcome.passed || active.level != played + 1) {
          break;
        }
      }
      final stars = await ladder.stars();
      if (mounted && widget.state.activeProfile == profile) {
        setState(() => _stars = stars);
      }
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ladder = _ladder;
    final order = _order;
    if (_error != null) {
      return Scaffold(body: Center(child: Text(L.t('sliderError'))));
    }
    if (ladder == null || order == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final current = _completedLegacyTail
        ? null
        : _nextEnabled(order, ladder.level + (_advanceCompletedTail ? 1 : 0));
    return HubTrailSetup(
      title: L.t('attentionConflict'),
      startKey: const Key('attention-trail-start'),
      last: order.length,
      current: current,
      stars: _stars,
      allowReplay: false,
      busy: _busy || _editing,
      onTrailSettings: _schedule == null || !_settingsCoverageComplete
          ? null
          : _editSchedule,
      skipAction: _adaptive == null || current == null ? null : _skipCurrent,
      onStart: (_) => _play(),
      previewAt: (number) {
        final step = order[number - 1];
        return TrailStepPreview(
          taskId: step.key,
          route: step.route,
          example: Uri.parse(step.route).path == '/games/stroop'
              ? const StroopSetupPreview()
              : null,
        );
      },
    );
  }
}
