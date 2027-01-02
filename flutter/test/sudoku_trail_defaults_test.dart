import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/sudoku/levels.dart';
import 'package:psygames_flutter/games/sudoku/roads.dart';
import 'package:psygames_flutter/games/sudoku/trail_plan.dart';
import 'package:psygames_flutter/games/sudoku/trail_profile.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/adaptive_trail_controller.dart';
import 'package:psygames_flutter/shell/trail/default_settings.dart';
import 'package:psygames_flutter/shell/trail/profile_schedule_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Список Дениса 24.12.2026: в тропе «Судоку» по умолчанию судочные игры и
/// «Кошки»; остальное включается шестерёнкой.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const profile = 'nzt48';
  const samurai = '/games/sudoku-samurai';
  const fractal = '/games/sudoku-fractal';
  final enabled = TrailDefaultSettings.of('/games/sudoku').enabledGames!;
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
    expect(route.map(game).toSet(), enabled);
    expect(enabled, hasLength(10));
    expect(route, hasLength(442));
    final trail = (await openSudokuTrail(state, legacy))!;
    // Выключенное остаётся в списке шестерёнки, иначе его не вернуть.
    expect(trail.roster.routes, containsAll({...enabled, samurai, fractal}));
  });

  test('кто уже идёт: пройденное и текущее на местах, меняется только впереди', () async {
    final old = (await loadSudokuTrailPlan()).steps;
    const reached = 200; // «Нежить» — игра, которой в новом списке нет
    expect(enabled, isNot(contains(game(old[reached - 1]))));
    final route = await saved(await stateAt(reached, old));
    expect(
      route.take(reached).map((s) => s.identity),
      old.take(reached).map((s) => s.identity),
    );
    expect(
      route.skip(reached).map(game).toSet().difference(enabled),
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
        if (step.boss['boss'] == true && enabled.contains(game(step)))
          step.identity,
    };
    expect(bosses(route), bosses(authored));
    await TrailProfileScheduleStore(state, hub: '/games/sudoku').save(
      profile,
      TrailProfileScheduleState(selectedGames: {...enabled, samurai}),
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

  test('сборщик не знает названий игр: берёт из плейлиста включённое в настройках', () async {
    // Общие файлы сборки — без единого адреса игры.
    for (final file in ['generator', 'profile_schedule', 'profile_schedule_controller']) {
      final code = File('lib/shell/trail/$file.dart').readAsStringSync();
      expect(RegExp("'/games/[a-z]").hasMatch(code), isFalse, reason: file);
    }
    // Другие настройки — другая тропа, без правки сборщика.
    final plan = await loadSudokuTrailPlan();
    final order = plan.orderForProfile(
      previousOrder: plan.steps,
      reached: 1,
      initial: const TrailDefaultSettings(enabledGames: {'/games/cats'}),
    );
    expect(order.skip(SudokuTrailPlan.fixedThrough).map(game).toSet(), {'/games/cats'});
    // Тропа без своих начальных настроек берёт все игры, как раньше.
    expect(TrailDefaultSettings.of('/games/span').enabledGames, isNull);
  });

  group('отзыв 26.12.2026: выключенные игры не возвращаются', () {
    const classic = SudokuTrailPlan.standaloneClassic;

    // Тропа до 24.12: «Пропустить» увело на 542-ю («Судоку для малышей»), там победа.
    Future<(SharedState, List<SudokuTrailStep>)> farWin({bool choose = true}) async {
      final old = (await loadSudokuTrailPlan()).steps;
      expect(old.length, greaterThanOrEqualTo(542));
      final state = await stateAt(94, old);
      await SudokuRoadStore(state, SudokuRoad.normal, profile: profile).writeStars('sudoku', {92: 3, 93: 3, 542: 3});
      if (choose) {
        await TrailProfileScheduleStore(state, hub: '/games/sudoku').save(
          profile,
          TrailProfileScheduleState(selectedGames: [classic]),
        );
      }
      return (state, old);
    }

    test('включено только обычное судоку — дальше идёт только оно', () async {
      final (state, old) = await farWin();
      final route = await saved(state);
      expect(route.take(93).map((s) => s.identity), old.take(93).map((s) => s.identity));
      expect(route[541].identity, old[541].identity, reason: 'звёзды взятой ступени остаются на её номере');
      final own = [for (final s in old) if (s.route == SudokuTrailPlan.sudoku) s.level];
      final rest = own.where((n) => n > 92).toList();
      expect(rest, isNotEmpty);
      expect(
        route.skip(93).take(rest.length).map((s) => (s.route, s.level)),
        [for (final n in rest) (SudokuTrailPlan.sudoku, n)],
        reason: 'с 94-й подряд все оставшиеся свои доски, ни одной «Кошки»',
      );
      expect(route.map((s) => s.identity).toSet(), hasLength(route.length));
    });

    test('повторное открытие ничего не двигает', () async {
      final (state, _) = await farWin();
      final first = await saved(state);
      expect((await saved(state)).map((s) => s.identity), first.map((s) => s.identity));
    });

    test('включил игру обратно — её ступени снова в тропе', () async {
      final (state, _) = await farWin();
      await saved(state);
      await TrailProfileScheduleStore(state, hub: '/games/sudoku').save(
        profile,
        TrailProfileScheduleState(selectedGames: [classic, '/games/cats']),
      );
      final route = await saved(state);
      expect(route.where((s) => s.route == '/games/cats').length, greaterThan(100));
      expect(route.map((s) => s.identity).toSet(), hasLength(route.length));
    });

    test('«Пропустить» выбирает только из включённых', () async {
      final (state, _) = await farWin();
      final trail = (await openSudokuTrail(state, legacy))!;
      expect(trail.enabledGames, {classic});
      final ids = {
        for (var p = 1; p <= trail.levels.lastStep; p++)
          SudokuTrailStep.fromJson(trail.levels.transitRow(p)!).taskId:
              game(SudokuTrailStep.fromJson(trail.levels.transitRow(p)!)),
      };
      final queue = AdaptiveTrailController(
        state: state,
        profile: profile,
        hub: 'sudoku-authored',
        taskIds: ids.keys.toList(),
        earnedSteps: AdaptiveTrailController.starsOnly,
        gameOf: (id) => ids[id]!,
        enabledGames: () => trail.enabledGames,
      );
      await queue.load();
      final stars = {for (final id in ids.keys.take(93)) id: 3};
      for (var i = 0; i < 5; i++) {
        final pick = queue.pickNext(stars: stars, nextIndex: 93);
        final id = ids.keys.elementAt(pick.index);
        expect(ids[id], classic, reason: 'шаг $i: $id');
        await queue.recordSkipped(id);
      }
    });
  });
}
