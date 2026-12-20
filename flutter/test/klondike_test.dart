import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/card_solitaire/klondike.dart';

void main() {
  test('раздача: 7 столбцов 1…7, сверху открыта одна, в колоде 24, всего 52 разные', () {
    final k = Klondike.deal(42);
    for (var c = 0; c < 7; c++) {
      expect(k.columns[c].cards.length, c + 1);
      expect(k.columns[c].hidden, c);
    }
    expect(k.stock.length, 24);
    final all = {...k.stock, for (final c in k.columns) ...c.cards};
    expect(all.length, 52);
  });

  test('один сид — одна раздача', () {
    expect(Klondike.deal(7).key(), Klondike.deal(7).key());
    expect(Klondike.deal(7).key(), isNot(Klondike.deal(8).key()));
  });

  test('правила столбца: чередование цвета, на ступень ниже; на пустое — только король', () {
    final k = Klondike.deal(1);
    k.columns[0]
      ..cards.clear()
      ..cards.add(const PlayingCard(Suit.spades, 9))
      ..hidden = 0;
    expect(k.fitsColumn(const PlayingCard(Suit.hearts, 8), 0), isTrue);
    expect(k.fitsColumn(const PlayingCard(Suit.clubs, 8), 0), isFalse, reason: 'тот же цвет');
    expect(k.fitsColumn(const PlayingCard(Suit.hearts, 7), 0), isFalse, reason: 'не та ступень');
    k.columns[0].cards.clear();
    expect(k.fitsColumn(const PlayingCard(Suit.hearts, 12), 0), isFalse);
    expect(k.fitsColumn(const PlayingCard(Suit.hearts, 13), 0), isTrue);
  });

  test('ход из столбца открывает карту под ним', () {
    final k = Klondike.deal(3);
    k.columns[1]
      ..cards
          .setAll(0, const [PlayingCard(Suit.clubs, 5), PlayingCard(Suit.hearts, 1)])
      ..hidden = 1;
    k.apply(const KMove(FromColumn(1, 1), ToFoundation()));
    expect(k.foundations[Suit.hearts.index], 1);
    expect(k.columns[1].hidden, 0, reason: 'пятёрка треф открылась');
  });

  test('колода: по одной; пустая — сброс переворачивается обратно', () {
    final k = Klondike.deal(5);
    for (var i = 0; i < 24; i++) {
      k.apply(const KMove.draw());
    }
    expect(k.stock, isEmpty);
    expect(k.waste.length, 24);
    final firstDrawn = k.waste.first;
    k.apply(const KMove.draw());
    expect(k.waste, isEmpty);
    expect(k.stock.last, firstDrawn, reason: 'первая открытая снова сверху');
  });

  test('по три карты', () {
    final k = Klondike.deal(5, drawCount: 3);
    k.apply(const KMove.draw());
    expect(k.waste.length, 3);
    expect(k.stock.length, 21);
  });

  test('незаконный ход не проходит', () {
    final k = Klondike.deal(9);
    expect(k.isLegal(const KMove(FromWaste(), ToFoundation())), isFalse, reason: 'сброс пуст');
    expect(() => k.apply(const KMove(FromWaste(), ToFoundation())), throwsStateError);
  });

  test('отмена — копией: копия не меняется от ходов оригинала', () {
    final k = Klondike.deal(11);
    final before = k.copy();
    k.apply(const KMove.draw());
    expect(before.key(), isNot(k.key()));
    expect(before.stock.length, 24);
  });

  test('решатель: найденный путь проигрывается до победы законными ходами', () {
    var checked = 0;
    for (var seed = 1; seed <= 40 && checked < 5; seed++) {
      final r = solveKlondike(Klondike.deal(seed), maxNodes: 60000);
      if (r.result != SolveResult.solved) continue;
      final k = Klondike.deal(seed);
      for (final m in r.path) {
        expect(k.isLegal(m), isTrue, reason: 'seed $seed: $m');
        k.apply(m);
      }
      expect(k.won, isTrue, reason: 'seed $seed');
      checked++;
    }
    expect(checked, 5, reason: 'из 40 раздач решено меньше пяти — решатель сломан');
  });

  test('подсказка есть в начале партии', () {
    expect(hintKlondike(Klondike.deal(2)), isNotNull);
  });

  test('цели нажатия: сперва «дом», и любой законный ход достижим повторными нажатиями', () {
    var withTwo = 0;
    for (var seed = 1; seed <= 30; seed++) {
      final k = Klondike.deal(seed);
      for (var step = 0; step < 60 && !k.won; step++) {
        final legal = k.legalMoves();
        for (final m in legal.where((m) => !m.isDraw)) {
          final o = k.tapTargets(m.source!);
          if (k.isLegal(KMove(m.source!, const ToFoundation()))) {
            expect(o.first.target, isA<ToFoundation>(), reason: 'seed $seed: «дом» не первый');
          }
          final t = m.target!;
          final reachable = o.contains(m) ||
              (t is ToColumn && k.columns[t.column].isEmpty &&
                  o.any((x) => x.target is ToColumn && k.columns[(x.target as ToColumn).column].isEmpty));
          final pointless = m.source is FromColumn && (m.source as FromColumn).index == 0 &&
              t is ToColumn && k.columns[t.column].isEmpty;
          expect(reachable || pointless, isTrue, reason: 'seed $seed: ход $m не достать нажатием');
          if (o.length > 1) withTwo++;
        }
        if (legal.isEmpty) break;
        k.apply(legal[(seed * 7 + step) % legal.length]);
      }
    }
    expect(withTwo, greaterThan(0), reason: 'ни разу не встретилось двух целей — проба ничего не проверила');
  });

  test('запись хода туда и обратно — для продолжения шага тропы', () {
    var seen = 0;
    for (var seed = 1; seed <= 30; seed++) {
      final g = Klondike.deal(seed);
      for (var step = 0; step < 60 && !g.won; step++) {
        for (final m in g.legalMoves()) {
          expect(KMove.decode(m.encode()), m, reason: m.encode());
          seen++;
        }
        final h = hintKlondike(g);
        if (h == null) break;
        g.apply(h);
      }
    }
    expect(seen, greaterThan(500));
    expect(KMove.decode('чужое'), isNull);
    expect(KMove.decode('c9.0>f'), isNull);
  });

  test('учебка: ходы законные, идут подряд, колода не листается без конца', () {
    var shown = 0;
    for (var seed = 1; seed <= 40; seed++) {
      final g = Klondike.deal(seed);
      final plan = klondikeLesson(g, max: 8);
      expect(plan, isNotEmpty, reason: 'seed $seed');
      expect(plan.length, lessThanOrEqualTo(8));
      var at = g.copy();
      for (final s in plan) {
        expect(s.before.key(), at.key(), reason: 'шаги идут подряд');
        expect(at.isLegal(s.move), isTrue);
        at = at.copy()..apply(s.move);
      }
      expect(g.key(), Klondike.deal(seed).key(), reason: 'учебка не трогает партию');
      if (plan.any((s) => !s.move.isDraw)) shown++;
    }
    expect(shown, greaterThan(30), reason: 'учебка почти всегда показывает ход картой, а не только колоду');
  });
}
