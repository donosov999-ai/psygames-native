/// ПОРЯДОК РАЗДАЧ «КОСЫНКИ» ПО ИЗМЕРЕННОЙ ТРУДНОСТИ.
///
/// ЗАПУСК (из flutter):  dart run tool/order_klondike_seeds.dart
///
/// 🔴 ЗАЧЕМ (24.12.2026). Раздачи лежали по возрастанию сида (1, 5, 6, 7, 8…), то есть
/// первые тридцать уровней не росли вовсе: трудность менялась случайно, пока с 31-го колода
/// не начинала открываться по три карты.
///
/// Те же 30 уровней по одной карте теперь идут от раздач, которые обычный игрок берёт всегда,
/// до тех, что он берёт раз в сотни партий.
///
/// ЧЕМ МЕРЯЕМ. Раздачу много раз играет «обычный игрок»: закрытых карт не видит, сперва
/// кладёт в дом и открывает карты, иногда ошибается. Доля выигранных партий и есть лёгкость
/// раздачи. Все раздачи списка решаемы — это доказано при его сборке и здесь не меняется.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:psygames_flutter/games/card_solitaire/klondike.dart';

/// Уровней с колодой по одной карте — как `klondikeDrawThreeFrom` в `screen.dart` (Flutter-файл,
/// из инструмента его не позвать; равенство держит `klondike_order_test.dart`).
const drawOneLevels = 30;

const _games = 400;

/// Одна партия «обычного игрока»: сколько карт он довёл до дома (52 — победа).
int _play(Klondike start, Random rnd) {
  final k = start.copy();
  var idle = 0; // сколько раз подряд только листали колоду
  for (var step = 0; step < 600 && !k.won; step += 1) {
    var best = <KMove>[], score = 0;
    KMove? draw;
    for (final m in k.legalMoves()) {
      if (m.isDraw) {
        draw = m;
        continue;
      }
      final s = m.source!;
      if (s is FromFoundation) continue;
      var v = 0;
      if (m.target is ToFoundation) {
        v = 4;
      } else if (s is FromColumn) {
        final c = k.columns[s.column];
        if (s.index == c.hidden && c.hidden > 0) v = 5;
      } else {
        v = 2;
      }
      if (v == 0) continue;
      if (rnd.nextInt(5) == 0) v = 1; // не заметил или передумал
      if (v > score) {
        best = [m];
        score = v;
      } else if (v == score) {
        best.add(m);
      }
    }
    if (best.isNotEmpty && !(score == 1 && draw != null && rnd.nextBool())) {
      k.apply(best[rnd.nextInt(best.length)]);
      idle = 0;
    } else if (draw != null && idle < 60) {
      k.apply(draw);
      idle += 1;
    } else {
      break;
    }
  }
  return k.foundations.fold(0, (a, b) => a + b);
}

/// Доля побед и среднее число карт в доме: второе различает раздачи без единой победы.
({double won, double home}) ease(int seed, int drawCount) {
  final start = Klondike.deal(seed, drawCount: drawCount);
  final rnd = Random(seed);
  var won = 0, home = 0;
  for (var i = 0; i < _games; i += 1) {
    final n = _play(start, rnd);
    home += n;
    if (n == 52) won += 1;
  }
  return (won: won / _games, home: home / _games);
}

/// [count] раздач через равные промежутки среди тех, что игрок хоть раз выиграл, — от самой
/// лёгкой к самой трудной; затем остальные.
List<int> spread(List<int> all, List<int> sorted, int count) {
  final head = [for (var i = 0; i < count; i += 1) sorted[(i * (sorted.length - 1) / (count - 1)).round()]];
  return [...head, ...all.where((s) => !head.contains(s))];
}

void main() {
  final file = File('assets/card_solitaire/klondike_seeds.json');
  final j = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  for (final (key, draw) in [('draw1', 1), ('draw3', 3)]) {
    final seeds = (j[key] as List).cast<int>(), moves = (j['${key}Moves'] as List).cast<int>();
    final lengths = Map.fromIterables(seeds, moves);
    final rate = {for (final s in seeds) s: ease(s, draw)};
    final sorted = [...seeds]..sort((a, b) {
        final d = rate[b]!.won.compareTo(rate[a]!.won);
        return d != 0 ? d : rate[b]!.home.compareTo(rate[a]!.home);
      });
    final out = draw == 1 ? spread(sorted, sorted.where((s) => rate[s]!.won > 0).toList(), drawOneLevels) : sorted;
    stdout.writeln('$key ДО:    ${seeds.take(30).map((s) => (rate[s]!.won * 100).toStringAsFixed(1)).join(' ')}');
    stdout.writeln('$key ПОСЛЕ: ${out.take(30).map((s) => (rate[s]!.won * 100).toStringAsFixed(1)).join(' ')}');
    j[key] = out;
    j['${key}Moves'] = [for (final s in out) lengths[s]];
  }
  if (Platform.environment['DRY'] == null) file.writeAsStringSync('${const JsonEncoder.withIndent(' ').convert(j)}\n');
}
