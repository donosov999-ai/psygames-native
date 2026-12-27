import 'dart:math';

enum LetterGridMode { linked, honeycomb }

typedef GridCell = ({int x, int y});

class LetterGridPuzzle {
  const LetterGridPuzzle(this.id, this.words, this.paths, this.givens);

  final String id;
  final List<String> words;
  final List<List<GridCell>> paths;
  final Map<GridCell, String> givens;

  Set<GridCell> get cells => paths.expand((path) => path).toSet();

  bool accepts(Map<GridCell, String> letters, LetterGridMode mode) {
    if (letters.length != cells.length ||
        !cells.every(letters.containsKey) ||
        !givens.entries.every((entry) => letters[entry.key] == entry.value)) {
      return false;
    }
    final remaining = words.toSet();
    for (final path in paths) {
      final read = path.map((cell) => letters[cell]!).join();
      if (mode == LetterGridMode.linked &&
          read.length - read.split('').toSet().length != 1) {
        return false;
      }
      if (!remaining.remove(read)) {
        final alternate = mode == LetterGridMode.linked
            ? read.split('').reversed.join()
            : [
                for (var i = 1; i < read.length; i++)
                  read.substring(i) + read.substring(0, i),
              ].firstWhere(remaining.contains, orElse: () => '');
        if (!remaining.remove(alternate)) return false;
      }
    }
    return remaining.isEmpty;
  }

  Point<double> center(GridCell cell, LetterGridMode mode) =>
      mode == LetterGridMode.linked
      ? Point(cell.x.toDouble(), cell.y.toDouble())
      : Point(cell.x + cell.y / 2, cell.y * sqrt(3) / 2);
}

LetterGridPuzzle _linked(
  String id,
  List<int> dimensions,
  List<String> words,
  Map<GridCell, String> givens,
) => LetterGridPuzzle(id, words, [
  for (var row = 0; row < dimensions.length; row++)
    [for (var col = 0; col < dimensions[row]; col++) (x: col, y: row)],
  for (var col = 0; col < dimensions.length; col++)
    [for (var row = 0; row < dimensions[col]; row++) (x: col, y: row)],
], givens);

const _clockwise = [
  (x: 1, y: -1),
  (x: 1, y: 0),
  (x: 0, y: 1),
  (x: -1, y: 1),
  (x: -1, y: 0),
  (x: 0, y: -1),
];

List<GridCell> hexCentersFor(int count) => [
  for (var i = 0; i < count; i++) (x: i * 2, y: 0),
];

LetterGridPuzzle _honeycomb(
  String id,
  List<String> words,
  Map<GridCell, String> givens,
) => LetterGridPuzzle(id, words, [
  for (final center in hexCentersFor(words.length))
    [
      for (final step in _clockwise)
        (x: center.x + step.x, y: center.y + step.y),
    ],
], givens);

