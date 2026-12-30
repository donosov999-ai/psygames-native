import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/world_loops/boards.dart';
import 'package:psygames_flutter/games/world_loops/model.dart';
import 'package:psygames_flutter/games/world_loops/sudoku_rules.dart';

/// Обычное решённое поле: на нём видно, что условие проверяется отдельно.
const _solved =
    '123456789456789123789123456214365897365897214897214365531642978642978531978531642';

LoopBoard _board(
  List<LoopClue> clues, {
  Set<int> shaded = const {},
  int w = 9,
}) => LoopBoard(
  w: w,
  h: w,
  clues: clues,
  shaded: shaded,
  blocked: {
    if (w == 10)
      for (var i = 0; i < 10; i++) ...[i, i * 10],
  },
);

LoopClue _path(List<int> cells, [String kind = 'path']) =>
    LoopClue(kind, cells.first, text: cells.join('.'));

/// Цифры в названных клетках, остальные пусты.
List<int> _put(Map<int, int> digits, [int size = 81]) => [
  for (var c = 0; c < size; c++) digits[c] ?? 0,
];

void main() {
  void rule(
    SudokuRule r,
    String what,
    LoopBoard b,
    Map<int, int> good,
    Map<int, int> bad,
  ) => test('${r.ww} ${r.slug}: $what', () {
    final size = b.grid.size;
    expect(SudokuJudge(r, b).ok(_put(good, size)), isTrue, reason: 'верно');
    expect(SudokuJudge(r, b).ok(_put(bad, size)), isFalse, reason: 'неверно');
    // Неверный пример не ломает само судоку: отказ именно за условие.
    expect(SudokuJudge(r, b, plain: true).ok(_put(bad, size)), isTrue);
  });

  // Дорожка по строке: клетки 0…5; разные блоки сами по себе ни при чём.
  Map<int, int> row(String s) => {
    for (final (i, c) in s.split('').indexed) i: int.parse(c),
  };
  final four = _path([0, 10, 20, 30]); // Наискосок: повтор возможен.
  Map<int, int> slope(int a, int b, int c, int d) => {
    0: a, 10: b, 20: c, 30: d, //
  };

  rule(
    SudokuRule.entropic,
    'проверяется каждая тройка подряд',
    _board([four]),
    slope(1, 4, 7, 1),
    slope(1, 4, 7, 8),
  );
  rule(
    SudokuRule.missingArrow,
    'сумма стоит на одном из концов',
    _board([_path([0, 1, 2])]),
    row('235'),
    row('236'),
  );
  rule(
    SudokuRule.missingThermo,
    'растёт по каждой ветви от открытого конца',
    _board([const LoopClue('tree', 0, text: '0.1.2/1.10')]),
    {0: 1, 1: 4, 2: 6, 10: 5},
    {0: 1, 1: 4, 2: 6, 10: 3},
  );
  rule(
    SudokuRule.noThree,
    'три подряд одной чётности нельзя',
    _board([_path([0, 1, 2])]),
    row('258'),
    row('135'),
  );
  rule(
    SudokuRule.apartLine,
    'соседние по линии не идут подряд',
    _board([_path([0, 1, 2])]),
    row('142'),
    row('145'),
  );
  rule(
    SudokuRule.tunnel,
    'внутри меньше обоих концов, шаг не больше 3',
    _board([_path([0, 1, 2, 3])]),
    row('7546'),
    row('6748'),
  );
  rule(
    SudokuRule.tunnel,
    'шаг 4 запрещён',
    _board([_path([0, 1, 2, 3])]),
    row('7546'),
    row('8436'),
  );
  rule(
    SudokuRule.slot,
    'сдвиг по кругу можно, разворот нельзя',
    _board([_path([0, 1, 2, 3], 'same'), _path([31, 32, 33, 34], 'same')]),
    {...row('1234'), 31: 3, 32: 4, 33: 1, 34: 2},
    {...row('1234'), 31: 4, 32: 3, 33: 2, 34: 1},
  );
  rule(
    SudokuRule.trishula,
    'среднее не округляется',
    _board([const LoopClue('fork', 0, text: '0.1.2/30.40.50')]),
    {...row('135'), 30: 5, 40: 3, 50: 1},
    {...row('136'), 30: 6, 40: 3, 50: 1},
  );
  rule(
    SudokuRule.consecutive,
    'под кругом разность 1, без круга можно любую',
    _board([const LoopClue('dot', 0)]),
    {0: 4, 1: 5, 9: 6, 10: 7},
    {0: 4, 1: 6},
  );
  rule(
    SudokuRule.transparent,
    'разность 1 или вдвое',
    _board([const LoopClue('dot', 0)]),
    {0: 3, 1: 6},
    {0: 3, 1: 7},
  );
  rule(
    SudokuRule.termination,
    'отмечены все пары: 2 и 5 без нуля нельзя',
    _board([const LoopClue('dot', 0)]),
    {0: 4, 1: 6},
    {0: 4, 1: 6, 9: 2, 10: 5},
  );
  rule(
    SudokuRule.squares,
    '16 — квадрат, 61 — нет',
    _board([const LoopClue('dot', 0)]),
    {0: 1, 1: 6},
    {0: 6, 1: 1},
  );
  const rings = [LoopClue('ring', 0), LoopClue('ring', 30), LoopClue('ring', 60)];
  rule(
    SudokuRule.enemies,
    'в кругах все цифры разные',
    _board(rings),
    {0: 2, 30: 3, 60: 7},
    {0: 2, 30: 3, 60: 2},
  );
  rule(
    SudokuRule.friends,
    'в кругах одна цифра',
    _board(rings),
    {0: 2, 30: 2, 60: 2},
    {0: 2, 30: 2, 60: 3},
  );
  // У клетки 11 соседи 2, 10, 12, 20: 10 и 12 в разных блоках не бывает равны,
  // а 2 и 12 — могут.
  rule(
    SudokuRule.sameNeighbours,
    'два соседа отмеченной клетки равны',
    _board([const LoopClue('ring', 11)]),
    {2: 4, 10: 1, 12: 4, 20: 6},
    {2: 4, 10: 1, 12: 5, 20: 6},
  );
  rule(
    SudokuRule.mirror,
    'поворот вокруг центра, а не отражение',
    _board(const [], shaded: const {0, 1, 80, 79}),
    {0: 5, 80: 5, 1: 3, 79: 3},
    {0: 5, 80: 3, 1: 3, 79: 5},
  );
  test('WW-324 sudoku-escape: из центра по нечётным ко всем краям', () {
    final judge = SudokuJudge(SudokuRule.escape, _board(const []));
    final open = _put(const {});
    expect(judge.ok(open), isTrue);
    // Чётные кольцом вокруг центра закрывают все пути.
    final shut = [...open]
      ..[31] = 2
      ..[39] = 4
      ..[41] = 6
      ..[49] = 8;
    expect(judge.ok(shut), isFalse);
    expect(SudokuJudge(SudokuRule.escape, _board(const []), plain: true).ok(shut), isTrue);
    // Угол считается за обе стороны: путь 40…0 и 40…80.
    final corner = [
      for (var c = 0; c < 81; c++)
        const {0, 9, 18, 27, 36, 37, 38, 39, 40, 41, 42, 43, 44, 53, 62, 71, 80}
                .contains(c)
            ? 0
            : 2,
    ];
    final paths = SudokuJudge(SudokuRule.escape, _board(const []));
    expect(paths.checks[40].single.$2(corner), isTrue);
  });
  rule(
    SudokuRule.diagonalApart,
    '4 и 5 рядом можно, наискосок — нет',
    _board(const []),
    {0: 4, 1: 5},
    {0: 4, 10: 5},
  );
  rule(
    SudokuRule.search6,
    'шестёрка ровно на названном шаге',
    _board([const LoopClue('arr', 0, text: 'r')]),
    {0: 3, 3: 6},
    {0: 3, 2: 6},
  );
  rule(
    SudokuRule.weighted,
    'тёмная клетка считается дважды',
    _board(
      [const LoopClue('cage', 0, n: 11, text: '0.1')],
      shaded: const {1},
    ),
    {0: 3, 1: 4},
    {0: 4, 1: 3},
  );
  rule(
    SudokuRule.sandwich,
    'названы цифры между двумя чётными, а не сумма',
    _board([const LoopClue('list', 10, text: '7')], w: 10),
    {11: 2, 12: 7, 13: 4},
    {11: 2, 12: 5, 13: 4},
  );

  test('обычное решение без условия принимается, с условием — нет', () {
    final v = [for (final c in _solved.split('')) int.parse(c)];
    expect(SudokuJudge(SudokuRule.diagonalApart, _board(const []), plain: true).ok(v), isTrue);
    expect(SudokuJudge(SudokuRule.diagonalApart, _board(const [])).ok(v), isFalse);
  });

  test('верная часть ответа не названа ошибкой, условие на каждой доске нужно', () {
    final rnd = Random(312);
    for (final rule in SudokuRule.values) {
      for (final b in [worldLessonBoard(rule), ...worldBoards(rule)]) {
        final judge = SudokuJudge(rule, b), full = rule.answer(b).cells;
        expect(judge.ok(full), isTrue, reason: '${rule.slug} ${b.encode()}');
        for (var k = 0; k < 8; k++) {
          final hide = rnd.nextDouble();
          final part = [
            for (var c = 0; c < b.grid.size; c++)
              judge.given.contains(c) || rnd.nextDouble() > hide ? full[c] : 0,
          ];
          expect(judge.ok(part), isTrue, reason: '${rule.slug} $part');
        }
        final from = rule.start(b).cells.sublist(0, b.grid.size);
        expect(_count(judge, from), 1, reason: '${rule.slug} один ответ');
        if (rule.shapeOnly) continue;
        expect(
          _count(SudokuJudge(rule, b, plain: true), from),
          2,
          reason: '${rule.slug}: без условия ответов больше одного',
        );
      }
    }
  });

  test('соседнее верное судоку, где нарушено только условие, не принимается', () {
    final log = StringBuffer();
    for (final rule in SudokuRule.values.skip(SudokuRule.outside.index).where((r) => !r.free)) {
      var refused = 0;
      for (final b in [worldLessonBoard(rule), ...worldBoards(rule)]) {
        final w = b.grid.w, from = w == 10 ? 1 : 0;
        // Без заданных цифр: иначе отказ пришёл бы за них, а не за условие.
        final open = LoopBoard(
          w: w,
          h: w,
          clues: [for (final c in b.clues) if (c.kind != 'giv') c],
          shaded: b.shaded,
          blocked: b.blocked,
        );
        final judge = SudokuJudge(rule, open);
        final plain = SudokuJudge(rule, open, plain: true);
        // Вторая половина ответа — карандаш.
        final full = rule.answer(b).cells.sublist(0, w * w);
        expect(judge.ok(full), isTrue, reason: rule.slug);
        for (final v in [full, ..._near(full, w, from)]) {
          expect(plain.ok(v), isTrue, reason: 'судоку цело');
          final ok = judge.ok(v);
          if (!ok) refused++;
          log.writeln('${rule.slug}\t${open.encode()}\t${v.join()}\t${ok ? 1 : 0}');
        }
      }
      expect(refused, greaterThan(0), reason: '${rule.ww} ${rule.slug}');
    }
    const dump = String.fromEnvironment('SUDOKU_VERDICTS');
    if (dump.isNotEmpty) File(dump).writeAsStringSync('$log');
  });

  test('свободная сетка: соседнее поле с чужими цифрами не принимается', () {
    final log = StringBuffer(), rnd = Random(4);
    for (final rule in SudokuRule.values.where((r) => r.free)) {
      var refused = 0;
      for (final b in [worldLessonBoard(rule), ...worldBoards(rule)]) {
        LoopBoard cutTo(double part) => LoopBoard(
          w: b.grid.w,
          h: b.grid.h,
          regions: b.regions,
          shaded: b.shaded,
          blocked: b.blocked,
          number: b.number,
          clues: [
            for (final c in b.clues)
              if (c.kind != 'giv' &&
                  (const {'grid', 'twin', 'half', 'kind', 'stem', 'over', 'zone'}
                          .contains(c.kind) ||
                      rnd.nextDouble() < part))
                c,
          ],
        );
        final full = rule.answer(b).cells.sublist(0, b.grid.size);
        final cells = rule.judge(b).inner, digits = rule.digits(b);
        final near = [full];
        for (var a = 0; a < digits.length; a++) {
          for (final z in digits.skip(a + 1)) {
            int turn(int d) {
              final half = rule.halved && d > 10 ? 10 : 0, face = d - half;
              return half + (face == digits[a] ? z : face == z ? digits[a] : face);
            }

            near.add([for (final d in full) d == 0 ? 0 : turn(d)]);
          }
        }
        for (var t = 0; t < 40; t++) {
          final v = [...near[rnd.nextInt(near.length)]];
          final c = cells[rnd.nextInt(cells.length)];
          if (t.isEven) {
            v[c] = digits[rnd.nextInt(digits.length)];
          } else {
            final z = cells[rnd.nextInt(cells.length)];
            final d = v[c];
            v[c] = v[z];
            v[z] = d;
          }
          near.add(v);
        }
        for (final part in [1.0, .3]) {
          final open = cutTo(part), judge = SudokuJudge(rule, cutTo(1));
          final own = part == 1 || rule.allMarked ? judge : SudokuJudge(rule, open);
          for (final v in near) {
            final ok = own.ok(v);
            if (!ok) refused++;
            log.writeln(
              '${rule.slug}\t${(own == judge ? judge.b : open).encode()}'
              '\t${v.map((d) => d.toRadixString(36)).join()}\t${ok ? 1 : 0}',
            );
          }
        }
        expect(SudokuJudge(rule, cutTo(1)).ok(full), isTrue, reason: rule.slug);
      }
      expect(refused, greaterThan(0), reason: '${rule.ww} ${rule.slug}');
    }
    const dump = String.fromEnvironment('FREE_VERDICTS');
    if (dump.isNotEmpty) File(dump).writeAsStringSync('$log');
  });

  test('разрезанная клетка: та же клавиша переносит цифру в другую половину', () {
    const rule = SudokuRule.halfCells;
    final b = worldBoards(rule).first;
    final c = b.clues
        .where((c) => c.kind == 'half' && !rule.fixed(b, c.at))
        .first
        .at;
    var s = rule.put(b, rule.start(b), c, 3);
    expect(s.cells[c], 3);
    s = rule.put(b, s, c, 3);
    expect(s.cells[c], 13);
    s = rule.put(b, s, c, 3);
    expect(s.cells[c], 3);
  });

  test('широкая плитка: цифра встаёт сразу в обе клетки', () {
    const rule = SudokuRule.wideTiles;
    final b = worldBoards(rule).last;
    final t = b.clues.firstWhere((c) => c.kind == 'twin' && !rule.fixed(b, c.at));
    final s = rule.put(b, rule.start(b), t.n, 2);
    expect(s.cells[t.at], 2);
    expect(rule.put(b, s, t.at, 0).cells[t.n], 0);
  });

  test('карандаш: пометка снимается той же клавишей, цифра чистит соседей', () {
    const rule = SudokuRule.entropic;
    final b = worldBoards(rule).first, n = b.grid.size;
    final empty = judgeEmpty(rule, b);
    final a = empty.first;
    final z = empty.firstWhere((c) => rule.judge(b).peers[a].contains(c));
    var s = rule.note(b, rule.start(b), z, 5);
    s = rule.note(b, s, z, 7);
    expect(s.cells[n + z], 1 << 5 | 1 << 7);
    s = rule.note(b, s, z, 7);
    expect(s.cells[n + z], 1 << 5);
    s = rule.put(b, s, a, 5);
    expect(s.cells[n + z], 0);
  });
}

