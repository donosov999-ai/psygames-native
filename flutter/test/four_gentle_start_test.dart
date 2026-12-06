// Мягкий старт Шульте, SET, OSpan и N-back — по образцу «Струпа»
// (attention_gentle_start_test.dart): «Урок» на первом уровне спрашивает
// «разбор или пробный заход»; пробный заход — диалог поверх каркаса, без
// своего Scaffold, без зашитого текста, без своего «Следующий»; лестница и
// сохранения не трогаются; «Начать» запускает настоящий уровень 1.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/n_back/screen.dart';
import 'package:psygames_flutter/games/ospan/screen.dart';
import 'package:psygames_flutter/games/schulte/screen.dart';
import 'package:psygames_flutter/games/set_game/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedState state;
  setUp(() async {
    GamePreset.clear();
    SharedPreferences.setMockInitialValues({});
    state = await SharedState.open();
    await L.load('ru');
  });
  tearDown(GamePreset.clear);

  Future<void> launch(WidgetTester tester, Widget game) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(home: game));
    await tester.pumpAndSettle();
  }

  Future<void> openPractice(WidgetTester tester, String game) async {
    final help = find.byKey(const Key('game-help-menu'));
    if (help.evaluate().isNotEmpty) {
      await tester.tap(help);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(const Key('game-lesson')));
    await tester.pumpAndSettle();
    expect(find.byKey(Key('$game-demo-option')), findsOneWidget, reason: 'разбор не вытеснен');
    await tester.tap(find.byKey(Key('$game-practice-option')));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
  }

  Future<Map<String, Object?>> prefsNow() async {
    final prefs = await SharedPreferences.getInstance();
    return {for (final k in prefs.getKeys()) k: prefs.get(k)};
  }

  Finder inDialog(Finder f) => find.descendant(of: find.byType(AlertDialog), matching: f);

  Future<void> begin(WidgetTester tester, String game) async {
    await tester.tap(find.byKey(Key('$game-intro-begin')));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    // Обучалка закрыта; поверх может встать карточка правила уровня из каркаса.
    expect(find.byKey(Key('$game-intro-begin')), findsNothing);
    expect(find.text(L.t('teachTitle')), findsNothing);
  }

  testWidgets('Шульте: 3×3, затем 4×4, затем настоящий уровень 1', (tester) async {
    await launch(tester, SchulteScreen(state: state));
    await openPractice(tester, 'schulte');
    final before = await prefsNow();
    await tester.tap(inDialog(find.text('2')));
    await tester.pump();
    expect(find.byKey(const Key('schulte-intro-done')), findsNothing);
    for (var n = 1; n <= 9; n++) {
      await tester.tap(inDialog(find.text('$n')));
      await tester.pump();
    }
    expect(find.byKey(const Key('schulte-intro-done')), findsOneWidget);
    await tester.tap(find.byKey(const Key('schulte-intro-next')));
    await tester.pump();
    for (var n = 1; n <= 16; n++) {
      await tester.tap(inDialog(find.text('$n')));
      await tester.pump();
    }
    expect(await prefsNow(), before);
    await begin(tester, 'schulte');
    expect(find.byKey(const Key('game-start')), findsNothing, reason: 'партия пошла');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('SET: пример тройки, стол из шести, затем настоящий уровень 1', (tester) async {
    await launch(tester, SetGameScreen(state: state));
    await openPractice(tester, 'set');
    final before = await prefsNow();
    await tester.tap(find.byKey(const Key('set-intro-next')));
    await tester.pumpAndSettle();
    for (final i in [0, 1, 2]) {
      await tester.tap(inDialog(find.byKey(Key('карта$i'))));
      await tester.pump();
    }
    expect(find.byKey(const Key('set-intro-wrong')), findsOneWidget);
    for (final i in [0, 2, 4]) {
      await tester.tap(inDialog(find.byKey(Key('карта$i'))));
      await tester.pump();
    }
    expect(find.byKey(const Key('set-intro-done')), findsOneWidget);
    expect(await prefsNow(), before);
    await begin(tester, 'set');
    expect(find.byKey(const Key('game-start')), findsNothing, reason: 'партия пошла');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('OSpan: заходы на 1, 2 и 3 буквы, затем настоящий уровень 1', (tester) async {
    await launch(tester, OspanScreen(state: state));
    await openPractice(tester, 'ospan');
    final before = await prefsNow();
    for (var round = 1; round <= 3; round++) {
      final letters = <String>[];
      for (var i = 0; i < round; i++) {
        await tester.tap(find.byKey(const Key('верно')));
        await tester.pump();
        if (find.byKey(const Key('ospan-intro-wrong')).evaluate().isNotEmpty) {
          await tester.tap(find.byKey(const Key('неверно')));
          await tester.pump();
        }
        letters.add(tester.widget<Text>(find.byKey(const Key('ospan-intro-letter'))).data!);
        await tester.tap(find.byKey(const Key('ospan-intro-next')));
        await tester.pump();
      }
      await tester.enterText(find.byKey(const Key('ospan-intro-input')), 'x');
      await tester.tap(find.byKey(const Key('ospan-intro-check')));
      await tester.pump();
      expect(find.byKey(const Key('ospan-intro-wrong')), findsOneWidget);
      await tester.enterText(find.byKey(const Key('ospan-intro-input')), letters.join().toLowerCase());
      await tester.tap(find.byKey(const Key('ospan-intro-check')));
      await tester.pump();
    }
    expect(await prefsNow(), before);
    await begin(tester, 'ospan');
    expect(find.byKey(const Key('ospan-start')), findsNothing, reason: 'партия пошла');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('N-back: 1 шаг назад в своём темпе, затем настоящий уровень 1', (tester) async {
    await launch(tester, NBackScreen(state: state));
    await openPractice(tester, 'nb');
    final before = await prefsNow();
    await tester.tap(find.byKey(const Key('nb-intro-go')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('nb-intro-no')));
    await tester.pump();
    expect(find.byKey(const Key('nb-intro-wrong')), findsOneWidget, reason: 'ошибка не двигает шаг');
    expect(find.text('2/8'), findsOneWidget);
    for (final match in [true, false, false, true, false, false, true]) {
      await tester.tap(find.byKey(Key(match ? 'nb-intro-match' : 'nb-intro-no')));
      await tester.pump();
    }
    expect(await prefsNow(), before);
    await begin(tester, 'nb');
    expect(find.byKey(const Key('game-start')), findsNothing, reason: 'партия пошла');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
  });
}
