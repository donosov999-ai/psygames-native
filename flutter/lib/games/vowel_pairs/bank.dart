import 'model.dart';

final vowelPairsBanks = <String, List<VowelPairsBoard>>{
  'en': [
    VowelPairsBoard(
      width: 3,
      height: 3,
      words: ['CAT', 'MAP'],
      vowels: 'AEIOU',
      dots: {(first: (q: 1, r: 1), second: (q: 2, r: 1)): true},
      givens: {(q: 1, r: 0): 'C', (q: 2, r: 0): 'M'},
    ),
    VowelPairsBoard(
      width: 3,
      height: 3,
      words: ['TIN', 'NET'],
      vowels: 'AEIOU',
      dots: {
        (first: (q: 0, r: 1), second: (q: 0, r: 2)): false,
        (first: (q: 2, r: 1), second: (q: 2, r: 2)): false,
      },
      givens: {(q: 0, r: 1): 'N', (q: 1, r: 1): 'E'},
    ),
    VowelPairsBoard(
      width: 4,
      height: 3,
      words: ['ROPE', 'POST'],
      vowels: 'AEIOU',
      dots: {
        (first: (q: 2, r: 1), second: (q: 1, r: 2)): true,
        (first: (q: 3, r: 1), second: (q: 2, r: 2)): false,
      },
      givens: {(q: 0, r: 1): 'T'},
    ),
    VowelPairsBoard(
      width: 4,
      height: 4,
      words: ['MINT', 'TIME'],
      vowels: 'AEIOU',
      dots: {
        (first: (q: 1, r: 0), second: (q: 2, r: 0)): false,
        (first: (q: 2, r: 1), second: (q: 1, r: 2)): true,
        (first: (q: 2, r: 2), second: (q: 1, r: 3)): false,
      },
      givens: {(q: 1, r: 0): 'T'},
    ),
    VowelPairsBoard(
      width: 5,
      height: 4,
      words: ['SHELF', 'FRESH'],
      vowels: 'AEIOU',
      dots: {
        (first: (q: 0, r: 0), second: (q: 0, r: 1)): false,
        (first: (q: 2, r: 0), second: (q: 2, r: 1)): true,
        (first: (q: 4, r: 0), second: (q: 3, r: 1)): false,
      },
      givens: {(q: 1, r: 0): 'L'},
    ),
  ],
  'ru': [
    VowelPairsBoard(
      width: 3,
      height: 3,
      words: ['КОТ', 'ДОМ'],
      vowels: 'АЕЁИОУЫЭЮЯ',
      dots: {(first: (q: 0, r: 1), second: (q: 1, r: 1)): true},
      givens: {(q: 0, r: 0): 'Д', (q: 1, r: 0): 'К'},
    ),
    VowelPairsBoard(
      width: 3,
      height: 3,
      words: ['ЛУК', 'ЛЕС'],
      vowels: 'АЕЁИОУЫЭЮЯ',
      dots: {(first: (q: 0, r: 0), second: (q: 1, r: 0)): false},
      givens: {(q: 0, r: 1): 'Е'},
    ),
    VowelPairsBoard(
      width: 4,
      height: 3,
      words: ['МОРЕ', 'КОРМ'],
      vowels: 'АЕЁИОУЫЭЮЯ',
      dots: {
        (first: (q: 2, r: 1), second: (q: 1, r: 2)): true,
        (first: (q: 3, r: 1), second: (q: 3, r: 2)): false,
      },
      givens: {(q: 0, r: 1): 'Е'},
    ),
    VowelPairsBoard(
      width: 4,
      height: 4,
      words: ['СЛОН', 'ЛОСЬ'],
      vowels: 'АЕЁИОУЫЭЮЯ',
      dots: {
        (first: (q: 1, r: 1), second: (q: 1, r: 2)): true,
        (first: (q: 3, r: 1), second: (q: 2, r: 2)): false,
      },
      givens: {(q: 0, r: 1): 'Н'},
    ),
    VowelPairsBoard(
      width: 5,
      height: 4,
      words: ['КРАН', 'РАМКА'],
      vowels: 'АЕЁИОУЫЭЮЯ',
      dots: {
        (first: (q: 1, r: 2), second: (q: 1, r: 3)): false,
        (first: (q: 3, r: 2), second: (q: 3, r: 3)): true,
      },
      givens: {(q: 0, r: 2): 'А'},
    ),
  ],
};
