/// ОШИБКА ГОРИТ СРАЗУ — японский кроссворд (`Pattern`).
///
/// 🔴 ПОВОД (Денис 07.12.2026): «ошибочное поле не горит ошибкой, и пользователь не знает,
/// что уже ошибся». Замер движком в тот же день, поле 5×5, зерно 7:
///   · закрасил клетку, которая по решению пустая → на кадре ни одного цвета ошибки (7);
///   · закрасил всю строку с подсказкой «2» → красной стала ТОЛЬКО цифра «2», клетки — нет.
/// Автор отмечает лишь доказанное противоречие строки. Пока неверную клетку ещё можно
/// вписать в подсказку, движок молчит, и человек уходит по ложному пути до конца поля.
/// Решение Дениса: «Сразу, как в Судоку» — неверный ход виден в момент хода.
///
/// Как: при раздаче движок решает доску, кадр решения запоминается, ход отменяется
/// обратно (тот же приём, что у разбора, `lesson.dart`). После каждого хода клетка
/// игрока сверяется с клеткой решения, неверная перекрашивается в цвет ошибки автора.
/// Состояние движка не трогается: победу и отмену считает он сам, как раньше.
library;

import 'engine.dart';

/// Режимы, где ошибка подсвечивается сразу. Список, а не «у всех»: у каждой игры свои
/// индексы цветов клетки, и для чужой игры перекраска по индексам Pattern была бы враньём.
const instantMistakeModes = {'Pattern'};

/// Индексы палитры `pattern.c`: 1 — «пусто» (крестик игрока), 2 — закрашено, 4 — не решено,
/// 7 — ошибка. Совпадают с раскладкой `board_surface.dart` для Pattern.
const _patternEmpty = 1, _patternFull = 2, _patternUnknown = 4, _patternError = 7;

/// Клетки поля в кадре: ключ — «x y ш в» внутренней заливки, значение — её цвет.
Map<String, int> patternCells(List<String> ops) {
  final out = <String, int>{};
  for (final op in ops) {
    final t = op.trim().split(RegExp(r'\s+'));
    if (t.length != 6 || t[0] != 'R') continue;
    final c = int.tryParse(t[5]);
    if (c != _patternEmpty && c != _patternFull && c != _patternUnknown) continue;
    out['${t[1]} ${t[2]} ${t[3]} ${t[4]}'] = c!;
  }
  return out;
}

/// Снять кадр решения и вернуть доску как была. `null` — решить не вышло.
List<String>? solvedFrame(TathamEngine engine) {
  final at = engine.statePos;
  if (!engine.solve()) return null;
  final solved = engine.draw();
  var guard = 0;
  while (engine.statePos != at && guard++ < 64) {
    if (!engine.undo()) break;
  }
  if (engine.statePos != at) return null;
  // Кадр после отмены движок обязан перерисовать целиком: следующий draw() — с нуля.
  engine.draw();
  return solved;
}

/// Кадр игрока с перекрашенными ошибками. Ошибка — клетка, где игрок РЕШИЛ
/// (закрасил или поставил крестик), а решение говорит обратное. Нерешённая — не ошибка.
List<String> markMistakes(List<String> ops, Map<String, int> solution) {
  if (solution.isEmpty) return ops;
  return [
    for (final op in ops) _mark(op, solution),
  ];
}

String _mark(String op, Map<String, int> solution) {
  final t = op.trim().split(RegExp(r'\s+'));
  if (t.length != 6 || t[0] != 'R') return op;
  final c = int.tryParse(t[5]);
  if (c != _patternEmpty && c != _patternFull) return op;
  final want = solution['${t[1]} ${t[2]} ${t[3]} ${t[4]}'];
  if (want == null || want == c) return op;
  return 'R ${t[1]} ${t[2]} ${t[3]} ${t[4]} $_patternError';
}

/// Сколько клеток сейчас неверны — для пробы и записи партии.
int mistakeCount(List<String> ops, Map<String, int> solution) {
  var n = 0;
  for (final e in patternCells(ops).entries) {
    if (e.value == _patternUnknown) continue;
    final want = solution[e.key];
    if (want != null && want != e.value) n++;
  }
  return n;
}
