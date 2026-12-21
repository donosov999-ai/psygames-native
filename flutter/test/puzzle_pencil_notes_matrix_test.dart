// ПОДПИСЬ ВТОРОГО ДЕЙСТВИЯ У ВСЕХ 42 РЕЖИМОВ ТЭТХЭМА (отзыв 21.12.2026).
//
// Эталон Дениса — «Пометки» (множественное): заметки в клетке у судоку-подобных
// режимов (Solo, Towers, Unequal, Keen, Undead) называются так же, как в Судоку,
// с карандашным значком — на ОБОИХ путях: панель действий под доской и вторая
// кнопка курсорного пульта. «Карта» — осознанное исключение: её второй жест
// штрихует целую область, подпись остаётся «Карандаш». Остальные вторые
// действия (флажок, крестик, белая клетка…) не переименовываются.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await L.load('ru');
    await PuzzleModes.load();
  });

  test('42 режима: заметки — «Пометки» на обоих путях, «Карандаш» только у «Карты»', () {
    expect(PuzzleModes.all.length, 42, reason: 'каталог Тэтхэма — 42 режима');
    const notesModes = {'Solo', 'Towers', 'Unequal', 'Keen', 'Undead'};
    final notes = <String>[];
    final pencil = <String>[];
    for (final mode in PuzzleModes.all.values) {
      final isNotes = PuzzlesScreen.pencilNotes(mode);
      if (isNotes) notes.add(mode.engineName);
      final aux = PuzzlesScreen.auxSecondLabelKey(mode);
      final pad = PuzzlesScreen.padSecondLabelKey(mode);
      if (aux == 'puzzleSecondPencil') pencil.add('${mode.engineName}/aux');
      if (pad == 'puzzleSecondPencil') pencil.add('${mode.engineName}/pad');
      if (isNotes) {
        expect(aux, 'sudokuPencilMode', reason: '${mode.engineName}: панель действий');
        expect(pad, 'sudokuPencilMode', reason: '${mode.engineName}: курсорный пульт');
      } else {
        expect(aux, isNot('sudokuPencilMode'),
            reason: '${mode.engineName}: чужих «Пометок» на панели нет');
        expect(pad, isNot('sudokuPencilMode'),
            reason: '${mode.engineName}: чужих «Пометок» на пульте нет');
      }
    }
    expect(notes, unorderedEquals(notesModes),
        reason: 'заметки в клетке — ровно пять судоку-подобных режимов');
    expect(pencil, ['Map/aux', 'Map/pad'],
        reason: '«Карандаш»-штриховка — только у «Карты»; у заметок его нет ни на одном пути');
    expect(L.t('sudokuPencilMode'), 'Пометки', reason: 'эталон подписи — множественное');
  });

  test('обычный Судоку подписывает заметки тем же ключом «Пометки»', () {
    final source = File('lib/games/sudoku/screen.dart').readAsStringSync();
    expect(source.contains("L.t('sudokuPencilMode')"), isTrue,
        reason: 'Судоку и Тэтхэм показывают одну и ту же подпись заметок');
  });
}
