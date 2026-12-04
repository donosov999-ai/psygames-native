import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/catalog.dart';
import 'package:psygames_flutter/shell/recent_plays.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Map<String, dynamic> asset(String name) =>
      jsonDecode(File('assets/$name.json').readAsStringSync())
          as Map<String, dynamic>;
  final catalog = Catalog.fromJson(asset('catalog'), asset('hubs'));
  late SharedState state;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    state = await SharedState.open();
  });

  Map<String, Object?> session(
    String type, {
    String? mode,
    String? profile,
    String timestamp = '2026-12-01T10:00:00Z',
    bool? passed,
    String? warmupId,
    Map<String, Object?> details = const {},
  }) => {
    'profile_id': profile ?? state.activeProfile,
    'game_type': type,
    'timestamp': timestamp,
    'time_seconds': 0,
    'passed': passed,
    'mode': ?mode,
    'warmup_id': ?warmupId,
    'details': details,
  };

  Future<void> put(List<Map<String, Object?>> rows) =>
      state.set('psygames_sessions', jsonEncode(rows));

  List<String> routes({int limit = 4}) => RecentPlays.read(
    state,
    catalog,
    limit: limit,
  ).latest.map((game) => game.route).toList();

  test('saved variants reopen their own modes, not the default game', () async {
    await put([
      session('sudoku', mode: 'level-12-thermo'),
      session('sudoku', mode: 'towers-4', passed: false),
      session('sudoku', mode: 'unequal-1'),
      session('sudoku', mode: 'junior-2'),
      session('sudoku', mode: 'killer-medium'),
      session('sudoku', mode: '6x6'),
      session('number_run', mode: 'levels'),
      session('number_run', mode: 'journey'),
      session('sum_mixed'),
      session('spatial_lab', mode: 'sixteen'),
      session('anagrams', mode: 'square'),
      session('anagrams_square'),
      session('puzzles', mode: 'Light Up'),
      session('puzzles', mode: 'unknown-variant'),
    ]);

    expect(routes(limit: 20), [
      '/games/puzzles?mode=Light%20Up',
      '/games/anagrams?mode=square',
      '/games/spatial-lab?mode=sixteen',
      '/games/counter?mode=mixed',
      '/games/number-run?runMode=free',
      '/games/number-run',
      '/games/sudoku?mode=free',
      '/games/sudoku?mode=killer',
      '/games/sudoku?mode=junior',
      '/games/sudoku?mode=unequal',
      '/games/sudoku?mode=towers',
      '/games/sudoku',
    ]);
  });

  test('only actual attempts in the active profile; newest first', () async {
    await state.set(
      'psygames_play_affinity_v1_${state.activeProfile}',
      '[["/games/math-slider",1796130000000]]',
    );
    await put([
      for (final flag in [
        'lesson',
        'solver_used',
        'answers_revealed',
        'skipped',
        'user_skip',
        'abandoned',
      ])
        session('math_slider', timestamp: '2026-12-02', details: {flag: true}),
      session('sudoku', timestamp: 'bad-date'),
      session('puzzles', mode: 'Bridges', warmupId: 'actual-workout-attempt'),
      session('math_sprint', timestamp: '2026-11-30', passed: false),
      session('corsi', profile: 'chess', timestamp: '2026-12-02'),
      session('dot_unknown_game', timestamp: '2026-12-02'),
      session('math_sprint', timestamp: '2026-11-29'),
      session('picture_pairs', timestamp: '2026-11-28'),
      session('sudoku', timestamp: '2026-11-27'),
      session('schulte_table', timestamp: '2026-11-26'),
    ]);

    expect(routes(), [
      '/games/puzzles?mode=Bridges',
      '/games/math-sprint',
      '/games/picture-pairs',
      '/games/sudoku',
    ]);
    expect(
      RecentPlays.read(state, catalog).favourite?.route,
      '/games/math-sprint',
    );
    expect(
      RecentPlays.read(state, catalog).mostPlayed.map((game) => game.route),
      [
        '/games/math-sprint',
        '/games/puzzles?mode=Bridges',
        '/games/picture-pairs',
        '/games/sudoku',
      ],
    );
    await state.set('psygames_active_profile', 'chess');
    expect(routes(), ['/games/corsi']);
  });
}
