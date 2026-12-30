// Судоку с одним условием: dart run tools/gen_world_sudoku.dart <режим> [секунд]
// Решённое поле → отметки по нему → цифры снимаются, пока ответ один. Каждая
// доска без своего условия имеет второй ответ: условие нужно для решения.
// ignore_for_file: avoid_print
import 'dart:io';
import 'dart:math';

import 'package:psygames_flutter/games/world_loops/model.dart';
import 'package:psygames_flutter/games/world_loops/sudoku_rules.dart';

late Random rnd;

/// До [limit] ответов; null — не уложились в [work] узлов.
List<List<int>>? solve(
  SudokuJudge j,
  List<int> from, {
  int limit = 2,
  int work = 3000,
  bool shuffle = false,
}) {
  final found = <List<int>>[];
  var left = work;
  List<int> can(List<int> v, int c) {
    final out = <int>[];
    for (var d = 1; d <= 9; d++) {
      v[c] = d;
      if (j.fits(v, c)) out.add(d);
    }
    v[c] = 0;
    return out;
  }

  bool go(List<int> v) {
    int? pick;
    var choice = const <int>[];
    for (var again = true; again;) {
      again = false;
      pick = null;
      for (final c in j.inner) {
        if (v[c] != 0) continue;
        final d = can(v, c);
        if (d.isEmpty) return true;
        if (d.length == 1) {
          v[c] = d.single;
          again = true;
        } else if (pick == null || d.length < choice.length) {
          pick = c;
          choice = d;
        }
      }
    }
    if (pick == null) {
      if (j.ok(v)) found.add([...v]);
      return found.length < limit;
    }
    if (--left < 0) return false;
    if (shuffle) choice.shuffle(rnd);
    for (final d in choice) {
      if (!go([...v]..[pick] = d)) return false;
    }
    return true;
  }

  go([...from]);
  return left < 0 && found.length < limit ? null : found;
}

LoopBoard board(
  SudokuRule rule,
  List<LoopClue> clues, {
  Set<int> shaded = const {},
  List<int>? answer,
}) {
  final w = rule.header ? 10 : 9, from = rule.header ? 1 : 0;
  return LoopBoard(
    w: w,
    h: w,
    regions: [
      for (var y = 0; y < w; y++)
        for (var x = 0; x < w; x++)
          x < from || y < from
              ? '.'
              : String.fromCharCode(
                  65 + (y - from) ~/ 3 * 3 + (x - from) ~/ 3,
                ),
    ].join(),
    shaded: shaded,
    blocked: {
      if (from == 1)
        for (var i = 0; i < w; i++) ...[i, i * w],
    },
    clues: clues,
    words: [if (answer != null) answer.join()],
  );
}

/// Дорожка без самопересечений; диагонали разрешены.
List<int>? walk(
  int length,
  Set<int> used,
  bool Function(List<int> path) ok, {
  bool diagonal = true,
}) {
  final path = [rnd.nextInt(81)];
  if (used.contains(path.first)) return null;
  while (path.length < length) {
    final x = path.last % 9, y = path.last ~/ 9;
    final next = [
      for (var dx = -1; dx < 2; dx++)
        for (var dy = -1; dy < 2; dy++)
          if ((dx != 0 || dy != 0) && (diagonal || dx * dy == 0))
            if (x + dx >= 0 && x + dx < 9 && y + dy >= 0 && y + dy < 9)
              (y + dy) * 9 + x + dx,
    ].where((c) => !path.contains(c) && !used.contains(c)).where((c) {
      // Косой шаг не пересекает ни свою, ни чужую линию.
      final a = path.last ~/ 9 * 9 + c % 9, z = c ~/ 9 * 9 + path.last % 9;
      bool busy(int c) => path.contains(c) || used.contains(c);
      return a == c || z == c || !busy(a) || !busy(z);
    }).toList()
      ..shuffle(rnd);
    final fit = next.where((c) => ok([...path, c])).firstOrNull;
    if (fit == null) return null;
    path.add(fit);
  }
  return path;
}

