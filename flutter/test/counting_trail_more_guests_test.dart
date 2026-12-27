import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/authored_trails/registry.dart';
import 'package:psygames_flutter/games/counting_trail/plan.dart' as counting;
import 'package:psygames_flutter/games/counting_trail/puzzles.dart';
import 'package:psygames_flutter/games/math_sprint/model.dart';
import 'package:psygames_flutter/games/number_bonds/model.dart' as bonds;
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/games/sum_mixed/model.dart' as mixed;
import 'package:psygames_flutter/games/sum_mixed/route.dart';
import 'package:psygames_flutter/shell/authored_hub_trail.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hub_trail_setup.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/seeded_random.dart';
import 'package:psygames_flutter/shell/trail_checkpoint.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'design/tatham_independent_win_audit_test.dart'
    show countingPuzzlePointerMoves;
import 'support/game_clock_fake.dart';

const _hub = HubTrailKind.counting;
const _profile = 'nzt48';
const _library = String.fromEnvironment('PSYGAMES_TATHAM_TEST_LIB');
Finder _key(String key) => find.byKey(ValueKey(key));

List<int> _sumTo(List<int> values, int target, {int minPicks = 1}) {
  for (var mask = 1; mask < (1 << values.length); mask++) {
    final indexes = [
      for (var i = 0; i < values.length; i++)
        if ((mask & (1 << i)) != 0) i,
    ];
    if (indexes.length >= minPicks &&
        indexes.fold<int>(0, (sum, index) => sum + values[index]) == target) {
      return indexes;
    }
  }
  throw StateError('A stock sum board has no answer');
}

class _Guest {
  _Guest(this.t, this.task, this.game);

  final WidgetTester t;
  final counting.Step task;
  final String game;
  final nav = GlobalKey<NavigatorState>();
  late final String personal = SharedState.levelKey(game, _profile);
  late final SharedState state;

