import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/word_search/restore_word_search.dart';
import 'package:psygames_flutter/games/word_search/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('WW-295 intersecting words share one recovered cell', () {
    const board = RestoreWordSearchBoard(['BGG', 'C.T', 'GGY'], ['CAT', 'BAY']);
    expect(board.solutions().single, {4: 'A'});
    expect(board.pathsWith('CAT', const {}), isEmpty);
    expect(board.pathsWith('CAT', {4: 'A'}).single, [3, 4, 5]);
    expect(board.pathsWith('BAY', {4: 'A'}).single, [0, 4, 8]);
  });

  test('WW-295 an incompatible crossing cannot count as solved', () {
    const board = RestoreWordSearchBoard(['BGG', 'C.T', 'GGY'], ['CAT', 'BOY']);
    expect(board.placements('CAT'), isNotEmpty);
    expect(board.placements('BOY'), isNotEmpty);
    expect(board.solutions(), isEmpty);
  });

  for (final bank in restoreWordSearchBanks.entries) {
    test(
      '${bank.key}: every authored crossing has one consistent solution',
      () {
        for (final board in bank.value) {
          final letters = board.solutions().single;
          expect(letters, isNotEmpty);
          for (final word in board.words) {
            expect(board.pathsWith(word, letters), hasLength(1));
          }
        }
      },
    );
  }

  testWidgets('shared letter, wrong line, resume, and independent level', (
    t,
  ) async {
    const oldGame = 'word_search_skip';
    const restoreGame = 'word_search_restore';
    SharedPreferences.setMockInitialValues({
      'language': 'en',
      SharedState.levelKey(oldGame, 'nzt48'): '4',
    });
    await t.runAsync(() => L.load('en'));
    final state = await SharedState.open();
    final board = restoreWordSearchBanks['en']!.first;
    final solution = board.solutions().single;
    final blank = solution.keys.single;
    final correct = solution.values.single;
    final wrong = board.letterChoices.firstWhere((letter) => letter != correct);
    final lines = [
      for (final word in board.words) board.pathsWith(word, solution).single,
    ];
    final restoreKey = SharedState.levelKey(restoreGame, state.activeProfile);

    Future<void> tap(Key key) async {
      final finder = find.byKey(key);
      await t.ensureVisible(finder);
      await t.tap(finder);
      await t.pumpAndSettle();
    }

    Future<void> open() async {
      LevelLadder.newScreen();
      await t.pumpWidget(
        MaterialApp(
          theme: appShellTheme(state),
          home: WordSearchScreen(state: state, mode: WordSearchMode.restore),
        ),
      );
      await t.pumpAndSettle();
      await tap(const Key('game-start'));
    }

    Future<void> cell(int index) => tap(ValueKey('restore-word-cell-$index'));
    Future<void> letter(String value) =>
        tap(ValueKey('word-search-letter-$value'));
    Future<void> word(List<int> path) async {
      await cell(path.first);
      await cell(path.last);
    }

    await open();
    await word(lines.first);
    expect(find.byKey(const Key('restore-word-error')), findsNothing);
    await letter(wrong);
    await word(lines.first);
    expect(find.byKey(const Key('restore-word-error')), findsOneWidget);
    expect(state.get(restoreKey), isNull);
    await cell(blank);
    await letter(correct);
    await word(lines.first);
    expect(find.text('1/2'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await open();
    expect(find.text('1/2'), findsOneWidget);
    await word(lines.last);
    expect(state.get(restoreKey), '2');
    expect(state.get(SharedState.levelKey(oldGame, state.activeProfile)), '4');
  });
}
