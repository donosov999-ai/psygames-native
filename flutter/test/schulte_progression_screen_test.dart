import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/schulte/pictograms.dart';
import 'package:psygames_flutter/games/schulte/progression_widgets.dart';
import 'package:psygames_flutter/games/schulte/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await L.load('ru');
  });

  testWidgets(
    'a legacy level 52 opens the new level 19 without overwriting old progress',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        SharedState.levelKey('schulte_table', 'nzt48'): '52',
        'psygames_schulte_table_best___shared__': '58',
        'psygames_schulte_table_stars___shared__': '{"51":3,"18":2}',
        'psygames_language': 'ru',
      });
      final state = await SharedState.open();
      LevelLadder.newScreen();
      await tester.pumpWidget(MaterialApp(home: SchulteScreen(state: state)));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const ValueKey('schulte-setup-19')), findsOneWidget);
      expect(find.byKey(const Key('schulte-preview-cell-63')), findsOneWidget);
      expect(find.byKey(const Key('schulte-sequence-goal')), findsNothing);
      expect(state.get(SharedState.levelKey('schulte_table', 'nzt48')), '52');
      expect(
        state.get('psygames_schulte_table_stars___shared__'),
        '{"51":3,"18":2}',
      );
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pump();
      expect(find.byKey(const Key('schulte-sequence-goal')), findsOneWidget);
      expect(find.byKey(const Key('клетка63')), findsOneWidget);
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    },
  );

  testWidgets(
    'speed map shows legacy timed stars without moving new progress',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        SharedState.levelKey('schulte_table', 'nzt48'): '35',
        'psygames_schulte_table_best___shared__': '58',
        'psygames_schulte_table_stars___shared__': '{"18":2,"19":2,"35":3}',
        'psygames_language': 'ru',
      });
      final state = await SharedState.open();
      LevelLadder.newScreen();
      await tester.pumpWidget(MaterialApp(home: SchulteScreen(state: state)));
      await tester.pump();
      await tester.pump();
      await tester.ensureVisible(find.byKey(const Key('hub-mode-speed')));
      await tester.ensureVisible(find.byKey(const Key('hub-mode-speed')));
      await tester.tap(find.byKey(const Key('hub-mode-speed')));
      await tester.pump();
      await tester.pump();
      final speedTrail = tester.widget<LadderSetupTrail>(
        find.byType(LadderSetupTrail),
      );
      expect(await speedTrail.ladder.stars(), {1: 2, 17: 3});
      await tester.pump();
      expect(find.byKey(const Key('setup-level-stars-17')), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('setup-level-trail')));
      await tester.drag(
        find.byKey(const Key('setup-level-trail')),
        const Offset(260, 0),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('level-node-16')));
      await tester.pump();
      expect(find.byKey(const ValueKey('schulte-setup-34')), findsOneWidget);
      expect(
        state.get(SharedState.levelKey('schulte_table_speed', 'nzt48')),
        isNull,
      );
      expect(state.get(SharedState.levelKey('schulte_table', 'nzt48')), '35');
      expect(
        state.get('psygames_schulte_table_stars___shared__'),
        '{"18":2,"19":2,"35":3}',
      );
      await tester.ensureVisible(find.byKey(const Key('hub-mode-levels')));
      await tester.tap(find.byKey(const Key('hub-mode-levels')));
      await tester.pump();
      final newTrail = tester.widget<LadderSetupTrail>(
        find.byType(LadderSetupTrail),
      );
      expect(await newTrail.ladder.stars(), {18: 2});
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    },
  );

  testWidgets('replaying an old speed level leaves both ladders unchanged', (
    tester,
  ) async {
    gameWallMs = () => tester.binding.clock.now().millisecondsSinceEpoch;
    addTearDown(() => gameWallMs = () => DateTime.now().millisecondsSinceEpoch);
    SharedPreferences.setMockInitialValues({
      SharedState.levelKey('schulte_table', 'nzt48'): '35',
      'psygames_schulte_table_best___shared__': '58',
      'psygames_schulte_table_stars___shared__': '{"18":2,"35":3}',
      'psygames_language': 'ru',
    });
    final state = await SharedState.open();
    LevelLadder.newScreen();
    await tester.pumpWidget(MaterialApp(home: SchulteScreen(state: state)));
    await tester.pump();
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('hub-mode-speed')));
    await tester.tap(find.byKey(const Key('hub-mode-speed')));
    await tester.pump();
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('setup-level-trail')));
    await tester.drag(
      find.byKey(const Key('setup-level-trail')),
      const Offset(260, 0),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('level-node-16')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1600));
    for (var turn = 0; turn < 36; turn++) {
      final goal = tester.widget<Text>(find.byKey(const Key('цель'))).data!;
      final target = goal.replaceFirst('Ищи: ', '');
      Finder? cell;
      for (var i = 0; i < 36; i++) {
        final candidate = find.byKey(Key('клетка$i'));
        if (find
            .descendant(of: candidate, matching: find.text(target))
            .evaluate()
            .isNotEmpty) {
          cell = candidate;
          break;
        }
      }
      expect(cell, isNotNull, reason: 'turn $turn target $target');
      await tester.tap(cell!);
      await tester.pump();
    }
    await tester.pump();
    expect(find.byType(LevelResult), findsOneWidget);
    final result = tester.widget<LevelResult>(find.byType(LevelResult));
    expect(result.passed, isTrue);
    expect(result.level, 16);
    expect(state.get(SharedState.levelKey('schulte_table', 'nzt48')), '35');
    expect(state.get('psygames_schulte_table_best___shared__'), '58');
    expect(
      state.get('psygames_schulte_table_stars___shared__'),
      '{"18":2,"35":3}',
    );
    expect(
      state.get(SharedState.levelKey('schulte_table_progression', 'nzt48')),
      isNull,
    );
    expect(
      state.get(SharedState.levelKey('schulte_table_speed', 'nzt48')),
      isNull,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
  });

  testWidgets(
    'new four-row board rejects another row and preserves it through shuffle',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        SharedState.levelKey('schulte_table', 'nzt48'): '52',
        'psygames_schulte_table_best___shared__': '58',
        SharedState.levelKey('schulte_table_progression', 'nzt48'): '55',
        'psygames_schulte_table_progression_best___shared__': '55',
        'psygames_language': 'ru',
      });
      final state = await SharedState.open();
      LevelLadder.newScreen();
      await tester.pumpWidget(MaterialApp(home: SchulteScreen(state: state)));
      await tester.pump();
      await tester.pump();
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pump();

      expect(find.text('1↑ 0/9'), findsOneWidget);
      expect(find.text('2↓ 0/9'), findsOneWidget);

      var tiles = tester
          .widgetList<SequenceTile>(find.byType(SequenceTile))
          .toList();
      final board = tiles.first.board;
      final wrong = tiles.indexWhere(
        (tile) => tile.cell.row == 1 && tile.cell.face == board.target,
      );
      final old = List.of(board.cells);
      await tester.tap(find.byKey(Key('клетка$wrong')));
      await tester.pump();
      expect(board.active, 0);
      expect(board.cells, old);

      for (var turn = 0; turn < 4; turn++) {
        tiles = tester
            .widgetList<SequenceTile>(find.byType(SequenceTile))
            .toList();
        final index = tiles.indexWhere(
          (tile) =>
              tile.cell.row == board.active && tile.cell.face == board.target,
        );
        await tester.tap(find.byKey(Key('клетка$index')));
        await tester.pump();
      }
      expect(board.active, 0);
      expect(board.cells, isNot(old));
      expect(find.text('1↑ 1/9'), findsOneWidget);
      expect(find.text('2↓ 1/9'), findsOneWidget);
      for (var turn = 4; turn < 36; turn++) {
        tiles = tester
            .widgetList<SequenceTile>(find.byType(SequenceTile))
            .toList();
        final index = tiles.indexWhere(
          (tile) =>
              tile.cell.row == board.active &&
              tile.cell.face == board.target &&
              !board.found(tile.cell),
        );
        await tester.tap(find.byKey(Key('клетка$index')));
        await tester.pump();
      }
      await tester.pump();
      expect(state.get(SharedState.levelKey('schulte_table', 'nzt48')), '52');
      expect(
        state.get(SharedState.levelKey('schulte_table_progression', 'nzt48')),
        '56',
      );
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      LevelLadder.newScreen();
      await tester.pumpWidget(MaterialApp(home: SchulteScreen(state: state)));
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const ValueKey('schulte-setup-56')), findsOneWidget);
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    },
  );
  testWidgets('pictogram sequence remains visible while playing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({
      SharedState.levelKey('schulte_table_progression', 'nzt48'): '49',
      'psygames_schulte_table_progression_best___shared__': '49',
      'psygames_language': 'ru',
    });
    final state = await SharedState.open();
    LevelLadder.newScreen();
    await tester.pumpWidget(MaterialApp(home: SchulteScreen(state: state)));
    await tester.pump();
    await tester.pump();
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pump();
    final chain = find.byKey(const ValueKey('schulte-chain-0'));
    expect(chain, findsOneWidget);
    expect(
      find.descendant(of: chain, matching: find.byType(SchultePictogram)),
      findsNWidgets(25),
    );
    final visibleArea = tester.getRect(chain);
    for (final element
        in find
            .descendant(of: chain, matching: find.byType(SchultePictogram))
            .evaluate()) {
      final rect = tester.getRect(find.byWidget(element.widget));
      expect(visibleArea.contains(rect.topLeft), isTrue);
      expect(rect.right, lessThanOrEqualTo(visibleArea.right + .01));
      expect(rect.bottom, lessThanOrEqualTo(visibleArea.bottom + .01));
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
  });
  testWidgets('level 53 starts with visible letter-picture examples', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      SharedState.levelKey('schulte_table_progression', 'nzt48'): '53',
      'psygames_schulte_table_progression_best___shared__': '53',
      'psygames_language': 'ru',
    });
    final state = await SharedState.open();
    LevelLadder.newScreen();
    await tester.pumpWidget(MaterialApp(home: SchulteScreen(state: state)));
    await tester.pump();
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('game-start')), findsOneWidget);
    expect(find.text('Дом → Д'), findsOneWidget);
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
  });
  testWidgets('Hindi example matches the actual first letter target', (
    tester,
  ) async {
    await L.load('hi');
    addTearDown(() => L.load('ru'));
    SharedPreferences.setMockInitialValues({
      SharedState.levelKey('schulte_table_progression', 'nzt48'): '53',
      'psygames_schulte_table_progression_best___shared__': '53',
      'psygames_language': 'hi',
    });
    final state = await SharedState.open();
    LevelLadder.newScreen();
    await tester.pumpWidget(MaterialApp(home: SchulteScreen(state: state)));
    await tester.pump();
    await tester.pump();
    expect(find.text('चाबी → च'), findsOneWidget);
    expect(find.text('चाबी → चा'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
  });
  testWidgets('four row counters fit on a small screen with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({
      SharedState.levelKey('schulte_table_progression', 'nzt48'): '55',
      'psygames_schulte_table_progression_best___shared__': '55',
      'psygames_language': 'ru',
    });
    final state = await SharedState.open();
    LevelLadder.newScreen();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.7)),
          child: child!,
        ),
        home: SchulteScreen(state: state),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pump();
    expect(find.byKey(const Key('schulte-row-progress')), findsOneWidget);
    expect(find.byType(SequenceTile), findsNWidgets(36));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
  });
  testWidgets('10x10 remains visible with large font and RTL in dark mode', (
    tester,
  ) async {
    await L.load('ar');
    addTearDown(() => L.load('ru'));
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({
      SharedState.levelKey('schulte_table_progression', 'nzt48'): '21',
      'psygames_schulte_table_progression_best___shared__': '21',
      'psygames_language': 'ar',
    });
    final state = await SharedState.open();
    LevelLadder.newScreen();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.7)),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: child!,
          ),
        ),
        home: SchulteScreen(state: state),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pump();
    expect(find.byType(SequenceTile), findsNWidgets(100));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
  });
  testWidgets('three-digit targets fit their tiles at large text size', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(720, 1280);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({
      SharedState.levelKey('schulte_table_progression', 'nzt48'): '58',
      'psygames_schulte_table_progression_best___shared__': '58',
      'psygames_language': 'ru',
    });
    final state = await SharedState.open();
    LevelLadder.newScreen();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.7)),
          child: child!,
        ),
        home: SchulteScreen(state: state),
      ),
    );
    await tester.pump();
    await tester.pump();
    final sumPreview = find.byKey(const ValueKey('schulte-chain-2'));
    expect(
      find.descendant(of: sumPreview, matching: find.text('273')),
      findsNothing,
    );
    expect(
      find.descendant(of: sumPreview, matching: find.text('?')),
      findsOneWidget,
    );
    final doublingPreview = find.byKey(const ValueKey('schulte-chain-1'));
    expect(
      find.descendant(of: doublingPreview, matching: find.text('×2')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: doublingPreview, matching: find.text('256')),
      findsNothing,
    );
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pump();
    for (final value in ['128', '256', '273']) {
      final label = find.text(value);
      expect(label, findsOneWidget);
      final tile = find.ancestor(
        of: label,
        matching: find.byType(SequenceTile),
      );
      expect(tile, findsOneWidget);
      expect(
        tester.getRect(tile).contains(tester.getRect(label).topLeft),
        isTrue,
      );
      expect(
        tester.getRect(tile).contains(tester.getRect(label).bottomRight),
        isTrue,
      );
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
  });
}
