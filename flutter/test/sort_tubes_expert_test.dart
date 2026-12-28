import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/sort_tubes/board.dart';
import 'package:psygames_flutter/games/sort_tubes/level_bank.dart';
import 'package:psygames_flutter/games/sort_tubes/model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final (skin, name, first, last) in [
    (TubeSkin.water, 'water', (11, 4), (12, 5)),
    (TubeSkin.nuts, 'nut', (8, 7), (10, 8)),
  ]) {
    test('$name expert ladder has 30 distinct, solvable layouts', () async {
      final standard = (await loadTubeLevelBank()).bank;
      final assets = await loadTubeLevelBank(skin: skin);
      final expert = assets.bank.levels.skip(standard.levels.length).toList();
      final solutions =
          (jsonDecode(
                File('test/fixtures/sort_tubes_expert_solutions.json')
                    .readAsStringSync(),
              ) as Map<String, dynamic>)[name]
              as List;
      expect(standard.levels, hasLength(60));
      expect(expert, hasLength(30));
      expect(solutions, hasLength(30));
      expect((expert.first.colors, expert.first.field.cap), first);
      expect((expert.last.colors, expert.last.field.cap), last);
      expect(expert.any((level) => level.hidden.isNotEmpty), isTrue);
      expect(expert.any((level) => level.field.opensAt != null), isTrue);
      expect(expert.any((level) => level.field.caps != null), isTrue);
      final seen = standard.levels
          .map((level) => level.field.fieldKey())
          .toSet();
      for (final (index, level) in expert.indexed) {
        final label = '$name ${level.level}';
        expect(assets.bank.byLevel(61 + index), same(level));
        expect(seen.add(level.field.fieldKey()), isTrue, reason: label);
        expect(level.field.tubes.where((tube) => tube.isEmpty), hasLength(2));
        expect(level.field.doneCount(), 0, reason: label);
        final counts = <int, int>{};
        for (final color in level.field.tubes.expand((tube) => tube)) {
          expect(color, inInclusiveRange(0, assets.palette.length - 1));
          counts.update(color, (count) => count + 1, ifAbsent: () => 1);
        }
        expect(counts, hasLength(level.colors), reason: label);
        expect(counts.values, everyElement(level.field.cap), reason: label);

        // The witnesses use initial vessel indices. As in the real game,
        // completed vessels leave the field after each move.
        var board = level.freshField();
        final indices = List.generate(board.length, (i) => i);
        for (final pair in (solutions[index] as List).cast<List>()) {
          final from = indices.indexOf(pair[0] as int);
          final to = indices.indexOf(pair[1] as int);
          expect(from, isNonNegative, reason: label);
          expect(to, isNonNegative, reason: label);
          final next = pour(board, from, to);
          expect(next, isNotNull, reason: '$label, move $pair');
          for (var i = next!.length - 1; i >= 0; i--) {
            if (next.tubes[i].isNotEmpty && next.isDone(i)) indices.removeAt(i);
          }
          board = sealDone(next).field;
        }
        expect(board.isSolved, isTrue, reason: label);
        expect(board.sealed, level.colors, reason: label);
      }
    });
  }
}
