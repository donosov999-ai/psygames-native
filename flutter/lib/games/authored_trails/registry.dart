import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../shell/authored_hub_trail.dart';
import '../../shell/hub_screen.dart' show HubCard;
import '../../shell/l10n.dart';
import '../../shell/level_transition.dart';
import '../../shell/shared_state.dart';
import '../chess_blind/screen.dart';
import '../chess_trail/source.dart';
import '../counting_trail/guest.dart' as count_guest;
import '../counting_trail/plan.dart' as count_plan;
import '../find_move/screen.dart';
import '../knights_queens/ladder.dart' show KqMode;
import '../knights_queens/screen.dart';
import '../scholars_mate/screen.dart';
import '../search_trail/guest.dart' as search_guest;
import '../search_trail/plan.dart' as search_plan;
import '../solitaire_chess/screen.dart';
import '../sorting_hub/trail_task.dart';

/// Keep the four candidates out of store builds until their per-game
/// checkpoints and real-device verification are complete.
const hubTrailsPreview = bool.fromEnvironment('PSYGAMES_HUB_TRAILS_PREVIEW');

enum HubTrailKind {
  counting('/games/counting-trail', 'counting_hub_trail', 'authoredCountingTrail'),
  search('/games/search-trail', 'search_hub_trail', 'authoredSearchTrail'),
  chess('/games/chess-trail', 'chess_hub_trail', 'authoredChessTrail'),
  sorting('/games/sorting-trail', 'sorting_hub_trail', 'authoredSortingTrail');

  const HubTrailKind(this.route, this.host, this.titleKey);
  final String route, host, titleKey;

  HubCard? get previewCard => hubTrailsPreview ? HubCard(
    route: route, icon: 'apps', nameKey: titleKey, descKey: 'levelMap',
    type: null, levelKey: host,
  ) : null;

  Widget screen(SharedState state) => AuthoredHubTrail(
    state: state, host: host, title: switch (this) {
      counting => L.t('authoredCountingTrail'),
      search => L.t('authoredSearchTrail'),
      chess => L.t('authoredChessTrail'),
      sorting => L.t('authoredSortingTrail'),
    }, load: load,
  );

  Future<List<AuthoredTrailStep>> load() async => switch (this) {
    counting => [
      for (final step in count_plan.readTrail(await _text(count_plan.trailAsset)))
        AuthoredTrailStep(step.taskId, _label(step.route),
            (context, state, host) => count_guest.playStep(context, state, host, step)),
    ],
    search => [
      for (final step in search_plan.readTrail(await _text(search_plan.trailAsset)))
        AuthoredTrailStep(step.taskId, _label(step.route),
            (context, state, host) => search_guest.playStep(context, state, host, step)),
    ],
    sorting => [
      for (final task in SortingTrailTask.decode(await _text('assets/levels/sorting-trail-candidate.json')))
        AuthoredTrailStep(task.taskId, _label(task.route),
            (context, state, host) => LevelTransition.play(
              context, state: state, host: host, step: task.transit, buildGuest: task.buildGuest,
            )),
    ],
    chess => await _chess(),
  };
}

Future<String> _text(String asset) async {
  final bytes = await rootBundle.load(asset);
  return utf8.decode(bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes));
}

String _label(String route) => switch (route) {
  '/games/counter' => L.t('counter'),
  '/games/pattern' => L.t('pattern'),
  '/games/math-slider' => L.t('mathSlider'),
  '/games/visual-search' => L.t('visualSearch'),
  '/games/find-differences' => L.t('findDiff'),
  '/games/set-game' => L.t('setGame'),
  '/games/goods-sort' => L.t('goodsSort'),
  '/games/water-sort' => L.t('waterSort'),
  '/games/ball-sort' => L.t('ballSort'),
  '/games/cake-sort' => L.t('cakeSort'),
  '/games/tower-london' => L.t('towerLondon'),
  '/games/scholars-mate' => L.t('scholarsMate'),
  '/games/find-move' => L.t('findMove'),
  '/games/knights-queens' => L.t('knightsQueens'),
  '/games/solitaire-chess' => L.t('solitaireChess'),
  '/games/chess-blind' => L.t('chessBlind'),
  _ => throw FormatException('Unknown trail destination: $route'),
};

Future<List<AuthoredTrailStep>> _chess() async {
  const asset = 'lib/games/chess_trail/chess-trail.candidate.json';
  final map = jsonDecode(await _text(asset)) as Map<String, Object?>;
  if (map['version'] != 1) throw const FormatException('Unknown chess trail version');
  return (map['steps'] as List).cast<Map<String, Object?>>().map((row) {
    final id = row['taskId'] as String;
    final route = row['route'] as String;
    final params = row['params'] as Map<String, Object?>;
    final mode = params['mode'] as String;
    final track = ChessTrailTrack.values.firstWhere((t) => t.route == route && t.mode == mode);
    final level = params['level'] as int;
    final seed = params['seed'] as int;
    final intro = params['intro'] == true;
    final guest = switch (track) {
      ChessTrailTrack.mate => (SharedState s) => ScholarsMateScreen(state: s, seed: seed),
      ChessTrailTrack.find => (SharedState s) => FindMoveScreen(state: s, seed: seed),
      ChessTrailTrack.queens => (SharedState s) => KnightsQueensScreen(state: s, seed: seed),
      ChessTrailTrack.tour => (SharedState s) => KnightsQueensScreen(state: s, seed: seed, initialMode: KqMode.tour),
      ChessTrailTrack.solitaire => (SharedState s) => SolitaireChessScreen(state: s, seed: seed),
      ChessTrailTrack.memory => (SharedState s) => ChessBlindScreen(state: s, random: Random(seed)),
    };
    return AuthoredTrailStep(
      id, _label(route),
      (context, state, host) => LevelTransition.play(
        context, state: state, host: host,
        step: LadderTransit(game: intro ? '$route?chessAuthoredStarter=1' : route,
            gameLevel: level, taskId: id),
        buildGuest: guest,
      ),
    );
  }).toList(growable: false);
}
