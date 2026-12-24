import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/card_solitaire/screen.dart';

// ignore: avoid_relative_lib_imports
import '../tool/order_klondike_seeds.dart';

/// Раздачи «Косынки» идут от лёгких к трудным (24.12.2026). Раньше они лежали по
/// возрастанию сида: первую «обычный игрок» брал в 2 партиях из 100, вторую — в 97.
void main() {
  final j = jsonDecode(File('assets/card_solitaire/klondike_seeds.json').readAsStringSync()) as Map;
  final draw1 = (j['draw1'] as List).cast<int>(), draw3 = (j['draw3'] as List).cast<int>();

  test('каждый следующий уровень до 30-го не легче предыдущего', () {
    expect(drawOneLevels, klondikeDrawThreeFrom - 1);
    final won = [for (final s in draw1.take(drawOneLevels)) ease(s, 1).won];
    for (var i = 1; i < won.length; i += 1) {
      expect(won[i], lessThanOrEqualTo(won[i - 1]), reason: 'уровень ${i + 1}');
    }
    expect(won.first, greaterThan(.9), reason: 'первая раздача — для новичка');
    expect(won.last, greaterThan(0), reason: 'тридцатая трудная, но берётся');
    expect(won.last, lessThan(.02));
  });

  test('с 31-го, где колода открывается по три, трудность тоже растёт', () {
    final won = [for (final s in draw3.take(30)) ease(s, 3).won];
    for (var i = 1; i < won.length; i += 1) {
      expect(won[i], lessThanOrEqualTo(won[i - 1]), reason: 'уровень ${i + 31}');
    }
  });

  test('ни одна проверенная раздача не потеряна', () {
    expect(draw1.toSet().length, 120);
    expect(draw3.toSet().length, 80);
    expect((j['draw1Moves'] as List).length, 120);
    expect((j['draw3Moves'] as List).length, 80);
  });
}
