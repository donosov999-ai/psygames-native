import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/card_solitaire/klondike.dart' hide Column;

/// Ключ карты на экране «Косынки».
Key klondikeKeyOf(Source s) => switch (s) {
      FromWaste() => const Key('klondike-waste'),
      FromColumn(:final column, :final index) => Key('klondike-card-$column-$index'),
      FromFoundation(:final suit) => Key('klondike-home-${suit.name}'),
    };

List<Source> _sources(Klondike g) => [
      if (g.waste.isNotEmpty) const FromWaste(),
      for (final suit in Suit.values)
        if (g.foundations[suit.index] > 0) FromFoundation(suit),
      for (var c = 0; c < 7; c++)
        for (var i = g.columns[c].hidden; i < g.columns[c].cards.length; i++) FromColumn(c, i),
    ];

/// Шаг пути нажатиями: `null` — нажать колоду, иначе карта-источник и номер цели
/// в [Klondike.tapTargets] (0 — первое нажатие, 1 — повторное и т. д.).
typedef KlondikeTap = ({Source source, int target})?;

/// Путь к победе одними нажатиями — как играет человек на экране. Карту, только что
/// переложенную с выбором из нескольких целей, следующим нажатием не трогаем: экран
/// понял бы его как «к следующей цели». `null` — за [maxNodes] узлов не нашёл.
List<KlondikeTap>? klondikeTapPath(Klondike start, {int maxNodes = 400000}) {
  final seen = <String>{};
  var nodes = 0;
  List<KlondikeTap>? dfs(Klondike g, PlayingCard? busy) {
    if (g.won) return [];
    if (++nodes > maxNodes || !seen.add(g.key())) return null;
    final moves = <(KlondikeTap, KMove)>[
      for (final s in _sources(g))
        if (g.cardsOf(s)!.first != busy)
          for (final (i, m) in g.tapTargets(s).indexed) ((source: s, target: i), m),
      if (g.canDraw()) (null, const KMove.draw()),
    ];
    moves.sort((a, b) => (b.$2.target is ToFoundation ? 1 : 0) - (a.$2.target is ToFoundation ? 1 : 0));
    for (final (tap, m) in moves) {
      final next = tap != null && g.tapTargets(tap.source).length > 1 ? g.cardsOf(tap.source)!.first : null;
      final rest = dfs(g.copy()..apply(m), next);
      if (rest != null) return [tap, ...rest];
    }
    return null;
  }

  return dfs(start, null);
}

/// Нажатие по видимой полоске карты у верхнего края — центр закрыт картой сверху.
Future<void> tapKlondikeCard(WidgetTester t, Source s) async {
  final f = find.byKey(klondikeKeyOf(s));
  expect(f, findsWidgets, reason: 'нет ${klondikeKeyOf(s)}');
  final r = t.getRect(f.last);
  await t.tapAt(Offset(r.center.dx, r.top + 6));
  await t.pump(const Duration(milliseconds: 40));
}

/// Выполнить шаг пути на экране: колоду или карту нужное число раз.
Future<void> playKlondikeTap(WidgetTester t, Klondike shown, KlondikeTap tap) async {
  // Экран меняет партию на месте — снимок берём до первого нажатия.
  final before = shown.copy();
  if (tap == null) {
    await t.tap(find.byKey(const Key('klondike-stock')), warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 40));
    return;
  }
  final card = before.cardsOf(tap.source)!.first;
  await tapKlondikeCard(t, tap.source);
  for (var i = 0; i < tap.target; i++) {
    // После хода карта лежит в другом месте: ищем её там и жмём ещё раз.
    final at = before.copy()..apply(before.tapTargets(tap.source)[i]);
    await tapKlondikeCard(t, _locate(at, card));
  }
}

Source _locate(Klondike g, PlayingCard card) {
  for (var c = 0; c < 7; c++) {
    final i = g.columns[c].cards.indexOf(card);
    if (i >= 0) return FromColumn(c, i);
  }
  return FromFoundation(card.suit);
}
