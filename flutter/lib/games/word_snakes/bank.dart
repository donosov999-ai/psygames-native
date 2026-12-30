import 'model.dart';

ScrabbleSnakesBoard _starter(
  String down,
  String across,
  String snake, {
  bool transpose = false,
}) {
  return ScrabbleSnakesBoard(
    width: transpose ? 3 : 5,
    height: transpose ? 5 : 3,
    words: [down, across, snake],
    starts: transpose
        ? {
            (row: 2, column: 0): down[0],
            (row: 0, column: 1): across[0],
            (row: 4, column: 0): snake[0],
          }
        : {
            (row: 0, column: 2): down[0],
            (row: 1, column: 0): across[0],
            (row: 0, column: 4): snake[0],
          },
  );
}

final scrabbleSnakesBanks = {
  'en': [
    _starter('CAT', 'SEA', 'DOG'),
    _starter('TIN', 'SKI', 'MAP', transpose: true),
    _starter('SUN', 'EMU', 'BOX'),
    _starter('MAP', 'TEA', 'OWL', transpose: true),
    _starter('CUP', 'EMU', 'RAT'),
  ],
  'ru': [
    _starter('КОТ', 'ДНО', 'СЫР'),
    _starter('МИР', 'ШЛИ', 'ДОМ', transpose: true),
    _starter('ЛУК', 'ЖГУ', 'САД'),
    _starter('РАК', 'ДВА', 'ТРИ', transpose: true),
    _starter('ЗУБ', 'ИЩУ', 'ЛЁД'),
  ],
};