List<LoopClue>? decor(SudokuRule rule, List<int> v, Set<int> shaded) {
  final g = LoopGrid(rule.header ? 10 : 9, rule.header ? 10 : 9);
  final out = <LoopClue>[];
  final used = <int>{};
  String line(List<int> p) => p.join('.');
  bool holds(String kind, List<int> p) {
    final text = kind == 'tree' ? line(p) : line(p);
    return SudokuJudge(
      rule,
      board(rule, [LoopClue(kind, p.first, text: text)]),
    ).ok(v);
  }

  void lines(int many, int least, int most, String kind, {bool whole = false}) {
    for (var t = 0; t < 4000 && out.length < many; t++) {
      final p = walk(
        least + rnd.nextInt(most - least + 1),
        used,
        (p) => whole || p.length < 3 && rule != SudokuRule.apartLine
            ? true
            : holds(kind, p),
      );
      if (p == null || !holds(kind, p)) continue;
      used.addAll(p);
      out.add(LoopClue(kind, p.first, text: line(p)));
    }
  }

  switch (rule) {
    case SudokuRule.entropic:
      lines(5, 4, 8, 'path');
    case SudokuRule.noThree:
      lines(6, 5, 9, 'path');
    case SudokuRule.apartLine:
      lines(6, 5, 9, 'path');
    case SudokuRule.tunnel:
      lines(6, 3, 6, 'path', whole: true);
    case SudokuRule.missingArrow:
      lines(8, 3, 4, 'path', whole: true);
    case SudokuRule.missingThermo:
      for (var t = 0; t < 6000 && out.length < 7; t++) {
        final p = walk(
          3 + rnd.nextInt(4),
          used,
          (p) => v[p.last] > v[p[p.length - 2]],
        );
        if (p == null) continue;
        // Часть термометров ветвится.
        var text = line(p);
        final own = {...used, ...p};
        if (p.length > 3 && rnd.nextBool()) {
          final at = p[1 + rnd.nextInt(p.length - 2)];
          final near = [
            for (final c in g.neighbours(at))
              if (!own.contains(c) && v[c] > v[at]) c,
          ];
          if (near.isNotEmpty) {
            final c = near[rnd.nextInt(near.length)];
            text = '$text/$at.$c';
            own.add(c);
          }
        }
        used.addAll(own);
        out.add(LoopClue('tree', p.first, text: text));
      }
    case SudokuRule.slot:
      final cells = <List<int>>[];
      for (var y = 0; y < 9; y++) {
        for (var x = 0; x <= 9 - 4; x++) {
          cells
            ..add([for (var k = 0; k < 4; k++) y * 9 + x + k])
            ..add([for (var k = 0; k < 4; k++) (x + k) * 9 + y]);
        }
      }
      cells.shuffle(rnd);
      bool turned(List<int> a, List<int> z) {
        final p = [for (final c in a) v[c]], q = [for (final c in z) v[c]];
        return [
          for (var k = 0; k < 4; k++) k,
        ].any((k) => [for (var i = 0; i < 4; i++) i].every((i) => p[i] == q[(i + k) % 4]));
      }
      var best = <List<int>>[];
      for (final a in cells) {
        final group = [a];
        for (final z in cells) {
          if (group.every((p) => !p.any(z.contains)) && turned(a, z))
            group.add(z);
        }
        if (group.length > best.length) best = group;
      }
      if (best.length < 2) return null;
      for (final p in best.take(4)) {
        out.add(LoopClue('same', p.first, text: line(p)));
      }
    case SudokuRule.trishula:
      break; // Трезубцы ставятся до решения поля, см. [forks].
    case SudokuRule.consecutive ||
        SudokuRule.transparent ||
        SudokuRule.termination ||
        SudokuRule.squares:
      final edges = [
        for (var e = 0; e < g.edgeCount; e++)
          if (g.ends(e) case (final a, final z) when pairFits(rule, v[a], v[z]))
            e,
      ]..shuffle(rnd);
      for (final e in rule.allMarked ? edges : edges.take(20)) {
        out.add(LoopClue('dot', e));
      }
    case SudokuRule.enemies || SudokuRule.friends:
      final free = [for (var c = 0; c < 81; c++) c]..shuffle(rnd);
      final d = 1 + rnd.nextInt(9);
      final seen = <int>{};
      for (final c in free) {
        final take = rule == SudokuRule.friends ? v[c] == d : seen.add(v[c]);
        if (take && out.length < 9) out.add(LoopClue('ring', c));
      }
      if (rule == SudokuRule.friends) out.length = 5;
    case SudokuRule.sameNeighbours:
      final free = [for (var c = 0; c < 81; c++) c]..shuffle(rnd);
      for (final c in free) {
        final near = [for (final x in g.neighbours(c)) v[x]];
        if (near.toSet().length < near.length && out.length < 24)
          out.add(LoopClue('ring', c));
      }
      if (out.length < 12) return null;
    case SudokuRule.search6:
      for (var c = 0; c < 81; c++) {
        for (final (way, dx, dy) in const [
          ('u', 0, -1), ('r', 1, 0), ('d', 0, 1), ('l', -1, 0), //
        ]) {
          final x = c % 9 + dx * v[c], y = c ~/ 9 + dy * v[c];
          if (x < 0 || y < 0 || x > 8 || y > 8) continue;
          if (v[y * 9 + x] == 6) out.add(LoopClue('arr', c, text: way));
        }
      }
      out.shuffle(rnd);
      final seen = <int>{};
      out.retainWhere((c) => seen.add(c.at));
      if (out.length < 5) return null;
    case SudokuRule.weighted:
      for (var c = 0; c < 81; c++) {
        if (rnd.nextInt(3) == 0) shaded.add(c);
      }
      for (var t = 0; t < 900 && out.length < 22; t++) {
        final p = walk(2 + rnd.nextInt(3), used, (p) {
          return p.map((c) => v[c]).toSet().length == p.length;
        }, diagonal: false);
        if (p == null) continue;
        used.addAll(p);
        p.sort();
        final sum = p.fold(0, (s, c) => s + v[c] * (shaded.contains(c) ? 2 : 1));
        out.add(LoopClue('cage', p.first, n: sum, text: line(p)));
      }
      shaded.removeWhere((c) => !used.contains(c));
    case SudokuRule.sandwich:
      for (var k = 1; k < 10; k++) {
        for (final (at, cells) in [
          (k, [for (var y = 1; y < 10; y++) y * 10 + k]),
          (k * 10, [for (var x = 1; x < 10; x++) k * 10 + x]),
        ]) {
          final mid = [
            for (var i = 1; i < 8; i++)
              if (v[cells[i - 1]].isEven && v[cells[i + 1]].isEven) v[cells[i]],
          ]..sort();
          out.add(LoopClue('list', at, text: mid.isEmpty ? '-' : mid.join('.')));
        }
      }
    case SudokuRule.mirror || SudokuRule.escape || SudokuRule.diagonalApart:
      break;
  }
  return out;
}

