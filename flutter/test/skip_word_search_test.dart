import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/word_search/screen.dart';
import 'package:psygames_flutter/games/word_search/skip_word_search.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('only a straight sequence skipping one cell is a valid word', () {
    const board = SkipWordSearchBoard(
      ['КБОБТ', 'КОТНР', 'АБОТР', 'ГНРПА', 'ТПАЛМ'],
      ['КОТ'],
    );
    expect(board.wordAt(0, 4), 'КОТ');
    expect(board.wordAt(0, 24), isNull);
    expect(board.wordAt(5, 7), isNull);
    expect(board.wordAt(0, 13), isNull);
    expect(board.wordAt(0, 3), isNull);
    expect(board.path(4, 5), isEmpty);
    expect(board.path(0, 25), isEmpty);
    expect(board.path(24, 0), [24, 12, 0]);
  });

  test('all eight straight directions are available without wrapping rows', () {
    const board = SkipWordSearchBoard(
      ['TTTTT', 'TAAAT', 'TAKAT', 'TAAAT', 'TTTTT'],
      ['KT'],
    );
    expect(board.solutions('KT').map((path) => path.last).toSet(), {
      0,
      2,
      4,
      10,
      14,
      20,
      22,
      24,
    });
  });

  for (final entry in skipWordSearchBanks.entries) {
    test('${entry.key}: every authored target has a unique answer', () {
      for (final board in entry.value) {
        expect(board.words.toSet(), hasLength(board.words.length));
        for (final word in board.words) {
          expect(board.solutions(word), hasLength(1), reason: word);
        }
      }
    });
  }

  testWidgets('partial input, error, resume and one automatic win', (t) async {
    SharedPreferences.setMockInitialValues({'language': 'en'});
    await t.runAsync(() => L.load('en'));
    final state = await SharedState.open();
    final levelKey = SharedState.levelKey(
      'word_search_skip',
      state.activeProfile,
    );
    final board = skipWordSearchBanks['en']!.first;
    final paths = board.words
        .map((word) => board.solutions(word).single)
        .toList();

    await t.binding.setSurfaceSize(const Size(312, 730));
    addTearDown(() => t.binding.setSurfaceSize(null));

    Future<void> open() async {
      LevelLadder.newScreen();
      await t.pumpWidget(
        MaterialApp(
          theme: appShellTheme(state, templateOverride: UiTemplate.aurora),
          home: AuroraGameScope(
            route: skipWordSearchRoute,
            child: WordSearchScreen(state: state, mode: WordSearchMode.skip),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byKey(const Key('game-header-aurora')), findsOneWidget);
      await t.tap(find.byKey(const Key('game-start')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('game-pause')), findsOneWidget);
    }

    Future<void> tapCell(int cell) async {
      final finder = find.byKey(ValueKey('skip-word-cell-$cell'));
      await t.ensureVisible(finder);
      await t.tap(finder);
      await t.pumpAndSettle();
    }

    await open();
    await tapCell(0);
    expect(state.get(levelKey), isNull);
    expect(find.byKey(const Key('skip-word-error')), findsNothing);
    await tapCell(1);
    expect(find.byKey(const Key('skip-word-error')), findsOneWidget);
    await tapCell(paths[0].first);
    await tapCell(paths[0].last);
    expect(find.text('1/2'), findsOneWidget);
    expect(find.byKey(const Key('skip-word-error')), findsNothing);
    await t.pumpWidget(const SizedBox());
    await open();
    expect(find.text('1/2'), findsOneWidget);
    await tapCell(paths[1].first);
    await tapCell(paths[1].last);
    expect(state.get(levelKey), '2');
    expect(find.byKey(const Key('level-result-next')), findsOneWidget);
  });

  testWidgets(
    'prescribed trail level opens without changing personal progress',
    (tester) async {
      SharedPreferences.setMockInitialValues({'language': 'en'});
      await tester.runAsync(() => L.load('en'));
      final state = await SharedState.open();
      final key = SharedState.levelKey('word_search_skip', state.activeProfile);
      await state.set(key, '4');
      GamePreset.set({
        'auto': '1',
        'lvl': '2',
        'ladderGame': 'trail_words',
        'ladderLevel': '12',
      });
      addTearDown(GamePreset.clear);
      LevelLadder.newScreen();
      final outcomes = <bool>[];
      LevelLadder.onOutcome = (passed, _) => outcomes.add(passed);
      addTearDown(() => LevelLadder.onOutcome = null);
      await tester.pumpWidget(
        MaterialApp(
          theme: appShellTheme(state),
          home: WordSearchScreen(state: state, mode: WordSearchMode.skip),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('game-start')), findsNothing);
      final board = skipWordSearchBanks['en']![1];
      for (final word in board.words) {
        final path = board.solutions(word).single;
        for (final cell in [path.first, path.last]) {
          final target = find.byKey(ValueKey('skip-word-cell-$cell'));
          await tester.ensureVisible(target);
          await tester.tap(target);
          await tester.pumpAndSettle();
        }
      }
      expect(outcomes, [true]);
      expect(state.get(key), '4');
    },
  );
}
