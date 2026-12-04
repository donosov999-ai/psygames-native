import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/schulte/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await L.load('ru');
  });

  testWidgets('gentle boards finish independently and return to normal setup', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'psygames_language': 'ru',
      'psygames_schulte_table_level_nzt48': '1',
      'psygames_schulte_table_best_nzt48': '1',
    });
    final prefs = await SharedPreferences.getInstance();
    final before = {for (final k in prefs.getKeys()) k: prefs.get(k)};
    final state = await SharedState.open();
    LevelLadder.newScreen();
    await tester.pumpWidget(MaterialApp(home: SchulteScreen(state: state)));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('schulte-gentle-open')));
    await tester.tap(find.byKey(const Key('schulte-gentle-open')));
    await tester.pumpAndSettle();
    for (final side in [3, 4]) {
      expect(find.text('Поле $side×$side'), findsOneWidget);
      expect(find.text('Время'), findsNothing);
      for (var number = 1; number <= side * side; number++) {
        final tile = find.ancestor(
          of: find.text('$number'),
          matching: find.byType(InkWell),
        );
        expect(tile, findsOneWidget, reason: 'field $side target $number');
        await tester.tap(tile);
        await tester.pump();
      }
      expect(find.byKey(const Key('schulte-gentle-done')), findsOneWidget);
      await tester.tap(find.byKey(const Key('schulte-gentle-next')));
      await tester.pumpAndSettle();
    }
    expect(find.byKey(const Key('game-start')), findsOneWidget);
    expect({for (final k in prefs.getKeys()) k: prefs.get(k)}, before);
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pump();
    expect(find.byKey(const Key('клетка24')), findsOneWidget);
    for (var number = 1; number <= 25; number++) {
      Finder? tile;
      for (var i = 0; i < 25; i++) {
        final candidate = find.byKey(Key('клетка$i'));
        if (find
            .descendant(of: candidate, matching: find.text('$number'))
            .evaluate()
            .isNotEmpty) {
          tile = candidate;
          break;
        }
      }
      expect(tile, isNotNull, reason: 'normal game target $number');
      await tester.tap(tile!);
      await tester.pump();
    }
    await tester.pump();
    final result = tester.widget<LevelResult>(find.byType(LevelResult));
    expect(result.passed, isTrue);
    expect(result.level, 1);
  });
}
