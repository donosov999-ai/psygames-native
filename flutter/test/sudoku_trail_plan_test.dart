import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/cats/expert_boards.dart';
import 'package:psygames_flutter/games/cats/upper_level_seeds.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/games/puzzles/size_ladder.dart';
import 'package:psygames_flutter/games/sudoku/levels.dart';
import 'package:psygames_flutter/games/sudoku/modes.dart';
import 'package:psygames_flutter/games/sudoku/trail_plan.dart';
import 'package:psygames_flutter/shell/level_transition.dart';

const _sync = bool.fromEnvironment('PSYGAMES_SYNC_SUDOKU_TRAIL');
const _write = bool.fromEnvironment('PSYGAMES_WRITE_SUDOKU_TRAIL');

/// Read precisely the ladders that the game routes can open. Unlimited random
/// deals and introductory tracks do not count as additional authored levels.
Future<Map<String, int>> _readSources(
  SudokuTrailPlan plan,
  TathamEngine engine,
) async {
  final levels = await SudokuLevels.load();
  final sideModes = await SideModes.load();
  await PuzzleModes.load();
  final steps = <String, int>{};
  for (final route in plan.accountedThrough.keys) {
    final mode = Uri.parse(route).queryParameters['mode'];
    if (route == SudokuTrailPlan.sudoku) {
      steps[route] = levels.lastLevel;
    } else if (route == '/games/cats') {
      steps[route] =
          max(
            catsExpertFirstLevel + catsExpertBoards.length,
            catsUpperFirstLevel + catsUpperSeeds.length,
          ) -
          1;
    } else if (route.startsWith('/games/sudoku?')) {
      final side = sideModeFrom(mode)!;
      steps[route] = sideModes.authoredSteps(side);
    } else {
      final puzzle = PuzzleModes.all[mode]!;
      final index = engine.indexOf(puzzle.engineName);
      expect(index, greaterThanOrEqualTo(0), reason: route);
      steps[route] = resolveSteps(puzzle, engine, index).length;
    }
  }
  for (final step in plan.steps) {
    final mode = Uri.parse(step.route).queryParameters['mode'];
    if (step.track == SudokuTrailTrack.counting) {
      expect(
        sudokuCountingTrailSteps(mode!).length,
        greaterThanOrEqualTo(step.level),
        reason: step.route,
      );
    } else if (step.track == SudokuTrailTrack.intro &&
        step.route.startsWith('/games/puzzles?')) {
      expect(
        puzzleSizeLadder(mode).length,
        greaterThanOrEqualTo(step.level),
        reason: step.route,
      );
    }
  }
  return steps;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final asset = File(SudokuTrailPlan.asset);
  final library = File('build/tatham/${TathamEngine.libraryName}').absolute;
  late SudokuTrailPlan plan;
  late String contents;
  setUp(() {
    contents = asset.readAsStringSync();
    plan = SudokuTrailPlan.decode(contents);
  });

  test('intro and counting rows choose different guest ladders', () {
    final intro = plan.steps.firstWhere(
      (step) => step.track == SudokuTrailTrack.intro,
    );
    final counting = plan.steps.firstWhere(
      (step) => step.track == SudokuTrailTrack.counting,
    );
    expect(LadderTransit.levelOf(intro.toJson())!.sudokuTrailIntro, isTrue);
    expect(LadderTransit.levelOf(intro.toJson())!.sudokuCountingTrail, isFalse);
    expect(LadderTransit.levelOf(counting.toJson())!.sudokuTrailIntro, isFalse);
    expect(
      LadderTransit.levelOf(counting.toJson())!.sudokuCountingTrail,
      isTrue,
    );
  });

  test(
    'upgrading keeps the older profile on its current original board',
    () async {
      final legacy = await SudokuLevels.load();
      final oldBoardOrder = [
        for (var level = 1; level <= legacy.lastLevel; level++)
          SudokuTrailStep.fromJson({
            ...?legacy.transitRow(level),
            'kind': 'board',
            'sourceLevel': level,
          }),
      ];
      const current = 157;
      final order = plan.orderForProfile(
        previousOrder: oldBoardOrder,
        reached: current,
      );
      expect(order.take(current), oldBoardOrder.take(current));
      expect(order[current - 1].identity, (
        SudokuTrailPlan.sudoku,
        SudokuTrailTrack.regular,
        current,
      ));
      final visited = order.take(current).map((step) => step.identity).toSet();
      expect(
        order.skip(current).map((step) => step.identity),
        plan.steps
            .where(
              (step) =>
                  step.route == SudokuTrailPlan.sudoku ||
                  SudokuTrailPlan.defaultGames.contains(step.route),
            )
            .map((step) => step.identity)
            .where((id) => !visited.contains(id)),
      );
      expect(order.map((step) => step.identity).toSet().length, order.length);
    },
  );

  test('new levels inserted into a published tail do not move the profile off its current task', () {
    const killer = '/games/sudoku?mode=killer';
    final newLevel = plan.accountedThrough[killer]! + 1;
    final next = plan.extend({
      ...plan.accountedThrough,
      killer: newLevel,
    });
    const reached = 500;
    final order = next.orderForProfile(
      previousOrder: plan.steps,
      reached: reached,
    );
    expect(order.take(reached), plan.steps.take(reached));
    expect(
      order
          .skip(reached)
          .where(
            (step) => step.identity == (killer, SudokuTrailTrack.regular, newLevel),
          ),
      hasLength(1),
    );
    expect(
      next
          .orderForProfile(
            previousOrder: plan.steps,
            reached: plan.steps.length + 1,
          )
          .last
          .identity,
      (killer, SudokuTrailTrack.regular, newLevel),
    );
    expect(
      () => next.orderForProfile(
        previousOrder: plan.steps,
        reached: plan.steps.length + 2,
      ),
      throwsFormatException,
    );
  });

  test(
    'positions 1–90 are fixed and later boards keep their own identifiers',
    () {
      expect(plan.accountedThrough, hasLength(21));
      final fixed = plan.steps.take(SudokuTrailPlan.fixedThrough);
      expect(fixed.map((step) => step.route).toSet(), {SudokuTrailPlan.sudoku});
      expect(fixed.map((step) => step.level), List.generate(90, (i) => i + 1));
      final boards = plan.steps.where(
        (step) => step.route == SudokuTrailPlan.sudoku,
      );
      expect(boards, hasLength(plan.accountedThrough[SudokuTrailPlan.sudoku]!));
      final boss = boards.singleWhere((step) => step.level == 96).boss;
      expect(boss['bossGame'], '/games/sudoku-samurai');
      expect(boss['bossBlocks'], isFalse);

      final raw = jsonDecode(contents) as Map<String, dynamic>;
      final steps = raw['steps'] as List;
      final level91 = steps.indexWhere((row) => row['sourceLevel'] == 91);
      final level92 = steps.indexWhere((row) => row['sourceLevel'] == 92);
      final old91 = steps[level91];
      steps[level91] = steps[level92];
      steps[level92] = old91;
      final reordered = SudokuTrailPlan.decode(jsonEncode(raw));
      expect(reordered.steps[level91].level, 92);
      expect(reordered.steps[level92].level, 91);
      expect(
        reordered.steps.take(90).map((s) => s.toJson()),
        fixed.map((s) => s.toJson()),
      );
      final old90 = steps[89];
      steps[89] = steps[90];
      steps[90] = old90;
      expect(
        () => SudokuTrailPlan.decode(jsonEncode(raw)),
        throwsFormatException,
      );
    },
  );

  test(
    'an added level of any of the 21 sources becomes exactly one position',
    () {
      for (final source in plan.accountedThrough.entries) {
        final updated = {
          ...plan.accountedThrough,
          source.key: source.value + 1,
        };
        final next = plan.extend(updated);
        expect(next.steps, hasLength(plan.steps.length + 1));
        expect(next.steps.where(plan.steps.contains), plan.steps);
        final fresh = next.steps.singleWhere(
          (step) => !plan.steps.contains(step),
        );
        expect(fresh.route, source.key);
        expect(fresh.level, source.value + 1);
        expect(fresh.track, SudokuTrailTrack.regular);
        final transit = LadderTransit.levelOf(fresh.toJson());
        if (source.key == SudokuTrailPlan.sudoku) {
          expect(transit, isNull);
        } else {
          expect(transit!.game, source.key);
          expect(transit.gameLevel, source.value + 1);
        }
        expect(next.extend(updated), same(next));
      }
    },
  );

  test('grows a long single-game tail in alternating blocks and keeps the fixed prefix', () {
    const cats = '/games/cats';
    const mosaic = '/games/puzzles?mode=Mosaic';
    const range = '/games/puzzles?mode=Range';
    final json = {
      'version': 1,
      'accountsThrough': {
        SudokuTrailPlan.sudoku: 90,
        cats: 8,
        mosaic: 12,
        range: 12,
      },
      'steps': [
        for (final step in plan.steps.take(90)) step.toJson(),
        for (var level = 1; level <= 8; level++)
          SudokuTrailStep(cats, level).toJson(),
      ],
    };
    final short = SudokuTrailPlan.decode(jsonEncode(json));
    final available = {...short.accountedThrough, mosaic: 14, range: 13};
    final expanded = short.extend(available);
    final saved = SudokuTrailPlan.decode(expanded.encode());
    expect(
      saved.steps.take(90).map((step) => step.toJson()),
      short.steps.take(90).map((step) => step.toJson()),
    );
    expect(saved.steps.skip(90).map((step) => (step.route, step.level)), [
      (cats, 1),
      (cats, 2),
      (cats, 3),
      (cats, 4),
      (mosaic, 13),
      (cats, 5),
      (cats, 6),
      (cats, 7),
      (cats, 8),
      (range, 13),
      (mosaic, 14),
    ]);
    expect(saved.extend(available), same(saved));
  });

  test('leaves standalone levels before the cutoff alone and rejects missing source levels', () {
    expect(plan.extend(plan.accountedThrough), same(plan));
    expect(
      plan.extend({...plan.accountedThrough, '/games/sudoku-samurai': 1000}),
      same(plan),
    );
    expect(
      () => plan.extend({
        ...plan.accountedThrough,
        '/games/puzzles?mode=Mosaic': 1,
      }),
      throwsStateError,
    );
  });

  test('syncs authored game content with the published trail', () async {
    final available = await _readSources(plan, TathamEngine.open(library.path));
    if (!_sync &&
        plan.accountedThrough.entries.any(
          (entry) => available[entry.key]! < entry.value,
        )) {
      // Standalone Wave 1 is based on the open #561 before the 12-level packs.
      // Explicit sync remains strict and refuses to publish a partial catalog.
      markTestSkipped(
        'The standalone branch is missing the published 12-level packs.',
      );
      return;
    }
    final updated = plan.extend(available);
    if (_write) {
      if (updated.encode() != contents) {
        final staging = await asset.absolute.parent.createTemp('sudoku-trail-');
        try {
          final staged = File('${staging.path}/trail.json');
          await staged.writeAsString(updated.encode(), flush: true);
          if (await asset.readAsString() != contents) {
            throw StateError('Sudoku trail changed during sync; run it again');
          }
          await staged.rename(asset.path);
        } finally {
          await staging.delete(recursive: true);
        }
      }
    } else {
      expect(
        updated.steps.length,
        plan.steps.length,
        reason:
            'New source levels: run flutter/tool/sync_sudoku_trail.sh --write',
      );
      expect(
        updated.encode(),
        contents,
        reason: 'Run the generator after editing the order beyond 90',
      );
    }
  }, skip: !_sync && !library.existsSync());
}
