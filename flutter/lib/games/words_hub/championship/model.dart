import '../../anagrams/guess/model.dart';

const championshipWordKeys = <String>[
  'wordChampionship_sharedRack_title',
  'wordChampionship_sharedRack_rule',
  'wordChampionship_findAndRead_title',
  'wordChampionship_findAndRead_rule',
  'wordChampionship_themePaths_title',
  'wordChampionship_themePaths_rule',
  'wordChampionship_crosswordLoop_title',
  'wordChampionship_crosswordLoop_rule',
  'wordChampionship_crosswordClues_title',
  'wordChampionship_crosswordClues_rule',
  'wordChampionship_crosswordRebus_title',
  'wordChampionship_crosswordRebus_rule',
  'wordChampionship_categoryOverlap_title',
  'wordChampionship_categoryOverlap_rule',
  'wordChampionship_twinGuess_title',
  'wordChampionship_twinGuess_rule',
  'wordChampionship_classicBank_title',
  'wordChampionship_classicBank_rule',
  'wordChampionship_linksBank_title',
  'wordChampionship_linksBank_rule',
  'wordChampionship_spareTile_title',
  'wordChampionship_spareTile_rule',
  'wordChampionship_overlapWords_title',
  'wordChampionship_overlapWords_rule',
  'wordChampionship_repeatedEdit_title',
  'wordChampionship_repeatedEdit_rule',
  'wordChampionship_trimPhrase_title',
  'wordChampionship_trimPhrase_rule',
  'wordChampionship_nestedPaths_title',
  'wordChampionship_nestedPaths_rule',
  'wordChampionship_directedPairs_title',
  'wordChampionship_directedPairs_rule',
  'wordChampionship_knightPaths_title',
  'wordChampionship_knightPaths_rule',
];

enum WordChampionshipMode {
  sharedRack('/games/anagrams?mode=shared-rack'),
  findAndRead('/games/word-search?mode=find-and-read'),
  themePaths('/games/letter-walk?mode=theme-paths'),
  crosswordLoop('/games/word-crossword?mode=loop'),
  crosswordClues('/games/word-crossword?mode=clue-build'),
  crosswordRebus('/games/word-crossword?mode=letter-pairs'),
  categoryOverlap('/games/semantic-sort?mode=category-overlap'),
  twinGuess('/games/anagrams?mode=twin-guess'),
  classicBank('/games/anagrams?mode=clue-bank'),
  linksBank('/games/anagrams?mode=link-bank'),
  spareTile('/games/anagrams?mode=spare-tile'),
  overlapWords('/games/word-connections?mode=overlap'),
  repeatedEdit('/games/anagrams?mode=repeat-edit'),
  trimPhrase('/games/cloze?mode=trim-phrase'),
  nestedPaths('/games/letter-walk?mode=nested-paths'),
  directedPairs('/games/word-labyrinth?mode=directed-pairs'),
  knightPaths('/games/letter-walk?mode=knight-paths');

  const WordChampionshipMode(this.route);

  final String route;
  int get levelCount => this == classicBank || this == linksBank ? 6 : 3;

  String get title => 'wordChampionship_${name}_title';
  String get rule => 'wordChampionship_${name}_rule';
  String progressId(String language) => 'words_championship_${name}_$language';
  static bool supports(String language) => language == 'ru' || language == 'en';
}

enum ChampionshipMove { drafting, accepted, wrong, victory, exhausted }

typedef WordClue = ({String clue, String answer});

/// A completed action is separate from the draft. The screen replays these
/// actions quietly when it restores a profile. All cell indices are row-major.
abstract class ChampionshipBoard {
  const ChampionshipBoard();

  ChampionshipMove move(List<List<int>> history, List<int> input);
}

class RackChampionshipBoard extends ChampionshipBoard {
  const RackChampionshipBoard(this.clues, this.tiles, {this.spare = 0});
  final List<WordClue> clues;
  final List<String> tiles;
  final int spare;

