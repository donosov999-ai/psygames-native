/// ПРАВИЛА «РАССТАНОВКИ»: тарелки с кусками ставят на стол, одинаковые куски
/// соседних тарелок съезжаются сами, полный круг одного вида уезжает.
///
/// Поток тарелок конечный и записан в уровне: та же партия после «Заново» — та же,
/// а прохождение доказано записанным решением (`tool/export_cake_place_levels.dart`).
library;

import 'dart:convert';

/// Кусков в полном круге и мест на тарелке.
const int circle = 6;

/// Сколько тарелок видно в руке.
const int handSize = 3;

/// Тарелка — виды кусков по возрастанию: одинаковые лежат рядом.
typedef Plate = List<int>;

class PlaceLevel {
  const PlaceLevel({
    required this.level,
    required this.cols,
    required this.rows,
    required this.goal,
    required this.blocked,
    required this.plates,
    required this.solution,
  });

  factory PlaceLevel.fromJson(Map<String, dynamic> j) => PlaceLevel(
        level: j['level'] as int,
        cols: j['cols'] as int,
        rows: j['rows'] as int,
        goal: j['goal'] as int,
        blocked: (j['blocked'] as List).cast<int>().toSet(),
        plates: [for (final p in j['plates'] as List) (p as List).cast<int>()],
        solution: (j['solution'] as List).cast<int>(),
      );

  final int level;
  final int cols;
  final int rows;

  /// Сколько кругов собрать.
  final int goal;

  /// Занятые места стола: поставить туда нельзя, через них куски не ходят.
  final Set<int> blocked;

  /// Все тарелки партии по порядку.
  final List<Plate> plates;

  /// Доказанное прохождение парами «место в руке, клетка».
  final List<int> solution;

  int get cells => cols * rows;

  /// Тарелок в записанном прохождении — от них считаются звёзды.
  int get reference => solution.length ~/ 2;

  Map<String, dynamic> toJson() => {
        'level': level, 'cols': cols, 'rows': rows, 'goal': goal,
        'blocked': blocked.toList()..sort(),
        'plates': plates, 'solution': solution,
      };
}

class PlaceLevelSet {
  PlaceLevelSet(this.levels);

  factory PlaceLevelSet.fromJsonString(String raw) => PlaceLevelSet([
        for (final row in (jsonDecode(raw) as Map<String, dynamic>)['levels'] as List)
          PlaceLevel.fromJson(row as Map<String, dynamic>),
      ]);

  final List<PlaceLevel> levels;

  /// За последним уровнем — по кругу последняя десятка.
  PlaceLevel byLevel(int level) {
    if (level <= levels.length) return levels[level < 1 ? 0 : level - 1];
    final tail = levels.length < 10 ? levels.length : 10;
    return levels[levels.length - tail + (level - levels.length - 1) % tail];
  }
}

/// Партия: стол, рука и сколько собрано. Неизменяемая — отмена хранит прежние.
class PlaceGame {
  const PlaceGame._(this.level, this.table, this.hand, this.next, this.done);

  factory PlaceGame.start(PlaceLevel level) => PlaceGame._(
        level,
        List.filled(level.cells, const []),
        [for (var i = 0; i < handSize; i++) i < level.plates.length ? i : null],
        handSize,
        0,
      );

  factory PlaceGame.fromJson(PlaceLevel level, Map<String, dynamic> j) {
    final table = [for (final p in j['table'] as List) (p as List).cast<int>()];
    final hand = (j['hand'] as List).cast<int?>();
    final next = j['next'] as int, done = j['done'] as int;
    if (table.length != level.cells || hand.length != handSize || next < handSize || done < 0 ||
        table.any((p) => p.length > circle) ||
        hand.any((i) => i != null && (i < 0 || i >= level.plates.length)) ||
        level.blocked.any((c) => table[c].isNotEmpty)) {
      throw const FormatException('Invalid placement checkpoint');
    }
    return PlaceGame._(level, table, hand, next, done);
  }

  Map<String, dynamic> toJson() => {'table': table, 'hand': hand, 'next': next, 'done': done};

  final PlaceLevel level;

  /// Пустой список — свободная клетка.
  final List<Plate> table;

  /// Номера тарелок уровня в руке; `null` — место пусто, поток кончился.
  final List<int?> hand;

  /// Номер следующей тарелки потока.
  final int next;

  /// Собрано кругов.
  final int done;

  Plate? handPlate(int slot) => hand[slot] == null ? null : level.plates[hand[slot]!];