final linkedBoards = [
  _linked(
    'linked-v2-en-01',
    [4, 4, 4, 3],
    ['EASE', 'EEL', 'EYES', 'LASS', 'MAYA', 'MESS', 'MUM', 'USES'],
    const {
      (x: 1, y: 2): 'S',
      (x: 0, y: 3): 'M',
      (x: 2, y: 3): 'M',
      (x: 2, y: 2): 'A',
      (x: 3, y: 0): 'L',
      (x: 2, y: 1): 'Y',
      (x: 1, y: 1): 'E',
      (x: 3, y: 1): 'E',
      (x: 1, y: 3): 'U',
      (x: 3, y: 2): 'E',
      (x: 2, y: 0): 'A',
    },
  ),
  _linked(
    'linked-v2-en-02',
    [4, 4, 4, 3],
    ['BASS', 'BEE', 'EASE', 'EYES', 'MAYA', 'MESS', 'MUM', 'USES'],
    const {
      (x: 0, y: 3): 'M',
      (x: 2, y: 0): 'A',
      (x: 2, y: 3): 'M',
      (x: 2, y: 2): 'A',
      (x: 3, y: 1): 'E',
      (x: 1, y: 1): 'E',
      (x: 0, y: 0): 'S',
      (x: 2, y: 1): 'Y',
      (x: 3, y: 2): 'E',
      (x: 0, y: 1): 'S',
    },
  ),
  _linked(
    'linked-v2-en-03',
    [4, 4, 4, 3],
    ['AGHA', 'AHA', 'ALAS', 'AREA', 'GLEE', 'HELL', 'HERE', 'SEE'],
    const {
      (x: 1, y: 2): 'E',
      (x: 1, y: 0): 'G',
      (x: 0, y: 0): 'A',
      (x: 2, y: 0): 'H',
      (x: 1, y: 3): 'E',
      (x: 3, y: 0): 'A',
      (x: 3, y: 1): 'H',
      (x: 2, y: 2): 'R',
      (x: 3, y: 2): 'A',
    },
  ),
  _linked(
    'linked-v2-en-04',
    [4, 4, 4, 3],
    ['AGHA', 'AHA', 'AREA', 'BALA', 'BEE', 'GLEE', 'HELL', 'HERE'],
    const {
      (x: 2, y: 1): 'E',
      (x: 3, y: 1): 'H',
      (x: 1, y: 1): 'L',
      (x: 1, y: 3): 'E',
      (x: 2, y: 2): 'R',
      (x: 2, y: 0): 'H',
      (x: 0, y: 0): 'A',
      (x: 0, y: 2): 'A',
    },
  ),
  _linked(
    'linked-v2-en-05',
    [4, 4, 4, 3],
    ['AHA', 'ARYA', 'ASHA', 'BALA', 'BEE', 'EYES', 'HEEL', 'HERE'],
    const {
      (x: 1, y: 3): 'E',
      (x: 0, y: 1): 'L',
      (x: 1, y: 0): 'S',
      (x: 0, y: 0): 'A',
      (x: 2, y: 2): 'R',
      (x: 1, y: 1): 'E',
      (x: 0, y: 2): 'A',
    },
  ),
  _linked(
    'linked-v2-en-06',
    [4, 4, 4, 3],
    ['AHA', 'AREA', 'ASHA', 'BALA', 'BEE', 'EELS', 'HELL', 'HERE'],
    const {
      (x: 0, y: 0): 'A',
      (x: 2, y: 0): 'H',
      (x: 0, y: 2): 'A',
      (x: 2, y: 3): 'E',
      (x: 0, y: 1): 'L',
      (x: 1, y: 0): 'S',
    },
  ),
  _linked(
    'linked-v2-en-07',
    [4, 4, 4, 4],
    ['ALBA', 'ALFA', 'AREA', 'ARYA', 'BEER', 'FLEE', 'REEL', 'YELL'],
    const {
      (x: 3, y: 0): 'A',
      (x: 3, y: 1): 'E',
      (x: 2, y: 1): 'E',
      (x: 0, y: 3): 'A',
      (x: 2, y: 0): 'B',
      (x: 2, y: 3): 'R',
    },
  ),
  _linked(
    'linked-v2-en-08',
    [4, 4, 4, 4],
    ['AREA', 'EYES', 'EYRE', 'HEEL', 'LASS', 'SEAS', 'SELL', 'SHES'],
    const {
      (x: 1, y: 1): 'Y',
      (x: 2, y: 1): 'R',
      (x: 1, y: 0): 'E',
      (x: 1, y: 3): 'S',
      (x: 3, y: 0): 'S',
    },
  ),
  _linked(
    'linked-v2-en-09',
    [4, 4, 4, 4],
    ['BALA', 'EASE', 'HELL', 'LASS', 'SELL', 'SHES', 'SUBS', 'USES'],
    const {
      (x: 0, y: 0): 'S',
      (x: 0, y: 2): 'A',
      (x: 3, y: 3): 'S',
      (x: 3, y: 1): 'U',
    },
  ),
  _linked(
    'linked-v2-en-10',
    [4, 4, 4, 4],
    ['AHAB', 'ALAS', 'ALBA', 'ARAB', 'AREA', 'BASS', 'HALL', 'SELL'],
    const {(x: 3, y: 1): 'A', (x: 0, y: 0): 'A', (x: 1, y: 1): 'A'},
  ),
];