  @override
  ChampionshipMove move(List<List<int>> history, List<int> input) {
    if (history.length >= clues.length) return ChampionshipMove.wrong;
    final answer = clues[history.length].answer;
    final available =
        _usable(input, tiles.length) &&
        !history.expand((row) => row).any(input.contains);
    if (!available || input.length > answer.length) {
      return ChampionshipMove.wrong;
    }
    if (input.length < answer.length) return ChampionshipMove.drafting;
    if (input.map((i) => tiles[i]).join() != answer) {
      return ChampionshipMove.wrong;
    }
    if (history.length + 1 != clues.length) return ChampionshipMove.accepted;
    return tiles.length -
                history.fold(input.length, (n, row) => n + row.length) ==
            spare
        ? ChampionshipMove.victory
        : ChampionshipMove.wrong;
  }
}

typedef WordPath = ({String word, Set<int>? area});

class PathChampionshipBoard extends ChampionshipBoard {
  const PathChampionshipBoard(
    this.columns,
    this.letters,
    this.words, {
    this.cover = false,
    this.spanWord,
    this.straight = false,
    this.knight = false,
    this.deletions = const [],
    this.blanks = const [],
  });

  final int columns;
  final List<String> letters;
  final List<WordPath> words;
  final bool cover;
  final String? spanWord;
  final bool straight;
  final bool knight;
  final List<String> deletions;
  final List<int> blanks;

  int get placementTurns => blanks.isEmpty ? 0 : 1;
  int get pathFinish => placementTurns + words.length;
  List<String> get placementTiles => [
    letters.last,
    ...blanks
        .map((cell) => letters[cell])
        .toSet()
        .where((tile) => tile != letters.last),
  ];

  List<String> placedLetters(List<int> assignments) {
    if (blanks.isEmpty) return letters;
    final field = letters.toList();
    final options = placementTiles;
    for (final (index, cell) in blanks.indexed) {
      final tile = assignments.length == blanks.length
          ? assignments[index]
          : -1;
      field[cell] = tile < 0 ? '' : options[tile];
    }
    return field;
  }

  List<String> fieldLetters(List<List<int>> history) => placedLetters(
    placementTurns == 0 || history.isEmpty ? const [] : history.first,
  );

  bool _hasPath(WordPath target, List<String> field, List<int> path) {
    if (path.length == target.word.length) return true;
    for (final (cell, tile) in field.indexed) {
      if (tile == target.word[path.length] &&
          !path.contains(cell) &&
          (target.area?.contains(cell) ?? true) &&
          (path.isEmpty || neighbors(path.last, cell)) &&
          _hasPath(target, field, [...path, cell])) {
        return true;
      }
    }
    return false;
  }

  ChampionshipMove _place(List<int> input) {
    if (input.length != blanks.length ||
        input.any((tile) => tile < -1 || tile >= placementTiles.length)) {
      return ChampionshipMove.wrong;
    }
    if (input.contains(-1)) return ChampionshipMove.drafting;
    final field = placedLetters(input);
    return words.every((word) => _hasPath(word, field, const []))
        ? ChampionshipMove.accepted
        : ChampionshipMove.wrong;
  }

  int get rows => letters.length ~/ columns;
  Set<int> get inner => {for (final word in words) ...?word.area};
  int get actionCount => pathFinish + deletions.length;

  bool neighbors(int a, int b) {
    final dy = ((a ~/ columns) - (b ~/ columns)).abs();
    final dx = ((a % columns) - (b % columns)).abs();
    if (knight) return dx * dy == 2;
    return a != b && dy <= 1 && dx <= 1;
  }

  Set<String> found(List<List<int>> history) {
    final field = fieldLetters(history);
    return history
        .skip(placementTurns)
        .take(words.length)
        .map((path) => path.map((i) => field[i]).join())
        .toSet();
  }