  Future<void> open(List<counting.Step> published) async {
    useFakeGameClock(t);
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': _profile,
      'psygames_sound_enabled': 'false',
      personal: '8',
      AuthoredTrailProgress.key(_profile, _hub.host): jsonEncode({
        for (final row in published.takeWhile(
          (row) => row.taskId != task.taskId,
        ))
          row.taskId: 3,
      }),
    });
    state = await SharedState.open();
    await t.pumpWidget(
      MaterialApp(navigatorKey: nav, home: _hub.screen(state)),
    );
  }

  Future<void> ready(Finder finder) async {
    await t.runAsync(() async {
      for (var i = 0; i < 80 && finder.evaluate().isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await t.pump(const Duration(milliseconds: 35));
      }
    });
    expect(finder, findsOneWidget);
  }

  Future<void> start(String marker) async {
    await ready(_key('hub-trail-preview-task-${task.taskId}'));
    await t.pumpAndSettle();
    await t.tap(_key('authored-trail-start'));
    await t.pump();
    await ready(_key(marker));
    await t.pump(const Duration(milliseconds: 380));
    expect(GamePreset.str('trailTask'), task.taskId);
  }

  Future<void> reopen(String marker) async {
    nav.currentState!.pop();
    await t.pumpAndSettle();
    await start(marker);
  }

  Future<void> credit() async {
    int? stars() =>
        AuthoredTrailProgress.read(state, _profile, _hub.host)[task.taskId];
    for (var i = 0; i < 65 && stars() == null; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(stars(), 3);
    expect(state.get(personal), '8');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final lib = File(
    _library.isEmpty ? 'build/tatham/${TathamEngine.libraryName}' : _library,
  ).absolute.path;
  final published = counting.readTrail(
    File(counting.trailAsset).readAsStringSync(),
  );
  setUpAll(() async {
    if (!File(lib).existsSync()) {
      final result = Process.runSync('bash', ['tool/build_tatham.sh']);
      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    }
    await L.load('ru');
  });
  setUp(() {
    GamePreset.clear();
    TathamEngine.debugLibraryPath = lib;
  });
  tearDown(() {
    GamePreset.clear();
    TathamEngine.debugLibraryPath = null;
  });

  testWidgets(
    'Counting lists old and new playable routes and defaults to one level',
    (t) async {
      final previousResolver = LevelTransition.resolve;
      // The real app injects this resolver. Without it the harness drops
      // every playlist-generated guest and cannot validate settings coverage.
      LevelTransition.resolve = (url) =>
          HybridApp.native[HybridApp.routeOf(url)];
      addTearDown(() => LevelTransition.resolve = previousResolver);
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': _profile,
      });
      final state = await SharedState.open();
      await t.pumpWidget(MaterialApp(home: _hub.screen(state)));
      final gear = _key('hub-trail-settings');
      await t.runAsync(() async {
        for (var i = 0; i < 80 && gear.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await t.pump(const Duration(milliseconds: 20));
        }
      });
      expect(gear, findsOneWidget);
      HubTrailSetup setup() =>
          t.widget<HubTrailSetup>(find.byType(HubTrailSetup));
      expect(setup().previewAt!(1)!.route, '/games/counter');
      expect(setup().previewAt!(2)!.route, '/games/pattern');
      await t.tap(gear);
      await t.pumpAndSettle();
      final cadence = _key('trail-settings-cadence');
      final list = t.widget<ListView>(
        find.ancestor(of: cadence, matching: find.byType(ListView)),
      );
      final games = (list.childrenDelegate as SliverChildListDelegate).children
          .whereType<CheckboxListTile>()
          .toList();
      final ids = games
          .map(
            (game) => (game.key! as ValueKey<String>).value.substring(
              'trail-settings-game-'.length,
            ),
          )
          .toSet();
      expect(
        ids,
        containsAll({
          ...counting.sources.keys,
          '/games/mobile-balance',
          '/games/matchstick-math',
          '/games/matchstick-math?mode=roman',
        }),
      );
      expect(games.every((game) => game.value == true), isTrue);
      expect(
        games.map((game) => game.key.toString()).join(),
        isNot(contains('number-run')),
      );
      await t.enterText(cadence, '2');
      await t.pumpAndSettle();
      await t.tap(_key('trail-settings-apply'));
      await t.pumpAndSettle();
      expect(setup().previewAt!(2)!.route, '/games/counter');
    },
  );

  testWidgets('Number Bonds keeps a picked chip and continues the same round', (
    t,
  ) async {
    final task = counting.sources['/games/number-bonds']!.first;
    final guest = _Guest(t, task, 'number_bonds');
    await guest.open(published);
    await guest.start('фишки');
    final cp = TrailCheckpoint.forTask(
      guest.state,
      profile: _profile,
      host: _hub.host,
      id: task.taskId,
    );
    final cfg = bonds.levelParams(task.gameLevel);
    List<int> solve(int round) {
      final board = bonds.makePuzzle(
        cfg,
        TrailSeededRandom('${task.taskId}/round/$round').nextDouble,
      );
      return _sumTo(board.chips, board.target, minPicks: bonds.bondsMinPicked);
    }

    final first = solve(1);
    await t.tap(_key('фишка${first.first}'));
    await t.pump();
    expect(cp.read()!['picked'], [first.first]);
    await guest.reopen('фишки');
    expect(cp.read()!['round'], 1);
    expect(cp.read()!['picked'], [first.first]);
    for (var round = 1; round <= cfg.trials; round++) {
      final picked = round == 1 ? first.skip(1) : solve(round);
      for (final index in picked) {
        await t.tap(_key('фишка$index'));
        await t.pump();
        if (cp.read()?['phase'] == 'feedback') break;
      }
      await t.pump(const Duration(milliseconds: 650));
    }
    await guest.credit();
    expect(cp.read(), isNull);
  });

  testWidgets(
    'Mixed Sum resumes the native rule and picked chip without losing its clock',
    (t) async {
      final task = counting.sources[sumMixedRoute]!.first;
      final guest = _Guest(t, task, 'sum_mixed');
      final cfg = mixed.mixedLevelParams(task.gameLevel);
      final rules = mixed.dealRules(
        cfg.rounds,
        TrailSeededRandom('${task.taskId}/rules').nextDouble,
      );
      String prefix(mixed.SumRule rule) =>
          rule == mixed.SumRule.speed ? 'cell' : 'фишка';
      List<int> solve(int round) {
        final r = rules[round - 1];
        final board = mixed.makeMixedRound(
          r,
          cfg,
          TrailSeededRandom('${task.taskId}/round/$round').nextDouble,
        );
        return _sumTo(board.values, board.target, minPicks: 2);
      }

      await guest.open(published);
      await guest.start('rule-banner-${rules.first.name}');
      await t.pump(const Duration(milliseconds: 1420));
      final cp = TrailCheckpoint.forTask(
        guest.state,
        profile: _profile,
        host: _hub.host,
        id: task.taskId,
      );
      final first = solve(1);
      await t.tap(_key('${prefix(rules.first)}${first.first}'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      final before = cp.read()!['leftMs']! as int;
      await guest.reopen('${prefix(rules.first)}${first.first}');
      expect(cp.read()!['round'], 1);
      expect(cp.read()!['phase'], 'playing');
      expect(cp.read()!['picked'], [first.first]);
      expect(cp.read()!['leftMs'] as int, lessThanOrEqualTo(before));
      for (var round = 1; round <= cfg.rounds; round++) {
        final indices = round == 1 ? first.skip(1) : solve(round);
        for (final index in indices) {
          await t.tap(_key('${prefix(rules[round - 1])}$index'));
          await t.pump();
          if (cp.read()?['phase'] == 'feedback') break;
        }
        await t.pump(const Duration(milliseconds: 750));
        if (round < cfg.rounds) {
          await t.pump(const Duration(milliseconds: 1450));
        }
      }
      await guest.credit();
      expect(cp.read(), isNull);
    },
  );

  testWidgets(
    'Math Sprint preserves its score, time and next question in Counting',
    (t) async {
      final task = counting.sources['/games/math-sprint']!.first;
      final guest = _Guest(t, task, 'math_sprint');
      await guest.open(published);
      await guest.start('задача');
      final checkpoint = TrailCheckpoint.forTask(
        guest.state,
        profile: _profile,
        host: _hub.host,
        id: task.taskId,
      );
      SprintProblem problem(int index) => generateSprintProblem(
        task.gameLevel,
        TrailSeededRandom('${task.taskId}/problem/$index').nextDouble,
      );
      Future<void> answer(int index) async {
        final p = problem(index);
        expect(t.widget<Text>(_key('задача')).data, p.display);
        for (final char in p.answer.toString().split('')) {
          await t.tap(_key('клавиша${char == '-' ? '−' : char}'));
          await t.pump();
        }
      }

      await answer(0);
      expect(checkpoint.read()!['correct'], 1);
      expect(checkpoint.read()!['typed'], '');
      await guest.reopen('задача');
      expect(checkpoint.read()!['correct'], 1);
      expect(checkpoint.read()!['elapsed'], isPositive);
      for (var i = 1; i < sprintCorrectToPass; i++) {
        await answer(i);
        await t.pump(const Duration(milliseconds: 650));
      }
      await t.pump(const Duration(seconds: 65));
      await guest.credit();
      expect(checkpoint.read(), isNull);
    },
  );

  test('all new Counting puzzle rows load their exact stock parameters', () {
    final control = TathamEngine.open(lib);
    for (final fixed in countingPuzzleById.values) {
      final row = published.singleWhere((row) => row.taskId == fixed.id);
      expect(row.rules, countingPuzzleRules(fixed));
      expect(
        control.start(control.indexOf(fixed.mode), fixed.params, fixed.seed),
        isTrue,
        reason: fixed.id,
      );
      expect(control.status, 0);
    }
  });

  for (final mode in ['Mines', 'Guess']) {
    testWidgets('$mode earns credit through its real native controls', (
      t,
    ) async {
      final fixed = countingPuzzleByRoute[countingPuzzleRoute(mode)]!.first;
      final task = published.singleWhere((row) => row.taskId == fixed.id);
      final guest = _Guest(t, task, 'puzzles_${mode.toLowerCase()}');
      final oracle = TathamEngine.open(lib);
      expect(
        oracle.start(oracle.indexOf(mode), fixed.params, fixed.seed),
        isTrue,
      );
      final before = PuzzleFrame.parse(oracle.draw());
      if (mode == 'Mines') oracle.tap(120, 120);
      expect(oracle.solve(), isTrue);
      final moves = countingPuzzlePointerMoves(
        mode,
        before,
        PuzzleFrame.parse(oracle.draw()),
      );
      await guest.open(published);
      await guest.start('board');
      var secondary = false;
      for (final (index, move) in moves.indexed) {
        if (PuzzlesScreen.debugEngine!.status == 1) break;
        if (move.secondary != secondary) {
          await t.tap(_key('puzzle-second-action').hitTestable());
          await t.pump();
          secondary = move.secondary;
        }
        final board = _key('board');
        final paint = t
            .widgetList<CustomPaint>(
              find.descendant(of: board, matching: find.byType(CustomPaint)),
            )
            .map((widget) => widget.painter)
            .whereType<PuzzlePainter>()
            .single;
        final bounds = t.getRect(board);
        final fit = PuzzleViewport.fit(
          bounds.size,
          paint.engineSize,
          paint.viewport,
        );
        Offset point(Offset p) => bounds.topLeft + fit.origin + p * fit.scale;
        if (move.to case final end?) {
          await t.dragFrom(point(move.at), point(end) - point(move.at));
        } else {
          await t.tapAt(point(move.at));
        }
        await t.pump();
        if (mode == 'Mines' && index == 0) {
          final after = PuzzlesScreen.debugEngine!.statePos;
          expect(after, greaterThan(1));
          await guest.reopen('board');
          expect(PuzzlesScreen.debugEngine!.statePos, after);
        }
      }
      expect(PuzzlesScreen.debugEngine!.status, 1);
      await guest.credit();
    });
  }
}
