import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/targets/model.dart';

void main() {
  test('лестница до 9×9 и расширенная палитра', () {
    expect(targetGridColors.toSet().length, 12);
    expect(targetGridColors.length * targetGridSymbolCount, greaterThanOrEqualTo(81));
    expect(roundsPerLevel, 10);
    for (var level = 16; level <= 30; level++) {
      final p = TargetsLevel.of(level);
      expect(p.numSquares + 1, 6 + (level - 15) * 5);
      expect(p.gridSide, sqrt(p.numSquares + 1).ceil());
    }
    expect(TargetsLevel.of(30).gridSide, 9);
    expect(TargetsLevel.of(30).numSquares, 80);
  });
  test('поле: ровно одно совпадение цвета и числа или ни одного', () {
    final rnd = Random(538);
    for (var level = 16; level <= 30; level++) {
      for (final want in [false, true]) {
        for (var trial = 0; trial < 100; trial++) {
          final r = buildRoundColors(numSquares: TargetsLevel.of(level).numSquares,
              mode: TargetsMode.field, wantTarget: want, prevColor: null,
              gridMode: true, rnd: rnd.nextDouble);
          final tokens = [(r.circle, r.circleSymbol),
            for (var i = 0; i < r.squares.length; i++) (r.squares[i], r.squareSymbols[i])];
          expect(tokens.length - tokens.toSet().length, want ? 1 : 0);
          expect(r.isTarget, want);
          expect(r.circleIndex, inInclusiveRange(0, r.squares.length));
        }
      }
    }
  });
  test('джокер сравнивает предыдущий цвет и число', () {
    final rnd = Random(54);
    for (var level = 16; level <= 30; level++) {
      for (final want in [false, true]) {
        for (var trial = 0; trial < 100; trial++) {
          final r = buildRoundColors(numSquares: TargetsLevel.of(level).numSquares,
              mode: TargetsMode.joker, wantTarget: want, prevColor: targetGridColors.first,
              prevSymbol: 1, gridMode: true, rnd: rnd.nextDouble);
          final matches = [for (var i = 0; i < r.squares.length; i++)
            if (r.squares[i] == targetGridColors.first && r.squareSymbols[i] == 1) i];
          expect(matches.length, want ? 1 : 0);
          expect(r.isTarget, want);
        }
      }
    }
    final first = buildRoundColors(numSquares: 80, mode: TargetsMode.joker,
        wantTarget: true, prevColor: targetGridColors.first, gridMode: true, rnd: rnd.nextDouble);
    expect(first.isTarget, false);
  });
  test('стыковка 15→16, потолок 30 и потолок зарядки', () {
    for (final config in [(15, 30), (29, 30), (15, 15), (30, 30)]) {
      final game = TargetsGame(startLevel: config.$1, maxLevel: config.$2, rnd: Random(4));
      for (var i = 0; i < roundsPerLevel; i++) {
        game.nextRound();
        if (game.current!.isTarget) { game.tap(); } else { game.timeout(); }
        game.advance();
      }
      if (config.$1 == config.$2) {
        expect(game.over, isTrue);
      } else {
        expect(game.level, config.$1 + 1);
        expect(game.nextRound(), isTrue);
        expect(game.current!.circleSymbol, isNotNull);
      }
    }
  });
}
