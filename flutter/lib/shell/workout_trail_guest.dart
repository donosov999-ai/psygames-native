import 'package:flutter/material.dart';

import '../games/attention_trail/inventory.dart' show attentionHubModeSuites;
import '../games/authored_trails/existing_cards.dart';
import '../games/span_hub/trail_credit.dart' show spanCreditHub;
import '../games/span_hub/trail_screen.dart' show spanTrailGroups;
import '../games/spatial_hub/groups.dart' show spatialModeGroups;
import '../games/spatial_hub/trail_progress.dart' show spatialTrailSettingsHost;
import '../games/authored_trails/registry.dart';
import 'hub_screen.dart';
import 'level_transition.dart';
import 'shared_state.dart';
import 'trail/default_settings.dart';
import 'trail/hub_roster.dart';
import 'trail/profile_schedule_store.dart';

const workoutTrailLevels = bool.fromEnvironment(
  'PSYGAMES_WORKOUT_TRAIL_LEVELS',
);

/// Resolves an automatic workout slot against the player's current trail.
class WorkoutTrailGuest extends StatefulWidget {
  const WorkoutTrailGuest({
    super.key,
    required this.state,
    required this.route,
    required this.fallback,
    required this.finish,
    this.selectionOnly = false,
  });

  final SharedState state;
  final String route;
  final Widget Function() fallback;
  final Future<void> Function(TransitOutcome) finish;
  final bool selectionOnly;

  @override
  State<WorkoutTrailGuest> createState() => _WorkoutTrailGuestState();
}

typedef _WorkoutCandidate = ({HubTrailKind? kind, String route, bool allowed});

class _WorkoutTrailGuestState extends State<WorkoutTrailGuest> {
  late final _profile = widget.state.activeProfile;
  late final _trail = _findTrail().onError((Object error, StackTrace stack) {
    debugPrint('Workout trail eligibility failed: ${error.runtimeType}');
    return (kind: null, route: widget.route, allowed: false);
  });

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final candidate = await _trail;
      if (mounted &&
          widget.state.activeProfile == _profile &&
          candidate?.allowed == false) {
        await widget.finish(TransitOutcome.skipped);
      }
    });
  }

  Future<_WorkoutCandidate?> _findTrail() async {
    final catalog = await HubCardRoster.loadCatalog();
    final incoming = Uri.parse(widget.route);
    final mode = incoming.queryParameters['mode'];
    final path = incoming.path;
    final address = mode == null
        ? path
        : '$path?mode=${Uri.encodeComponent(mode)}';

    // The classic game is a dedicated selectable source in the Sudoku trail.
    // Its normal game URL has no mode or carries "classic".
    final sudokuRoute =
        path == '/games/sudoku' && (mode == null || mode == 'classic')
        ? classicalSudokuCard.route
        : address;
    final sudokuCards = HubCardRoster(
      widget.state,
      '/games/sudoku-hub',
    ).resolve(catalog, additional: const [classicalSudokuCard]).cards;
    if (sudokuCards.any((card) => card.route == sudokuRoute)) {
      final defaults = TrailDefaultSettings.of(sudokuTrailCard.route);
      final saved = TrailProfileScheduleStore(
        widget.state,
        hub: sudokuTrailCard.route,
      ).read(_profile);
      final enabled =
          saved?.selectedGames ??
          defaults.enabledGames ??
          sudokuCards.map((card) => card.route).toSet();
      return (
        kind: null,
        route: sudokuRoute,
        allowed:
            defaults.allows(sudokuRoute, enabled) &&
            !(saved?.offModes.contains(sudokuRoute) ?? false),
      );
    }

    for (final kind in HubTrailKind.values) {
      if (kind == HubTrailKind.unified ||
          kind == HubTrailKind.puzzles ||
          kind == HubTrailKind.relaxation ||
          kind == HubTrailKind.languages) {
        continue;
      }
      final trail = kind.build(widget.state);
      final composition = trail.composition!;
      final cards = HubCardRoster(
        widget.state,
        composition.hubRoute,
      ).resolve(catalog).cards;
      final card =
          cards.where((card) => card.route == address).firstOrNull ??
          cards.where((card) => card.route == path).firstOrNull;
      if (card == null) continue;
      final roster = await HubTrailRoster.forHub(
        state: widget.state,
        hubRoute: composition.hubRoute,
        trailRoute: composition.trailRoute,
        modeGroups: composition.modeGroups,
        displayGroups: composition.displayGroups,
      );
      final game = roster.gameOf(card.route);
      final saved = TrailProfileScheduleStore(
        widget.state,
        hub: trail.host,
      ).read(_profile);
      final selected =
          saved?.selectedGames ??
          roster.defaultGames.difference(composition.nonDefaultGames);
      return (
        kind: kind,
        route: card.route,
        allowed:
            game != null &&
            selected.contains(game) &&
            !(saved?.offModes.contains(card.route) ?? false),
      );
    }
    // These trails have their own task runners. Reuse their actual settings
    // groups here, then keep the ordinary workout launch for an enabled game.
    final nested = (catalog['nestedGameOwners'] as Map?)?[path] as String?;
    for (final (hub, trail, host, suites, modeGroups) in [
      (
        '/games/span',
        spanTrailCard.route,
        spanCreditHub,
        {'suite_positions'},
        <HubModeGroup>[],
      ),
      (
        '/games/spatial-hub',
        spatialTrailCard.route,
        spatialTrailSettingsHost,
        <String>{},
        spatialModeGroups,
      ),
      (
        '/games/attention-conflict',
        attentionTrailCard.route,
        'attention_trail',
        attentionHubModeSuites,
        <HubModeGroup>[],
      ),
    ]) {
      final roster = await HubTrailRoster.forHub(
        state: widget.state,
        hubRoute: hub,
        trailRoute: trail,
        suiteIds: suites,
        displayGroups: host == spanCreditHub ? spanTrailGroups() : const {},
        modeGroups: modeGroups,
      );
      final game =
          roster.gameOf(address) ??
          (nested == null ? null : roster.gameOf(nested)) ??
          roster.gameOf(path);
      if (game == null) continue;
      final saved = TrailProfileScheduleStore(
        widget.state,
        hub: host,
      ).read(_profile);
      return (
        kind: null,
        route: address,
        allowed:
            (saved?.selectedGames ?? roster.defaultGames).contains(game) &&
            !(saved?.offModes.contains(address) ?? false),
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _trail,
    builder: (context, snapshot) {
      final candidate = snapshot.data;
      if (snapshot.connectionState != ConnectionState.done ||
          candidate?.allowed == false) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      final kind = candidate?.kind;
      if (widget.selectionOnly || kind == null) return widget.fallback();
      return kind.build(
        widget.state,
        workout: (
          route: candidate!.route,
          fallback: widget.fallback(),
          finish: widget.finish,
        ),
      );
    },
  );
}