final russianLinkedBoards = [
  _linked(
    'linked-v2-ru-01',
    [4, 4, 4, 3],
    ['КАК', 'КАРА', 'КАША', 'РАКА', 'ТАКА', 'ТАРА', 'ТАТ', 'ШАРА'],
    const {
      (x: 1, y: 2): 'Р',
      (x: 0, y: 3): 'Т',
      (x: 2, y: 3): 'Т',
      (x: 2, y: 2): 'А',
      (x: 3, y: 0): 'К',
      (x: 2, y: 1): 'К',
      (x: 1, y: 1): 'А',
      (x: 3, y: 1): 'А',
      (x: 1, y: 3): 'А',
      (x: 3, y: 2): 'К',
      (x: 2, y: 0): 'А',
    },
  ),
  _linked(
    'linked-v2-ru-02',
    [4, 4, 4, 4],
    ['ИМАМ', 'РАМА', 'РАСА', 'САМА', 'ТАРА', 'ФАРА', 'ФАТА', 'ФИФА'],
    const {
      (x: 2, y: 0): 'М',
      (x: 1, y: 3): 'Ф',
      (x: 2, y: 2): 'М',
      (x: 3, y: 0): 'А',
      (x: 3, y: 2): 'А',
      (x: 3, y: 1): 'Т',
      (x: 1, y: 1): 'Р',
      (x: 0, y: 0): 'Р',
      (x: 3, y: 3): 'Ф',
      (x: 0, y: 3): 'А',
      (x: 0, y: 1): 'А',
    },
  ),
  _linked(
    'linked-v2-ru-03',
    [4, 4, 4, 4],
    ['ДАМА', 'ЛАМА', 'ЛАПА', 'МАРА', 'ПАРА', 'РАДА', 'РАСА', 'САМА'],
    const {
      (x: 0, y: 0): 'Л',
      (x: 2, y: 2): 'Р',
      (x: 3, y: 1): 'Д',
      (x: 1, y: 0): 'А',
      (x: 2, y: 0): 'М',
      (x: 2, y: 3): 'А',
      (x: 3, y: 0): 'А',
      (x: 1, y: 2): 'А',
      (x: 3, y: 2): 'А',
      (x: 3, y: 3): 'Р',
    },
  ),
  _linked(
    'linked-v2-ru-04',
    [4, 4, 4, 4],
    ['ДАМА', 'РАДА', 'РАКА', 'РАСА', 'САМА', 'ТАКА', 'ФАРА', 'ФАТА'],
    const {
      (x: 2, y: 1): 'А',
      (x: 3, y: 1): 'Р',
      (x: 1, y: 1): 'К',
      (x: 1, y: 3): 'Т',
      (x: 2, y: 2): 'М',
      (x: 2, y: 0): 'Д',
      (x: 0, y: 0): 'Р',
      (x: 0, y: 2): 'С',
      (x: 1, y: 2): 'А',
    },
  ),
  _linked(
    'linked-v2-ru-05',
    [4, 4, 4, 4],
    ['ЛАМА', 'ЛАПА', 'МАРА', 'ПАРА', 'РАКА', 'ТАКА', 'ФАРА', 'ФАТА'],
    const {
      (x: 1, y: 3): 'Т',
      (x: 0, y: 1): 'А',
      (x: 1, y: 0): 'А',
      (x: 0, y: 0): 'Л',
      (x: 2, y: 2): 'Р',
      (x: 3, y: 3): 'Ф',
      (x: 0, y: 2): 'П',
      (x: 3, y: 0): 'А',
    },
  ),
  _linked(
    'linked-v2-ru-06',
    [4, 4, 4, 4],
    ['ДАМА', 'КАРА', 'МАРА', 'РАДА', 'РАКА', 'РАМА', 'РАСА', 'САМА'],
    const {
      (x: 3, y: 0): 'А',
      (x: 0, y: 0): 'Р',
      (x: 1, y: 1): 'Р',
      (x: 2, y: 0): 'Д',
      (x: 0, y: 2): 'С',
      (x: 0, y: 1): 'А',
      (x: 1, y: 0): 'А',
      (x: 2, y: 3): 'А',
      (x: 3, y: 3): 'Р',
      (x: 2, y: 2): 'М',
      (x: 2, y: 1): 'А',
      (x: 1, y: 3): 'М',
    },
  ),
  _linked(
    'linked-v2-ru-07',
    [4, 4, 4, 4],
    ['ДАМА', 'ИМАМ', 'РАДА', 'РАМА', 'ТАРА', 'ФАРА', 'ФАТА', 'ФИФА'],
    const {
      (x: 3, y: 0): 'А',
      (x: 3, y: 1): 'Ф',
      (x: 2, y: 1): 'А',
      (x: 0, y: 3): 'А',
      (x: 2, y: 0): 'Д',
      (x: 2, y: 3): 'А',
    },
  ),
  _linked(
    'linked-v2-ru-08',
    [4, 4, 4, 4],
    ['ИМАМ', 'КАРА', 'КАША', 'КИКА', 'РАМА', 'РАСА', 'САМА', 'ШАРА'],
    const {
      (x: 1, y: 1): 'М',
      (x: 2, y: 1): 'А',
      (x: 1, y: 0): 'И',
      (x: 1, y: 3): 'М',
      (x: 3, y: 0): 'А',
    },
  ),
  _linked(
    'linked-v2-ru-09',
    [4, 4, 4, 4],
    ['ЖАРА', 'МАРА', 'РАКА', 'САЖА', 'САМА', 'ТАКА', 'ФАРА', 'ФАТА'],
    const {
      (x: 0, y: 0): 'С',
      (x: 0, y: 2): 'М',
      (x: 3, y: 3): 'Ф',
      (x: 3, y: 1): 'Р',
    },
  ),
  _linked(
    'linked-v2-ru-10',
    [4, 4, 4, 4],
    ['ДАМА', 'ДАТА', 'МАРА', 'РАКА', 'ТАКА', 'ТАРА', 'ФАРА', 'ФАТА'],
    const {
      (x: 3, y: 1): 'Р',
      (x: 0, y: 0): 'Д',
      (x: 1, y: 1): 'К',
      (x: 1, y: 0): 'А',
      (x: 0, y: 1): 'А',
      (x: 3, y: 2): 'А',
      (x: 2, y: 1): 'А',
      (x: 1, y: 3): 'Т',
      (x: 2, y: 0): 'Т',
    },
  ),
];

