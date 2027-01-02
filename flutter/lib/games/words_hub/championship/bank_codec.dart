import 'model.dart';

/// Convert the bundled JSON to exactly the boards the game, lesson and
/// offline validation consume. Load/cache policy lives in the caller.
Map<WordChampionshipMode, List<ChampionshipBoard>> decodeChampionshipWordBank(
  Object? data, {
  required String language,
}) {
  if (data is! Map<String, dynamic> ||
      data['version'] != 1 ||
      data['language'] != language ||
      !WordChampionshipMode.supports(language)) {
    throw const FormatException('Invalid championship word bank');
  }
  final modes = data['modes'];
  if (modes is! Map || modes.length != WordChampionshipMode.values.length) {
    throw const FormatException('Missing championship word modes');
  }
  return Map<WordChampionshipMode, List<ChampionshipBoard>>.unmodifiable({
    for (final mode in WordChampionshipMode.values)
      mode: List<ChampionshipBoard>.unmodifiable(
        _readLevels(mode, modes[mode.name]),
      ),
  });
}

Iterable<ChampionshipBoard> _readLevels(
  WordChampionshipMode mode,
  Object? rows,
) {
  if (rows is! List || rows.length != mode.levelCount) {
    throw FormatException('Invalid level count for ${mode.name}');
  }
  return rows.cast<Map<String, dynamic>>().map(_readBoard);
}

WordClue _clue(Map row) =>
    (clue: row['clue'] as String, answer: row['answer'] as String);

ChampionshipBoard _readBoard(Map<String, dynamic> row) {
  List<T> list<T>(String key) => (row[key] as List).cast<T>();
  List<WordClue> clues() => list<Map>('clues').map(_clue).toList();
  String str(String key) => row[key] as String;
  int number(String key) => row[key] as int;
  bool flag(String key) => row[key] == true;
  return switch (row['type']) {
    'rack' => RackChampionshipBoard(
      clues(),
      list<String>('tiles'),
      spare: number('spare'),
    ),
    'paths' => PathChampionshipBoard(
      number('columns'),
      str('letters').split(''),
      [
        for (final w in list<Map>('words'))
          (
            word: w['word'] as String,
            area: (w['area'] as List?)?.cast<int>().toSet(),
          ),
      ],
      cover: flag('cover'),
      spanWord: row['spanWord'] as String?,
      straight: flag('straight'),
      knight: flag('knight'),
      deletions: (row['deletions'] as List?)?.cast<String>() ?? const [],
      blanks: (row['blanks'] as List?)?.cast<int>() ?? const [],
    ),
    'loop' => CrosswordLoopBoard(
      clues(),
      list<String>('options'),
      list<String>('readings'),
    ),
    'crossword' => CrosswordBuildBoard(
      starts: list<String>('starts'),
      ends: list<String>('ends'),
      answers: list<String>('answers'),
      solutions: [
        for (final pair in list<List>('solutions'))
          (end: pair[0] as int, answer: pair[1] as int),
      ],
      joinAt: (list<int>('joinAt')[0], list<int>('joinAt')[1]),
    ),
    'rebus' => RebusCrosswordBoard(
      _clue(row['across'] as Map),
      _clue(row['down'] as Map),
      list<String>('tiles'),
      number('acrossPair'),
      number('downPair'),
    ),
    'category' => CategoryChampionshipBoard(
      list<String>('titles'),
      list<String>('options'),
      [for (final group in list<List>('groups')) group.cast<int>().toSet()],
    ),
    'twin' => TwinGuessBoard(
      list<String>('answers'),
      list<String>('vocabulary'),
      maxTries: number('maxTries'),
    ),
    'chain' => WordChainBoard(
      str('start'),
      clues(),
      list<String>('choices'),
      alternate: flag('alternate'),
    ),
    'trim' => TrimPhraseBoard(list<String>('tokens'), str('restored')),
    'overlap' => OverlapWordBoard(
      _clue(row['left'] as Map),
      _clue(row['right'] as Map),
      str('prefix'),
      str('suffix'),
      list<String>('choices'),
    ),
    'edit' => RepeatWordEditBoard(
      [
        for (final pair in list<List>('examples'))
          (pair[0] as String, pair[1] as String),
      ],
      str('testWord'),
      list<String>('choices'),
      WordEdit.values.byName(str('edit')),
    ),
    'directed' => DirectedPairBoard(
      _clue(row['clue'] as Map),
      list<String>('tiles'),
      {
        for (final pair in list<List>('edges'))
          (pair[0] as String, pair[1] as String),
      },
    ),
    _ => throw FormatException('Unknown board type: ${row['type']}'),
  };
}
