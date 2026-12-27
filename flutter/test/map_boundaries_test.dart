import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:psygames_flutter/games/puzzles/map_boundaries/model.dart';
import 'package:psygames_flutter/games/puzzles/map_boundaries/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const inlandWitness = ['AAABB', 'ACCBB', 'ACFDD', 'ECCDD', 'EEDDD'];
const coastalWitness = ['AAABB', 'ACCBB', 'ACCDD', 'ECCDD', 'EECDD'];

List<int> cellsOf(List<String> rows) => [
  for (final code in rows.join().codeUnits) code - 65,
];

void paint(BoundaryMap map, List<String> rows) {
  for (final (cell, label) in cellsOf(rows).indexed) {
    map.label(cell, label);
  }
}

void main() {
  test('each original board has exactly one solution', () {
    for (final map in BoundaryMap.levels()) {
      expect(map.solved, isFalse);
      var solutions = 0;
      void fill(int cell) {
        if (cell == map.cells.length) {
          if (map.solved) solutions++;
          return;
        }
        if (map.capitals.contains(cell)) {
          fill(cell + 1);
          return;
        }
        for (var country = 0; country < map.capitals.length; country++) {
          map.label(cell, country);
          fill(cell + 1);
        }
      }

      fill(0);
      expect(solutions, 1, reason: '${map.side}×${map.side}');
    }
  });

  test('coastal challenge uses five connected countries with a coast', () {
    final map = BoundaryMap.coastalChallenge();
    expect(map.capitals, hasLength(5));
    expect(map.requiresCoast, isTrue);
    paint(map, coastalWitness);
    expect(map.solved, isTrue);
    map.label(22, 3);
    expect(map.solved, isFalse);
  });

  test('Country map accepts multiple connected inland layouts', () {
    final map = BoundaryMap.inlandMap();
    expect(map.capitals, hasLength(6));
    expect(map.requiresCoast, isFalse);
    paint(map, inlandWitness);
    expect(map.solved, isTrue);
    const alternative = ['AAABB', 'ACCBB', 'ACFDD', 'ECFDD', 'EEDDD'];
    paint(map, alternative);
    expect(map.solved, isTrue);

    final coastal = BoundaryMap(5, map.capitals, cellsOf(inlandWitness));
    paint(coastal, inlandWitness);
    expect(coastal.solved, isFalse);
  });

  test('an inland country still cannot split into disconnected cells', () {
    final map = BoundaryMap.inlandMap();
    paint(map, inlandWitness);
    map.label(16, 5);
    expect(map.solved, isFalse);
    map.label(16, 2);
    expect(map.solved, isTrue);
  });

  testWidgets('select and solve the six-country mode with an inland capital', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(414, 896);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(() => L.load('en'));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => MapBoundariesScreen.choose(context),
              child: const Text('Other modes'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Other modes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Country map'));
    await tester.pumpAndSettle();
    // Кнопка ведёт на общий вход режима, партию начинает «Начать».
    await tester.tap(find.byKey(const Key('game-start-face')).hitTestable());
    await tester.pumpAndSettle();

    Future<void> tapKey(String key) async {
      final finder = find.byKey(ValueKey('map-boundaries-$key'));
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    final model = BoundaryMap.inlandMap();
    expect(
      tester
          .widget<InkWell>(find.byKey(const Key('map-boundaries-cell-12')))
          .onTap,
      isNull,
    );
    for (var country = 0; country < model.capitals.length; country++) {
      final toLabel = [
        for (final (cell, label) in cellsOf(inlandWitness).indexed)
          if (label == country && !model.capitals.contains(cell)) cell,
      ];
      if (toLabel.isEmpty) continue;
      await tapKey('country-$country');
      for (final cell in toLabel) {
        await tapKey('cell-$cell');
      }
    }
    final store = SharedLevelStore(await SharedState.open());
    expect(await store.readStars('inland_map'), {1: 3});
    await tester.pumpAndSettle();
    expect(find.byType(LevelResult), findsOneWidget);
  });

  test('capital cannot be relabeled', () {
    final map = BoundaryMap.levels().first;
    map.label(map.capitals.first, 1);
    expect(map.cells[map.capitals.first], 0);
  });
}