final honeycombBoards = [
  _honeycomb(
    'honeycomb-v2-en-01',
    ['PLANET'],
    const {(x: 1, y: -1): 'A', (x: 0, y: -1): 'L', (x: -1, y: 0): 'P'},
  ),
  _honeycomb(
    'honeycomb-v2-en-02',
    ['POCKET'],
    const {(x: -1, y: 1): 'T', (x: 0, y: -1): 'O'},
  ),
  _honeycomb(
    'honeycomb-v2-en-03',
    ['TIGERS', 'PURPLE'],
    const {(x: 1, y: 0): 'R', (x: -1, y: 0): 'I', (x: -1, y: 1): 'T'},
  ),
  _honeycomb(
    'honeycomb-v2-en-04',
    ['PURPLE', 'STREET'],
    const {
      (x: 1, y: -1): 'L',
      (x: 0, y: -1): 'P',
      (x: 1, y: 0): 'E',
      (x: -1, y: 0): 'R',
      (x: -1, y: 1): 'U',
      (x: 2, y: 1): 'R',
    },
  ),
  _honeycomb(
    'honeycomb-v2-en-05',
    ['PIRATE', 'POCKET'],
    const {(x: -1, y: 0): 'I', (x: 0, y: 1): 'E'},
  ),
  _honeycomb(
    'honeycomb-v2-en-06',
    ['BREEZE', 'TURTLE'],
    const {(x: 0, y: 1): 'E', (x: 2, y: 1): 'T', (x: 0, y: -1): 'E'},
  ),
  _honeycomb(
    'honeycomb-v2-en-07',
    ['BOTTLE', 'WINTER'],
    const {(x: 2, y: 1): 'N', (x: 0, y: 1): 'B'},
  ),
  _honeycomb(
    'honeycomb-v2-en-08',
    ['ROCKET', 'TIGERS', 'POCKET'],
    const {(x: 3, y: 0): 'E', (x: 1, y: 0): 'T', (x: 0, y: 1): 'R'},
  ),
  _honeycomb(
    'honeycomb-v2-en-09',
    ['TUNNEL', 'SUMMER', 'PLANET'],
    const {(x: 0, y: 1): 'N', (x: -1, y: 1): 'N', (x: 3, y: 1): 'N'},
  ),
  _honeycomb(
    'honeycomb-v2-en-10',
    ['ORANGE', 'PENCIL', 'PIRATE'],
    const {(x: 0, y: -1): 'N', (x: 1, y: 0): 'E', (x: 2, y: 1): 'L'},
  ),
];

