import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/mahjong/model.dart' as mj;
import 'package:psygames_flutter/games/runner/mahjong_search_road.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/set_search_road.dart';
import 'package:psygames_flutter/games/set_game/model.dart' as match;

import 'runner_counting_puzzles_test.dart' show crossCounting;
import 'runner_search_boards_test.dart' show selectAndCross;

List<int> badSet(List<match.SetCard> table) {
  for (var i = 0; i < table.length; i++) {
    for (var j = i + 1; j < table.length; j++) {
      for (var k = j + 1; k < table.length; k++) {
        if (!match.isSet(table[i], table[j], table[k])) return [i, j, k];
      }
    }
  }
  throw StateError('Test deal needs a non-SET triple');
}

void targetTile(MahjongSearchRoad run, int id) {
  run.setPage(id ~/ MahjongSearchRoad.lanesPerPage);
  crossCounting(run, id % MahjongSearchRoad.lanesPerPage);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final misses in [1, 2]) {
    test(
      'SET: six original tables, deselection and pass threshold ($misses)',
      () {
        const seed = 196;
        final road = SetSearchRoad(seed)..resume();
        final nativeRng = Random(seed).nextDouble;
        expect(road.possible, 6);
        expect(road.params.timeLimit, 0);
        for (var i = 0; i < road.possible; i++) {
          final oracle = match.buildBoard(nativeRng);
          expect(road.table.map((c) => c.id), oracle.map((c) => c.id));
          expect(road.table.length, 12);
          final chosen = i < misses
              ? badSet(oracle)
              : match.findAnySet(oracle)!;
          if (i == 0) {
            selectAndCross(road, chosen.first);
            expect(road.picked, [chosen.first]);
            selectAndCross(road, chosen.first);
            expect(road.picked, isEmpty);
            expect(road.hits + road.errors, 0);
            road.advance(.75);
            expect(road.round, 1);
          }
          for (final id in chosen) {
            selectAndCross(road, id);
          }
          expect(road.lastRight, i >= misses);
          expect(road.inputUnlocked, isFalse);
          for (var step = 0; step < 150 && road.reviewing; step++) {
            road.advance(.005);
          }
          expect(road.reviewing, isFalse);
        }
        expect((road.hits, road.errors), (6 - misses, misses));
        expect(
          road.phase,
          misses == 1 ? RunnerPhase.passed : RunnerPhase.missed,
        );
      },
    );
  }

  test(
    'Mahjong: full original board, real blockers, mismatch and undo',
    () async {
      const seed = 138;
      final run = await MahjongSearchRoad.load(seed)
        ..resume();
      final oracle = mj.dealSolvable(
        run.layout.places,
        36,
        rnd: Random(seed).nextDouble,
      );
      expect(run.possible, 10);
      expect(
        run.tiles.map((t) => (t.x, t.y, t.layer, t.symbol)),
        oracle.tiles.map((t) => (t.x, t.y, t.layer, t.symbol)),
      );
      expect(run.tiles.map((t) => t.layer).toSet(), {0, 1});
      final (a, b) = (oracle.peelOrder.first[0], oracle.peelOrder.first[1]);
      final blocked = List.generate(
        run.tiles.length,
        (i) => i,
      ).firstWhere((id) => !mj.isFree(run.tiles, run.alive, id));
      run.stageTile(a);
      targetTile(run, blocked);
      expect(run.blockedAttempts, 1);
      expect(run.blockers, mj.blockersOf(run.tiles, run.alive, blocked));
      expect(run.errors, 0);
      expect(run.source, a);
      final mismatch = List.generate(run.tiles.length, (i) => i).firstWhere(
        (id) =>
            mj.isFree(run.tiles, run.alive, id) &&
            run.tiles[id].symbol != run.tiles[a].symbol,
      );
      targetTile(run, mismatch);
      expect(run.source, mismatch);
      expect(run.errors, 1);
      expect(run.score, 0);
      run.stageTile(mismatch);
      expect(run.source, isNull);
      run.stageTile(a);
      targetTile(run, b);
      expect(run.score, 1);
      run.undoPair();
      expect(run.score, 0);
      expect(run.undos, 1);

      for (final [a, b] in oracle.peelOrder) {
        final before = [...run.alive];
        run.stageTile(a);
        expect(run.alive, before);
        expect(mj.isFree(oracle.tiles, before, a), isTrue);
        expect(mj.isFree(oracle.tiles, before, b), isTrue);
        expect(oracle.tiles[a].symbol, oracle.tiles[b].symbol);
        targetTile(run, b);
        expect(
          run.alive,
          before
            ..[a] = false
            ..[b] = false,
        );
      }
      expect(run.score, 10);
      expect(run.phase, RunnerPhase.passed);
    },
  );

  test(
    'Mahjong shuffle preserves the unrecovered layout and rebuilds real pairs',
    () async {
      final run = await MahjongSearchRoad.load(91)
        ..resume();
      final [a, b] = run.deal.peelOrder.first;
      run.stageTile(a);
      targetTile(run, b);
      final before = [...run.alive];
      final positions = run.tiles.map((t) => (t.x, t.y, t.layer)).toList();
      expect(run.canUndo, isTrue);
      run.shuffleRemaining();
      expect(run.shuffles, 1);
      expect(run.openPairs, greaterThan(0));
      expect(run.score, 1);
      expect(run.alive, before);
      expect(run.tiles.map((t) => (t.x, t.y, t.layer)), positions);
      expect(run.canUndo, isFalse);
    },
  );
}
