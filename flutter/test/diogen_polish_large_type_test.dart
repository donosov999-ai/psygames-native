import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/diogen/logic_game.dart';
import 'package:psygames_flutter/games/diogen/logic_view.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('logic fields stay tappable at 320 pt, large text and RTL', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({
      'psygames_ui_template_id': 'aurora_v1',
    });
    final state = await SharedState.open();
    t.view.physicalSize = const Size(320, 650);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    for (final game in diogenLogicGames) {
      final puzzle = game.puzzleAt((game.levelCount + 1) ~/ 2);
      for (final brightness in Brightness.values) {
        int? selected;
        await t.pumpWidget(
          MaterialApp(
            themeAnimationDuration: Duration.zero,
            theme: appShellTheme(state, brightness: brightness),
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 650),
                textScaler: TextScaler.linear(1.8),
              ),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Scaffold(
                  body: LogicBoardView(
                    puzzle: puzzle,
                    values: puzzle.givens,
                    selected: -1,
                    marks: List.filled(puzzle.layout.cells.length, 0),
                    onTap: (i) => selected = i,
                  ),
                ),
              ),
            ),
          ),
        );
        final first = find
            .byKey(const Key('diogen-logic-cell-0'))
            .hitTestable();
        expect(first, findsOneWidget, reason: '${game.slug} $brightness');
        await t.tap(first);
        expect(selected, 0, reason: '${game.slug} $brightness');
        expect(t.takeException(), isNull, reason: '${game.slug} $brightness');
      }
    }
  });
}
