import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/set_game/model.dart';
import 'package:psygames_flutter/games/set_game/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await L.load('ru');
  });
  testWidgets(
    'a visual example leads to a real set without recording progress',
    (tester) async {
      SharedPreferences.setMockInitialValues({'psygames_language': 'ru'});
      final prefs = await SharedPreferences.getInstance();
      final before = {for (final k in prefs.getKeys()) k: prefs.get(k)};
      final state = await SharedState.open();
      LevelLadder.newScreen();
      await tester.pumpWidget(
        MaterialApp(
          home: SetGameScreen(state: state, rnd: createRng('bridge')),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('set-gentle-open')));
      await tester.tap(find.byKey(const Key('set-gentle-open')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('set-setup-card-0')), findsOneWidget);
      expect(find.byKey(const Key('set-setup-card-2')), findsOneWidget);
      await tester.tap(find.byKey(const Key('set-gentle-next')));
      await tester.pumpAndSettle();
      for (final index in [0, 1, 2]) {
        await tester.tap(find.byKey(Key('карта$index')));
        await tester.pump();
      }
      expect(find.byKey(const Key('set-gentle-wrong')), findsOneWidget);
      for (final index in [0, 2, 4]) {
        await tester.tap(find.byKey(Key('карта$index')));
        await tester.pump();
      }
      expect(find.byKey(const Key('set-gentle-done')), findsOneWidget);
      await tester.tap(find.byKey(const Key('set-gentle-next')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('game-start')), findsOneWidget);
      expect({for (final k in prefs.getKeys()) k: prefs.get(k)}, before);
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pump();
      final board = buildBoard(createRng('bridge'));
      expect(board.length, 12);
      for (final index in findAnySet(board)!) {
        await tester.tap(find.byKey(Key('карта$index')));
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.text('2/6'), findsOneWidget);
    },
  );
}
