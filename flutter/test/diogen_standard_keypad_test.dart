import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/diogen/game.dart';
import 'package:psygames_flutter/games/diogen/logic_game.dart';
import 'package:psygames_flutter/games/diogen/logic_model.dart';
import 'package:psygames_flutter/games/diogen/screen.dart';
import 'package:psygames_flutter/games/sudoku/keypad.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => L.load('ru'));

  for (final slug in ['cross-sums', 'jigsaw-latin', 'letter-kakuro']) {
    testWidgets('$slug keeps literal zero next to erase', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      final game = diogenLogicGames.singleWhere((game) => game.slug == slug);
      final puzzle = game.puzzle;
      final cell = puzzle.givens.indexOf(unentered);
      tester.view.physicalSize = const Size(440, 956);
      tester.view.devicePixelRatio = 1;
      GamePreset.set({'auto': '1'});
      LevelLadder.newScreen();
      addTearDown(() {
        tester.view.reset();
        GamePreset.clear();
        LevelLadder.newScreen();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: DiogenScreen.logic(state: state, game: game),
        ),
      );
      await tester.pumpAndSettle();
      Finder digit(int value) => find.byKey(Key('diogen-logic-value-$value'));
      final zero = tester.getCenter(digit(0));
      final erase = tester.getCenter(
        find.byKey(const Key('diogen-logic-erase')),
      );
      final largest = puzzle.domain.reduce((a, b) => a > b ? a : b);
      expect(tester.getCenter(digit(largest)).dy, zero.dy);
      expect(tester.getCenter(digit(largest)).dx, lessThan(zero.dx));
      expect(zero.dy, erase.dy);
      expect(zero.dx, lessThan(erase.dx));
      if (puzzle.domain.length == 10) {
        expect(tester.getCenter(digit(1)).dy, tester.getCenter(digit(5)).dy);
        expect(tester.getCenter(digit(6)).dy, zero.dy);
        expect(tester.getCenter(digit(1)).dy, lessThan(zero.dy));
      }
      await tester.tap(find.byKey(Key('diogen-logic-cell-$cell')));
      await tester.pump();
      await tester.tap(digit(0));
      await tester.pumpAndSettle();
      expect(
        (ResumeStore(state, game.gameId, 1).peek()!['values'] as List)[cell],
        0,
      );
    });
  }

  for (final (slug, pictograms) in [
    (
      'street-map',
      [
        (Icons.home_rounded, 'diogenHouse'),
        (Icons.route_rounded, 'diogenRoad'),
      ],
    ),
    (
      'rain-clouds',
      [
        (Icons.wb_sunny_outlined, 'diogenClearSky'),
        (Icons.cloud_outlined, 'diogenCloud'),
      ],
    ),
    (
      'nurikabe',
      [
        (Icons.waves_rounded, 'diogenSea'),
        (Icons.landscape_rounded, 'diogenIsland'),
      ],
    ),
  ]) {
    testWidgets('$slug shows icons and saves their matching moves', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      final game = diogenLogicGames.singleWhere((game) => game.slug == slug);
      final cell = game.puzzle.givens.indexOf(unentered);
      GamePreset.set({'auto': '1'});
      LevelLadder.newScreen();
      addTearDown(() {
        GamePreset.clear();
        LevelLadder.newScreen();
      });
      await tester.pumpWidget(
        MaterialApp(
          home: DiogenScreen.logic(state: state, game: game),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('diogen-logic-cell-$cell')));
      await tester.pump();
      for (final (value, (icon, description)) in pictograms.indexed) {
        expect(L.t(description), isNot(description));
        final control = find.byKey(Key('diogen-logic-value-$value'));
        expect(
          find.descendant(of: control, matching: find.byIcon(icon)),
          findsOneWidget,
        );
        expect(
          find.ancestor(
            of: control,
            matching: find.byTooltip(L.t(description)),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(of: control, matching: find.text(L.t(description))),
          findsNothing,
        );
        await tester.tap(control);
        await tester.pumpAndSettle();
        expect(
          (ResumeStore(state, game.gameId, 1).peek()!['values'] as List)[cell],
          value,
        );
      }
    });
  }

  testWidgets('the tent key and placed tent share the picture', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    GamePreset.set({'auto': '1'});
    LevelLadder.newScreen();
    addTearDown(() {
      GamePreset.clear();
      LevelLadder.newScreen();
    });
    await tester.pumpWidget(
      MaterialApp(
        home: DiogenScreen(state: state, game: DiogenGame.tentPairs),
      ),
    );
    await tester.pumpAndSettle();
    final button = find.byKey(const Key('diogen-mark-1'));
    expect(tester.widget<ChoiceChip>(button).tooltip, L.t('runnerTentsTent'));
    final picture = find.byWidgetPredicate(
      (w) =>
          w is Image &&
          w.image is AssetImage &&
          (w.image as AssetImage).assetName == 'assets/puzzle_pieces/tent.png',
    );
    expect(find.descendant(of: button, matching: picture), findsOneWidget);
    final target = find.byKey(const Key('diogen-cell-1'));
    await tester.tap(button);
    await tester.pump();
    await tester.tap(target);
    await tester.pumpAndSettle();
    expect(find.descendant(of: target, matching: picture), findsOneWidget);
    final saved = ResumeStore(state, DiogenGame.tentPairs.gameId, 1).peek();
    expect((saved!['values'] as List)[1], 1);
  });

  testWidgets('decimal input separates zero and erase in two rows', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    final game = diogenLogicGames.singleWhere(
      (g) => g.slug == 'exact-differences',
    );
    final level = Iterable.generate(game.levelCount, (index) => index + 1)
        .firstWhere((level) {
          final puzzle = game.puzzleAt(level);
          return puzzle.domain.contains(1) &&
              puzzle.solution.indexed.any(
                (item) => item.$2 == 12 && puzzle.givens[item.$1] == unentered,
              );
        });
    final puzzle = game.puzzleAt(level);
    final cell = puzzle.solution.indexed
        .firstWhere(
          (item) => item.$2 == 12 && puzzle.givens[item.$1] == unentered,
        )
        .$1;
    final store = SharedLevelStore(state);
    final resume = ResumeStore(state, game.gameId, 1);
    await store.writeInt('${game.gameId}.level', level);
    await store.writeInt('${game.gameId}.best', level);
    await resume.save({
      'level': level,
      'values': [...puzzle.solution]..[cell] = unentered,
      'marks': List.filled(puzzle.solution.length, 0),
      'mates': <int>[],
      'frame': 0,
      'checked': false,
    });

    tester.view.physicalSize = const Size(320, 760);
    tester.view.devicePixelRatio = 1;
    GamePreset.set({'auto': '1'});
    LevelLadder.newScreen();
    addTearDown(() {
      tester.view.reset();
      GamePreset.clear();
      LevelLadder.newScreen();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: DiogenScreen.logic(state: state, game: game),
      ),
    );
    await tester.pumpAndSettle();
    final selectedCell = find.byKey(Key('diogen-logic-cell-$cell'));
    Finder digit(int value) => find.byKey(Key('diogen-logic-value-$value'));
    final erase = find.byKey(const Key('diogen-logic-erase'));
    final locations = [
      for (var v = 1; v <= 9; v++) tester.getCenter(digit(v)),
      tester.getCenter(digit(0)),
      tester.getCenter(erase),
    ];
    expect(locations.take(5).map((p) => p.dy).toSet(), hasLength(1));
    expect(locations.skip(5).map((p) => p.dy).toSet(), hasLength(1));
    expect(locations.last.dy, greaterThan(locations.first.dy));
    expect(locations.last.dx, greaterThan(locations[9].dx));
    expect(find.text('0'), findsWidgets);
    expect(find.byKey(const Key('diogen-logic-palette')), findsNothing);
    expect(find.byKey(const Key('diogen-check')), findsNothing);

    int savedValue() => (resume.peek()?['values'] as List)[cell] as int;
    Future<void> press(Finder target) async {
      await tester.tap(target);
      await tester.pump(const Duration(milliseconds: 80));
    }

    await press(selectedCell);
    await press(digit(1));
    expect(
      find.descendant(of: selectedCell, matching: find.text('1')),
      findsOneWidget,
    );
    expect(find.text(L.t('a11yWrong')), findsNothing);
    expect(savedValue(), unentered);
    await press(erase);
    expect(
      find.descendant(of: selectedCell, matching: find.text('1')),
      findsNothing,
    );

    await press(digit(1));
    await press(selectedCell);
    expect(savedValue(), 1);
    expect(find.text(L.t('a11yWrong')), findsOneWidget);
    await press(erase);
    expect(savedValue(), unentered);
    expect(await store.readStars(game.gameId), isEmpty);

    await press(digit(1));
    await press(digit(0));
    await press(selectedCell);
    expect(savedValue(), 10);
    expect(find.text(L.t('a11yWrong')), findsOneWidget);

    await press(digit(1));
    expect(find.text(L.t('a11yWrong')), findsNothing);
    await press(digit(2));
    expect(savedValue(), 12);
    expect(await store.readStars(game.gameId), {level: 3});
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'a wrong digit is flagged immediately and a correct last move wins',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      final game = diogenLogicGames.singleWhere(
        (g) => g.slug == 'magic-edge-sums',
      );
      final puzzle = game.puzzle;
      final cell = puzzle.givens.indexOf(unentered);
      final answer = puzzle.solution[cell];
      final wrong = puzzle.domain.firstWhere((v) => v != answer);
      final store = SharedLevelStore(state);
      await ResumeStore(state, game.gameId, 1).save({
        'level': 1,
        'values': [...puzzle.solution]..[cell] = unentered,
        'marks': List.filled(puzzle.solution.length, 0),
        'mates': <int>[],
        'frame': 0,
        'checked': false,
      });
      GamePreset.set({'auto': '1'});
      LevelLadder.newScreen();
      addTearDown(() {
        GamePreset.clear();
        LevelLadder.newScreen();
      });
      await tester.pumpWidget(
        MaterialApp(
          home: DiogenScreen.logic(state: state, game: game),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('diogen-logic-cell-$cell')));
      await tester.pump();
      await tester.tap(find.byKey(Key('diogen-logic-value-$wrong')));
      await tester.pump();
      expect(find.text(L.t('a11yWrong')), findsOneWidget);
      expect(await store.readStars(game.gameId), isEmpty);
      await tester.tap(find.byKey(Key('diogen-logic-value-$answer')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(await store.readStars(game.gameId), {1: 3});
    },
  );

  testWidgets('nine-number logic field has the classic Sudoku key positions', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    tester.view.physicalSize = const Size(320, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.reset();
      GamePreset.clear();
      LevelLadder.newScreen();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SudokuKeys(
            n: 9,
            onDigit: (_) {},
            onErase: () {},
            onPaint: (_) {},
          ),
        ),
      ),
    );
    final classic = [
      for (var v = 1; v <= 9; v++) tester.getCenter(find.byKey(Key('digit$v'))),
      tester.getCenter(find.byKey(const Key('erase'))),
    ];

    GamePreset.set({'auto': '1'});
    LevelLadder.newScreen();
    final game = diogenLogicGames.singleWhere(
      (g) => g.slug == 'magic-edge-sums',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: DiogenScreen.logic(state: state, game: game),
      ),
    );
    await tester.pumpAndSettle();
    final actual = [
      for (var v = 1; v <= 9; v++)
        tester.getCenter(find.byKey(Key('diogen-logic-value-$v'))),
      tester.getCenter(find.byKey(const Key('diogen-logic-erase'))),
    ];
    final offset = actual.first - classic.first;
    for (final (index, position) in actual.indexed) {
      expect((position - classic[index] - offset).distance, lessThan(0.5));
    }
    expect(find.byKey(const Key('diogen-check')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('marking an empty cell with × differs from erasing the move', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    final game = diogenLogicGames.singleWhere((g) => g.slug == 'easy-sums');
    final puzzle = game.puzzle;
    final cell = puzzle.givens.indexOf(unentered);
    final draft = ResumeStore(state, game.gameId, 1);
    GamePreset.set({'auto': '1'});
    LevelLadder.newScreen();
    addTearDown(() {
      GamePreset.clear();
      LevelLadder.newScreen();
    });
    await tester.pumpWidget(
      MaterialApp(
        home: DiogenScreen.logic(state: state, game: game),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(Key('diogen-logic-cell-$cell')));
    await tester.pump();
    final blank = find.byKey(const Key('diogen-logic-value-0'));
    expect(
      find.descendant(of: blank, matching: find.text('×')),
      findsOneWidget,
    );
    await tester.tap(blank);
    await tester.pumpAndSettle();
    expect((draft.peek()?['values'] as List)[cell], 0);

    await tester.tap(find.byKey(const Key('diogen-logic-erase')));
    await tester.pumpAndSettle();
    expect((draft.peek()?['values'] as List)[cell], unentered);
  });
}
