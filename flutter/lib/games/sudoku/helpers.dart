/// ПОМОЩНИКИ «СУДОКУ»: счётчик цифр, чистка пометок, невозможная пометка, подсказка с объяснением.
///
/// Решение Дениса 25.12.2026 по видео Вали. Где работают: «Полегче» — всегда; «Обычная» —
/// по настройке (новичку включены, игравшему раньше выключены); «Пожёстче» — никогда.
///
/// ⚠️ АВТОЗАПОЛНЕНИЯ ПОМЕТОК ЗДЕСЬ НЕТ И НЕ БУДЕТ (`marks.dart`): помощник убирает за игроком
/// то, что тот пометил сам, но кандидатов не раздаёт.
///
/// Все выводы — только по базовому правилу (строка, столбец, квадрат или область). Правило
/// варианта лишь сужает варианты, поэтому такой вывод верен на любой доске, где каждая цифра
/// стоит в группе один раз. Доски, где это не так, отсекает [sudokuHelpersFit].
library;

import '../../shell/shared_state.dart';
import 'roads.dart';

typedef SudokuCellRef = ({int r, int c});

/// Группа, в которой нашлась причина: от неё зависят слова.
enum SudokuUnit { row, col, box }

String sudokuHelpersKey() => SharedState.gamePreferenceKey('sudoku_helpers');

/// Настройка «Обычной» дороги. Записи нет — у новичка включено, у того, кто уже играл, всё
/// остаётся как было. Только читает: открытие экрана сохранений не трогает. Ответ закрепляет
/// первый ход ([keepSudokuHelpersSetting]), иначе на втором уровне помощники выключились бы сами.
bool sudokuHelpersSetting(SharedState state, String profile) {
  final saved = state.get(sudokuHelpersKey());
  if (saved != null) return saved == '1';
  final p = SharedState.progressProfile(profile);
  final played = SudokuRoad.values.any((r) => effectiveRoadLevel(state, profile, r) > 1) ||
      state.get('${SharedState.prefix}sudoku_stars_$p') != null ||
      state.get('${SharedState.prefix}resume_sudoku_$p') != null;
  return !played;
}

/// Закрепить ответ за человеком, если записи ещё нет.
Future<void> keepSudokuHelpersSetting(SharedState state, bool on) async {
  if (state.get(sudokuHelpersKey()) == null) await state.set(sudokuHelpersKey(), on ? '1' : '0');
}

/// Работают ли помощники на дороге.
bool sudokuHelpersOn(SudokuRoad road, {required bool setting}) => switch (road) {
      SudokuRoad.easy => true,
      SudokuRoad.normal => setting,
      SudokuRoad.hard => false,
    };

/// Туман: счёт цифр и «мешает вон та» выдали бы скрытое. Клетка Шрёдингера держит две цифры,
/// и «каждая по разу» к ней неприменимо.
bool sudokuHelpersFit(String variant) => variant != 'fog' && variant != 'schrodinger';

/// Доска глазами помощников: неверные цифры не считаются — по ним выводов делать нельзя.
class SudokuHelperBoard {
  SudokuHelperBoard({
    required List<List<int>> grid,
    required this.solution,
    required this.br,
    required this.bc,
    String variant = 'none',
    List<List<int>>? regions,
  })  : n = solution.length,
        _noBoxes = variant == 'chaos',
        _regions = variant == 'jigsaw' ? regions : null,
        grid = [
          for (var r = 0; r < solution.length; r++)
            [for (var c = 0; c < solution.length; c++) grid[r][c] == solution[r][c] ? grid[r][c] : 0],
        ];

  final int n, br, bc;
  final List<List<int>> solution, grid;
  final List<List<int>>? _regions;
  final bool _noBoxes;

  /// Сколько цифр [d] ещё не поставлено.
  int left(int d) {
    var on = 0;
    for (final row in grid) {
      for (final v in row) {
        if (v == d) on++;
      }
    }
    return n - on;
  }

  /// Клетки группы вместе с самой клеткой; у самосборки квадрата нет — пусто.
  List<SudokuCellRef> unit(SudokuUnit kind, int r, int c) => switch (kind) {
        SudokuUnit.row => [for (var k = 0; k < n; k++) (r: r, c: k)],
        SudokuUnit.col => [for (var k = 0; k < n; k++) (r: k, c: c)],
        SudokuUnit.box when _noBoxes => const [],
        SudokuUnit.box => switch (_regions) {
            final regions? => [
                for (var i = 0; i < n; i++)
                  for (var j = 0; j < n; j++)
                    if (regions[i][j] == regions[r][c]) (r: i, c: j),
              ],
            null => [
                for (var i = 0; i < br; i++)
                  for (var j = 0; j < bc; j++) (r: r ~/ br * br + i, c: c ~/ bc * bc + j),
              ],
          },
      };

