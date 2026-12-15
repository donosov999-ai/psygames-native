import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/targets/model.dart';

class _AllNonTargets implements Random {
  @override
  bool nextBool() => true;
  @override
  double nextDouble() => 0.99;
  @override
  int nextInt(int max) => max - 1;
}

void main() {
  test('even the most one-sided grid offers both responses before scoring', () {
    for (final mode in TargetsMode.values) {
      final game = TargetsGame(startLevel: 30, mode: mode, rnd: _AllNonTargets());
      for (var i = 0; i < roundsPerLevel; i++) {
        expect(game.nextRound(), isTrue);
        if (game.current!.isTarget) {
          game.tap();
        } else {
          game.timeout();
        }
        game.advance();
      }
      expect(game.shownTargets, 1);
      expect(game.shownNonTargets, 9);
      expect(game.passed, isTrue);
    }
  });

  test('grid does not pass on indiscriminate taps with spare lives', () {
    final blind = TargetsGame(startLevel: 30, rnd: Random(4));
    final careful = TargetsGame(startLevel: 30, rnd: Random(4));
    for (var i = 0; i < roundsPerLevel; i++) {
      for (final game in [blind, careful]) {
        expect(game.nextRound(), isTrue);
        if (identical(game, blind) || game.current!.isTarget) {
          game.tap();
        } else {
          game.timeout();
        }
        game.advance();
      }
    }
    expect(blind.lives, greaterThan(0));
    expect(blind.over, isTrue);
    expect(blind.passed, isFalse);
    expect(careful.passed, isTrue);
  });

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

  test('сетка восстанавливает цвет, число и ход того же сеанса', () {
    var ms = 1000;
    TargetsGame create() => TargetsGame(
      startLevel: 16,
      mode: TargetsMode.joker,
      singleLevel: true,
      rnd: Random(109),
      nowMs: () => ms,
    );
    final running = create();
    final accepted = <int?>[];
    for (var i = 0; i < 3; i++) {
      expect(running.nextRound(), isTrue);
      final elapsed = running.current!.isTarget ? 130 : null;
      accepted.add(elapsed);
      if (elapsed == null) {
        running.timeout();
      } else {
        running.tap(elapsedMs: elapsed);
      }
      expect(running.advance(), isFalse);
    }

    final resumed = create()..restoreTrailResponses(accepted);
    expect(resumed.rts, running.rts);
    expect(resumed.round, running.round);
    expect(running.nextRound(), isTrue);
    ms += 240;
    expect(resumed.nextRound(elapsedMs: running.stimulusElapsedMs), isTrue);
    expect(resumed.stimulusElapsedMs, running.stimulusElapsedMs);
    final expected = running.current!;
    final actual = resumed.current!;
    expect(actual.circle, expected.circle);
    expect(actual.circleSymbol, expected.circleSymbol);
    expect(actual.circleIndex, expected.circleIndex);
    expect(actual.squares, expected.squares);
    expect(actual.squareSymbols, expected.squareSymbols);
    expect(actual.isTarget, expected.isTarget);

    for (var i = 3; i < roundsPerLevel; i++) {
      if (i > 3) expect(resumed.nextRound(), isTrue);
      if (resumed.current!.isTarget) {
        resumed.tap(elapsedMs: 200);
      } else {
        resumed.timeout();
      }
      expect(resumed.advance(), isFalse);
    }
    expect(resumed.over, isTrue);
    expect(resumed.level, 16, reason: 'тропа не продолжает личную лестницу');
  });
}
