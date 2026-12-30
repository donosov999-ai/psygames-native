import 'model.dart';

const hexaWordsRoute = '/games/anagrams?mode=hexa';
const hexaWordsGameId = 'anagrams_hexa_words';

final hexaWordBanks = <String, List<LetterGridPuzzle>>{
  'en': [
    wordHoneycomb(
      'hexa-en-01',
      ['PLANET'],
      {(x: -1, y: 1): 'E', (x: 0, y: -1): 'A', (x: 0, y: 1): 'T'},
    ),
    wordHoneycomb(
      'hexa-en-02',
      ['ORANGE'],
      {(x: -1, y: 0): 'O', (x: 0, y: 1): 'A', (x: 1, y: -1): 'G'},
    ),
    wordHoneycomb(
      'hexa-en-03',
      ['CASTLE', 'FOREST'],
      {
        (x: -1, y: 0): 'C',
        (x: -1, y: 1): 'E',
        (x: 1, y: -1): 'S',
        (x: 1, y: 1): 'F',
        (x: 2, y: -1): 'S',
      },
    ),
    wordHoneycomb(
      'hexa-en-04',
      ['GARDEN', 'MARKET'],
      {
        (x: 0, y: 1): 'D',
        (x: 1, y: 0): 'R',
        (x: 2, y: -1): 'A',
        (x: 2, y: 1): 'E',
        (x: 3, y: -1): 'M',
      },
    ),
    wordHoneycomb(
      'hexa-en-05',
      ['FLOWER', 'RABBIT'],
      {
        (x: 0, y: -1): 'B',
        (x: 0, y: 1): 'T',
        (x: 1, y: -1): 'A',
        (x: 3, y: -1): 'L',
        (x: 3, y: 0): 'O',
      },
    ),
  ],
  'ru': [
    wordHoneycomb(
      'hexa-ru-01',
      ['РАКЕТА'],
      {(x: -1, y: 0): 'А', (x: 1, y: -1): 'А', (x: 1, y: 0): 'Т'},
    ),
    wordHoneycomb(
      'hexa-ru-02',
      ['СОБАКА'],
      {(x: 0, y: -1): 'А', (x: 0, y: 1): 'Б', (x: 1, y: -1): 'К'},
    ),
    wordHoneycomb(
      'hexa-ru-03',
      ['КОРОВА', 'СОРОКА'],
      {
        (x: -1, y: 0): 'К',
        (x: 1, y: -1): 'Р',
        (x: 1, y: 1): 'Р',
        (x: 2, y: -1): 'В',
        (x: 2, y: 1): 'О',
      },
    ),
    wordHoneycomb(
      'hexa-ru-04',
      ['КАРЕТА', 'КОРОНА'],
      {
        (x: 0, y: -1): 'Е',
        (x: 1, y: -1): 'Т',
        (x: 2, y: -1): 'Н',
        (x: 3, y: -1): 'О',
        (x: 3, y: 0): 'Р',
      },
    ),
    wordHoneycomb(
      'hexa-ru-05',
      ['ПАЛЬМА', 'ЛОПАТА'],
      {
        (x: -1, y: 0): 'Л',
        (x: 0, y: -1): 'А',
        (x: 0, y: 1): 'П',
        (x: 1, y: 1): 'П',
        (x: 3, y: 0): 'М',
      },
    ),
  ],
};
