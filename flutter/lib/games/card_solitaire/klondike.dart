/// «КОСЫНКА» — правила без экрана: раздача по сиду, законные ходы, отмена, победа, решатель.
///
/// Основа — правила классического пасьянса (Klondike): 7 столбцов, в каждом сверху одна
/// открытая карта; в столбцах — по убыванию с чередованием цвета, на пустое место только
/// король; в «дома» — по масти от туза к королю. Пример движка Flame (MIT,
/// `flame-engine/flame/doc/tutorials/klondike`) прочитан как справка по разбиению на
/// стопки; код здесь свой и без Flame — правила проверяются пробами без экрана.
library;

import 'dart:math';

/// Масть. Порядок задаёт цвет: чётные — чёрные, нечётные — красные.
enum Suit { spades, hearts, clubs, diamonds }

extension SuitColor on Suit {
  bool get red => this == Suit.hearts || this == Suit.diamonds;
  String get glyph => const ['♠', '♥', '♣', '♦'][index];
}

/// Карта: масть и достоинство 1 (туз) … 13 (король). Открыта ли — хранится в столбце.
class PlayingCard {
  const PlayingCard(this.suit, this.rank);
  final Suit suit;
  final int rank;

  int get id => suit.index * 13 + rank - 1;
  bool get red => suit.red;

  static const _ranks = ['A', '2', '3', '4', '5', '6', '7', '8', '9', '10', 'J', 'Q', 'K'];
  String get rankLabel => _ranks[rank - 1];

  @override
  bool operator ==(Object other) => other is PlayingCard && other.id == id;
  @override
  int get hashCode => id;
  @override
  String toString() => '$rankLabel${suit.glyph}';
}

/// Столбец: карты снизу вверх; первые [hidden] — рубашкой вверх.
class Column {
  Column(this.cards, this.hidden);
  final List<PlayingCard> cards;
  int hidden;

  bool get isEmpty => cards.isEmpty;
  PlayingCard? get top => cards.isEmpty ? null : cards.last;
  Column copy() => Column(List.of(cards), hidden);
}

/// Откуда берётся карта или стопка.
sealed class Source {
  const Source();
}

class FromWaste extends Source {
  const FromWaste();
  @override
  bool operator ==(Object other) => other is FromWaste;
  @override
  int get hashCode => 1;
}

class FromColumn extends Source {
  const FromColumn(this.column, this.index);
  final int column;

  /// С какой карты столбца берётся стопка (до верха).
  final int index;
  @override
  bool operator ==(Object other) => other is FromColumn && other.column == column && other.index == index;
  @override
  int get hashCode => Object.hash(column, index);
}

class FromFoundation extends Source {
  const FromFoundation(this.suit);
  final Suit suit;
  @override
  bool operator ==(Object other) => other is FromFoundation && other.suit == suit;
  @override
  int get hashCode => Object.hash('f', suit);
}

/// Куда кладётся.
sealed class Target {
  const Target();
}

class ToColumn extends Target {
  const ToColumn(this.column);
  final int column;
  @override
  bool operator ==(Object other) => other is ToColumn && other.column == column;
  @override
  int get hashCode => column;
}

class ToFoundation extends Target {
  const ToFoundation();
  @override
  bool operator ==(Object other) => other is ToFoundation;
  @override
  int get hashCode => 99;
}

/// Ход. [draw] — открыть карты колоды (или перевернуть сброс обратно, когда колода пуста).
class KMove {
  const KMove.draw()
      : source = null,
        target = null;
  const KMove(Source this.source, Target this.target);
  final Source? source;
  final Target? target;
  bool get isDraw => source == null;

  @override
  bool operator ==(Object other) => other is KMove && other.source == source && other.target == target;
  @override
  int get hashCode => Object.hash(source, target);
  @override
  String toString() => isDraw ? 'draw' : '$source→$target';

  /// Короткая запись хода для сохранения партии: `d`, `w>f`, `c3.2>c5`, `f1>c0`.
  String encode() {
    if (isDraw) return 'd';
    final s = switch (source!) {
      FromWaste() => 'w',
      FromColumn(:final column, :final index) => 'c$column.$index',
      FromFoundation(:final suit) => 'f${suit.index}',
    };
    final t = switch (target!) {
      ToFoundation() => 'f',
      ToColumn(:final column) => 'c$column',
    };
    return '$s>$t';
  }

