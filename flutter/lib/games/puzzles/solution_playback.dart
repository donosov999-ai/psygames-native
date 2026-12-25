/// ПОКАЗ РЕШЕНИЯ ХОДАМИ — для игр, где движок по «Показать решение» отдаёт не готовую
/// доску, а путь к ней.
///
/// Замер 25.12.2026 по всем режимам с этой кнопкой: `midend_solve` в «Клоцках», «Инерции»
/// и «Заливке» только запоминает путь и подсвечивает первый ход, доска остаётся
/// нерешённой. Следующий ход пути движок делает по второй клавише выбора.
library;

import 'engine.dart';

/// Только эти игры: у остальных вторая клавиша выбора — обычный ход и испортила бы решение.
const solutionPathModes = {'Slide', 'Inertia', 'Flood'};

/// Доиграть запомненный путь до конца и вернуть кадр после каждого хода.
/// Движок остаётся на решённой доске. Пусто — показывать по ходам нечего.
List<List<String>> playSolutionPath(TathamEngine engine, String mode) {
  if (!solutionPathModes.contains(mode)) return const [];
  final frames = <List<String>>[];
  while (engine.status == 0 && frames.length < 2000) {
    final at = engine.statePos;
    engine.select(second: true);
    if (engine.statePos == at) break;
    frames.add(engine.draw());
  }
  if (mode != 'Slide' || frames.isEmpty) return frames;
  return _withoutHints(engine, frames.length) ?? frames;
}

/// «Клоцки» рисуют тень следующего хода поверх доски, и на складе она читалась бы лишним
/// ящиком. Те же ходы без строки решения в записи партии дают чистые кадры.
List<List<String>>? _withoutHints(TathamEngine engine, int moves) {
  final game = engine.indexOf('Slide');
  final solved = engine.saveGame();
  if (solved == null) return null;
  final plain = savedGameWithoutSolve(solved);
  if (plain == null || !engine.restoreGame(game, plain)) return null;
  final back = <List<String>>[];
  for (var i = 0; i < moves; i++) {
    back.add(engine.draw());
    if (!engine.undo()) break;
  }
  if (!engine.restoreGame(game, solved) || back.length != moves) return null;
  return back.reversed.toList(growable: false);
}

/// Запись партии Тэтхэма (`ключ:длина:значение`) без последнего хода SOLVE.
String? savedGameWithoutSolve(String saved) {
  final rows = saved.split('\n');
  final at = rows.lastIndexWhere((row) => row.startsWith('SOLVE   :'));
  if (at < 0) return null;
  rows.removeAt(at);
  for (final key in const ['NSTATES ', 'STATEPOS']) {
    final i = rows.indexWhere((row) => row.startsWith('$key:'));
    if (i < 0) return null;
    final count = int.tryParse(rows[i].split(':').last);
    if (count == null || count < 2) return null;
    final value = '${count - 1}';
    rows[i] = '$key:${value.length}:$value';
  }
  return rows.join('\n');
}

/// Пауза между ходами показа: короткое решение — чтобы успеть разглядеть, длинное —
/// чтобы весь показ занял секунды, а не минуты.
Duration solutionStepPause(int moves) =>
    Duration(milliseconds: moves <= 0 ? 0 : (12000 ~/ moves).clamp(90, 400));