/// Четыре трезубца: прямая ручка и три острия веером перед ней.
List<LoopClue> forks() {
  final out = <LoopClue>[], used = <int>{};
  for (var t = 0; t < 400 && out.length < 3; t++) {
    final n = 3 + rnd.nextInt(2);
    final (dx, dy) = const [(1, 0), (0, 1), (-1, 0), (0, -1)][rnd.nextInt(4)];
    final x = rnd.nextInt(9), y = rnd.nextInt(9);
    int? at(int k, int side) {
      final a = x + dx * k + dy * side, z = y + dy * k + dx * side;
      return a < 0 || z < 0 || a > 8 || z > 8 ? null : z * 9 + a;
    }

    final hand = [for (var k = 0; k < n; k++) at(k, 0)];
    final tips = [at(n, -1), at(n, 0), at(n, 1)];
    final all = [...hand, ...tips];
    if (all.contains(null) || all.any(used.contains)) continue;
    used.addAll(all.cast<int>());
    final text = '${hand.join('.')}/${tips.join('.')}';
    out.add(LoopClue('fork', hand.first!, text: text));
  }
  return out;
}

void main(List<String> args) {
  final rule = SudokuRule.values.firstWhere((r) => r.slug == args.first);
  final limit = Duration(seconds: args.length > 1 ? int.parse(args[1]) : 50);
  // У каждого режима свои поля: общее зерно дало бы одинаковые решения.
  rnd = Random(args.length > 2 ? int.parse(args[2]) : 1000 + rule.index);
  // Первая доска — для разбора, дальше данных всё меньше.
  const wanted = [50, 46, 42, 38, 35, 32, 30, 28, 26, 24, 0];
  var why = <String, int>{};
  final out = <String>[];
  final clock = Stopwatch()..start();
  var tries = 0;
  // Редкие доски собирают частями: с какой ступени начать.
  final skip = args.length > 4 ? int.parse(args[4]) : 0;
  while (out.length + skip < wanted.length && clock.elapsed < limit) {
    tries++;
    final shaded = <int>{};
    if (rule == SudokuRule.mirror) {
      final right = rnd.nextBool() ? 6 : 0;
      for (var c = 0; c < 9; c++) {
        final at = c ~/ 3 * 9 + right + c % 3;
        shaded.addAll([at, 80 - at]);
      }
    }
    final early = rule == SudokuRule.trishula ? forks() : const <LoopClue>[];
    final bare = SudokuJudge(rule, board(rule, early, shaded: shaded),
        plain: rule.allMarked);
    final seed = List.filled(bare.w * bare.w, 0);
    // Один случайный блок и быстрый перебор с перемешиванием.
    final full = solve(bare, seed, limit: 1, shuffle: true, work: early.isEmpty ? 400 : 3000);
    if (full == null || full.isEmpty) continue;
    final v = full.first;
    final marks = early.isNotEmpty ? early : decor(rule, v, shaded);
    if (marks == null) {
      why['мало отметок'] = (why['мало отметок'] ?? 0) + 1;
      continue;
    }
    LoopBoard make(Set<int> givens) => board(
      rule,
      [for (final c in givens) LoopClue('giv', c, n: v[c]), ...marks],
      shaded: shaded,
      answer: v,
    );
    final judge = SudokuJudge(rule, make(const {}));
    final plain = SudokuJudge(rule, make(const {}), plain: true);
    if (!judge.ok(v)) throw StateError('${rule.slug}: отметки не сошлись');
    List<int> only(Set<int> givens) => [
      for (var c = 0; c < v.length; c++) givens.contains(c) ? v[c] : 0,
    ];
    final givens = judge.inner.toSet();
    // У редких отметок сперва пустеют их клетки, иначе условие не пригодится.
    final marked = {
      if (rule == SudokuRule.trishula)
        for (final m in marks)
          for (final p in m.text.split('/')) ...SudokuJudge.path(p),
    };
    final order = [...givens]..shuffle(rnd);
    for (final c in [
      ...order.where(marked.contains),
      ...order.where((c) => !marked.contains(c)),
    ]) {
      givens.remove(c);
      if (solve(judge, only(givens), work: 60)?.length != 1) givens.add(c);
    }
    // Добавки не должны лишать условие смысла.
    final want = wanted[out.length + skip];
    for (final c in [...judge.inner]..shuffle(rnd)) {
      if (givens.length >= want || givens.contains(c)) continue;
      givens.add(c);
      if (solve(plain, only(givens), work: 300)?.length == 1) givens.remove(c);
    }
    if (givens.length < want - 4 || givens.length > max(want + 2, 27)) continue;
    if (solve(plain, only(givens), work: 2000)?.length == 1) {
      why['условие лишнее'] = (why['условие лишнее'] ?? 0) + 1;
      continue;
    }
    out.add(make({...(givens.toList()..sort())}).encode());
    stderr.writeln('${out.length}: данных ${givens.length}, отметок ${marks.length}');
  }
  File(args.length > 3 ? args[3] : 'tools/world_loops/${rule.slug}.txt')
      .writeAsStringSync('${out.join('\n')}\n');
  print('${rule.slug}: ${out.length} за ${clock.elapsed.inSeconds} с, попыток $tries $why');
}
