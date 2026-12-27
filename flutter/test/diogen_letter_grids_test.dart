import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/authored_bank.dart';
import 'package:psygames_flutter/games/anagrams/letter_grids/model.dart';
import 'package:psygames_flutter/games/anagrams/letter_grids/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/diogen_words_answers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('linked lines need exactly one equal pair and respect their quota', () {
    const path = [(x: 0, y: 0), (x: 1, y: 0), (x: 2, y: 0), (x: 3, y: 0)];
    const mode = LetterGridMode.linked;
    Map<GridCell, String> place(String word) => {
      for (var i = 0; i < word.length; i++) path[i]: word[i],
    };
    LetterGridPuzzle line(String word) =>
        LetterGridPuzzle('test-line', [word], [path], const {});
    expect(line('BASS').accepts(place('SSAB'), mode), isTrue);
    expect(line('ABBA').accepts(place('ABBA'), mode), isFalse);
    expect(line('AAAB').accepts(place('AAAB'), mode), isFalse);
    expect(line('ABCD').accepts(place('ABCD'), mode), isFalse);
    expect(
      line('BASS').accepts({...place('BASS'), (x: 4, y: 0): 'A'}, mode),
      isFalse,
    );
  });

  test('honeycomb rejects reversal and reuse of a word', () {
    final paths = [
      [for (var x = 0; x < 6; x++) (x: x, y: 0)],
      [for (var x = 0; x < 6; x++) (x: x, y: 1)],
    ];
    const mode = LetterGridMode.honeycomb;
    final board = LetterGridPuzzle(
      'test-rings',
      const ['PLANET', 'SILVER'],
      paths,
      const {},
    );
    Map<GridCell, String> place(String first, String second) => {
      for (var i = 0; i < 6; i++) ...{
        paths[0][i]: first[i],
        paths[1][i]: second[i],
      },
    };
    expect(board.accepts(place('NETPLA', 'VERSIL'), mode), isTrue);
    expect(board.accepts(place('TENALP', 'SILVER'), mode), isFalse);
    expect(board.accepts(place('NETPLA', 'PLANET'), mode), isFalse);
  });

  test('all forty bundled letter grids have exactly one legal fill', () async {
    final english = await AuthoredAnagramBank.load('en');
    final russian = await AuthoredAnagramBank.load('ru');
    final fallback = await AuthoredAnagramBank.load('und');
    expect(
      fallback.linked.map((board) => board.id),
      english.linked.map((board) => board.id),
    );
    expect(fallback.honeycombExample, english.honeycombExample);
    for (final (mode, boards) in [
      (LetterGridMode.linked, english.linked),
      (LetterGridMode.linked, russian.linked),
      (LetterGridMode.honeycomb, english.honeycomb),
      (LetterGridMode.honeycomb, russian.honeycomb),
    ]) {
      expect(boards, hasLength(20));
      expect(boards.map((board) => board.id).toSet(), hasLength(20));
      for (final puzzle in boards) {
        final results = solutions(
          puzzle,
          mode,
          0,
          puzzle.givens,
          puzzle.words,
        ).take(2);
        expect(results, hasLength(1), reason: puzzle.id);
        final answer = results.single;
        expect(answer.keys.toSet(), puzzle.cells);
        expect(puzzle.accepts(puzzle.givens, mode), isFalse);
        final mutable = {...answer}..remove(puzzle.cells.first);
        expect(puzzle.accepts(mutable, mode), isFalse);
      }
    }
  });

  testWidgets(
    'Russian linked grid keeps a draft stored before the asset move',
    (tester) async {
      const key =
          'psygames_anagrams_linked_grid_ru_draft_nzt48_linked-v2-ru-01';
      final oldDraft = jsonEncode({'0,0': 'К'});
      SharedPreferences.setMockInitialValues({
        'language': 'ru',
        'psygames_active_profile': 'nzt48',
        key: oldDraft,
      });
      GamePreset.clear();
      await L.load('ru');
      final state = await SharedState.open();
      await tester.pumpWidget(
        MaterialApp(
          home: LetterGridScreen(state: state, mode: LetterGridMode.linked),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(LevelSetupTrail), findsOneWidget);
      final cell = find.byKey(const Key('letter-grid-0-0'));
      expect(cell, findsNothing);
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: cell, matching: find.text('К')),
        findsOneWidget,
      );
      expect(state.get(key), oldDraft);
    },
  );
}
