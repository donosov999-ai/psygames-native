import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../shell/l10n.dart';
import '../../shell/level_transition.dart';
import '../../shell/shared_state.dart';
import '../cake_sort/board.dart';
import '../cake_sort/screen.dart';
import '../goods_sort/screen.dart';
import '../sort_tubes/board.dart';
import '../sort_tubes/screen.dart';
import '../tower_london/screen.dart';

/// Local task adapter. Card registration and trail progress belong to the shell.
final class SortingTrailTask {
  const SortingTrailTask._(this.taskId, this.route, this.gameLevel);

  final String taskId;
  final String route;
  final int gameLevel;

  static Future<List<SortingTrailTask>> load() async {
    final raw = await rootBundle.loadString(
      'assets/levels/sorting-trail-candidate.json',
    );
    return decode(raw);
  }

  static List<SortingTrailTask> decode(String raw) {
    final data = jsonDecode(raw) as Map<String, dynamic>;
    if (data['version'] != 1) {
      throw const FormatException('Unknown sorting trail version');
    }
    final ids = <String>{};
    return List.unmodifiable([
      for (final entry in (data['steps'] as List).cast<Map<String, dynamic>>())
        _decodeEntry(entry, ids),
    ]);
  }

  static SortingTrailTask _decodeEntry(
    Map<String, dynamic> row,
    Set<String> ids,
  ) {
    final id = row['taskId'] as String;
    final route = row['route'] as String;
    final level = row['gameLevel'] as int;
    final params = row['params'] as Map<String, dynamic>;
    final expected = switch (route) {
      '/games/goods-sort' => const {'set': 'mix', 'layout': 'narrow'},
      '/games/water-sort' => const {'skin': 'water'},
      '/games/ball-sort' => const {'skin': 'balls'},
      '/games/cake-sort' => const {'skin': 'cake'},
      '/games/tower-london' => const {'rounds': 'stock'},
      _ => throw FormatException('Unsupported sorting trail route: $route'),
    };
    if (level < 1 ||
        id != '${route.substring('/games/'.length)}/$level' ||
        !ids.add(id) ||
        params.length != expected.length ||
        expected.entries.any((e) => params[e.key] != e.value)) {
      throw FormatException('Invalid sorting trail task: $id');
    }
    return SortingTrailTask._(id, route, level);
  }

  LadderTransit get transit =>
      LadderTransit(game: route, gameLevel: gameLevel, taskId: taskId);

  Widget buildGuest(SharedState state) => switch (route) {
    '/games/goods-sort' => GoodsSortScreen(state: state, fixedTrailBoard: true),
    '/games/water-sort' => SortTubesScreen(
      state: state,
      gameId: 'water_sort',
      title: L.t('waterSort'),
      skin: TubeSkin.water,
    ),
    '/games/ball-sort' => SortTubesScreen(
      state: state,
      gameId: 'ball_sort',
      title: L.t('ballSort'),
      skin: TubeSkin.balls,
    ),
    '/games/cake-sort' => CakeSortScreen(
      state: state,
      gameId: 'cake_sort',
      title: L.t('cakeSort'),
      skin: CakeSkin.cake,
    ),
    '/games/tower-london' => TowerLondonScreen(state: state),
    _ => throw StateError('Unsupported sorting trail route: $route'),
  };
}
