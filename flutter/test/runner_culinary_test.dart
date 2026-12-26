import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/cake_place/model.dart' as place;
import 'package:psygames_flutter/games/cake_sort/board.dart' show CakeSkin;
import 'package:psygames_flutter/games/cake_sort/model.dart' as cake;
import 'package:psygames_flutter/games/runner/culinary_roads.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';

import 'runner_counting_puzzles_test.dart' show crossCounting;

Future<List<(int, int, int)>> sliceSolution() async {
  final raw = await rootBundle.loadString('assets/levels/cake_solutions.json');
  final moves = (jsonDecode(raw)['moves']['1'] as List).cast<int>();
  return [
    for (var i = 0; i < moves.length; i += 3)
      (moves[i], moves[i + 1], moves[i + 2]),
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final skin in CakeSkin.values) {
    test('${skin.name}: original 11 moves, invalid plate and undo', () async {
      final run = await SliceSortRoad.load(skin)
        ..resume();
      final initial = run.board;
      final path = await sliceSolution();
      final (from, type, to) = path.first;
      expect(initial.plates[from].last, isNot(type));
      run.selectPlate(from);
      run.carryType(type);
      expect(run.canDeliver(0), isFalse);
      expect(run.canDeliver(to), isTrue);
      crossCounting(run, 0);
      expect(run.wrongTurns, 1);
      expect(run.board, same(initial));
      expect(run.carriedType, type);

      crossCounting(run, to);
      expect(run.moves, 1);
      run.undoMove();
      expect(run.board, same(initial));
      expect(run.moves, 0);

      var source = initial;
      for (final (from, type, to) in path) {
        run.selectPlate(from);
        run.carryType(type);
        expect(run.board.plates, source.plates);
        source = cake.moveType(source, from, type, to)!;
        crossCounting(run, to);
        expect(run.board.plates, source.plates);
        expect(run.board.queue, source.queue);
      }
      expect((run.moves, run.stars, run.score), (11, 3, 3));
      expect(source.isCleared, isTrue);
      expect(run.phase, RunnerPhase.passed);
    });
  }

  for (final reduceMotion in [false, true]) {
    test(
      'Placement: source frames, undo and five moves ($reduceMotion)',
      () async {
        final run = await CakePlaceRoad.load()
          ..reducedMotion = reduceMotion
          ..resume();
        final level = run.level;
        var source = place.PlaceGame.start(level);
        var sawTransfer = false;
        for (var i = 0; i < level.solution.length; i += 2) {
          final slot = level.solution[i];
          final cell = level.solution[i + 1];
          final frames = source.place(slot, cell)!;
          final sameRow = cell ~/ level.cols;
          run.selectHand(slot);
          run.selectRow(sameRow);
          expect(run.game.toJson(), source.toJson());
          crossCounting(run, cell % level.cols);
          if (!reduceMotion && frames.length > 1) {
            sawTransfer = true;
            expect(run.shown.toJson(), frames.first.toJson());
            expect(run.inputUnlocked, isFalse);
            final paused = run.shown;
            run.pause();
            run.advance(.26);
            expect(run.shown, same(paused));
            run.resume();
            for (var j = 1; j < frames.length; j++) {
              for (var frames = 0; frames < 33; frames++) {
                run.advance(.008);
              }
              expect(run.shown.toJson(), frames[j].toJson());
            }
          }
          expect(run.inputUnlocked, isTrue);
          expect(run.shown.toJson(), frames.last.toJson());
          source = frames.last;

          if (i == 0) {
            crossCounting(run, cell % level.cols);
            expect(run.rejected, 1);
            expect(run.game.toJson(), source.toJson());
            run.undoMove();
            expect(run.game.toJson(), place.PlaceGame.start(level).toJson());
            run.selectHand(slot);
            run.selectRow(sameRow);
            crossCounting(run, cell % level.cols);
          }
        }
        expect(sawTransfer, !reduceMotion);
        expect((run.moves, run.score, run.stars), (5, 2, 3));
        expect(source.won, isTrue);
        expect(run.phase, RunnerPhase.passed);
      },
    );
  }
}