  /// Что мешает поставить [d] в клетку: первая группа, где цифра уже стоит. `null` — не мешает ничто.
  ({SudokuUnit unit, SudokuCellRef at})? blocker(int r, int c, int d) {
    for (final kind in SudokuUnit.values) {
      for (final p in unit(kind, r, c)) {
        if ((p.r != r || p.c != c) && grid[p.r][p.c] == d) return (unit: kind, at: p);
      }
    }
    return null;
  }

  bool _fits(int r, int c, int d) => grid[r][c] == 0 && blocker(r, c, d) == null;

  /// Пометки [d], ставшие лишними после верной цифры в клетке.
  List<SudokuCellRef> staleMarks(List<List<int>> marks, int r, int c, int d) {
    final bit = 1 << (d - 1);
    return {
      for (final kind in SudokuUnit.values)
        for (final p in unit(kind, r, c))
          if ((p.r != r || p.c != c) && marks[p.r][p.c] & bit != 0) p,
    }.toList();
  }

  /// Почему в этой клетке стоит именно её цифра; `null` — простым приёмом не объяснить.
  SudokuHintReason? explain(int r, int c) {
    if (grid[r][c] != 0) return null;
    final d = solution[r][c];
    // Квадрат нагляднее строки, поэтому первым.
    for (final kind in const [SudokuUnit.box, SudokuUnit.row, SudokuUnit.col]) {
      final cells = unit(kind, r, c);
      if (cells.isEmpty) continue;
      if (cells.any((p) => (p.r != r || p.c != c) && _fits(p.r, p.c, d))) continue;
      final crossed = [
        for (final p in cells)
          if ((p.r != r || p.c != c) && grid[p.r][p.c] == 0) p,
      ];
      return SudokuHintReason(
        r: r, c: c, digit: d, unit: kind, area: cells.toSet(), crossed: crossed.toSet(),
        blockers: {for (final p in crossed) blocker(p.r, p.c, d)!.at},
      );
    }
    final others = [for (var v = 1; v <= n; v++) if (v != d) v];
    final why = [for (final v in others) blocker(r, c, v)];
    if (why.contains(null)) return null;
    return SudokuHintReason(
      r: r, c: c, digit: d, unit: null,
      area: {for (final kind in SudokuUnit.values) ...unit(kind, r, c)},
      crossed: const {}, blockers: {for (final w in why) w!.at},
    );
  }

  /// Подсказка: для выбранной незаполненной клетки, иначе для самой понятной на доске.
  /// Простого приёма нет — цифра без объяснения ([SudokuHintReason.plain]). `null` — доска решена.
  SudokuHintReason? hint([SudokuCellRef? selected]) {
    if (selected != null && grid[selected.r][selected.c] == 0) {
      return explain(selected.r, selected.c) ?? _plain(selected.r, selected.c);
    }
    SudokuHintReason? naked, first;
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        if (grid[r][c] != 0) continue;
        first ??= _plain(r, c);
        final why = explain(r, c);
        if (why?.unit != null) return why;
        naked ??= why;
      }
    }
    return naked ?? first;
  }

  SudokuHintReason _plain(int r, int c) => SudokuHintReason(
      r: r, c: c, digit: solution[r][c], unit: null, plain: true,
      area: {(r: r, c: c)}, crossed: const {}, blockers: const {});
}

/// Объяснение подсказки: клетка, цифра и то, что показать на доске.
class SudokuHintReason {
  const SudokuHintReason({
    required this.r,
    required this.c,
    required this.digit,
    required this.unit,
    required this.area,
    required this.crossed,
    required this.blockers,
    this.plain = false,
  });

  final int r, c, digit;

  /// Группа, где цифре осталось одно место; `null` — в клетку подходит одна цифра (или [plain]).
  final SudokuUnit? unit;
  final bool plain;

  /// Светлая область, клетки с «×» и цифры, которые мешают.
  final Set<SudokuCellRef> area, crossed, blockers;
}