  @override
  ChampionshipMove move(List<List<int>> history, List<int> input) {
    if (history.length >= actionCount) return ChampionshipMove.wrong;
    if (placementTurns != 0 && history.isEmpty) return _place(input);
    if (history.length >= pathFinish) {
      final word = deletions[history.length - pathFinish];
      if (input.length != 1 || !_usable(input, word.length)) {
        return ChampionshipMove.wrong;
      }
      final right =
          word.substring(0, input.single) + word.substring(input.single + 1);
      if (right != right.split('').reversed.join()) {
        return ChampionshipMove.wrong;
      }
      return history.length + 1 == actionCount
          ? ChampionshipMove.victory
          : ChampionshipMove.accepted;
    }

    final occupied = cover ? history.expand((path) => path).toSet() : <int>{};
    if (!_usable(input, letters.length) || input.any(occupied.contains)) {
      return ChampionshipMove.wrong;
    }
    for (var i = 1; i < input.length; i++) {
      if (!neighbors(input[i - 1], input[i])) return ChampionshipMove.wrong;
      if (straight &&
          i >= 2 &&
          input[i] - input[i - 1] != input[1] - input[0]) {
        return ChampionshipMove.wrong;
      }
    }

    final foundWords = found(history);
    final field = fieldLetters(history);
    final prefix = input.map((i) => field[i]).join();
    final possibilities = words.where(
      (word) =>
          !foundWords.contains(word.word) &&
          word.word.startsWith(prefix) &&
          (word.area == null || input.every(word.area!.contains)),
    );
    final completed = possibilities.where((word) => word.word == prefix);
    if (completed.isEmpty) {
      final longest = words
          .where((word) => !foundWords.contains(word.word))
          .fold(0, (n, word) => word.word.length > n ? word.word.length : n);
      return input.length < longest
          ? ChampionshipMove.drafting
          : ChampionshipMove.wrong;
    }

    if (prefix == spanWord) {
      final pathRows = input.map((i) => i ~/ columns).toSet();
      final pathColumns = input.map((i) => i % columns).toSet();
      if (!(pathRows.length == rows || pathColumns.length == columns)) {
        return ChampionshipMove.wrong;
      }
    }
    final allWords = foundWords.length + 1 == words.length;
    if (allWords && cover && occupied.length + input.length != letters.length) {
      return ChampionshipMove.wrong;
    }
    return allWords && deletions.isEmpty
        ? ChampionshipMove.victory
        : ChampionshipMove.accepted;
  }
}

class CrosswordLoopBoard extends ChampionshipBoard {
  const CrosswordLoopBoard(this.clues, this.options, this.readings);
  final List<WordClue> clues;
  final List<String> options;
  final List<String> readings;
  int get columns => clues.first.answer.length;

  String letterAt(int index) => clues[index ~/ columns].answer[index % columns];

  bool edge(int a, int b) =>
      ((a ~/ columns) - (b ~/ columns)).abs() +
          ((a % columns) - (b % columns)).abs() ==
      1;

  @override
  ChampionshipMove move(List<List<int>> history, List<int> input) {
    if (history.length < clues.length) {
      return input.length == 1 &&
              _usable(input, options.length) &&
              options[input.single] == clues[history.length].answer
          ? ChampionshipMove.accepted
          : ChampionshipMove.wrong;
    }
    final readingIndex = history.length - clues.length;
    if (readingIndex >= readings.length ||
        !_usable(input, clues.length * columns)) {
      return ChampionshipMove.wrong;
    }
    final earlierCells = history.skip(clues.length).expand((path) => path);
    if (earlierCells.any(input.contains) ||
        input.length > readings[readingIndex].length) {
      return ChampionshipMove.wrong;
    }
    for (var n = 1; n < input.length; n++) {
      if (!edge(input[n - 1], input[n])) return ChampionshipMove.wrong;
    }
    if (input.length < readings[readingIndex].length) {
      return ChampionshipMove.drafting;
    }
    if (input.map(letterAt).join() != readings[readingIndex] ||
        (readingIndex > 0 && !edge(history.last.last, input.first))) {
      return ChampionshipMove.wrong;
    }
    if (readingIndex + 1 != readings.length) return ChampionshipMove.accepted;
    return edge(input.last, history[clues.length].first)
        ? ChampionshipMove.victory
        : ChampionshipMove.wrong;
  }
}

class CrosswordBuildBoard extends ChampionshipBoard {
  const CrosswordBuildBoard({
    required this.starts,
    required this.ends,
    required this.answers,
    required this.solutions,
    required this.joinAt,
  });
  final List<String> starts;
  final List<String> ends;
  final List<String> answers;
  final List<({int end, int answer})> solutions;
  final (int, int) joinAt;

