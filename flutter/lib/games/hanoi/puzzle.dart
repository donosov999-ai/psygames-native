library;

import '../../shell/board_puzzle.dart';
import 'model.dart';

/// Ход: снять верхний диск со стержня [from] и положить на [to].
typedef HanoiMove = ({int from, int to});

/// ХАНОЙ ПОД ОБЩИМ ДОГОВОРОМ ДОСКИ — восемнадцать строк, и разбор работает.
///
/// 🔴 ПОЧЕМУ ЭТО ТАК ДЁШЕВО. `HanoiState` уже умеет `canMove`, `move` и `solved` —
/// они написаны до всякого разбора, потому что нужны самой игре. Договор их
/// только называет общими именами: снимок, ходы, применить, решено. Ни одной
/// новой строки про правила игры здесь нет и быть не должно.
class HanoiPuzzle extends BoardPuzzle<HanoiState, HanoiMove> {
  const HanoiPuzzle();

  @override
  String keyOf(HanoiState s) => s.pegs.map((p) => p.join(',')).join('|');

  @override
  bool solved(HanoiState s) => s.solved;

  @override
  List<HanoiMove> movesFrom(HanoiState s) => [
        for (var from = 0; from < s.pegs.length; from += 1)
          for (var to = 0; to < s.pegs.length; to += 1)
            if (s.canMove(from, to)) (from: from, to: to),
      ];

  @override
  HanoiState? apply(HanoiState s, HanoiMove m) => s.move(m.from, m.to);
}

/// Решение ИЗ ЛЮБОГО положения — для подсказки и разбора.
///
/// 🔴 ЗАЧЕМ СВОЁ РЯДОМ С ОБЩИМ РЕШАТЕЛЕМ. `BoardSolver` ищет перебором и сдаётся на
/// 120 000 положений, а 9 дисков на 4 стержнях — это 4⁹ = 262 144. На таких досках ни
/// подсказки, ни разбора не было вовсе: кнопка нажималась и ничего не происходила.
///
/// Приём — разбиение Фрейма — Стюарта, обобщённое на разложенные диски: убрать мелкие на
/// запасной стержень, перенести крупные на остальных, вернуть мелкие. Из полной башни и
/// на трёх стержнях даёт минимум; из середины партии на 4–5 стержнях — короткий путь,
/// но не обязательно кратчайший.
List<HanoiMove> hanoiRoute(HanoiState from) {
  final at = List<int>.filled(from.discs + 1, 0);
  for (var p = 0; p < from.pegs.length; p += 1) {
    for (final d in from.pegs[p]) {
      at[d] = p;
    }
  }
  final route = <HanoiMove>[];
  _carry(at, 1, from.discs, from.pegs.length - 1, (1 << from.pegs.length) - 1, route);
  return route;
}

/// Переносит диски [lo]…[hi] на стержень [target], пользуясь только стержнями из [mask].
void _carry(List<int> at, int lo, int hi, int target, int mask, List<HanoiMove> route) {
  while (hi >= lo && at[hi] == target) {
    hi -= 1;
  }
  if (hi < lo) return;
  if (hi == lo) {
    route.add((from: at[lo], to: target));
    at[lo] = target;
    return;
  }
  final plan = _plan(at, lo, hi, target, mask, {})!;
  _carry(at, lo, plan.split, plan.spare, mask, route);
  _carry(at, plan.split + 1, hi, target, mask & ~(1 << plan.spare), route);
  _carry(at, lo, plan.split, target, mask, route);
}

typedef _Plan = ({int cost, int split, int spare});

/// Лучшее разбиение: мелкие [lo]…split едут на spare. null — с этими стержнями не решить.
_Plan? _plan(List<int> at, int lo, int hi, int target, int mask, Map<int, _Plan?> memo) {
  while (hi >= lo && at[hi] == target) {
    hi -= 1;
  }
  if (hi < lo) return (cost: 0, split: 0, spare: 0);
  if (mask & (1 << at[hi]) == 0) return null;
  if (hi == lo) return (cost: 1, split: 0, spare: 0);
  final key = (((lo * 32 + hi) * 8) + target) * 256 + mask;
  if (memo.containsKey(key)) return memo[key];
  var free = 0;
  for (var m = mask; m > 0; m >>= 1) {
    free += m & 1;
  }
  _Plan? best;
  for (var spare = 0; mask >> spare > 0; spare += 1) {
    if (spare == target || mask & (1 << spare) == 0) continue;
    for (var split = free > 3 ? lo : hi - 1; split < hi; split += 1) {
      final small = _plan(at, lo, split, spare, mask, memo);
      if (small == null) continue;
      final big = _plan(at, split + 1, hi, target, mask & ~(1 << spare), memo);
      if (big == null) continue;
      final cost = small.cost + big.cost + frameStewart(split - lo + 1, free);
      if (best == null || cost < best.cost) best = (cost: cost, split: split, spare: spare);
    }
  }
  return memo[key] = best;
}
