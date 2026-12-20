// Список решаемых раздач «Косынки» — данные для лестницы уровней.
//
// Зачем: «зрячий» решатель (lib/games/card_solitaire/klondike.dart) отвечает за
// 0,1–2,5 с на раздачу — в приложении это пауза перед каждой партией. Поэтому
// решаемость проверяется здесь, один раз, а в приложение едет список сидов.
// Уровень N берёт N-й сид списка — первая партия всегда выигрышна.
//
// Запуск из flutter/:  dart run tools/gen_klondike_seeds.dart
import 'dart:convert';
import 'dart:io';

import 'package:psygames_flutter/games/card_solitaire/klondike.dart';

void main() {
  const want = {1: 120, 3: 80};
  final out = <String, Object>{
    'about': 'Решаемые раздачи «Косынки»: сид → Klondike.deal(seed, drawCount). '
        'Собрано tools/gen_klondike_seeds.dart, решатель solveKlondike, путь проверен до победы.',
  };
  for (final e in want.entries) {
    final seeds = <int>[];
    final moves = <int>[];
    for (var seed = 1; seeds.length < e.value; seed++) {
      final r = solveKlondike(Klondike.deal(seed, drawCount: e.key), maxNodes: 40000);
      if (r.result != SolveResult.solved) continue;
      final k = Klondike.deal(seed, drawCount: e.key);
      for (final m in r.path) {
        k.apply(m);
      }
      if (!k.won) throw StateError('путь сида $seed не довёл до победы');
      seeds.add(seed);
      moves.add(r.path.length);
    }
    out['draw${e.key}'] = seeds;
    out['draw${e.key}Moves'] = moves;
    stderr.writeln('draw=${e.key}: ${seeds.length} сидов, последний ${seeds.last}');
  }
  final f = File('assets/card_solitaire/klondike_seeds.json');
  f.parent.createSync(recursive: true);
  f.writeAsStringSync('${const JsonEncoder.withIndent(' ').convert(out)}\n');
}