  @override
  ChampionshipMove move(List<List<int>> history, List<int> input) {
    if (history.length >= starts.length ||
        input.isEmpty ||
        input[0] < 0 ||
        input[0] >= ends.length) {
      return ChampionshipMove.wrong;
    }
    if (input.length == 1) return ChampionshipMove.drafting;
    final expected = solutions[history.length];
    if (input.length != 2 ||
        input[0] != expected.end ||
        input[1] != expected.answer) {
      return ChampionshipMove.wrong;
    }
    if (history.isEmpty) return ChampionshipMove.accepted;
    return answers[history.first[1]][joinAt.$1] == answers[input[1]][joinAt.$2]
        ? ChampionshipMove.victory
        : ChampionshipMove.wrong;
  }
}

class RebusCrosswordBoard extends ChampionshipBoard {
  const RebusCrosswordBoard(
    this.across,
    this.down,
    this.tiles,
    this.acrossPair,
    this.downPair,
  );
  final WordClue across;
  final WordClue down;
  final List<String> tiles;
  final int acrossPair;
  final int downPair;
  int get cellCount => across.answer.length + down.answer.length - 3;

  List<int> armCells(String spelling, int pair, {required bool across}) => [
    for (var n = 0; n < spelling.length - 1; n++)
      if (n == pair)
        0
      else if (across)
        n + 1 - (n > pair ? 1 : 0)
      else
        this.across.answer.length - 1 + n - (n > pair ? 1 : 0),
  ];

  @override
  ChampionshipMove move(List<List<int>> history, List<int> input) {
    if (input.length != cellCount) return ChampionshipMove.wrong;
    if (input.every((value) => value == -1)) return ChampionshipMove.drafting;
    for (final (index, tile) in input.indexed) {
      if (tile == -1) continue;
      if (tile < 0 ||
          tile >= tiles.length ||
          tiles[tile].length != (index == 0 ? 2 : 1)) {
        return ChampionshipMove.wrong;
      }
    }
    if (input.contains(-1)) return ChampionshipMove.drafting;
    String read(WordClue clue, int pair, bool horizontal) => armCells(
      clue.answer,
      pair,
      across: horizontal,
    ).map((i) => tiles[input[i]]).join();
    return read(across, acrossPair, true) == across.answer &&
            read(down, downPair, false) == down.answer
        ? ChampionshipMove.victory
        : ChampionshipMove.wrong;
  }
}

class CategoryChampionshipBoard extends ChampionshipBoard {
  const CategoryChampionshipBoard(this.titles, this.options, this.groups);
  final List<String> titles;
  final List<String> options;
  final List<Set<int>> groups;

  @override
  ChampionshipMove move(List<List<int>> history, List<int> input) {
    if (input.length != 1 ||
        !_usable(input, options.length) ||
        !groups.every((group) => group.contains(input.single))) {
      return ChampionshipMove.wrong;
    }
    return ChampionshipMove.victory;
  }
}

class TwinGuessBoard extends ChampionshipBoard {
  const TwinGuessBoard(this.answers, this.vocabulary, {this.maxTries = 6});
  final List<String> answers;
  final List<String> vocabulary;
  final int maxTries;

  @override
  ChampionshipMove move(List<List<int>> history, List<int> input) {
    if (history.length >= maxTries ||
        history.expand((x) => x).toSet().length != history.length ||
        input.length != 1 ||
        !_usable(input, vocabulary.length) ||
        history.any((attempt) => attempt.single == input.single)) {
      return ChampionshipMove.wrong;
    }
    final seen = {
      vocabulary[input.single],
      for (final turn in history) vocabulary[turn.single],
    };
    if (seen.containsAll(answers)) return ChampionshipMove.victory;
    return history.length + 1 == maxTries
        ? ChampionshipMove.exhausted
        : ChampionshipMove.accepted;
  }

  List<LetterMark> marks(int board, int guess) =>
      markGuess(answers[board], vocabulary[guess]);
}

class WordChainBoard extends ChampionshipBoard {
  const WordChainBoard(
    this.start,
    this.clues,
    this.choices, {
    this.alternate = false,
  });
  final String start;
  final List<WordClue> clues;
  final List<String> choices;
  final bool alternate;

