import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/schulte/model.dart';
import 'package:psygames_flutter/games/schulte/trail_table.dart';

void main() {
  test(
    'twenty authored tables produce complete and repeatable playable boards',
    () {
      expect(SchulteTrailTable.all, hasLength(20));
      expect(SchulteTrailTable.byId, hasLength(20));
      for (final table in SchulteTrailTable.all) {
        final game = table.deal();
        expect(game.items, table.deal().items, reason: table.id);
        for (var index = 0; index < game.total; index++) {
          final cell = game.items.indexOf(game.target);
          expect(cell, greaterThanOrEqualTo(0), reason: table.id);
          expect(
            game.press(cell),
            index == game.total - 1 ? PressResult.finished : PressResult.hit,
            reason: table.id,
          );
        }
        expect(game.done, isTrue, reason: table.id);
      }
    },
  );

  test(
    'restoring the moving table reconstructs errors, sequence and next shuffle',
    () {
      final table = SchulteTrailTable.all.last;
      expect(table.params.moving, isTrue);
      final first = table.deal();
      final moves = <int>[];
      moves.add(first.items.indexWhere((cell) => cell != first.target));
      expect(first.press(moves.last), PressResult.miss);
      for (var i = 0; i < 5; i++) {
        moves.add(first.items.indexOf(first.target));
        expect(first.press(moves.last), PressResult.hit);
      }
      final restored = table.restore({
        'rules': table.rules,
        'moves': moves,
        'elapsedMs': 2300,
      })!;
      expect(restored.board.errors, 1);
      expect(restored.board.index, 5);
      expect(restored.board.target, first.target);
      expect(restored.board.items, first.items);
      expect(restored.elapsedMs, 2300);
      final next = first.items.indexOf(first.target);
      first.press(next);
      restored.board.press(next);
      expect(restored.board.items, first.items);
      expect(
        table.restore({
          'rules': table.rules,
          'moves': [-1],
          'elapsedMs': 0,
        }),
        isNull,
      );
    },
  );
}