  /// Обратное к [encode]; чужая строка — `null`, а не исключение.
  static KMove? decode(String code) {
    if (code == 'd') return const KMove.draw();
    final m = RegExp(r'^(w|c([0-6])\.(\d+)|f([0-3]))>(f|c([0-6]))$').firstMatch(code);
    if (m == null) return null;
    final Source s = m.group(1) == 'w'
        ? const FromWaste()
        : m.group(2) != null
            ? FromColumn(int.parse(m.group(2)!), int.parse(m.group(3)!))
            : FromFoundation(Suit.values[int.parse(m.group(4)!)]);
    final Target t = m.group(5) == 'f' ? const ToFoundation() : ToColumn(int.parse(m.group(6)!));
    return KMove(s, t);
  }
}

/// Положение партии. Копируется целиком для отмены — 52 карты, это дёшево.
class Klondike {
  Klondike._(this.stock, this.waste, this.foundations, this.columns, this.drawCount);

  /// Раздача по сиду: одна и та же у всех и на всех устройствах (свой ГПСЧ, не `Random`).
  factory Klondike.deal(int seed, {int drawCount = 1}) {
    final deck = [for (final s in Suit.values) for (var r = 1; r <= 13; r++) PlayingCard(s, r)];
    final rng = _Lcg(seed);
    for (var i = deck.length - 1; i > 0; i--) {
      final j = rng.next(i + 1);
      final t = deck[i];
      deck[i] = deck[j];
      deck[j] = t;
    }
    var k = 0;
    final cols = <Column>[];
    for (var c = 0; c < 7; c++) {
      cols.add(Column([for (var i = 0; i <= c; i++) deck[k++]], c));
    }
    // Колода — остаток; берём сверху (с конца списка).
    return Klondike._(deck.sublist(k), [], [0, 0, 0, 0], cols, drawCount);
  }

  final List<PlayingCard> stock;
  final List<PlayingCard> waste;

  /// Сколько карт уже в «доме» каждой масти (по индексу [Suit]).
  final List<int> foundations;
  final List<Column> columns;

  /// Открывать по 1 или по 3 карты.
  final int drawCount;

  Klondike copy() => Klondike._(List.of(stock), List.of(waste), List.of(foundations),
      [for (final c in columns) c.copy()], drawCount);

  bool get won => foundations.every((n) => n == 13);

  PlayingCard? get wasteTop => waste.isEmpty ? null : waste.last;

  /// Карта сверху «дома» масти.
  PlayingCard? foundationTop(Suit s) => foundations[s.index] == 0 ? null : PlayingCard(s, foundations[s.index]);

  bool canDraw() => stock.isNotEmpty || waste.isNotEmpty;

  /// Можно ли положить [card] в «дом».
  bool fitsFoundation(PlayingCard card) => foundations[card.suit.index] == card.rank - 1;

  /// Можно ли положить [card] на столбец [col].
  bool fitsColumn(PlayingCard card, int col) {
    final top = columns[col].top;
    if (top == null) return card.rank == 13;
    return top.red != card.red && top.rank == card.rank + 1;
  }

  /// Карты, которые берёт [source] (снизу вверх).
  List<PlayingCard>? cardsOf(Source source) {
    switch (source) {
      case FromWaste():
        return waste.isEmpty ? null : [waste.last];
      case FromFoundation(:final suit):
        final top = foundationTop(suit);
        return top == null ? null : [top];
      case FromColumn(:final column, :final index):
        final c = columns[column];
        if (index < c.hidden || index >= c.cards.length) return null;
        return c.cards.sublist(index);
    }
  }

  bool isLegal(KMove m) {
    if (m.isDraw) return canDraw();
    final cards = cardsOf(m.source!);
    if (cards == null) return false;
    switch (m.target!) {
      case ToFoundation():
        return cards.length == 1 && m.source is! FromFoundation && fitsFoundation(cards.first);
      case ToColumn(:final column):
        final from = m.source;
        if (from is FromColumn && from.column == column) return false;
        return fitsColumn(cards.first, column);
    }
  }