  /// Тарелок осталось: в руке и в потоке.
  int get left =>
      hand.whereType<int>().length + (level.plates.length - next).clamp(0, level.plates.length);

  int get used => level.plates.length - left;

  bool isFree(int cell) => table[cell].isEmpty && !level.blocked.contains(cell);

  bool canPlace(int slot, int cell) =>
      !won && slot >= 0 && slot < handSize && hand[slot] != null &&
      cell >= 0 && cell < table.length && isFree(cell);

  bool get won => done >= level.goal;

  /// Ставить некуда или нечего.
  bool get lost => !won && (left == 0 || !List.generate(table.length, isFree).contains(true));

  /// Поставить тарелку. Возвращает КАДРЫ: стол после постановки и после каждого
  /// переезда кусков; последний кадр — итог хода. `null` — ход невозможен.
  List<PlaceGame>? place(int slot, int cell) {
    if (!canPlace(slot, cell)) return null;
    final hand = [...this.hand];
    final plate = level.plates[hand[slot]!];
    hand[slot] = next < level.plates.length ? next : null;
    var at = PlaceGame._(level, [...table]..[cell] = plate, hand, next + 1, done);
    final frames = [at];
    while (true) {
      final after = at._step(cell);
      if (after == null) return frames;
      frames.add(at = after);
    }
  }

  /// Соседи по стороне.
  Iterable<int> neighbours(int cell) sync* {
    final c = cell % level.cols, r = cell ~/ level.cols;
    if (r > 0) yield cell - level.cols;
    if (c > 0) yield cell - 1;
    if (c < level.cols - 1) yield cell + 1;
    if (r < level.rows - 1) yield cell + level.cols;
  }

  /// Один переезд: куски одного вида со всех связанных тарелок едут на ту, где их
  /// больше; поровну — на только что поставленную. Полный круг уезжает.
  ///
  /// Переезды кончаются всегда: кусок едет только туда, где их не меньше, и сумма
  /// квадратов «сколько кусков вида на тарелке» каждый раз растёт.
  PlaceGame? _step(int placed) {
    // Полный круг уезжает прежде любых переездов.
    for (var i = 0; i < table.length; i++) {
      final p = table[i];
      if (p.length == circle && p.first == p.last) {
        return PlaceGame._(level, [...table]..[i] = const [], hand, next, done + 1);
      }
    }
    ({int type, int to, int sum, List<int> from})? best;
    final types = <int>{for (final p in table) ...p}.toList()..sort();
    for (final type in types) {
      final seen = <int>{};
      for (var start = 0; start < table.length; start++) {
        if (seen.contains(start) || !table[start].contains(type)) continue;
        final group = [start];
        seen.add(start);
        for (var i = 0; i < group.length; i++) {
          for (final n in neighbours(group[i])) {
            if (table[n].contains(type) && seen.add(n)) group.add(n);
          }
        }
        if (group.length < 2) continue;
        final sum = group.fold(0, (s, c) => s + _count(c, type));
        if (best != null && sum <= best.sum) continue;
        final targets = [...group]..sort((a, b) {
            final d = _count(b, type) - _count(a, type);
            if (d != 0) return d;
            if (a == placed || b == placed) return a == placed ? -1 : 1;
            return a - b;
          });
        for (final to in targets) {
          if (table[to].length >= circle) continue;
          final from = [
            for (final c in group)
              if (c != to && _count(c, type) <= _count(to, type)) c,
          ]..sort((a, b) => _distance(a, to) != _distance(b, to) ? _distance(a, to) - _distance(b, to) : a - b);
          if (from.isEmpty) continue;
          best = (type: type, to: to, sum: sum, from: from);
          break;
        }
      }
    }
    if (best == null) return null;
    final after = [for (final p in table) [...p]];
    for (final c in best.from) {
      while (after[best.to].length < circle && after[c].remove(best.type)) {
        after[best.to].add(best.type);
      }
    }
    after[best.to].sort();
    return PlaceGame._(level, after, hand, next, done);
  }

  int _count(int cell, int type) => table[cell].where((t) => t == type).length;

  int _distance(int a, int b) =>
      (a % level.cols - b % level.cols).abs() + (a ~/ level.cols - b ~/ level.cols).abs();
}

/// Звёзды — за тарелки: три, если их ушло не больше, чем в записанном прохождении
/// плюс две; две — до полутора; иначе одна.
int placeStars(int used, int reference) =>
    used <= reference + 2 ? 3 : used <= (reference * 1.5).ceil() ? 2 : 1;