  static bool links(String left, String right, {required bool rearrange}) {
    if (left == right || left.length != right.length) return false;
    if (rearrange) {
      return (left.split('')..sort()).join() ==
          (right.split('')..sort()).join();
    }
    return [
          for (var i = 0; i < left.length; i++)
            if (left[i] != right[i]) i,
        ].length ==
        1;
  }

  @override
  ChampionshipMove move(List<List<int>> history, List<int> input) {
    final next = history.length;
    if (next >= clues.length ||
        input.length != 1 ||
        !_usable(input, choices.length)) {
      return ChampionshipMove.wrong;
    }
    final previous = history.isEmpty ? start : clues[next - 1].answer;
    final answer = choices[input.single];
    if (answer != clues[next].answer ||
        !links(previous, answer, rearrange: alternate && next.isEven)) {
      return ChampionshipMove.wrong;
    }
    return next + 1 == clues.length
        ? ChampionshipMove.victory
        : ChampionshipMove.accepted;
  }
}

bool _usable(List<int> input, int from) =>
    input.toSet().length == input.length &&
    input.every((i) => i >= 0 && i < from);

class TrimPhraseBoard extends ChampionshipBoard {
  const TrimPhraseBoard(this.tokens, this.restored);
  final List<String> tokens;
  final String restored;

  @override
  ChampionshipMove move(List<List<int>> history, List<int> input) =>
      input.length == 1 &&
          _usable(input, tokens.length) &&
          [
                for (final (i, token) in tokens.indexed)
                  if (i != input.single) token,
              ].join(' ') ==
              restored
      ? ChampionshipMove.victory
      : ChampionshipMove.wrong;
}

class OverlapWordBoard extends ChampionshipBoard {
  const OverlapWordBoard(
    this.left,
    this.right,
    this.prefix,
    this.suffix,
    this.choices,
  );
  final WordClue left;
  final WordClue right;
  final String prefix;
  final String suffix;
  final List<String> choices;

  @override
  ChampionshipMove move(List<List<int>> history, List<int> input) {
    if (input.length != 1 || !_usable(input, choices.length)) {
      return ChampionshipMove.wrong;
    }
    final middle = choices[input.single];
    return prefix + middle == left.answer && middle + suffix == right.answer
        ? ChampionshipMove.victory
        : ChampionshipMove.wrong;
  }
}

enum WordEdit {
  reverse,
  swapEnds,
  dropSecond;

  String apply(String word) => switch (this) {
    reverse => word.split('').reversed.join(),
    swapEnds =>
      word[word.length - 1] + word.substring(1, word.length - 1) + word[0],
    dropSecond => word[0] + word.substring(2),
  };
}

class RepeatWordEditBoard extends ChampionshipBoard {
  const RepeatWordEditBoard(
    this.examples,
    this.testWord,
    this.choices,
    this.edit,
  );
  final List<(String, String)> examples;
  final String testWord;
  final List<String> choices;
  final WordEdit edit;

  @override
  ChampionshipMove move(List<List<int>> history, List<int> input) =>
      input.length == 1 &&
          _usable(input, choices.length) &&
          edit.apply(testWord) == choices[input.single]
      ? ChampionshipMove.victory
      : ChampionshipMove.wrong;
}

class DirectedPairBoard extends ChampionshipBoard {
  const DirectedPairBoard(this.clue, this.tiles, this.edges);
  final WordClue clue;
  final List<String> tiles;
  final Set<(String, String)> edges;

  @override
  ChampionshipMove move(List<List<int>> history, List<int> input) {
    if (!_usable(input, tiles.length) || input.length > clue.answer.length) {
      return ChampionshipMove.wrong;
    }
    if (input.length < clue.answer.length) return ChampionshipMove.drafting;
    final letters = input.map((i) => tiles[i]).toList();
    final travels = [
      for (var i = 1; i < letters.length; i++) (letters[i - 1], letters[i]),
    ];
    return travels.every(edges.contains) && letters.join() == clue.answer
        ? ChampionshipMove.victory
        : ChampionshipMove.wrong;
  }
}
