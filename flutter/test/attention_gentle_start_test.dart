import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/stroop/screen.dart';
import 'package:psygames_flutter/games/stroop/model.dart';
import 'package:psygames_flutter/games/switching_task/model.dart';
import 'package:psygames_flutter/games/switching_task/screen.dart';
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
    await tester.tap(find.text(L.t('start')));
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
    await tester.tap(find.byKey(Key('$game-practice-option')));
    await tester.pumpAndSettle();
  }

  testWidgets('Струп: цвет без времени, конфликт, затем реальный уровень 1', (tester) async {
    await tester.pumpWidget(MaterialApp(home: StroopScreen(state: state)));
    await tester.pumpAndSettle();
    await openPractice(tester, 'stroop');
    final prefs = await SharedPreferences.getInstance();
    final before = {for (final k in prefs.getKeys()) k: prefs.get(k)};
    expect(find.byKey(const Key('stroop-intro-color')), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('1/6'), findsOneWidget);
    await tester.tap(find.byKey(const Key('stroop-intro-blue')));
    await tester.pump();
    expect(find.byKey(const Key('stroop-intro-error')), findsOneWidget);
    expect(find.text('1/6'), findsOneWidget);
    for (final name in ['red', 'blue', 'green']) {
      await tester.tap(find.byKey(Key('stroop-intro-$name')));
      await tester.pump();
    }
    expect(find.byKey(const Key('stroop-intro-stimulus')), findsOneWidget);
    for (final name in ['yellow', 'red', 'blue']) {
      await tester.tap(find.byKey(Key('stroop-intro-$name')));
      await tester.pumpAndSettle(const Duration(milliseconds: 30));
    }
    expect({for (final k in prefs.getKeys()) k: prefs.get(k)}, before);
    expect(state.get('psygames_stroop_level___shared__'), isNull);
    await tester.tap(find.byKey(const Key('stroop-intro-begin')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('stroop-stimulus')), findsOneWidget);
    expect(state.get('psygames_stroop_level___shared__'), isNull);
    for (var i = 0; i < 20; i++) {
      final stimulus = tester.widget<Text>(find.byKey(const Key('stroop-stimulus')));
      final ink = stroopColorsDefault.firstWhere((c) => int.parse(c.hex.substring(1), radix: 16) == (stimulus.style!.color!.toARGB32() & 0xFFFFFF));
      await tester.tap(find.byKey(Key('stroop-answer-${ink.name}')));
      await tester.pump();
      expect(find.byKey(const Key('stroop-hit')), findsOneWidget);
      await tester.pump(const Duration(milliseconds: stroopFeedbackMs + 30));
    }
    await tester.pumpAndSettle();
    expect(state.get('psygames_stroop_level___shared__'), '2');
    expect(find.byKey(const Key('stroop-intro-step')), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Переключение: два правила, смены, затем реальный уровень 1', (tester) async {
    await tester.pumpWidget(MaterialApp(home: SwitchingTaskScreen(state: state)));
    await tester.pumpAndSettle();
    await openPractice(tester, 'switching');
    final prefs = await SharedPreferences.getInstance();
    final before = {for (final k in prefs.getKeys()) k: prefs.get(k)};
    expect(find.text('1/8'), findsOneWidget);
    await tester.tap(find.byKey(const Key('switching-intro-right')));
    await tester.pump();
    expect(find.byKey(const Key('switching-intro-error')), findsOneWidget);
    for (var i = 0; i < 8; i++) {
      if (i == 4) {
        expect(find.byKey(const Key('switching-switch-mark')), findsOneWidget);
      }
      final left = [true, false, true, false, true, true, false, true][i];
      await tester.tap(find.byKey(Key('switching-intro-${left ? 'left' : 'right'}')));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect({for (final k in prefs.getKeys()) k: prefs.get(k)}, before);
    expect(state.get('psygames_switching_task_level___shared__'), isNull);
    await tester.tap(find.byKey(const Key('switching-intro-begin')));
    await tester.pump(const Duration(milliseconds: 550));
    expect(find.byKey(const Key('switching-stimulus')), findsOneWidget);
    expect(state.get('psygames_switching_task_level___shared__'), isNull);
    for (var i = 0; i < 12; i++) {
      for (var wait = 0; wait < 30; wait++) {
        final finder = find.byKey(const Key('switching-stimulus'));
        if (finder.evaluate().isNotEmpty && (tester.widget<Text>(finder).data ?? '').isNotEmpty) break;
        await tester.pump(const Duration(milliseconds: 50));
      }
      final cue = tester.widget<Text>(find.byKey(const Key('switching-cue'))).data!;
      final stim = tester.widget<Text>(find.byKey(const Key('switching-stimulus'))).data!;
      final task = cue.contains(taskMeta(StimMode.mix, 0).cue) ? 0 : 1;
      final isLeft = judgeLeft(StimMode.mix, task, int.parse(stim[0]), stim[1]);
      await tester.tap(find.byKey(Key('switching-answer-${isLeft ? 'left' : 'right'}')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }
    await tester.pumpAndSettle();
    expect(state.get('psygames_switching_task_level___shared__'), '2');
    expect(find.byKey(const Key('switching-intro-step')), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  for (final which in ['stroop', 'switching']) {
    testWidgets('$which: чужая лестница минует вводное обучение', (tester) async {
      GamePreset.set({'ladderGame': 'sudoku', 'ladderLevel': '77'});
      await launch(tester, which == 'stroop' ? StroopScreen(state: state) : SwitchingTaskScreen(state: state));
      expect(find.byKey(Key('$which-intro-step')), findsNothing);
      if (which == 'switching') await tester.pump(const Duration(milliseconds: 550));
      expect(find.byKey(Key('$which-stimulus')), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });
    testWidgets('$which: зарядка не открывает обучение', (tester) async {
      GamePreset.set({'wu': '1'});
      await tester.pumpWidget(MaterialApp(home: which == 'stroop' ? StroopScreen(state: state) : SwitchingTaskScreen(state: state)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byKey(Key('$which-intro-step')), findsNothing);
      expect(find.byKey(Key('$which-stimulus')), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  for (final which in ['stroop', 'switching']) {
    testWidgets('$which: узкий экран, увеличенный текст и отмена', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final game = which == 'stroop' ? StroopScreen(state: state) : SwitchingTaskScreen(state: state);
      await tester.pumpWidget(MaterialApp(builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)), child: child!), home: game));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'setup before intro');
      await openPractice(tester, which);
      final answers = which == 'stroop' ? ['red', 'blue', 'green', 'yellow', 'red', 'blue'] : ['left', 'right', 'left', 'right', 'left', 'left', 'right', 'left'];
      for (final answer in answers) {
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.byKey(Key('$which-intro-$answer')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(Key('$which-intro-$answer')));
        await tester.pump();
      }
      expect(tester.takeException(), isNull);
      await tester.tap(find.text(L.t('close')).last);
      await tester.pumpAndSettle();
      expect(find.byKey(Key('$which-stimulus')), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  for (final which in ['stroop', 'switching']) {
    testWidgets('$which: повторный вход L1 без обучения и зачётная партия', (tester) async {
      Widget game() => which == 'stroop' ? StroopScreen(state: state) : SwitchingTaskScreen(state: state);
      await tester.pumpWidget(MaterialApp(home: game()));
      await tester.pumpAndSettle();
      await openPractice(tester, which);
      final answers = which == 'stroop' ? ['red', 'blue', 'green', 'yellow', 'red', 'blue'] : ['left', 'right', 'left', 'right', 'left', 'left', 'right', 'left'];
      for (final answer in answers) {
        await tester.tap(find.byKey(Key('$which-intro-$answer')));
        await tester.pump();
      }
      expect(find.byKey(Key('$which-intro-begin')), findsOneWidget);
      await tester.tap(find.byKey(Key('$which-intro-repeat')));
      await tester.pump();
      expect(find.byKey(Key('$which-intro-step')), findsOneWidget);
      await tester.tap(find.text(L.t('close')).last);
      await tester.pumpAndSettle();
      // Повтор разбора доступен по желанию, он начинается сначала.
      await openPractice(tester, which);
      expect(find.byKey(Key('$which-intro-step')), findsOneWidget);
      await tester.tap(find.text(L.t('close')).last);
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(MaterialApp(home: game()));
      await tester.pumpAndSettle();
      await tester.tap(find.text(L.t('start')));
      await tester.pump();
      expect(find.byKey(Key('$which-intro-step')), findsNothing);
      expect(find.byKey(Key('$which-practice-option')), findsNothing);
      if (which == 'stroop') {
        for (var i = 0; i < 20; i++) {
          final stimulus = tester.widget<Text>(find.byKey(const Key('stroop-stimulus')));
          final ink = stroopColorsDefault.firstWhere((c) => int.parse(c.hex.substring(1), radix: 16) == (stimulus.style!.color!.toARGB32() & 0xFFFFFF));
          await tester.tap(find.byKey(Key('stroop-answer-${ink.name}')));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: stroopFeedbackMs + 30));
        }
        await tester.pumpAndSettle();
        expect(state.get('psygames_stroop_level___shared__'), '2');
      } else {
        for (var i = 0; i < 12; i++) {
          for (var wait = 0; wait < 30; wait++) {
            final finder = find.byKey(const Key('switching-stimulus'));
            if (finder.evaluate().isNotEmpty && (tester.widget<Text>(finder).data ?? '').isNotEmpty) break;
            await tester.pump(const Duration(milliseconds: 50));
          }
          final cue = tester.widget<Text>(find.byKey(const Key('switching-cue'))).data!;
          final stim = tester.widget<Text>(find.byKey(const Key('switching-stimulus'))).data!;
          final task = cue.contains(taskMeta(StimMode.mix, 0).cue) ? 0 : 1;
          final left = judgeLeft(StimMode.mix, task, int.parse(stim[0]), stim[1]);
          await tester.tap(find.byKey(Key('switching-answer-${left ? 'left' : 'right'}')));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
        }
        await tester.pumpAndSettle();
        expect(state.get('psygames_switching_task_level___shared__'), '2');
      }
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

}