final russianHoneycombBoards = [
  _honeycomb(
    'honeycomb-v2-ru-01',
    ['РАКЕТА'],
    const {(x: 1, y: -1): 'А', (x: 0, y: -1): 'Р', (x: -1, y: 0): 'А'},
  ),
  _honeycomb(
    'honeycomb-v2-ru-02',
    ['ФОНАРЬ'],
    const {(x: -1, y: 1): 'Ф', (x: 0, y: -1): 'Н'},
  ),
  _honeycomb(
    'honeycomb-v2-ru-03',
    ['ФОНАРЬ', 'БАРСУК'],
    const {(x: 1, y: 0): 'Р', (x: -1, y: 0): 'О', (x: -1, y: 1): 'Ф'},
  ),
  _honeycomb(
    'honeycomb-v2-ru-04',
    ['СНЕЖОК', 'БАНАНЫ'],
    const {
      (x: 1, y: -1): 'С',
      (x: 0, y: -1): 'К',
      (x: 1, y: 0): 'Н',
      (x: -1, y: 0): 'О',
      (x: -1, y: 1): 'Ж',
      (x: 2, y: 1): 'Н',
    },
  ),
  _honeycomb(
    'honeycomb-v2-ru-05',
    ['БУМАГА', 'ФОНАРЬ'],
    const {(x: -1, y: 0): 'М', (x: 0, y: 1): 'Б'},
  ),
  _honeycomb(
    'honeycomb-v2-ru-06',
    ['ЖУРНАЛ', 'БЕРЁЗА'],
    const {(x: 0, y: 1): 'Л', (x: 2, y: 1): 'Ё'},
  ),
  _honeycomb(
    'honeycomb-v2-ru-07',
    ['ЛОШАДЬ', 'МАЛИНА'],
    const {(x: 2, y: 1): 'И', (x: 0, y: 1): 'Д'},
  ),
  _honeycomb(
    'honeycomb-v2-ru-08',
    ['ТУМАНЫ', 'КАМЕРА', 'ЧАЙНИК'],
    const {(x: 3, y: 0): 'А', (x: 1, y: 0): 'М', (x: 0, y: 1): 'А'},
  ),
  _honeycomb(
    'honeycomb-v2-ru-09',
    ['ВОРОНА', 'КАМЕРА', 'РАКЕТА'],
    const {
      (x: 0, y: 1): 'В',
      (x: -1, y: 1): 'О',
      (x: 3, y: 1): 'А',
      (x: 5, y: -1): 'К',
    },
  ),
  _honeycomb(
    'honeycomb-v2-ru-10',
    ['КНОПКА', 'СТАКАН', 'БЕРЁЗА'],
    const {(x: 0, y: -1): 'А', (x: 1, y: 0): 'Н', (x: 2, y: 1): 'К'},
  ),
];