  /// Сделать ход. Незаконный — исключение: экран проверяет [isLegal] заранее.
  void apply(KMove m) {
    if (!isLegal(m)) throw StateError('Illegal move $m');
    if (m.isDraw) {
      if (stock.isEmpty) {
        stock.addAll(waste.reversed);
        waste.clear();
      } else {
        for (var i = 0; i < drawCount && stock.isNotEmpty; i++) {
          waste.add(stock.removeLast());
        }
      }
      return;
    }
    final cards = cardsOf(m.source!)!;
    switch (m.source!) {
      case FromWaste():
        waste.removeLast();
      case FromFoundation(:final suit):
        foundations[suit.index]--;
      case FromColumn(:final column, :final index):
        final c = columns[column];
        c.cards.removeRange(index, c.cards.length);
        if (c.hidden >= c.cards.length && c.hidden > 0) c.hidden = c.cards.length - 1;
        if (c.cards.isEmpty) c.hidden = 0;
    }
    switch (m.target!) {
      case ToFoundation():
        foundations[cards.first.suit.index]++;
      case ToColumn(:final column):
        columns[column].cards.addAll(cards);
    }
  }

  /// Куда может уйти [source] при нажатии — по порядку: «дом», столбцы с картами
  /// слева направо, одно пустое место (пустые места равноценны). Первая цель —
  /// ход по нажатию, повторное нажатие на ту же карту ведёт к следующей.
  List<KMove> tapTargets(Source source) {
    final out = <KMove>[];
    final home = KMove(source, const ToFoundation());
    if (isLegal(home)) out.add(home);
    KMove? empty;
    for (var c = 0; c < 7; c++) {
      final m = KMove(source, ToColumn(c));
      if (!isLegal(m)) continue;
      if (columns[c].isEmpty) {
        empty ??= m;
      } else {
        out.add(m);
      }
    }
    // Король, который уже лежит на пустом месте, на другое пустое не перекладывается.
    final from = source;
    final kingAlone = from is FromColumn && from.index == 0;
    if (empty != null && !kingAlone) out.add(empty);
    return out;
  }

  /// Все законные ходы, кроме бессмысленных (король с пустого места на пустое место).
  List<KMove> legalMoves() {
    final out = <KMove>[];
    final w = wasteTop;
    if (w != null) {
      if (fitsFoundation(w)) out.add(const KMove(FromWaste(), ToFoundation()));
      for (var c = 0; c < 7; c++) {
        if (fitsColumn(w, c)) out.add(KMove(const FromWaste(), ToColumn(c)));
      }
    }
    for (var c = 0; c < 7; c++) {
      final col = columns[c];
      if (col.isEmpty) continue;
      if (fitsFoundation(col.top!)) out.add(KMove(FromColumn(c, col.cards.length - 1), const ToFoundation()));
      for (var i = col.hidden; i < col.cards.length; i++) {
        final card = col.cards[i];
        for (var d = 0; d < 7; d++) {
          if (d == c || !fitsColumn(card, d)) continue;
          if (card.rank == 13 && i == 0 && columns[d].isEmpty) continue;
          out.add(KMove(FromColumn(c, i), ToColumn(d)));
        }
      }
    }
    for (final s in Suit.values) {
      final top = foundationTop(s);
      if (top == null) continue;
      for (var d = 0; d < 7; d++) {
        if (fitsColumn(top, d)) out.add(KMove(FromFoundation(s), ToColumn(d)));
      }
    }
    if (canDraw()) out.add(const KMove.draw());
    return out;
  }

  /// Ключ положения для решателя: открытые части столбцов, колода, сброс, дома.
  String key() {
    final b = StringBuffer();
    for (final f in foundations) {
      b.writeCharCode(65 + f);
    }
    b.write('|');
    for (final c in stock) {
      b.writeCharCode(48 + c.id);
    }
    b.write('|');
    for (final c in waste) {
      b.writeCharCode(48 + c.id);
    }
    final cols = [
      for (final c in columns)
        '${c.hidden}:${String.fromCharCodes(c.cards.map((x) => 48 + x.id))}',
    ]..sort();
    b.write('|');
    b.writeAll(cols, '/');
    return b.toString();
  }
}

/// Линейный конгруэнтный генератор: одна и та же раздача на любом устройстве и в вебе.
class _Lcg {
  _Lcg(int seed) : _s = seed & 0x7fffffff;
  int _s;
  int next(int n) {
    _s = (_s * 1103515245 + 12345) & 0x7fffffff;
    return (_s >> 8) % n;
  }
}

/// Итог решателя.
enum SolveResult { solved, unsolvable, unknown }

