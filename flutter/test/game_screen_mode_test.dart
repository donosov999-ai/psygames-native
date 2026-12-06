import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/game_rules.dart';
import 'package:psygames_flutter/shell/game_screen_mode.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Два режима экрана у каждой игры (решение Дениса 06.12.2026): стандартный с каркасом
/// и полный экран. Переключение — значок в шапке и пункт паузы; выбор — по игре.
void main() {
  setUpAll(() => L.load('ru'));
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    GameScreenMode.debugReset();
  });
  tearDown(() => GameRules.currentRoute = null);

  Widget game({bool fieldOnly = false, VoidCallback? onLesson}) => MaterialApp(
        home: GameShell(
          title: 'Игра',
          fieldOnly: fieldOnly,
          onLesson: onLesson,
          field: (_, _) => const Center(child: Text('поле')),
        ),
      );

  testWidgets('обычная игра: значок в шапке → полный экран → «Обычный экран» в паузе', (t) async {
    GameRules.currentRoute = '/games/sudoku?mode=killer&auto=1';
    var lessons = 0;
    await t.pumpWidget(game(onLesson: () => lessons++));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('game-lesson')), findsOneWidget, reason: 'стандартный режим: шапочка в шапке');

    await t.tap(find.byKey(const Key('game-fullscreen')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('game-fullscreen')), findsNothing, reason: 'в полном экране шапки нет');
    expect(find.text('поле'), findsOneWidget);
    expect(GameScreenMode.choice('/games/sudoku?mode=killer'), isTrue, reason: 'выбор помнится по игре и режиму');
    expect(GameScreenMode.choice('/games/sudoku'), isNull, reason: 'у другого режима — свой выбор');

    await t.tap(find.byKey(const Key('field-only-pause')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('game-lesson')));
    await t.pumpAndSettle();
    expect(lessons, 1, reason: 'в полном экране урок открывается из паузы');

    await t.tap(find.byKey(const Key('field-only-pause')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('game-screen-standard')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('game-fullscreen')), findsOneWidget, reason: 'вернулись к каркасу');
  });

  testWidgets('игра «только поле» по умолчанию в полном экране, но человек может выбрать каркас', (t) async {
    GameRules.currentRoute = '/games/number-run';
    await t.pumpWidget(game(fieldOnly: true, onLesson: () {}));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('field-only-pause')), findsOneWidget);
    expect(find.byKey(const Key('game-fullscreen')), findsNothing);

    GameScreenMode.set('/games/number-run', fullscreen: false);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('game-fullscreen')), findsOneWidget, reason: 'стандартный режим со шапкой');
    expect(find.byKey(const Key('game-lesson')), findsOneWidget);
  });

  testWidgets('без адреса игры переключателя нет — игра идёт в объявленном режиме', (t) async {
    await t.pumpWidget(game());
    await t.pumpAndSettle();
    expect(find.byKey(const Key('game-fullscreen')), findsNothing);
  });
}
