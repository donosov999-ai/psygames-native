import 'package:psygames_flutter/games/words_hub/championship/model.dart';

/// Compute reproducible UI moves from the authored rule, not stored button coordinates.
List<List<int>> championshipSolution(ChampionshipBoard board) =>
    switch (board) {
      RackChampionshipBoard rack => _rackMoves(rack),
      PathChampionshipBoard paths => _paths(paths, []),
      CrosswordLoopBoard loop => [
        for (final clue in loop.clues) [loop.options.indexOf(clue.answer)],
        ..._loop(loop, [
          for (final clue in loop.clues) [loop.options.indexOf(clue.answer)],
        ]),
      ],
      CrosswordBuildBoard crossword => [
        for (final answer in crossword.solutions) [answer.end, answer.answer],
      ],
      RebusCrosswordBoard rebus => [_rebus(rebus)],
      CategoryChampionshipBoard categories => [
        [
          for (var i = 0; i < categories.options.length; i++)
            if (categories.groups.every((group) => group.contains(i))) i,
        ],
      ],
      TwinGuessBoard twin => [
        for (final answer in twin.answers) [twin.vocabulary.indexOf(answer)],
      ],
      WordChainBoard chain => [
        for (final clue in chain.clues) [chain.choices.indexOf(clue.answer)],
      ],
      OverlapWordBoard overlap => [
        [
          overlap.choices.indexOf(
            overlap.left.answer.substring(overlap.prefix.length),
          ),
        ],
      ],
      TrimPhraseBoard phrase => [
        [
          for (var i = 0; i < phrase.tokens.length; i++)
            if ([
                  ...phrase.tokens.take(i),
                  ...phrase.tokens.skip(i + 1),
                ].join(' ') ==
                phrase.restored)
              i,
        ],
      ],
      RepeatWordEditBoard edit => [
        [edit.choices.indexOf(edit.edit.apply(edit.testWord))],
      ],
      DirectedPairBoard directed => _rackMoves(
        RackChampionshipBoard([directed.clue], directed.tiles),
      ),
      _ => throw UnsupportedError('${board.runtimeType}'),
    };

List<List<int>> _rackMoves(RackChampionshipBoard board) {
  final pool = List.generate(board.tiles.length, (index) => index);
  return [
    for (final clue in board.clues)
      [
        for (final letter in clue.answer.split(''))
          pool.removeAt(
            pool.indexWhere((index) => board.tiles[index] == letter),
          ),
      ],
  ];
}

Iterable<List<int>> _letterPaths(
  List<String> letters,
  String word,
  List<int> partial,
  bool Function(int, int) neighbors,
) sync* {
  if (partial.length == word.length) {
    yield partial;
    return;
  }
  for (final (i, letter) in letters.indexed) {
    if (letter == word[partial.length] &&
        !partial.contains(i) &&
        (partial.isEmpty || neighbors(partial.last, i))) {
      yield* _letterPaths(letters, word, [...partial, i], neighbors);
    }
  }
}

List<List<int>> _paths(PathChampionshipBoard board, List<List<int>> history) {
  if (history.isEmpty && board.placementTurns != 0) {
    return _paths(board, [
      [
        for (final cell in board.blanks)
          board.placementTiles.indexOf(board.letters[cell]),
      ],
    ]);
  }
  final found = board.found(history);
  if (found.length == board.words.length) {
    return [
      ...history,
      for (final word in board.deletions)
        [
          for (var i = 0; i < word.length; i++)
            if (_palindrome(word.substring(0, i) + word.substring(i + 1))) i,
        ],
    ];
  }
  for (final next in board.words.where((word) => !found.contains(word.word))) {
    for (final path in _letterPaths(
      board.letters,
      next.word,
      [],
      board.neighbors,
    )) {
      final outcome = board.move(history, path);
      if (outcome == ChampionshipMove.victory ||
          outcome == ChampionshipMove.accepted) {
        final remaining = _paths(board, [...history, path]);
        if (remaining.isNotEmpty) return remaining;
      }
    }
  }
  return const [];
}

bool _palindrome(String text) => text.split('').reversed.join() == text;

List<List<int>> _loop(CrosswordLoopBoard board, List<List<int>> history) {
  final read = history.length - board.clues.length;
  final letters = List.generate(
    board.clues.length * board.columns,
    board.letterAt,
  );
  for (final path in _letterPaths(
    letters,
    board.readings[read],
    [],
    board.edge,
  )) {
    final outcome = board.move(history, path);
    if (outcome == ChampionshipMove.victory) return [path];
    if (outcome == ChampionshipMove.accepted) {
      final next = _loop(board, [...history, path]);
      if (next.isNotEmpty) return [path, ...next];
    }
  }
  return const [];
}

List<int> _rebus(RebusCrosswordBoard board) {
  final result = List<int>.filled(board.cellCount, -1);
  for (final across in [true, false]) {
    final clue = across ? board.across : board.down;
    final pair = across ? board.acrossPair : board.downPair;
    final cells = board.armCells(clue.answer, pair, across: across);
    for (final (i, cell) in cells.indexed) {
      final after = i > pair ? 1 : 0;
      final tile = clue.answer.substring(
        i + after,
        i + after + (i == pair ? 2 : 1),
      );
      final selected = board.tiles.indexOf(tile);
      if (result[cell] != -1 && result[cell] != selected) {
        throw StateError('The authored words disagree at their shared square');
      }
      result[cell] = selected;
    }
  }
  return result;
}