/// Соседние решённые поля: две цифры поменяны местами по всему полю либо две
/// строки или два столбца одной тройки блоков.
Iterable<List<int>> _near(List<int> v, int w, int from) sync* {
  for (var a = 1; a < 10; a++) {
    for (var z = a + 1; z < 10; z++) {
      yield [for (final d in v) d == a ? z : d == z ? a : d];
    }
  }
  int at(int x, int y) => (y + from) * w + x + from;
  for (var band = 0; band < 9; band += 3) {
    for (final (a, z) in const [(0, 1), (1, 2), (0, 2)]) {
      final rows = [...v], columns = [...v];
      for (var k = 0; k < 9; k++) {
        rows[at(k, band + a)] = v[at(k, band + z)];
        rows[at(k, band + z)] = v[at(k, band + a)];
        columns[at(band + a, k)] = v[at(band + z, k)];
        columns[at(band + z, k)] = v[at(band + a, k)];
      }
      yield rows;
      yield columns;
    }
  }
}

List<int> judgeEmpty(SudokuRule rule, LoopBoard b) => [
  for (final c in rule.judge(b).inner)
    if (!rule.fixed(b, c)) c,
];

/// Свой перебор, не из генератора: до двух ответов, с отсечением по судье.
int _count(SudokuJudge j, List<int> from) {
  final v = [...from];
  var found = 0;
  void go() {
    int? pick;
    var choice = const <int>[];
    for (final c in j.inner) {
      if (v[c] != 0) continue;
      final can = <int>[];
      for (var d = 1; d < 20; d++) {
        if (j.allowed[c] >> d & 1 == 0) continue;
        v[c] = d;
        if (j.fits(v, c)) can.add(d);
      }
      v[c] = 0;
      if (pick == null || can.length < choice.length) {
        pick = c;
        choice = can;
        if (can.length < 2) break;
      }
    }
    if (pick == null) {
      if (j.ok(v)) found++;
      return;
    }
    for (final d in choice) {
      v[pick] = d;
      go();
      if (found > 1) break;
    }
    v[pick] = 0;
  }

  go();
  return found;
}
