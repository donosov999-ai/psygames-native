/// УРОВНИ «РАССТАНОВКИ» — по замеру. Запуск из папки flutter:
///   dart run tool/export_cake_place_levels.dart          (все уровни в ассет)
///   PLACE_PROBE=1 dart run tool/export_cake_place_levels.dart   (только таблица)
///
/// Перебираем раздачи (не больше [_perLevel]), пока не попадём в долю с точностью 3 %: у каждой меряем, какую долю партий проходит
/// ПРОСТОЙ ИГРОК (ставит туда, где сойдётся больше, но в каждом пятом ходе — наугад), и
/// оставляем ближайшую к доле, заданной уровню. Прохождение записывает лучевой поиск.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

// ignore: avoid_relative_lib_imports
import '../lib/games/cake_place/model.dart';

const levelsTotal = 60;
const _perLevel = 80;

/// Доля партий, которую простой игрок проходит на уровне: от 98 % к 25 %.
double targetShare(int level) => 0.98 - 0.73 * (level - 1) / (levelsTotal - 1);

({int cols, int rows, int types, int goal, int blocked}) shape(int level) {
  final (cols, rows) = level < 11 ? (3, 3) : level < 23 ? (3, 4) : level < 43 ? (4, 4) : (4, 5);
  // Виды — главная трудность: с ростом стола их прибавляется, внутри одного стола тоже.
  final types = 3 + [3, 7, 11, 19, 23, 37, 50].where((from) => level >= from).length;
  return (
    cols: cols, rows: rows, types: types,
    goal: 2 + (level - 1) ~/ 5,
    blocked: level < 31 ? 0 : 1,
  );
}

PlaceLevel deal(int level, int seed) {
  final s = shape(level), rand = Random(level * 100003 + seed);
  // Запас потока — вдвое от нужного материала; средняя тарелка — 3 куска.
  final count = s.goal * 4 + 6;
  final plates = <Plate>[
    for (var i = 0; i < count; i++)
      () {
        final kinds = 1 + (rand.nextDouble() < 0.75 ? 1 : 0) + (rand.nextDouble() < level / 120 ? 1 : 0);
        final size = max(kinds, 2 + rand.nextInt(3));
        final pick = List.generate(s.types, (t) => t)..shuffle(rand);
        return [for (var k = 0; k < size; k++) pick[k < kinds ? k : rand.nextInt(kinds)]]..sort();
      }(),
  ];
  final cells = List.generate(s.cols * s.rows, (i) => i)..shuffle(rand);
  return PlaceLevel(
    level: level, cols: s.cols, rows: s.rows, goal: s.goal,
    blocked: cells.take(s.blocked).toSet(), plates: plates, solution: const [],
  );
}

/// Насколько стол хорош: собранное, свободные места, сошедшиеся куски.
double value(PlaceGame g) {
  var v = g.done * 60.0;
  for (final p in g.table) {
    if (p.isEmpty) {
      v += 12;
      continue;
    }
    final kinds = p.toSet();
    for (final t in kinds) {
      final n = p.where((x) => x == t).length;
      v += n * n * 0.6;
    }
    v -= (kinds.length - 1) * 4;
  }
  return v;
}

Iterable<(int, int, PlaceGame)> moves(PlaceGame g) sync* {
  final seen = <String>{};
  for (var slot = 0; slot < handSize; slot++) {
    final p = g.handPlate(slot);
    if (p == null || !seen.add(p.join(','))) continue;
    for (var c = 0; c < g.table.length; c++) {
      final frames = g.place(slot, c);
      if (frames != null) yield (slot, c, frames.last);
    }
  }
}

double share(PlaceLevel level, {int games = 80}) {
  var won = 0;
  for (var n = 0; n < games; n++) {
    final rand = Random(n * 7919 + level.level);
    var g = PlaceGame.start(level);
    while (!g.won && !g.lost) {
      final all = moves(g).toList();
      if (rand.nextDouble() < 0.2) {
        g = all[rand.nextInt(all.length)].$3;
      } else {
        g = all.map((m) => (value(m.$3) + rand.nextDouble() * 3, m.$3)).reduce((a, b) => a.$1 >= b.$1 ? a : b).$2;
      }
    }
    if (g.won) won++;
  }
  return won / games;
}

/// Прохождение с наименьшим числом тарелок, какое нашёл луч.
List<int>? solve(PlaceLevel level, {int width = 60}) {
  var beam = [(PlaceGame.start(level), const <int>[])];
  while (beam.isNotEmpty) {
    final next = <String, (double, PlaceGame, List<int>)>{};
    for (final (g, path) in beam) {
      for (final (slot, cell, after) in moves(g)) {
        final way = [...path, slot, cell];
        if (after.won) return way;
        if (after.lost) continue;
        next.putIfAbsent('${after.table}${after.hand}', () => (value(after), after, way));
      }
    }
    final sorted = next.values.toList()..sort((a, b) => b.$1.compareTo(a.$1));
    beam = [for (final n in sorted.take(width)) (n.$2, n.$3)];
  }
  return null;
}

({PlaceLevel level, double share}) build(int level) {
  ({PlaceLevel level, double share, double miss})? best;
  for (var seed = 0; seed < _perLevel; seed++) {
    final dealt = deal(level, seed);
    final got = share(dealt);
    final miss = (got - targetShare(level)).abs();
    if (best != null && best.miss <= 0.03) break;
    if (best != null && miss >= best.miss) continue;
    final way = solve(dealt);
    if (way == null) continue;
    best = (
      level: PlaceLevel(
        level: level, cols: dealt.cols, rows: dealt.rows, goal: dealt.goal,
        blocked: dealt.blocked, plates: dealt.plates, solution: way,
      ),
      share: got, miss: miss,
    );
  }
  if (best == null) throw StateError('L$level: ни одной проходимой раздачи');
  return (level: best.level, share: best.share);
}

Future<void> main() async {
  final only = Platform.environment['PLACE_LEVELS']?.split(',').map(int.parse).toList();
  final list = only ?? [for (var l = 1; l <= levelsTotal; l++) l];
  final out = <int, PlaceLevel>{};
  final queue = [...list.reversed];
  Future<void> worker() async {
    while (queue.isNotEmpty) {
      final l = queue.removeLast();
      final watch = Stopwatch()..start();
      final r = await Isolate.run(() => build(l));
      out[l] = r.level;
      final s = shape(l);
      stdout.writeln('L$l ${s.cols}x${s.rows} видов ${s.types} цель ${s.goal} занято ${s.blocked}: '
          'простой игрок ${(r.share * 100).round()}% (задано ${(targetShare(l) * 100).round()}%), '
          'решение ${r.level.reference} из ${r.level.plates.length}, ${watch.elapsed.inSeconds} с');
    }
  }

  await Future.wait([for (var i = 0; i < 6; i++) worker()]);
  if (Platform.environment['PLACE_PROBE'] == '1') return;
  final rows = [for (final l in list) '  ${jsonEncode(out[l]!.toJson())}'].join(',\n');
  File('assets/levels/cake_place.json').writeAsStringSync('{"levels": [\n$rows\n]}\n');
}