/// Решатель «зрячий»: видит закрытые карты. Отвечает на вопрос «выигрышна ли раздача»,
/// а не играет за человека. Поиск в глубину с запоминанием положений и порядком ходов:
/// сперва в дом, потом открывающие закрытую карту, потом прочие, колода — последней.
({SolveResult result, List<KMove> path, int nodes}) solveKlondike(Klondike start, {int maxNodes = 200000}) {
  final seen = <String>{};
  final path = <KMove>[];
  var nodes = 0;
  var cut = false;

  int score(Klondike k, KMove m) {
    if (m.isDraw) return 100;
    final t = m.target!;
    final s = m.source!;
    if (t is ToFoundation) return 0;
    if (s is FromColumn) {
      final c = k.columns[s.column];
      if (s.index == c.hidden && c.hidden > 0) return 10; // откроет карту
      if (s.index == 0) return 30; // освобождает столбец
      return 60;
    }
    if (s is FromWaste) return 20;
    return 80; // из дома обратно
  }

  bool dfs(Klondike k) {
    if (k.won) return true;
    if (++nodes > maxNodes) {
      cut = true;
      return false;
    }
    // Безопасное в дом: туз и двойка всегда, остальное — когда обе карты противоположного
    // цвета на ступень ниже уже дома (тогда карта никому в столбцах не нужна).
    final moves = k.legalMoves()
      ..removeWhere((m) {
        final s = m.source;
        if (s is FromColumn && m.target is ToColumn) {
          // Перенос части стопки без открытия и без освобождения — только если ниже лежит
          // карта, которую надо достать в дом.
          final c = k.columns[s.column];
          if (s.index > c.hidden) {
            final under = c.cards[s.index - 1];
            return !k.fitsFoundation(under);
          }
        }
        return false;
      })
      ..sort((a, b) => score(k, a).compareTo(score(k, b)));
    for (final m in moves) {
      final next = k.copy()..apply(m);
      final key = next.key();
      if (!seen.add(key)) continue;
      path.add(m);
      if (dfs(next)) return true;
      path.removeLast();
      if (cut) return false;
    }
    return false;
  }

  final ok = dfs(start.copy());
  return (
    result: ok ? SolveResult.solved : (cut ? SolveResult.unknown : SolveResult.unsolvable),
    path: List.of(path),
    nodes: nodes,
  );
}

/// Простая подсказка для человека: лучший по порядку решателя ход без перебора.
KMove? hintKlondike(Klondike k) {
  final moves = k.legalMoves();
  KMove? best;
  var bestScore = 1 << 30;
  for (final m in moves) {
    var s = 100;
    if (m.isDraw) {
      s = 90;
    } else if (m.target is ToFoundation) {
      s = 0;
    } else if (m.source is FromColumn) {
      final src = m.source as FromColumn;
      final c = k.columns[src.column];
      if (src.index == c.hidden && c.hidden > 0) {
        s = 10;
      } else if (src.index == 0) {
        s = 70;
      } else {
        continue; // перекладывание без пользы — не подсказываем
      }
    } else if (m.source is FromWaste) {
      s = 20;
    } else {
      continue;
    }
    if (s < bestScore) {
      bestScore = s;
      best = m;
    }
  }
  return best;
}

/// Генерация номера раздачи для уровня, если готового списка нет: сид от уровня.
int seedForLevel(int level) => 1000003 * level + 17;

/// Случайный сид для «Новой раздачи».
int randomSeed() => Random().nextInt(0x7fffffff);

/// Учебка: до [max] ходов подсказки от данного расклада. Каждый шаг — расклад ДО хода
/// и сам ход, чтобы на доске была видна подсвеченная карта. Решатель здесь не нужен:
/// учебка показывает правила хода, а не решение партии.
List<({Klondike before, KMove move})> klondikeLesson(Klondike from, {int max = 8}) {
  final g = from.copy();
  final out = <({Klondike before, KMove move})>[];
  var draws = 0;
  while (out.length < max && !g.won) {
    final m = hintKlondike(g);
    if (m == null) break;
    // Колоду листают не больше одного круга подряд: дальше учить нечему.
    draws = m.isDraw ? draws + 1 : 0;
    if (draws > g.stock.length + g.waste.length + 1) break;
    out.add((before: g.copy(), move: m));
    g.apply(m);
  }
  return out;
}
