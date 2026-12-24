import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/sudoku/levels.dart';
import 'package:psygames_flutter/games/sudoku/trail_plan.dart';
import 'package:psygames_flutter/games/sudoku/trail_profile.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/profile_schedule_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Список Дениса 24.12.2026: в тропе «Судоку» по умолчанию судочные игры и
/// «Кошки»; остальное включается шестерёнкой.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const profile = 'nzt48';
  const samurai = '/games/sudoku-samurai';
  const fractal = '/games/sudoku-fractal';
  late SudokuLevels legacy;
  setUpAll(() async {
    await L.load('ru');
    legacy = await SudokuLevels.load();
  });

  Future<SharedState> stateAt(int level, [List<SudokuTrailStep>? order]) async {
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': profile,
      if (level > 1) SharedState.levelKey('sudoku', profile): '$level',
    });
    final state = await SharedState.open();
    if (order != null) {
      await state.set(
        sudokuTrailOrderKey(profile),
        jsonEncode([for (final step in order) step.toJson()]),
      );
    }
    return state;
  }

  Future<List<SudokuTrailStep>> saved(SharedState state) async {
    final trail = (await openSudokuTrail(state, legacy))!;
    await trail.remember(state);
    return [
      for (final row in jsonDecode(state.get(sudokuTrailOrderKey(profile))!) as List)
        SudokuTrailStep.fromJson((row as Map).cast<String, Object?>()),
    ];
  }

  String game(SudokuTrailStep step) => step.route == SudokuTrailPlan.sudoku
      ? SudokuTrailPlan.standaloneClassic
      : step.route;

  test('новому игроку — ровно десять игр, без «Самурая» и «Фрактала»', () async {
    final state = await stateAt(1);
    final route = await saved(state);
    expect(route.map(game).toSet(), SudokuTrailPlan.defaultGames);
    expect(SudokuTrailPlan.defaultGames, hasLength(10));
    expect(route, hasLength(442));
    final trail = (await openSudokuTrail(state, legacy))!;
    // Выключенное остаётся в списке шестерёнки, иначе его не вернуть.
    expect(trail.roster!.routes, containsAll({...SudokuTrailPlan.defaultGames, samurai, fractal}));
  });

  test('кто уже идёт: пройденное и текущее на местах, меняется только впереди', () async {
    final old = (await loadSudokuTrailPlan()).steps;
    const reached = 200; // «Нежить» — игра, которой в новом списке нет
    expect(SudokuTrailPlan.defaultGames, isNot(contains(game(old[reached - 1]))));
    final route = await saved(await stateAt(reached, old));
    expect(
      route.take(reached).map((s) => s.identity),
      old.take(reached).map((s) => s.identity),
    );
    expect(
      route.skip(reached).map(game).toSet().difference(SudokuTrailPlan.defaultGames),
      isEmpty,
    );
    expect(route.map((s) => s.identity).toSet(), hasLength(route.length));
  });

  test('босс не зовёт в выключенную игру, а во включённую — зовёт', () async {
    Set<Object?> invites(List<SudokuTrailStep> route) => {
      for (final step in route) step.boss['bossGame'],
    }..remove(null);
    final authored = (await loadSudokuTrailPlan()).steps;
    expect(invites(authored), containsAll([samurai, fractal, '$fractal-deep']));
    final state = await stateAt(1);
    final route = await saved(state);
    expect(invites(route), isEmpty);
    // Сами ступени-боссы не пропадают.
    Set<Object> bosses(List<SudokuTrailStep> steps) => {
      for (final step in steps)
        if (step.boss['boss'] == true && SudokuTrailPlan.defaultGames.contains(game(step)))
          step.identity,
    };
    expect(bosses(route), bosses(authored));
    await TrailProfileScheduleStore(state, hub: '/games/sudoku').save(
      profile,
      TrailProfileScheduleState(selectedGames: {...SudokuTrailPlan.defaultGames, samurai}),
    );
    expect(invites(await saved(state)), {samurai});
  });

  test('свой выбор в шестерёнке главнее списка по умолчанию', () async {
    final state = await stateAt(1);
    await TrailProfileScheduleStore(state, hub: '/games/sudoku').save(
      profile,
      TrailProfileScheduleState(selectedGames: [samurai, fractal]),
    );
    final route = await saved(state);
    expect(route.skip(90).map(game).toSet(), {samurai, fractal});
  });
}
