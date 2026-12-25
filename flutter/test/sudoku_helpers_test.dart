import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/sudoku/helpers.dart';
import 'package:psygames_flutter/games/sudoku/marks.dart';
import 'package:psygames_flutter/games/sudoku/roads.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

List<List<int>> rows(List<String> s) => [for (final r in s) [for (final x in r.split('')) int.parse(x)]];

final puzzle = rows(['530070000', '600195000', '098000060', '800060003', '400803001', '700020006', '060000280', '000419005', '000080079']);
final solution = rows(['534678912', '672195348', '198342567', '859761423', '426853791', '713924856', '961537284', '287419635', '345286179']);

SudokuHelperBoard board([List<List<int>>? grid]) =>
    SudokuHelperBoard(grid: grid ?? puzzle, solution: solution, br: 3, bc: 3);

void main() {
  test('счётчик: сколько цифр осталось; неверная цифра не засчитана', () {
    expect(board().left(5), 6);
    expect(board(solution).left(5), 0);
    final wrong = [for (final r in puzzle) [...r]];
    wrong[0][2] = 5; // по решению там 4
    expect(board(wrong).left(5), 6);
  });

  test('лишние пометки: строка, столбец и квадрат, остальные целы', () {
    final marks = emptyPencilMarks(9);
    void mark(int r, int c, int d) => marks[r][c] |= 1 << (d - 1);
    mark(0, 8, 4); // квадрат
    mark(1, 1, 4); // строка
    mark(3, 7, 4); // столбец
    mark(3, 6, 4); // чужая клетка
    mark(1, 8, 2); // другая цифра
    mark(1, 7, 4); // сама клетка
    expect(board().staleMarks(marks, 1, 7, 4).toSet(), {(r: 0, c: 8), (r: 1, c: 1), (r: 3, c: 7)});
  });

  test('невозможная пометка называет, где мешает', () {
    expect(board().blocker(0, 6, 3), (unit: SudokuUnit.row, at: (r: 0, c: 1)));
    expect(board().blocker(0, 6, 2), (unit: SudokuUnit.col, at: (r: 6, c: 6)));
    expect(board().blocker(0, 6, 6), (unit: SudokuUnit.box, at: (r: 2, c: 7)));
    expect(board().blocker(0, 6, 9), isNull);
  });

  test('🔴 подсказка до конца доски: цифра всегда по решению, у каждого × есть причина', () {
    final g = [for (final r in puzzle) [...r]];
    var explained = 0;
    for (;;) {
      final b = board(g), h = b.hint();
      if (h == null) break;
      expect(h.digit, solution[h.r][h.c]);
      if (!h.plain) explained++;
      for (final x in h.crossed) {
        expect(b.blocker(x.r, x.c, h.digit), isNotNull);
        expect(h.area, contains(x));
      }
      g[h.r][h.c] = h.digit;
    }
    expect(g, solution);
    expect(explained, 51, reason: 'простая доска решается объяснимыми ходами целиком');
  });

  test('подсказка слушает выбранную клетку, а решённую пропускает', () {
    final h = board().hint((r: 0, c: 2))!;
    expect((h.r, h.c), (0, 2));
    expect(board().hint((r: 0, c: 0))!.unit, isNotNull);
    expect(board(solution).hint(), isNull);
  });

  test('кривые блоки: группа — область, а не квадрат; у самосборки квадрата нет', () {
    final regions = [for (var r = 0; r < 9; r++) List.filled(9, r)];
    final jig = SudokuHelperBoard(grid: puzzle, solution: solution, br: 3, bc: 3, variant: 'jigsaw', regions: regions);
    expect(jig.blocker(0, 6, 6), isNull);
    final chaos = SudokuHelperBoard(grid: puzzle, solution: solution, br: 3, bc: 3, variant: 'chaos');
    expect(chaos.unit(SudokuUnit.box, 0, 0), isEmpty);
  });

  test('дороги: «Полегче» всегда, «Обычная» по настройке, «Пожёстче» никогда', () {
    for (final s in [true, false]) {
      expect(sudokuHelpersOn(SudokuRoad.easy, setting: s), isTrue);
      expect(sudokuHelpersOn(SudokuRoad.normal, setting: s), s);
      expect(sudokuHelpersOn(SudokuRoad.hard, setting: s), isFalse);
    }
    expect(sudokuHelpersFit('none'), isTrue);
    expect(sudokuHelpersFit('fog'), isFalse);
    expect(sudokuHelpersFit('schrodinger'), isFalse);
  });

  Future<SharedState> open(Map<String, Object> v) {
    SharedPreferences.setMockInitialValues(v);
    return SharedState.open();
  }

  test('новичку включено и не выключается с ростом уровня; игравшему — как было', () async {
    final fresh = await open({});
    expect(sudokuHelpersSetting(fresh, 'nzt48'), isTrue);
    expect(fresh.get(sudokuHelpersKey()), isNull, reason: 'чтение ничего не пишет');
    await keepSudokuHelpersSetting(fresh, true);
    await fresh.set(sudokuLevelKey('nzt48', SudokuRoad.normal), '7');
    expect(sudokuHelpersSetting(fresh, 'nzt48'), isTrue);
    for (final old in [
      {'psygames_sudoku_level___shared__': '5'},
      {'psygames_sudoku_level___shared___hard': '3'},
      {'psygames_sudoku_stars___shared__': '{"1":3}'},
      {'psygames_resume_sudoku___shared__': '{}'},
    ]) {
      expect(sudokuHelpersSetting(await open(old), 'nzt48'), isFalse, reason: '$old');
    }
  });
}
