import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/sudoku/levels.dart';
import 'package:psygames_flutter/games/sudoku/resume.dart';
import 'package:psygames_flutter/games/sudoku/screen.dart';
import 'package:psygames_flutter/games/sudoku/symbols.dart';
import 'package:psygames_flutter/games/sudoku/trail_plan.dart';
import 'package:psygames_flutter/games/sudoku/trail_profile.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/profile_schedule_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:psygames_flutter/shell/trail/adaptive_trail_controller.dart';
/// Отзыв 28.12.2026 (2.75.19): после «Пропустить» победа откатывала на старый уровень,
/// а начатая там партия затиралась при следующем входе.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const key = 'psygames_resume_sudoku___shared__';
  late SharedState state;

  setUpAll(() async {
    await L.load('ru');
    await WordokuWords.load();
  });

  Future<void> boot(WidgetTester tester, Map<String, Object> prefs, {
    bool useTrail = false,
    Future<void> Function(SharedState)? prepare,
  }) async {
    SharedPreferences.setMockInitialValues({'language': 'ru', ...prefs});
    await tester.runAsync(() async {
      state = await SharedState.open();
      await prepare?.call(state);
      await tester.pumpWidget(MaterialApp(home: SudokuScreen(state: state, useAuthoredTrail: useTrail)));
      for (var i = 0; i < 80; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        if (find.byKey(const Key('cell_0_0')).evaluate().isNotEmpty ||
            find.byKey(const Key('ladderstep-card')).evaluate().isNotEmpty) {
          break;
        }
      }
    });
    await tester.pump();
  }

  /// Вход в ту же общую память (настройки уже лежат в `state`).
  Future<void> reboot(WidgetTester tester, {bool useTrail = false}) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(home: SudokuScreen(state: state, useAuthoredTrail: useTrail)));
      for (var i = 0; i < 80; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        if (find.byKey(const Key('cell_0_0')).evaluate().isNotEmpty) break;
      }
    });
    await tester.pump();
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.tap(f, warnIfMissed: false);
    await tester.pump();
  }

  Map<String, Object?> stored() => ((jsonDecode(state.get(key)!) as Map)['state'] as Map).cast<String, Object?>();

  const classic = SudokuTrailPlan.standaloneClassic;

  /// Личный уровень 92, но «Пропустить» уже увело на 95: так было у автора отзыва 28.12.2026.
  Future<void> openQueued(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await boot(tester, {
      'psygames_sudoku_level___shared__': '92',
      'psygames_sudoku_stars___shared__': jsonEncode({for (var n = 1; n < 92; n++) '$n': 3}),
    }, useTrail: true, prepare: (s) async {
      await TrailProfileScheduleStore(s, hub: '/games/sudoku')
          .save('nzt48', TrailProfileScheduleState(selectedGames: [classic]));
      final trail = (await openSudokuTrail(s, await SudokuLevels.load()))!;
      final ids = [
        for (var p = 1; p <= trail.levels.lastStep; p++)
          SudokuTrailStep.fromJson(trail.levels.transitRow(p)!).taskId,
      ];
      await s.set(AdaptiveTrailController.storageKey('nzt48', 'sudoku-authored'), jsonEncode({
        'events': [
          {'task_id': ids[91], 'kind': 'skipped'},
          {'task_id': ids[94], 'kind': 'shown'},
        ],
        'queue': [...ids.skip(94), ids[91]],
        'deferred': <String>[],
        'round': 2,
      }));
    });
    expect(stored()['level'], 95);
  }

  Future<void> put(WidgetTester tester, int r, int c, int d) async {
    await tap(tester, find.byKey(Key('cell_${r}_$c')));
    await tap(tester, find.byKey(Key('digit$d')));
  }

  Future<void> settle(WidgetTester tester) => tester.runAsync(() async {
        for (var i = 0; i < 40; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          await Future<void>.delayed(const Duration(milliseconds: 15));
        }
      });

  /// Верный ход, уход, холодный вход: тот же уровень, та же доска, цифра на месте.
  Future<void> survivesRestart(WidgetTester tester, int level) async {
    final before = sudokuFromSnapshot(stored())!;
    expect(before.level, level);
    final r = before.grid.indexWhere((row) => row.contains(0));
    final c = before.grid[r].indexOf(0);
    await put(tester, r, c, before.solution[r][c]);
    await leave(tester);
    await reboot(tester, useTrail: true);
    final after = sudokuFromSnapshot(stored())!;
    expect(after.level, level);
    expect(after.puzzle, before.puzzle);
    expect(after.grid[r][c], before.solution[r][c]);
    await leave(tester);
    await tester.pump(const Duration(seconds: 10));
  }

  testWidgets('выход посреди уровня из личной очереди сохраняет партию', (tester) async {
    await openQueued(tester);
    await survivesRestart(tester, 95);
  });

  testWidgets('победа ведёт дальше по личной очереди, а не на пропущенный уровень', (tester) async {
    await openQueued(tester);
    final s = sudokuFromSnapshot(stored())!;
    for (var r = 0; r < s.n; r++) {
      for (var c = 0; c < s.n; c++) {
        if (s.grid[r][c] == 0) await put(tester, r, c, s.solution[r][c]);
      }
    }
    await settle(tester);
    expect(jsonDecode(state.get('psygames_sudoku_stars___shared__')!), containsPair('95', 3));
    await tester.tap(find.byKey(const Key('next')).first, warnIfMissed: false);
    await settle(tester);
    await survivesRestart(tester, 96);
  });

  /// Отзыв 02.01.2027 (2.75.20): пройден 96-й уровень, и сам собой открылся второй. Круг очереди
  /// кончался на 96-м, а первым в следующем стоял уровень 2: на нём когда-то нажали «Пропустить».
  for (final (saved, why) in [(92, 'личный уровень отстал от очереди'), (96, 'личный уровень тот же')]) {
    testWidgets('после победы на 96-м открывается 97-й, а не пропущенный второй: $why', (tester) async {
      tester.view.physicalSize = const Size(1200, 2600);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await boot(tester, {
        'psygames_sudoku_level___shared__': '$saved',
        'psygames_sudoku_stars___shared__': jsonEncode({'1': 3, for (var n = 40; n < 96; n++) '$n': 3}),
      }, useTrail: true, prepare: (s) async {
        await TrailProfileScheduleStore(s, hub: '/games/sudoku')
            .save('nzt48', TrailProfileScheduleState(selectedGames: [classic]));
        final trail = (await openSudokuTrail(s, await SudokuLevels.load()))!;
        final ids = [
          for (var p = 1; p <= trail.levels.lastStep; p++)
            SudokuTrailStep.fromJson(trail.levels.transitRow(p)!).taskId,
        ];
        await s.set(AdaptiveTrailController.storageKey('nzt48', 'sudoku-authored'), jsonEncode({
          'events': [
            {'task_id': ids[0], 'kind': 'passed', 'outcome': 'self', 'has_attempt': true},
            {'task_id': ids[1], 'kind': 'skipped'},
            {'task_id': ids[95], 'kind': 'shown'},
          ],
          'queue': [ids[95]],
          'deferred': [ids[1], ...ids.skip(96)],
          'round': 2,
        }));
      });
      expect(stored()['level'], 96);
      final s = sudokuFromSnapshot(stored())!;
      for (var r = 0; r < s.n; r++) {
        for (var c = 0; c < s.n; c++) {
          if (s.grid[r][c] == 0) await put(tester, r, c, s.solution[r][c]);
        }
      }
      await settle(tester);
      expect(jsonDecode(state.get('psygames_sudoku_stars___shared__')!), containsPair('96', 3));
      // После 96-го — босс: либо приглашение в другую игру, либо короткий бой на время.
      final later = find.byKey(const Key('ladderboss-later')), next = find.byKey(const Key('next'));
      for (var i = 0; i < 8 && next.evaluate().isEmpty; i++) {
        if (later.evaluate().isNotEmpty) await tester.tap(later);
        await settle(tester);
      }
      await tester.tap(find.byKey(const Key('next')).first, warnIfMissed: false);
      await settle(tester);
      expect(stored()['level'], 97);
      await leave(tester);
      await tester.pump(const Duration(seconds: 10));
    });
  }

  /// Телефон с 2.75.19, 29.12.2026: личный уровень 92, за ранние ступени звёзд нет (пройдены до
  /// их появления), был пропуск, очередь кончилась. Карта открывалась на уровне 1.
  ///
  /// Отзыв 30.12.2026 (2.75.20): пока тропа откатывала назад, человек прошёл уровень 1 и нажал
  /// «Пропустить» на уровне 2. Пропуск пройденного уровня принимался за дыру, и карта открывалась
  /// на уровне 2.
  for (final (firstStar, skippedLow) in [(1, false), (2, false), (40, false), (92, true)]) {
    testWidgets('после пропуска тропа не возвращает на первый уровень, звёзды с $firstStar'
        '${skippedLow ? ', пропущен и пройденный уровень 2' : ''}', (tester) async {
      tester.view.physicalSize = const Size(1200, 2600);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({
        'language': 'ru',
        'psygames_sudoku_level___shared__': '92',
        'psygames_sudoku_stars___shared__': jsonEncode({
          for (var n = firstStar; n < 92; n++) '$n': 3,
          if (skippedLow) '1': 3,
        }),
      });
      final queueKey = AdaptiveTrailController.storageKey('nzt48', 'sudoku-authored');
      late List<String> ids;
      Future<void> open() async {
        await tester.runAsync(() async {
          await tester.pumpWidget(MaterialApp(
            key: UniqueKey(),
            home: SudokuScreen(state: state, useAuthoredTrail: true, showLevelSetup: true),
          ));
          for (var i = 0; i < 80; i++) {
            await tester.pump(const Duration(milliseconds: 50));
            await Future<void>.delayed(const Duration(milliseconds: 20));
            if (find.byType(LevelSetupTrail).evaluate().isNotEmpty) break;
          }
        });
        await tester.pump();
      }
      int shown() => tester.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).current;
      await tester.runAsync(() async {
        state = await SharedState.open();
        await TrailProfileScheduleStore(state, hub: '/games/sudoku')
            .save('nzt48', TrailProfileScheduleState(selectedGames: [classic]));
        final trail = (await openSudokuTrail(state, await SudokuLevels.load()))!;
        ids = [
          for (var p = 1; p <= trail.levels.lastStep; p++)
            SudokuTrailStep.fromJson(trail.levels.transitRow(p)!).taskId,
        ];
        // Очередь, уже испорченная прежней версией: первый уровень впереди.
        await state.set(queueKey, jsonEncode({
          'events': [
            {'task_id': ids[93], 'kind': 'skipped'},
            {'task_id': ids[0], 'kind': 'shown'},
            if (skippedLow) ...[
              {'task_id': ids[0], 'kind': 'passed', 'outcome': 'self', 'has_attempt': true},
              {'task_id': ids[1], 'kind': 'skipped'},
            ],
          ],
          'queue': firstStar == 1 || skippedLow ? <String>[] : [ids[0], ...ids.skip(91)],
          'deferred': skippedLow ? ids.skip(1).toList() : <String>[],
          'round': 2,
        }));
      });
      await open();
      expect(shown(), 92);
      await tester.runAsync(() async {
        await tester.tap(find.text(L.t('start')).first, warnIfMissed: false);
        for (var i = 0; i < 40; i++) {
          await tester.pump(const Duration(milliseconds: 60));
          await Future<void>.delayed(const Duration(milliseconds: 15));
        }
      });
      final before = sudokuFromSnapshot(stored())!;
      expect(before.level, 92);
      await leave(tester);
      await open();
      expect(shown(), 92);
      expect(sudokuFromSnapshot(stored())!.puzzle, before.puzzle);
      await leave(tester);
      await tester.pump(const Duration(seconds: 10));
    });
  }
}
