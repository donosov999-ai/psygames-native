import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/cats/ladder.dart';
import 'package:psygames_flutter/games/cats/screen.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/games/sudoku/levels.dart';
import 'package:psygames_flutter/games/sudoku/resume.dart';
import 'package:psygames_flutter/games/sudoku/roads.dart';
import 'package:psygames_flutter/games/sudoku/screen.dart';
import 'package:psygames_flutter/games/sudoku/symbols.dart';
import 'package:psygames_flutter/games/sudoku/trail_credit.dart';
import 'package:psygames_flutter/games/sudoku/trail_plan.dart';
import 'package:psygames_flutter/games/sudoku/trail_profile.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/profile_schedule_store.dart';
import 'package:psygames_flutter/shell/trail/progress.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 🔴 НЕЗАКОНЧЕННАЯ ПАРТИЯ ЛЕСТНИЦЫ «СУДОКУ» ПЕРЕЖИВАЕТ УХОД — СНИМОК В ФОРМАТЕ ВЕБА.
///
/// Сверка «веб против натива» 138f7818, задача b5df5096 п.3 (строка 114). Пробы: цифра, пометка
/// и цвет → уход → вход — всё на месте, отмена работает; поля снимка = поля `SudokuResume` из
/// исходника веба; геометрия КАЖДОЙ вариантной ступени переживает перевод в форму веба и обратно;
/// проигрыш стирает снимок; чужая дорога не поднимает партию.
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

  int digitAt(WidgetTester tester, int r, int c) {
    final text = find.descendant(of: find.byKey(Key('cell_${r}_$c')), matching: find.byType(Text));
    if (text.evaluate().isEmpty) return 0;
    return int.tryParse(tester.widget<Text>(text.first).data ?? '') ?? 0;
  }

  ({int r, int c}) firstEmpty(WidgetTester tester, int n, {({int r, int c})? skip}) {
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        if (skip != null && skip.r == r && skip.c == c) continue;
        if (digitAt(tester, r, c) == 0) return (r: r, c: c);
      }
    }
    fail('пустой клетки нет');
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.tap(f, warnIfMissed: false);
    await tester.pump();
  }

  Map<String, Object?> stored() => ((jsonDecode(state.get(key)!) as Map)['state'] as Map).cast<String, Object?>();

  testWidgets('the new trail resumes the old board and pencil mark at level 157', (tester) async {
    const levelKey = 'psygames_sudoku_level___shared__';
    const starsKey = 'psygames_sudoku_stars___shared__';
    await boot(tester, {levelKey: '157', starsKey: '{"156":2}'});
    // Animal clues render as symbols, not as digit Text widgets.
    final grid = sudokuFromSnapshot(stored())!.grid;
    final r = grid.indexWhere((row) => row.contains(0));
    final c = grid[r].indexOf(0);
    await tap(tester, find.byKey(Key('cell_${r}_$c')));
    await tap(tester, find.byKey(const Key('pencil')));
    await tap(tester, find.byKey(const Key('digit3')));
    await leave(tester);
    final existing = sudokuFromSnapshot(stored())!;
    expect(existing.marks[r][c], isNot(0));
    await reboot(tester, useTrail: true);
    expect(find.byKey(Key('marks_${r}_$c')), findsOneWidget);
    expect(state.get(sudokuTrailOrderKey('nzt48')), isNotNull);
    expect(state.get(levelKey), '157');
    expect(state.get(starsKey), '{"156":2}');
    await leave(tester);
    final resumed = sudokuFromSnapshot(stored())!;
    expect(resumed.puzzle, existing.puzzle);
    expect(resumed.grid, existing.grid);
    expect(resumed.marks, existing.marks);
  });

  testWidgets('the trail hands off its first guest and animates the saved Sudoku unlock', (tester) async {
    final oldEffects = LevelResult.effects;
    LevelResult.effects = true;
    addTearDown(() => LevelResult.effects = oldEffects);
    final plan = SudokuTrailPlan.decode(File(SudokuTrailPlan.asset).readAsStringSync());
    final position = 1 + plan.steps.indexWhere((step) =>
        step.route == '/games/cats' && step.track == SudokuTrailTrack.intro);
    expect(position, greaterThan(SudokuTrailPlan.fixedThrough));
    final source = plan.steps[position - 1];
    expect(source.route, '/games/cats');
    final previous = LevelTransition.resolve;
    addTearDown(() => LevelTransition.resolve = previous);
    LevelTransition.resolve = (route) => route == source.route
        ? (state) => CatsScreen(state: state)
        : null;
    final order = jsonEncode(plan.steps.map((step) => step.toJson()).toList());
    await boot(tester, {
      sudokuTrailOrderKey('nzt48'): order,
      'psygames_sudoku_level___shared__': '$position',
      'psygames_cats_level___shared__': '5',
    }, useTrail: true);
    expect(find.byKey(const Key('ladderstep-card')), findsOneWidget);
    await tester.tap(find.byKey(const Key('ladderstep-go')));
    await tester.pumpAndSettle();
    final board = dealCatsSizeLevel(source.level, 0)!.puzzle.board;
    expect(find.byType(CatsScreen), findsOneWidget);
    expect(find.byKey(Key('cell_${board.n}_0')), findsNothing);
    for (var row = 0; row < board.n; row++) {
      await tester.longPress(find.byKey(Key('cell_${row}_${board.solution[row]}')));
      await tester.pump();
    }
    const journey = Key('level-advance-trail');
    await tester.pump(LevelTransition.closeDelay);
    for (var i = 0; i < 15 && find.byKey(journey).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(find.byKey(journey), findsOneWidget);
    expect(state.get('psygames_sudoku_level___shared__'), '${position + 1}');
    expect(state.get('psygames_cats_level___shared__'), '5');
    for (var i = 0; i < 100 && find.byKey(journey).evaluate().isNotEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.pumpAndSettle();
    expect(find.byKey(journey), findsNothing);
    expect(find.byType(SudokuScreen), findsOneWidget);
  });

  testWidgets(
      '🔴 журнал тропы впереди лестницы: одно «Начать» сразу открывает ступень журнала',
      (tester) async {
    // Отзыв 21.12.2026: победа на ступени уже записана в журнал зачёта тропы, а лестница
    // ещё стоит на ней. Старое поведение молча переставляло лестницу и оставляло ту же
    // карточку — «Кошки» не открывались без второго нажатия, видимой ошибки не было.
    final plan = SudokuTrailPlan.decode(File(SudokuTrailPlan.asset).readAsStringSync());
    var position = 0;
    for (var i = 0; i + 1 < plan.steps.length; i++) {
      if (i + 1 > SudokuTrailPlan.fixedThrough &&
          plan.steps[i].route == '/games/cats' &&
          plan.steps[i + 1].route == '/games/cats') {
        position = i + 1;
        break;
      }
    }
    expect(position, greaterThan(SudokuTrailPlan.fixedThrough),
        reason: 'нужны две подряд ступени «Кошек» за закреплённым началом тропы');
    final credited = plan.steps[position - 1];
    final next = plan.steps[position];
    final ledgerKey = TrailCreditLedger.storageKey('nzt48', sudokuCreditHub);
    final previous = LevelTransition.resolve;
    addTearDown(() => LevelTransition.resolve = previous);
    String? openedLevel;
    LevelTransition.resolve = (route) => route == '/games/cats'
        ? (state) {
            openedLevel = GamePreset.params['lvl'];
            return CatsScreen(state: state);
          }
        : null;
    await boot(tester, {
      sudokuTrailOrderKey('nzt48'):
          jsonEncode(plan.steps.map((step) => step.toJson()).toList()),
      'psygames_sudoku_level___shared__': '$position',
      'psygames_cats_level___shared__': '5',
      ledgerKey: jsonEncode({
        'stars': {credited.taskId: 3},
        'delivered': <String, int>{},
        'pending': <String, Object>{},
      }),
    }, useTrail: true);
    expect(find.byKey(const Key('ladderstep-card')), findsOneWidget);
    await tester.tap(find.byKey(const Key('ladderstep-go')));
    await tester.pumpAndSettle();
    expect(find.byType(CatsScreen), findsOneWidget,
        reason: 'одно нажатие открывает ступень позиции журнала, а не оставляет карточку');
    expect(find.byType(CatsBoardView), findsOneWidget, reason: 'живая доска «Кошек»');
    expect(find.byKey(const Key('ladderstep-card')), findsNothing);
    expect(openedLevel, '${next.level}',
        reason: '«Кошки» открыты на уровне позиции журнала, а не той, что была');
    expect(state.get('psygames_sudoku_level___shared__'), '${position + 1}');
    await tester.pump(LevelTransition.closeDelay);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    GamePreset.clear();
  });

  for (final reopenAfterSkip in [false, true]) {
    testWidgets(
      'a real Cats skip opens Towers without credit (cold reopen=$reopenAfterSkip)',
      skip: reopenAfterSkip && !const bool.fromEnvironment('PSY_AUDIT_SUDOKU_COLD_SKIP'),
      (tester) async {
    final lib = File('build/tatham/${TathamEngine.libraryName}').absolute;
    if (!lib.existsSync()) {
      markTestSkipped('Compile the host Tatham engine first.');
      return;
    }
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const cats = '/games/cats';
    const towers = '/games/puzzles?mode=Towers';
    const profile = 'nzt48';
    final plan = SudokuTrailPlan.decode(File(SudokuTrailPlan.asset).readAsStringSync());
    final reached = plan.steps.indexWhere((step) => step.route == cats) + 1;
    expect(reached, greaterThan(SudokuTrailPlan.fixedThrough));
    final ledgerKey = TrailCreditLedger.storageKey(profile, sudokuCreditHub);
    final played = <(String, String, String)>[];
    final savedResolve = LevelTransition.resolve;
    addTearDown(() => LevelTransition.resolve = savedResolve);
    LevelTransition.resolve = (route) {
      debugPrint('CATS-TOWERS lookup $route');
      if (route != cats && route != towers) return null;
      return (state) {
        final launched = (route, GamePreset.str('lvl'), GamePreset.str('trailTask'));
        if (played.lastOrNull != launched) played.add(launched);
        return route == cats
            ? CatsScreen(state: state)
            : PuzzlesScreen(state: state, mode: 'Towers', libraryPath: lib.path);
      };
    };
    await boot(tester, {
      sudokuTrailOrderKey(profile): jsonEncode(plan.steps.map((step) => step.toJson()).toList()),
      'psygames_sudoku_level___shared__': '$reached',
      'psygames_sudoku_stars___shared__': jsonEncode({
        for (var step = 1; step < reached; step++) '$step': 3,
      }),
      'psygames_cats_level___shared__': '5',
    }, useTrail: true, prepare: (state) async {
      final store = TrailProfileScheduleStore(state, hub: SudokuTrailPlan.sudoku);
      await store.save(profile, TrailProfileScheduleState(
        protectedPrefix: plan.steps.take(reached - 1).map((s) => s.taskId).toList(),
        selectedGames: [cats, towers],
        levelsPerGame: 1,
      ));
    });
    await tester.tap(find.byKey(const Key('ladderstep-go')));
    await tester.pumpAndSettle();
    expect(find.byType(CatsBoardView), findsOneWidget);
    expect(played.single.$1, cats);
    final before = state.get(ledgerKey);
    final skipPicks = [for (final key in ['game-skip-action', 'warmup-skip-step']) find.byKey(Key(key)).hitTestable()];
    final skip = skipPicks.firstWhere((f) => f.evaluate().isNotEmpty);
    final skipBounds = tester.getRect(skip);
    expect(const Rect.fromLTWH(0, 0, 390, 844).contains(skipBounds.topLeft), isTrue);
    expect(skipBounds.right, lessThanOrEqualTo(390));
    await tester.tap(skip);
    await tester.pumpAndSettle();
    debugPrint('CATS-TOWERS after skip: $played; visible route=${GamePreset.params}; '
        'ladder=${state.get('psygames_sudoku_level___shared__')}; ledger=${state.get(ledgerKey) == before ? 'unchanged' : 'changed'}');
    expect(find.byType(PuzzlesScreen), findsOneWidget, reason: 'skip must reach Towers');
    expect(played.map((entry) => entry.$1), [cats, towers]);
    expect(played.last.$3, isNot(played.first.$3));
    expect(state.get(ledgerKey), before);
    expect(state.get('psygames_cats_level___shared__'), '5');
    debugPrint('CATS-TOWERS PROBE: $played; width=390; Cats credit unchanged');
    await leave(tester);
    GamePreset.clear();
    if (!reopenAfterSkip) return;
    state = await SharedState.open();
    await reboot(tester, useTrail: true);
    await tester.pumpAndSettle();
    final go = find.byKey(const Key('ladderstep-go')).hitTestable();
    expect(go, findsOneWidget);
    await tester.tap(go);
    await tester.pumpAndSettle();
    debugPrint('CATS-TOWERS after re-open: $played; preset=${GamePreset.params}');
    expect(find.byType(PuzzlesScreen), findsOneWidget, reason: 'cold reopen must resume Towers, not skipped Cats');
    expect(GamePreset.str('trailTask'), played[1].$3, reason: 'persisted same Towers deal');
    expect(state.get(ledgerKey), before);
    expect(state.get('psygames_sudoku_level___shared__'), '$reached',
        reason: 'resuming a skipped-to task must not advance earned progress');
    await leave(tester);
    GamePreset.clear();
    });
  }

  for (final includeNewGames in [false, true]) {
    testWidgets(
      'winning the old Sudoku finale completes only when no games remain '
      '(all games=$includeNewGames)',
      (tester) async {
        tester.view.physicalSize = const Size(430, 932);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final plan = SudokuTrailPlan.decode(
          File(SudokuTrailPlan.asset).readAsStringSync(),
        );
        final last = plan.steps.last;
        expect(last.identity, ('/games/cats', SudokuTrailTrack.regular, 150));
        final resolve = LevelTransition.resolve;
        final effects = LevelResult.effects;
        addTearDown(() {
          LevelTransition.resolve = resolve;
          LevelResult.effects = effects;
        });
        LevelResult.effects = false;
        LevelTransition.resolve = (route) =>
            route == last.route ? (state) => CatsScreen(state: state) : null;
        await boot(
          tester,
          {
            sudokuTrailOrderKey('nzt48'): jsonEncode(
              plan.steps.map((step) => step.toJson()).toList(),
            ),
            'psygames_sudoku_level___shared__': '${plan.steps.length}',
          },
          useTrail: true,
          prepare: includeNewGames ? null : (state) async {
            final store = TrailProfileScheduleStore(
              state, hub: SudokuTrailPlan.sudoku,
            );
            await store.save(
              'nzt48', TrailProfileScheduleState(selectedGames: [last.route]),
            );
          },
        );

        await tester.tap(find.byKey(const Key('ladderstep-go')));
        await tester.pumpAndSettle();
        final board = dealCatsLevel(last.level, 'cats|L150|A0')!.puzzle.board;
        for (var row = 0; row < board.n; row++) {
          await tester.longPress(
            find.byKey(Key('cell_${row}_${board.solution[row]}')),
          );
          await tester.pump();
        }
        await tester.pump(LevelTransition.closeDelay);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('ladderdone-card')),
          includeNewGames ? findsNothing : findsOneWidget,
        );
        expect(
          find.byKey(const Key('ladderstep-go')),
          includeNewGames ? findsOneWidget : findsNothing,
        );
        expect(
          state.get('psygames_sudoku_level___shared__'), '${plan.steps.length + 1}',
        );
      },
    );
  }

  testWidgets('🔴 цифра и пометка → уход → вход: обе на месте, отмена работает; снимок v4 лестницы', (tester) async {
    await boot(tester, {'psygames_sudoku_level___shared__': '5'});
    final d = firstEmpty(tester, 9);
    await tap(tester, find.byKey(Key('cell_${d.r}_${d.c}')));
    await tap(tester, find.byKey(const Key('digit5')));
    final m = firstEmpty(tester, 9, skip: d);
    await tap(tester, find.byKey(Key('cell_${m.r}_${m.c}')));
    await tap(tester, find.byKey(const Key('pencil')));
    await tap(tester, find.byKey(const Key('digit3')));
    await leave(tester);

    final env = jsonDecode(state.get(key)!) as Map;
    expect(env['v'], sudokuResumeVersion, reason: 'версия — та же, что у веба (SUDOKU_RESUME_V)');
    expect(stored()['mode'], 'levels');
    expect(stored()['road'], 'normal');

    await reboot(tester);
    expect(digitAt(tester, d.r, d.c), 5, reason: 'цифра поднялась');
    expect(find.byKey(Key('marks_${m.r}_${m.c}')), findsOneWidget, reason: 'пометка поднялась');
    await tap(tester, find.byTooltip(L.t('btn_undo')));   // отменяет пометку
    await tap(tester, find.byTooltip(L.t('btn_undo')));   // отменяет цифру
    expect(digitAt(tester, d.r, d.c), 0, reason: 'лента пережила уход — отмена работает');
  });

  testWidgets('🔴 поля снимка — ровно поля SudokuResume веба (app/games/sudoku.tsx)', (tester) async {
    await boot(tester, {'psygames_sudoku_level___shared__': '50'});
    await leave(tester);
    final web = File('../frontend/app/games/sudoku.tsx').readAsStringSync();
    final body = RegExp(r'interface SudokuResume \{([\s\S]*?)\n\}').firstMatch(web)!.group(1)!
        .replaceAll(RegExp(r'/\*\*[\s\S]*?\*/'), '');
    final webFields = RegExp(r'^\s*(\w+)\??:', multiLine: true).allMatches(body).map((x) => x.group(1)!).toSet();
    expect(webFields.length, greaterThan(30));
    expect(stored().keys.toSet(), webFields, reason: 'натив и веб пишут одни и те же поля');
    expect(web, contains('const RESUME_V = $sudokuResumeVersion;'));
    expect(stored()['variant'], 'thermocage');
    expect(stored()['cages'], isNotNull, reason: 'клетки-суммы термо-клеток в снимке');
    expect(stored()['thermo'], isNotNull, reason: 'термометры в снимке');
  });

  test('🔴 геометрия КАЖДОЙ вариантной ступени переживает перевод в форму веба и обратно', () async {
    final levels = await SudokuLevels.load();
    var checked = 0;
    for (var lv = 1; lv <= levels.lastLevel; lv++) {
      final b = levels.boardAt(lv, 0);
      if (b == null || b.geometryJson.isEmpty) continue;
      final back = exportGeometry(webGeometry(b.geometryJson));
      String canon(Object? v) {
        if (v is Map) {
          final keys = v.keys.map((k) => '$k').toList()..sort();
          return '{${[for (final k in keys) '$k:${canon(v[k])}'].join(',')}}';
        }
        if (v is List) return '[${v.map(canon).join(',')}]';
        return '$v';
      }

      final orig = Map<String, Object?>.from(b.geometryJson);
      // cells клеток-сумм восстанавливаются из cageOf — порядок клеток внутри группы не важен.
      Map<String, Object?> norm(Map<String, Object?> g) {
        final cages = g['cages'];
        if (cages is! Map) return {for (final e in g.entries) if (e.value != null) e.key: e.value};
        final cells = [
          for (final cage in (cages['cells'] as List)) ((cage as List?) ?? const []).map((p) => '$p').toList()..sort(),
        ];
        return {
          for (final e in g.entries) if (e.value != null && e.key != 'cages') e.key: e.value,
          'cages': {'cageOf': cages['cageOf'], 'sum': cages['sum'], 'anchor': cages['anchor'] ?? const [], 'cells': cells},
        };
      }

      expect(canon(norm(back)), canon(norm(orig)), reason: 'ступень $lv (${b.variant}): геометрия разошлась');
      checked++;
    }
    expect(checked, greaterThan(50), reason: 'вариантных ступеней проверено мало — не сломан ли перебор');
  });

  testWidgets('🔴 проигрыш стирает снимок', (tester) async {
    await boot(tester, {'psygames_sudoku_level___shared__': '5'});
    expect(state.get(key), isNotNull, reason: 'свежая доска сразу ложится снимком');
    final hud = find.byWidgetPredicate((w) => w is Text && RegExp(r'^0/\d+$').hasMatch(w.data ?? ''));
    final limit = int.parse(tester.widget<Text>(hud).data!.split('/').last);
    var made = 0;
    for (var r = 0; r < 9 && made < limit; r++) {
      for (var c = 0; c < 9 && made < limit; c++) {
        if (digitAt(tester, r, c) != 0) continue;
        final row = [for (var j = 0; j < 9; j++) digitAt(tester, r, j)].where((v) => v != 0);
        if (row.isEmpty) continue;
        await tap(tester, find.byKey(Key('cell_${r}_$c')));
        await tap(tester, find.byKey(Key('digit${row.first}')));
        made++;
      }
    }
    expect(state.get(key), isNull, reason: 'проигранная партия не поднимается');
  });

  testWidgets('🔴 снимок другой дороги не поднимается и не перезаписывается', (tester) async {
    await boot(tester, {'psygames_sudoku_level___shared__': '5'});
    final d = firstEmpty(tester, 9);
    await tap(tester, find.byKey(Key('cell_${d.r}_${d.c}')));
    await tap(tester, find.byKey(const Key('digit5')));
    await leave(tester);
    final normal = state.get(key);
    await state.set(sudokuRoadKey('nzt48'), 'easy');
    await reboot(tester);
    final easy = state.get('psygames_resume_sudoku_road_easy___shared__');
    expect(easy, isNotNull);
    expect((jsonDecode(easy!) as Map)['state']['road'], 'easy');
    expect(state.get(key), normal, reason: 'доска обычной дороги остаётся');
  });

  testWidgets('выход с лестницы обещает сохранение', (tester) async {
    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues({'language': 'ru', 'psygames_sudoku_level___shared__': '5'});
      state = await SharedState.open();
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (c) => Scaffold(
            body: ElevatedButton(
              key: const Key('hub'),
              onPressed: () => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => SudokuScreen(state: state))),
              child: const Text('hub'),
            ),
          ),
        ),
      ));
      await tester.tap(find.byKey(const Key('hub')));
      for (var i = 0; i < 80; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        if (find.byKey(const Key('cell_0_0')).evaluate().isNotEmpty) break;
      }
    });
    await tester.pumpAndSettle();
    final d = firstEmpty(tester, 9);
    await tap(tester, find.byKey(Key('cell_${d.r}_${d.c}')));
    await tap(tester, find.byKey(const Key('digit5')));
    await tester.tap(find.byTooltip(L.t('back')));
    await tester.pumpAndSettle();
    expect(find.text(L.t('exitConfirmSaved')), findsOneWidget, reason: 'лестница хранит партию — вопрос обещает сохранение');
  });
}
