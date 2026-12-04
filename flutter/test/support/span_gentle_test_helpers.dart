import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/n_back/screen.dart';

Future<void> completeNBackIntro(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    final action = find.byKey(Key('nb-intro-action-$i'));
    if (action.evaluate().isEmpty) return;
    await tester.tap(action);
    await tester.pump();
  }
  await completeNBackPractice(tester);
}

Future<void> completeNBackPractice(WidgetTester tester, {int trials = 20}) async {
  for (final length in [5, trials]) {
    int? previous;
    for (var i = 0; i < length; i++) {
      final current = tester.widget<NbGrid>(find.byKey(const Key('nb-intro-grid'))).lit;
      final key = i == 0 ? 'nb-intro-practice-next' : current == previous ? 'nb-intro-practice-match' : 'nb-intro-practice-no';
      await tester.tap(find.byKey(Key(key)));
      await tester.pump();
      previous = current;
    }
  }
}

Future<void> completeOspanIntro(WidgetTester tester) async {
  var first = '';
  var letters = '';
  for (var equation = 0; equation < 6; equation++) {
    final finder = find.byKey(const Key('ospan-intro-equation'));
    if (finder.evaluate().isEmpty) return;
    final expression = tester.widget<Text>(finder).data!.split(' = ');
    final parts = expression[0].split(' ');
    final a = int.parse(parts[0]), b = int.parse(parts[2]);
    final result = parts[1] == '+' ? a + b : a - b;
    await tester.tap(find.byKey(Key(result == int.parse(expression[1]) ? 'верно' : 'неверно')));
    await tester.pump();
    final letter = tester.widget<Text>(find.byKey(const Key('ospan-intro-letter'))).data!;
    if (equation == 0) { first = letter; } else { letters += letter; }
    await tester.tap(find.byKey(const Key('ospan-intro-next')));
    await tester.pump();
    if (equation == 0 || equation == 2 || equation == 5) {
      await tester.enterText(find.byKey(const Key('ospan-intro-input')), equation == 0 ? first : letters);
      await tester.tap(find.byKey(const Key('ospan-intro-check')));
      await tester.pump();
      letters = '';
    }
  }
}
