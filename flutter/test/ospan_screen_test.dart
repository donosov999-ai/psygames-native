import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/ospan/model.dart';
import 'package:psygames_flutter/games/ospan/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/span_gentle_test_helpers.dart';

/// КРУГ ИГРАЕТСЯ НАЖАТИЯМИ И ВВОДОМ. Равенство и букву проба читает С ЭКРАНА —
/// как человек, а не из состояния игры.
void main() {
  setUpAll(() async {
    // Подписи — из общего словаря, как в приложении (экран переведён на L.t, задача 4b6f863e).
    TestWidgetsFlutterBinding.ensureInitialized();
    await L.load('ru');
  });

  late SharedState state;
  var opens = 0;

  Future<void> open(WidgetTester tester, {int level = 1, Size? screen, String seed = 'проба'}) async {
    if (screen != null) {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = screen;
      addTearDown(tester.view.reset);
    }
    SharedPreferences.setMockInitialValues({
      if (level != 1) '${SharedState.prefix}ospan_level_nzt48': '$level',
      // Со словарём каркас объявляет правило уровня (с L6 — «hardmath») карточкой поверх
      // поля, и она перехватила бы нажатия. Правило здесь не предмет пробы — помечено показанным.
      LevelRules.seenKey('ospan', 'hardmath'): '1',
    });
    state = await SharedState.open();
    await tester.pumpWidget(MaterialApp(
      home: OspanScreen(key: ValueKey('открытие${opens += 1}'), state: state, rnd: createRng(seed)),
    ));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('равенство')), findsNothing);
    await tester.tap(find.byKey(const Key('ospan-start')));
    await tester.pump();
    await completeOspanIntro(tester);
  }

  String textOf(WidgetTester tester, String key) =>
      tester.widget<Text>(find.byKey(Key(key))).data ?? '';

  /// Проходит круг: отвечает на равенства и собирает показанные буквы.
  Future<List<String>> playRound(WidgetTester tester, OspanParams p, {bool truthful = true}) async {
    final seen = <String>[];
    for (var i = 0; i < p.setSize; i += 1) {
      final shown = textOf(tester, 'равенство');
      // Считаем сами по показанному: проба решает задачу, а не спрашивает ответ.
      final parts = shown.split(' = ');
      final right = int.parse(parts[1]);
      final left = parts[0];
      int? real;
      if (left.contains(' + ')) {
        final ab = left.split(' + ');
        real = int.parse(ab[0]) + int.parse(ab[1]);
      } else if (left.contains(' - ')) {
        final ab = left.split(' - ');
        real = int.parse(ab[0]) - int.parse(ab[1]);
      } else if (left.contains(' × ')) {
        final ab = left.split(' × ');
        real = int.parse(ab[0]) * int.parse(ab[1]);
      }
      final saysCorrect = truthful ? (real == right) : !(real == right);
      await tester.tap(find.byKey(Key(saysCorrect ? 'верно' : 'неверно')));
      await tester.pump();
      seen.add(textOf(tester, 'буква'));
      await tester.pump(Duration(milliseconds: p.letterMs + 20));
    }
    return seen;
  }

  testWidgets('OSpan intro is self-paced, unscored and followed by a normal round', (tester) async {
    SharedPreferences.setMockInitialValues({});
    state = await SharedState.open();
    final reports = <String>[];
    SessionReport.sink = (body) async => reports.add(body);
    addTearDown(() => SessionReport.sink = null);
    await tester.pumpWidget(MaterialApp(home: OspanScreen(state: state, rnd: createRng('intro-proof'))));
    await tester.pump(); await tester.pump();
    final levelBefore = state.get('psygames_ospan_level_nzt48');
    await tester.tap(find.byKey(const Key('ospan-start'))); await tester.pump();
    expect(tester.widget<GameShell>(find.byType(GameShell)).practice, isTrue);
    final eq = textOf(tester, 'ospan-intro-equation');
    final terms = eq.split(' = '), operands = terms[0].split(' ');
    final a = int.parse(operands[0]), b = int.parse(operands[2]);
    final correct = (operands[1] == '+' ? a + b : a - b) == int.parse(terms[1]);
    await tester.pump(const Duration(seconds: 20));
    expect(textOf(tester, 'ospan-intro-equation'), eq);
    await tester.tap(find.byKey(Key(correct ? 'неверно' : 'верно'))); await tester.pump();
    expect(find.byKey(const Key('ospan-intro-wrong')), findsOneWidget);
    expect(textOf(tester, 'ospan-intro-equation'), eq);
    await tester.tap(find.byKey(Key(correct ? 'верно' : 'неверно'))); await tester.pump();
    final first = textOf(tester, 'ospan-intro-letter');
    await tester.pump(const Duration(seconds: 20));
    expect(textOf(tester, 'ospan-intro-letter'), first, reason: 'no timer on the memory element');
    await tester.tap(find.byKey(const Key('ospan-intro-next'))); await tester.pump();
    await tester.enterText(find.byKey(const Key('ospan-intro-input')), 'Ё');
    await tester.tap(find.byKey(const Key('ospan-intro-check'))); await tester.pump();
    expect(find.byKey(const Key('ospan-intro-wrong')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('ospan-intro-input')), first);
    await tester.tap(find.byKey(const Key('ospan-intro-check'))); await tester.pump();
    var pair = '';
    for (var i = 0; i < 2; i++) {
      final parts = textOf(tester, 'ospan-intro-equation').split(' = ');
      final operands = parts[0].split(' ');
      final x = int.parse(operands[0]), y = int.parse(operands[2]);
      final valid = (operands[1] == '+' ? x + y : x - y) == int.parse(parts[1]);
      await tester.tap(find.byKey(Key(valid ? 'верно' : 'неверно'))); await tester.pump();
      pair += textOf(tester, 'ospan-intro-letter');
      await tester.tap(find.byKey(const Key('ospan-intro-next'))); await tester.pump();
    }
    await tester.enterText(find.byKey(const Key('ospan-intro-input')), pair);
    await tester.tap(find.byKey(const Key('ospan-intro-check'))); await tester.pump();
    var triple = '';
    for (var i = 0; i < 3; i++) {
      final parts = textOf(tester, 'ospan-intro-equation').split(' = ');
      final operands = parts[0].split(' ');
      final x = int.parse(operands[0]), y = int.parse(operands[2]);
      final valid = (operands[1] == '+' ? x + y : x - y) == int.parse(parts[1]);
      await tester.tap(find.byKey(Key(valid ? 'верно' : 'неверно'))); await tester.pump();
      triple += textOf(tester, 'ospan-intro-letter');
      await tester.tap(find.byKey(const Key('ospan-intro-next'))); await tester.pump();
    }
    await tester.enterText(find.byKey(const Key('ospan-intro-input')), triple);
    await tester.tap(find.byKey(const Key('ospan-intro-check'))); await tester.pump();
    expect(find.byKey(const Key('ospan-intro-equation')), findsNothing);
    expect(find.byKey(const Key('равенство')), findsOneWidget);
    expect(state.get('psygames_ospan_level_nzt48'), levelBefore);
    expect(reports, isEmpty);
    final seen = await playRound(tester, levelParams(1));
    expect(seen.length, 3);
    await tester.enterText(find.byKey(const Key('ввод')), seen.join());
    await tester.tap(find.byKey(const Key('проверить')));
    await tester.pumpAndSettle();
    expect(reports, hasLength(1), reason: 'only the independent round is reported');
    expect(find.textContaining(L.t('nextLabel')), findsOneWidget);
  });

  testWidgets('🔴 круг играется нажатиями: равенство → буква, потом буквы по порядку', (tester) async {
    await open(tester);
    final p = levelParams(1);
    expect(find.text(L.t('ospan')), findsOneWidget);
    expect(find.byKey(const Key('равенство')), findsOneWidget);

    final seen = await playRound(tester, p);
    expect(seen.length, p.setSize, reason: 'букв показано столько, сколько обещает уровень');
    expect(find.byKey(const Key('ввод')), findsOneWidget, reason: 'после набора спрашивают буквы');

    await tester.enterText(find.byKey(const Key('ввод')), seen.join());
    await tester.tap(find.byKey(const Key('проверить')));
    await tester.pump();
    expect(find.textContaining(L.t('nextLabel')), findsOneWidget, reason: 'все буквы по порядку — уровень взят');
  });

  testWidgets('🔴 порядок букв важен: та же строка задом наперёд уровень не берёт', (tester) async {
    await open(tester, seed: 'порядок');
    final p = levelParams(1);
    final seen = await playRound(tester, p);
    await tester.enterText(find.byKey(const Key('ввод')), seen.reversed.join());
    await tester.tap(find.byKey(const Key('проверить')));
    await tester.pump();
    // Если буквы совпали случайно (палиндром) — проба бессмысленна, проверяем это явно.
    if (seen.join() != seen.reversed.join()) {
      expect(find.text(L.t('retry')), findsOneWidget, reason: 'порядок нарушен — уровень не взят');
    }
  });

  testWidgets('🔴 буква показывается СТОЛЬКО, сколько обещает уровень, и не дольше', (tester) async {
    await open(tester, level: 8, seed: 'скорость');
    final p = levelParams(8);
    expect(p.letterMs < 1100, isTrue, reason: 'на восьмом показ уже быстрее начального');
    await tester.tap(find.byKey(const Key('верно')));
    await tester.pump();
    expect(find.byKey(const Key('буква')), findsOneWidget);
    await tester.pump(Duration(milliseconds: p.letterMs - 50));
    expect(find.byKey(const Key('буква')), findsOneWidget, reason: 'до срока буква ещё на экране');
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('буква')), findsNothing, reason: 'после срока буква ушла');
  });

  testWidgets('🔴 РАСКЛАДКА: равенство и кнопки помещаются на 360×640', (tester) async {
    await open(tester, level: 24, screen: const Size(360, 640), seed: 'раскладка');
    final eq = tester.getRect(find.byKey(const Key('равенство')));
    expect(eq.left >= 0 && eq.right <= 360, isTrue, reason: 'длинное равенство не вылезает: $eq');
    for (final k in ['верно', 'неверно']) {
      final r = tester.getRect(find.byKey(Key(k)));
      expect(r.height >= 48, isTrue, reason: 'кнопка «$k» ниже пальца: ${r.height}');
      expect(r.left >= 0 && r.right <= 360, isTrue, reason: 'кнопка «$k» за экраном: $r');
    }
  });
}
