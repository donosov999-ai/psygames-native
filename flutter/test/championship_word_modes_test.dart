import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/words_hub/championship/bank.dart';
import 'package:psygames_flutter/games/words_hub/championship/model.dart';

import 'support/championship_word_moves.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Map<String, ChampionshipWordBank> banks;
  setUpAll(() async {
    banks = {
      for (final language in ['ru', 'en'])
        language: (await ChampionshipWordBank.load(language))!,
    };
  });
  List<ChampionshipBoard> levelsFor(WordChampionshipMode mode, String language) =>
      banks[language]!.levels(mode);

  for (final language in ['ru', 'en']) {
    for (final mode in WordChampionshipMode.values) {
      test(
        '$language ${mode.name} rejects an invalid move and every level is winnable',
        () {
          final levels = levelsFor(mode, language);
          expect(
            levels,
            hasLength(
              mode == WordChampionshipMode.linksBank ||
                      mode == WordChampionshipMode.classicBank
                  ? 6
                  : 3,
            ),
          );
          for (final (index, board) in levels.indexed) {
            final solution = championshipSolution(board);
            expect(solution, isNotEmpty, reason: 'L${index + 1}');
            final history = <List<int>>[];
            for (final (step, move) in solution.indexed) {
              // -1 is an intentionally empty cell in the nested-grid draft.
              expect(board.move(history, [-2, -2, -2]), ChampionshipMove.wrong);
              final expected = step == solution.length - 1
                  ? ChampionshipMove.victory
                  : ChampionshipMove.accepted;
              expect(
                board.move(history, move),
                expected,
                reason: 'L${index + 1} move ${step + 1}',
              );
              history.add(move);
            }
          }
        },
      );
    }
  }

  test('other languages have no fallback bank', () async {
    for (final mode in WordChampionshipMode.values) {
      for (final locale in [
        'ar',
        'de',
        'es',
        'fr',
        'hi',
        'it',
        'ja',
        'ko',
        'pt',
        'tr',
        'zh',
        'zh-Hant',
      ]) {
        expect(await ChampionshipWordBank.load(locale), isNull);
      }
      expect(mode.progressId('en'), isNot(mode.progressId('ru')));
    }
  });

  test('a shared letter tile cannot be used again in the next word', () {
    final rack =
        levelsFor(WordChampionshipMode.sharedRack, 'en').first
            as RackChampionshipBoard;
    final [a, b] = championshipSolution(rack);
    expect(rack.move([], a.take(2).toList()), ChampionshipMove.drafting);
    expect(rack.move([a], [a[1], ...b.skip(1)]), ChampionshipMove.wrong);
    expect(rack.move([a], b), ChampionshipMove.victory);
  });

  test('an inner word entirely outside the inner area does not score', () {
    final field = PathChampionshipBoard(3, 'CATCHXCAT'.split(''), [
      (word: 'CAT', area: {0, 1, 2}),
      (word: 'CHX', area: null),
    ]);
    expect(field.move([], [6, 7, 8]), ChampionshipMove.wrong);
    expect(field.move([], [0, 1, 2]), ChampionshipMove.accepted);
    expect(
      field.move(
        [
          [0, 1, 2],
        ],
        [3, 4, 5],
      ),
      ChampionshipMove.victory,
    );
  });

  test(
    'two letters at the crossing use a single common tile in both words',
    () {
      final board =
          levelsFor(WordChampionshipMode.crosswordRebus, 'en').first
              as RebusCrosswordBoard;
      final arrangement = championshipSolution(board).single;
      expect(
        board.move([], arrangement.toList()..[0] = -1),
        ChampionshipMove.drafting,
      );
      expect(
        board.move([], arrangement.toList()..[0] = board.tiles.indexOf('TR')),
        ChampionshipMove.wrong,
      );
      expect(board.move([], arrangement), ChampionshipMove.victory);
    },
  );

  test(
    'a shared guess consumes one turn and needs two separate correct words',
    () {
      final board =
          levelsFor(WordChampionshipMode.twinGuess, 'en').first
              as TwinGuessBoard;
      final [first, second] = championshipSolution(board);
      expect(board.move([], first), ChampionshipMove.accepted);
      expect(board.move([first], first), ChampionshipMove.wrong);
      expect(board.marks(0, first.single), isNot(board.marks(1, first.single)));
      expect(board.move([first], second), ChampionshipMove.victory);
      final nonAnswers = [
        for (final (i, word) in board.vocabulary.indexed)
          if (!board.answers.contains(word)) [i],
      ];
      expect(
        board.move(nonAnswers.take(5).toList(), nonAnswers[5]),
        ChampionshipMove.exhausted,
      );
    },
  );

  test('category membership accepts all legitimate alternatives in unranked fixtures', () {
    const level = CategoryChampionshipBoard(
      ['Trees', 'Evergreen'],
      ['FIR', 'SPRUCE', 'BIRCH'],
      [
        {0, 1, 2},
        {0, 1},
      ],
    );
    expect(level.move([], [0]), ChampionshipMove.victory);
    expect(level.move([], [1]), ChampionshipMove.victory);
    expect(level.move([], [2]), ChampionshipMove.wrong);
  });

  test('a one-way pair does not permit the reverse spelling', () {
    final board = levelsFor(
      WordChampionshipMode.directedPairs,
      'en',
    ).first;
    final path = championshipSolution(board).single;
    expect(board.move([], path.reversed.toList()), ChampionshipMove.wrong);
    expect(board.move([], path), ChampionshipMove.victory);
  });

  test('knight search rejects an ordinary neighbor without consuming it', () {
    final board =
        levelsFor(WordChampionshipMode.knightPaths, 'en').first
            as PathChampionshipBoard;
    final moves = championshipSolution(board);
    expect(board.move([], moves.first), ChampionshipMove.accepted);
    expect(board.move([], [0, 1]), ChampionshipMove.wrong);
    expect(board.move([moves.first], moves.last), ChampionshipMove.victory);
  });

  test('the nested grid checks its paths after the last placement', () {
    final board =
        levelsFor(WordChampionshipMode.nestedPaths, 'en')[2]
            as PathChampionshipBoard;
    final solution = championshipSolution(board);
    final setup = solution.first;
    expect(board.move([], setup.toList()..[0] = -1), ChampionshipMove.drafting);
    expect(
      board.move([], List.filled(board.blanks.length, 0)),
      ChampionshipMove.wrong,
    );
    expect(board.move([], setup), ChampionshipMove.accepted);
    expect(board.move([setup], solution[1]), ChampionshipMove.accepted);
  });
}
