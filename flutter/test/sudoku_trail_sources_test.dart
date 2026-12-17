import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/games/puzzles/size_ladder.dart';
import 'package:psygames_flutter/games/sudoku/trail_plan.dart';
import 'package:psygames_flutter/games/sudoku/trail_sources.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _export = String.fromEnvironment('PSYGAMES_SUDOKU_SOURCE_INVENTORY');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final library = File('build/tatham/${TathamEngine.libraryName}').absolute;
  late TathamEngine engine;
  late SudokuTrailPlan map;
  late SudokuTrailSources sources;
  late List<SudokuTrailBinding> inventory;

  setUpAll(() async {
    engine = TathamEngine.open(library.path);
    map = SudokuTrailPlan.decode(
      File(SudokuTrailPlan.asset).readAsStringSync(),
    );
    sources = await SudokuTrailSources.load(engine);
    inventory = map.steps.map(sources.describe).toList();
  });

  test('the published map has stable IDs, a fixed opening and a real finale', () {
    expect(inventory, hasLength(534));
    expect(inventory.map((entry) => entry.taskId).toSet(), hasLength(534));
    expect(
      inventory.take(90).map((entry) => entry.taskId),
      List.generate(90, (i) => jsonEncode(['/games/sudoku', 'regular', i + 1])),
    );
    expect({
      for (final route in map.accountedThrough.keys)
        route: sources.regularLevels(route),
    }, map.accountedThrough);
    expect(inventory.where((entry) => entry.source != null), hasLength(322));
    expect(
      inventory.where(
        (entry) => entry.trailOnlyReason == 'hostLadderNoSeparateEquivalent',
      ),
      hasLength(180),
    );
    expect(inventory.last.step.identity, (
      '/games/cats',
      SudokuTrailTrack.regular,
      150,
    ));
    expect(inventory.last.source?.sourceLevelId, '150');
    final mosaic = sources.regularCatalog('/games/puzzles?mode=Mosaic');
    expect(mosaic, hasLength(12));
    expect(mosaic.last.source?.sourceLevelId, '12');
    if (_export.isNotEmpty) {
      final file = File(_export);
      final rows = [
        for (final (i, entry) in inventory.indexed)
          {'position': i + 1, ...entry.toJson()},
      ];
      final columns = rows.expand((row) => row.keys).toSet().toList();
      // JSON-escape each value so embedded tabs or newlines cannot corrupt TSV.
      final lines = [
        columns.join('\t'),
        for (final row in rows)
          columns
              .map((key) => row[key] == null ? '' : jsonEncode(row[key]))
              .join('\t'),
      ];
      file.writeAsStringSync('${lines.join('\n')}\n');
    }
  }, skip: !library.existsSync() && _export.isEmpty);

  test('sixteen aliases are the same deal and 32 curated deals have no personal equivalent', () {
    final counting = inventory.where(
      (entry) => entry.step.track == SudokuTrailTrack.counting,
    );
    expect(counting, hasLength(48));
    var shared = 0;
    var exclusive = 0;
    for (final entry in counting) {
      final step = entry.step;
      final mode = Uri.parse(step.route).queryParameters['mode']!;
      final index = engine.indexOf(mode);
      final config = PuzzleModes.all[mode]!;
      final fixed = sudokuCountingTrailSteps(mode)[step.level - 1];
      final sizes = puzzleSizeLadder(mode);
      expect(engine.start(index, fixed.params, fixed.seed!), isTrue);
      final trailBoard = engine.saveGame();
      expect(trailBoard, isNotNull);
      if (step.level <= 2) {
        final ordinary = sizes[step.level - 1];
        expect(engine.start(index, ordinary.params, ordinary.seed!), isTrue);
        expect(engine.saveGame(), trailBoard, reason: step.route);
        final binding = sources.describe(
          SudokuTrailStep(step.route, step.level, SudokuTrailTrack.intro),
        );
        expect(entry.source, binding.source);
        expect(entry.taskId, isNot(binding.taskId));
        shared++;
      } else {
        final standalone = [...sizes, ...resolveSteps(config, engine, index)];
        expect(
          standalone.any(
            (candidate) => candidate.previewKey == fixed.previewKey,
          ),
          isFalse,
        );
        expect(entry.source, isNull);
        exclusive++;
      }
    }
    expect((shared, exclusive), (16, 32));
  }, skip: !library.existsSync());

  test('source credit preserves old stars, open attempts, progress gaps and profile', () async {
    const player = 'nzt48';
    const otherPlayer = 'g7fm3';
    const game = 'sudoku_killer';
    const key = 'psygames_resume_sudoku_killer___shared__';
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': player,
      'psygames_${game}_step___shared__': '5',
      key: '{"v":4,"state":{"level":5,"marks":[1,3],"elapsed":55}}',
    });
    final state = await SharedState.open();
    final store = SharedLevelStore(state, profile: player);
    final adapter = SudokuTrailSourceProgress(state, inventory);
    final entry = sources.describe(
      const SudokuTrailStep('/games/sudoku?mode=killer', 12),
    );
    final source = entry.source!;
    final changedVersion = (
      gameId: source.gameId,
      modeId: source.modeId,
      sourceLevelId: source.sourceLevelId,
      difficultyVersion: 'other',
      variantKey: source.variantKey,
    );
    final openAttempt = state.get(key);
    await store.writeStars(game, {4: 3, 12: 1});
    expect(adapter.starsFor(player, changedVersion), 0);
    await expectLater(
      adapter.applySourceCredit(player, changedVersion, 3),
      throwsArgumentError,
    );
    await adapter.applySourceCredit(player, source, 3);
    await adapter.applySourceCredit(player, source, 2);
    await adapter.applySourceCredit(player, source, 3);
    expect(await store.readStars(game), {4: 3, 12: 3});
    expect(state.get('psygames_${game}_step___shared__'), '5');
    expect(state.get(key), openAttempt);
    expect(adapter.starsFor(otherPlayer, source), 3);
  }, skip: !library.existsSync());
}
