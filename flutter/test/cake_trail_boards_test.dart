import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/cake_sort/model.dart';
import 'package:psygames_flutter/games/sorting_hub/trail_credit.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/progress.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Личная лестница «Тортов» с 18-го уровня переснята (24.12.2026), а шаги тропы закреплены.
Map<String, dynamic> read(String file) =>
    jsonDecode(File('assets/levels/$file').readAsStringSync()) as Map<String, dynamic>;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('до 17-го уровня доски лестницы и тропы одни, с 18-го у лестницы очередь длиннее', () {
    final own = read('cake_sort.json')['levels'] as List;
    final trail = read('cake_sort_trail.json')['levels'] as List;
    expect((own.length, trail.length), (120, 120));
    for (var i = 0; i < 120; i++) {
      if (i < 17) {
        expect(jsonEncode(own[i]), jsonEncode(trail[i]), reason: 'L${i + 1}');
      } else {
        expect((own[i]['queue'] as List).length, greaterThan((trail[i]['queue'] as List).length), reason: 'L${i + 1}');
      }
    }
  });

  test('записанные решения тропы разбирают доски тропы', () {
    final set = CakeLevelSet.fromJsonString(jsonEncode(read('cake_sort_trail.json')));
    final moves = read('cake_solutions_trail.json')['moves'] as Map;
    for (final level in set.levels) {
      final flat = (moves['${level.level}'] as List).cast<int>();
      var b = level.freshBoard();
      for (var i = 0; i < flat.length; i += 3) {
        b = moveType(b, flat[i], flat[i + 1], flat[i + 2])!;
      }
      expect(b.isCleared, isTrue, reason: 'L${level.level}');
    }
  });

  test('победа на шаге тропы идёт в лестницу только там, где доска та же', () async {
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    final service = await sortingCreditService(state);
    for (final level in [17, 18]) {
      final id = 'cake-sort/$level';
      final guest = service.guest(sortingCreditHub, id)!;
      await guest.record(ConfirmedTrailVictory(
        profile: state.activeProfile, origin: TrailVictoryOrigin.trail,
        stars: 2, source: guest.task.source, taskId: id,
      ));
      expect(service.stars(sortingCreditHub, state.activeProfile)[id], 2, reason: 'шаг свои звёзды помнит');
    }
    expect(await SharedLevelStore(state, profile: state.activeProfile).readStars('cake_sort'), {17: 2});
  });
}
