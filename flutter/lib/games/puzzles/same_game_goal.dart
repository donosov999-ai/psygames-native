/// ЦЕЛЬ «СНОСА ГРУПП»: оставить не больше N плиток (решение Дениса 24.12.2026).
///
/// Движок считает победой только пустое поле. Замер: на прежней пятой ступени (15×20,
/// 4 цвета) простая программа очищала поле в одной партии из ста, поэтому лестница
/// и кончалась на пятой. Поле по-прежнему можно очистить полностью — это
/// гарантирует генератор, — но для прохождения достаточно уложиться в цель.
library;

/// Сколько плиток осталось. Считается по записи партии, а не по картинке: ход «Сноса
/// групп» перечисляет снятые клетки (`M12,13,27`), отменённые ходы лежат после STATEPOS.
int? sameGameLeft(String? save) {
  if (save == null) return null;
  final size = RegExp(r'^PARAMS\s*:\d+:(\d+)x(\d+)', multiLine: true).firstMatch(save);
  final at = RegExp(r'^STATEPOS\s*:\d+:(\d+)', multiLine: true).firstMatch(save);
  if (size == null || at == null) return null;
  var left = int.parse(size[1]!) * int.parse(size[2]!);
  final moves = RegExp(r'^MOVE\s*:\d+:M([\d,]+)', multiLine: true).allMatches(save);
  for (final m in moves.take(int.parse(at[1]!) - 1)) {
    left -= m[1]!.split(',').length;
  }
  return left;
}

/// Звёзды за остаток: до трети цели — три, до двух третей — две, иначе одна.
int sameGameStars(int left, int goal) =>
    left * 3 <= goal ? 3 : left * 3 <= goal * 2 ? 2 : 1;
