library;

import '../../shell/board_puzzle.dart';
import 'model.dart';

typedef TolMove = ({int from, int to});

/// БАШНИ ЛОНДОНА ПОД ОБЩИМ ДОГОВОРОМ.
///
/// ⚠️ ОТЛИЧИЕ ОТ ХАНОЯ — В ЦЕЛИ, И ОНО ВАЖНО. У ханоя цель встроена в правила
/// («все диски на последнем стержне»), у башен цель СВОЯ у каждой задачи: надо
/// прийти в заданное положение. Поэтому цель приходит параметром, а не берётся
/// из состояния: иначе разбор решал бы не ту задачу, что показана человеку.
class TolPuzzleAdapter extends BoardPuzzle<TolState, TolMove> {
  const TolPuzzleAdapter(this.goalKey);

  /// Ключ ЦЕЛЕВОГО положения (`TolState.key`).
  final String goalKey;

  @override
  String keyOf(TolState s) => s.key;

  @override
  bool solved(TolState s) => s.key == goalKey;

  @override
  List<TolMove> movesFrom(TolState s) => s.legalMoves();

  @override
  TolState? apply(TolState s, TolMove m) => s.move(m.from, m.to);
}

/// Кратчайший путь от [from] до [goal]: поиск в ширину с ДВУХ сторон.
///
/// 🔴 ЗАЧЕМ СВОЙ РЯДОМ С ОБЩИМ РЕШАТЕЛЕМ. `BoardSolver` сдаётся на 120 000 положений, а у
/// восьми шаров их 604 800 — кнопка разбора ничего бы не делала. Ход здесь обратим, поэтому
/// можно идти навстречу и встретиться посередине: каждой стороне хватает половины глубины.
List<TolMove> tolRoute(TolState from, TolState goal) {
  if (from.key == goal.key) return const [];
  // Положение → ход, которым в него пришли, и откуда. Две карты: от старта и от цели.
  final seen = [
    <String, (String, TolMove)?>{from.key: null},
    <String, (String, TolMove)?>{goal.key: null},
  ];
  final edge = [[from], [goal]];
  while (edge[0].isNotEmpty && edge[1].isNotEmpty) {
    final side = edge[0].length <= edge[1].length ? 0 : 1;
    final next = <TolState>[];
    String? meet;
    for (final s in edge[side]) {
      for (final m in s.legalMoves()) {
        final n = s.move(m.from, m.to)!;
        if (seen[side].containsKey(n.key)) continue;
        seen[side][n.key] = (s.key, m);
        if (seen[1 - side].containsKey(n.key)) {
          meet = n.key;
          break;
        }
        next.add(n);
      }
      if (meet != null) break;
    }
    if (meet != null) {
      final head = <TolMove>[], tail = <TolMove>[];
      for (var at = seen[0][meet]; at != null; at = seen[0][at.$1]) {
        head.add(at.$2);
      }
      for (var at = seen[1][meet]; at != null; at = seen[1][at.$1]) {
        tail.add((from: at.$2.to, to: at.$2.from));
      }
      return [...head.reversed, ...tail];
    }
    edge[side] = next;
  }
  return const [];
}
