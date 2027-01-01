import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/runner/answer_feedback_adapter.dart';
import 'package:psygames_flutter/shell/answer_feedback.dart';
import 'package:psygames_flutter/shell/app_haptics.dart';
import 'package:psygames_flutter/shell/game_effect_audio.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 🔴 ОТКЛИК НА ОТВЕТ — ОДИН КОМПОНЕНТ КАРКАСА (задача 5d4d04bb, правило Дениса 13.11.2026).
/// Видно (✓ зелёный / ✗ красный, при ошибке верный — ✓, 600 мс), ощутимо (AppHaptics hit/miss по тумблеру
/// «Вибрация»), слышно (GameEffectAudio по тумблеру «Звук»).
class _Sound implements GameSoundBackend {
  final played = <GameSound>[];
  @override
  Future<void> play(GameSound sound, double volume, bool Function() current) async => played.add(sound);
  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {}
}

class _ReplaceAndSilence implements AnswerFeedbackAdapter {
  const _ReplaceAndSilence();

  @override
  AnswerFeedbackDelivery adapt(AnswerMarkState signal) => AnswerFeedbackDelivery(
    center: (picked: 'rendered', correct: signal.correct, right: signal.right),
    hold: const Duration(milliseconds: 50),
  );
}

class _FeedbackOwner extends StatefulWidget {
  const _FeedbackOwner(this.feedback);

  final AnswerFeedback feedback;

  @override
  State<_FeedbackOwner> createState() => _FeedbackOwnerState();
}

class _FeedbackOwnerState extends State<_FeedbackOwner> {
  @override
  void dispose() {
    unawaited(widget.feedback.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GameShell(
    title: 'Feedback',
    field: (_, _) => AnswerMark(
      feedback: widget.feedback,
      value: 4,
      child: const SizedBox.expand(),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final haptics = <String>[];
  setUp(() {
    haptics.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') haptics.add('${call.arguments}');
        return null;
      },
    );
  });

  testWidgets('runner sends the common signal without a center mark or waiting', (t) async {
    SharedPreferences.setMockInitialValues({});
    final sound = _Sound();
    final f = AnswerFeedback(
      await SharedState.open(),
      backend: sound,
      adapter: runnerAnswerFeedback,
    );
    await f.show('road event', null, right: false);
    expect(f.busy, isFalse);
    expect(f.mark.value, isNull);
    expect(f.centerMark.value, isNull);
    expect(AnswerFeedback.current.value, isNot(same(f)));
    expect(haptics, ['HapticFeedbackType.heavyImpact']);
    expect(sound.played, isEmpty);
    await f.dispose();
  });

  testWidgets('delayed input clicks once; loss is felt only on reveal', (t) async {
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    final f = AnswerFeedback(state, adapter: const InlineAnswerFeedbackAdapter());
    f.acceptedInput();
    expect(haptics, ['HapticFeedbackType.selectionClick']);
    await f.show('card', 'card', haptic: false);
    expect(haptics, ['HapticFeedbackType.selectionClick']);
    f.acceptedInput();
    await f.show('card', null);
    expect(haptics, [
      'HapticFeedbackType.selectionClick',
      'HapticFeedbackType.selectionClick',
      'HapticFeedbackType.heavyImpact',
    ]);
    await state.set(hapticKey, 'false');
    haptics.clear();
    f.acceptedInput();
    await f.show('card', null);
    expect(haptics, isEmpty);
    await f.dispose();
  });

  testWidgets('an adapter can replace one visual channel and silence the rest', (t) async {
    SharedPreferences.setMockInitialValues({});
    final sound = _Sound();
    final f = AnswerFeedback(
      await SharedState.open(),
      backend: sound,
      adapter: const _ReplaceAndSilence(),
    );
    await f.show('original', 'answer');
    expect(f.busy, isFalse, reason: 'visual lifetime does not have to block input');
    expect(f.mark.value, isNull);
    expect(f.centerMark.value?.picked, 'rendered');
    expect(AnswerFeedback.current.value, same(f));
    await t.pump(const Duration(milliseconds: 50));
    expect(f.busy, isFalse);
    expect(f.centerMark.value, isNull);
    expect(haptics, isEmpty);
    expect(sound.played, isEmpty);
    await f.dispose();
  });

  Future<(AnswerFeedback, _Sound)> pump(WidgetTester t, {Map<String, Object> prefs = const {}}) async {
    SharedPreferences.setMockInitialValues(prefs);
    final state = await SharedState.open();
    final sound = _Sound();
    final f = AnswerFeedback(state, backend: sound);
    await t.pumpWidget(
      MaterialApp(
        home: GameShell(
          title: 'Test',
          field: (context, _) => Row(
            children: [
              for (final v in [3, 4, 5])
                AnswerMark(
                  key: Key('choice$v'),
                  feedback: f,
                  value: v,
                  child: SizedBox(width: 60, height: 60, child: Text('$v', key: Key('v$v'))),
                ),
            ],
          ),
        ),
      ),
    );
    return (f, sound);
  }

  Finder markOn(int v, String kind) =>
      find.descendant(of: find.byKey(Key('choice$v')), matching: find.byKey(Key('answer-mark-$kind')));

  testWidgets('a restored answer uses the remaining visual hold without repeating sound or haptic', (t) async {
    final (f, sound) = await pump(t);
    var done = false;
    unawaited(f.resumeVisual(3, 4, const Duration(milliseconds: 125))
        .then((_) => done = true));
    await t.pump();
    expect(markOn(3, 'bad'), findsOneWidget);
    expect(markOn(4, 'good'), findsOneWidget);
    expect(f.busy, isTrue);
    await t.pump(const Duration(milliseconds: 124));
    expect(done, isFalse);
    await t.pump(const Duration(milliseconds: 1));
    expect(done, isTrue);
    expect(markOn(3, 'bad'), findsNothing);
    expect(haptics, isEmpty);
    expect(sound.played, isEmpty);
    await f.dispose();
  });

  testWidgets('🔴 верно: выбранное — зелёный ✓, щелчок hit, звук «верно»; через 600 мс снято, show вернулся', (
    t,
  ) async {
    final (f, sound) = await pump(t);
    var done = false;
    f.show(4, 4).then((_) => done = true);
    await t.pump();
    expect(markOn(4, 'good'), findsOneWidget);
    expect(find.byKey(const Key('answer-mark-bad')), findsNothing);
    final center = find.byKey(const Key('answer-feedback-center-good'));
    expect(center, findsOneWidget, reason: 'не только цвет — большой значок по центру экрана');
    expect(t.getCenter(center), const Offset(400, 300));
    expect(t.getSize(center), const Size.square(68));
    final check = find.descendant(of: center, matching: find.byIcon(Icons.check_rounded));
    expect(t.widget<Icon>(check).size, 48);
    expect(f.busy, isTrue, reason: 'пока горит — новые ответы не принимаются');
    expect(haptics, ['HapticFeedbackType.selectionClick']);
    await t.pump(const Duration(milliseconds: 590));
    expect(done, isFalse);
    expect(markOn(4, 'good'), findsOneWidget, reason: 'держится 600 мс');
    await t.pump(const Duration(milliseconds: 20));
    expect(done, isTrue);
    expect(find.byKey(const Key('answer-mark-good')), findsNothing);
    expect(f.busy, isFalse);
    expect(sound.played, [GameSound.correct]);
  });

  testWidgets('🔴 ошибка: выбранное — красный ✗, верное — зелёный ✓, тяжёлый толчок miss, звук «ошибка»', (t) async {
    final (f, sound) = await pump(t);
    f.show(3, 5);
    await t.pump();
    expect(markOn(3, 'bad'), findsOneWidget);
    expect(markOn(5, 'good'), findsOneWidget, reason: 'при ошибке верный вариант тоже виден');
    final center = find.byKey(const Key('answer-feedback-center-bad'));
    expect(center, findsOneWidget, reason: 'ошибка — большой красный крест по центру экрана');
    expect(t.getCenter(center), const Offset(400, 300));
    expect(t.getSize(center), const Size.square(136));
    final cross = find.descendant(of: center, matching: find.byIcon(Icons.close_rounded));
    expect(t.widget<Icon>(cross).size, 96);
    expect(haptics, ['HapticFeedbackType.heavyImpact']);
    await t.pump(AnswerFeedback.hold);
    expect(sound.played, [GameSound.wrong]);
  });

  testWidgets('тумблеры «Звук» и «Вибрация» выключены — подсветка и пауза есть, звука и толчка нет', (t) async {
    final (f, sound) = await pump(
      t,
      prefs: {'psygames_sound_enabled': 'false', '${SharedState.prefix}haptic_enabled': 'false'},
    );
    f.show(3, 5);
    await t.pump();
    expect(markOn(3, 'bad'), findsOneWidget);
    await t.pump(AnswerFeedback.hold);
    expect(sound.played, isEmpty);
    expect(haptics, isEmpty);
  });

  testWidgets('a whole-board signal does not tint or remount the board or keyboard', (t) async {
    SharedPreferences.setMockInitialValues({});
    final feedback = AnswerFeedback(await SharedState.open(), backend: _Sound());
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final board = find.byKey(const Key('probe-board'));
    final keyboard = find.byKey(const Key('probe-keypad'));
    await t.pumpWidget(MaterialApp(home: GameShell(
      title: 'Geometry',
      field: (_, _) => AnswerMark(
        feedback: feedback, value: 'board',
        child: const SizedBox.expand(key: Key('probe-board')),
      ),
      toolbar: TextField(key: const Key('probe-keypad'), focusNode: focus),
    )));
    await t.tap(keyboard);
    await t.pump();
    final before = [t.getRect(board), t.getRect(keyboard)];
    final boardElement = t.element(board);
    final keyboardElement = t.element(keyboard);
    for (final right in [true, false]) {
      final finished = feedback.show('board', right ? 'board' : null, right: right);
      await t.pump();
      expect(find.byKey(Key('answer-feedback-center-${right ? 'good' : 'bad'}')), findsOneWidget);
      expect(find.byKey(const Key('answer-mark-good')), findsNothing);
      expect(find.byKey(const Key('answer-mark-bad')), findsNothing);
      expect([t.getRect(board), t.getRect(keyboard)], before);
      expect(t.element(board), same(boardElement));
      expect(t.element(keyboard), same(keyboardElement));
      expect(focus.hasFocus, isTrue);
      await t.pump(AnswerFeedback.hold);
      await finished;
      expect([t.getRect(board), t.getRect(keyboard)], before);
    }
    await t.pumpWidget(const SizedBox());
    await feedback.dispose();
  });

  testWidgets('центральный знак сохраняет поле, его семантику и жесты', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final semantics = t.ensureSemantics();
    SharedPreferences.setMockInitialValues({});
    final f = AnswerFeedback(await SharedState.open(), backend: _Sound());
    var taps = 0;
    var dragUpdates = 0;
    const label = 'Игровая клетка';
    final target = find.byKey(const Key('feedback-gesture-target'));
    final level = find.bySemanticsLabel(RegExp(r'(?:^|\n)Уровень: 7(?:\n|$)'));
    await t.pumpWidget(MaterialApp(
      home: GameShell(
        title: 'Test',
        hud: const [HudItem(label: 'Уровень', value: '7')],
        field: (_, _) => Align(
          alignment: Alignment.topLeft,
          child: Semantics(
            container: true,
            label: label,
            child: GestureDetector(
              key: const Key('feedback-gesture-target'),
              behavior: HitTestBehavior.opaque,
              onTap: () => taps++,
              onPanUpdate: (_) => dragUpdates++,
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    ));
    final fieldBefore = t.element(target);
    expect(find.bySemanticsLabel(label), findsOneWidget);
    expect(level, findsOneWidget);
    var completed = false;
    f.show(1, 1).then((_) => completed = true);
    await t.pump();
    final mark = find.byKey(const Key('answer-feedback-center-good'));
    expect(mark, findsOneWidget);
    final center = t.getCenter(mark);
    expect(center, const Offset(195, 422));
    expect(t.getRect(target).contains(center), isTrue);
    expect(t.element(target), same(fieldBefore));
    expect(find.bySemanticsLabel(label), findsOneWidget);
    expect(level, findsOneWidget);
    await t.tapAt(center);
    await t.dragFrom(center, const Offset(72, 0));
    expect(taps, 1);
    expect(dragUpdates, greaterThan(0));
    await t.pump(AnswerFeedback.hold);
    expect(completed, isTrue);
    expect(mark, findsNothing);
    expect(t.element(target), same(fieldBefore));
    expect(find.bySemanticsLabel(label), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await f.dispose();
    semantics.dispose();
  });

  testWidgets('уход во время подсветки: отложенный таймер не пишет в закрытый экран', (t) async {
    final (f, _) = await pump(t);
    var done = false;
    f.show(4, 4).then((_) => done = true);
    await t.pump();
    await t.pumpWidget(const SizedBox());
    await f.dispose();
    await t.pump(AnswerFeedback.hold);
    expect(done, isTrue);
    expect(t.takeException(), isNull);
  });

  testWidgets('закрытие владельца во время отклика не уведомляет закрываемый экран', (t) async {
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    final feedback = AnswerFeedback(state, backend: _Sound());
    Future<void> mount({required bool withOwner}) => t.pumpWidget(MaterialApp(
      home: Stack(children: [
        if (withOwner) _FeedbackOwner(feedback)
        else const SizedBox.expand(),
        // The shell overlay is still mounted while the old game closes.
        ValueListenableBuilder<AnswerFeedback?>(
          valueListenable: AnswerFeedback.current,
          builder: (_, active, _) => Text(active == null ? 'idle' : 'active'),
        ),
      ]),
    ));
    await mount(withOwner: true);
    var completed = false;
    unawaited(feedback.show(4, 4).then((_) => completed = true));
    await t.pump();
    expect(find.byKey(const Key('answer-mark-good')), findsOneWidget);
    expect(AnswerFeedback.current.value, same(feedback));
    await mount(withOwner: false);
    await t.pump(AnswerFeedback.hold);
    expect(t.takeException(), isNull);
    expect(completed, isTrue);
    expect(AnswerFeedback.current.value, isNull);
    expect(find.text('idle'), findsOneWidget);
  });

  testWidgets('поздняя очистка предыдущей игры не снимает новый отклик', (t) async {
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    final old = AnswerFeedback(state, backend: _Sound());
    final next = AnswerFeedback(state, backend: _Sound());
    final oldWait = old.show(1, 1);
    final closing = old.dispose();
    final nextWait = next.show(2, 2);
    await closing;
    await oldWait;
    expect(AnswerFeedback.current.value, same(next));
    expect(next.centerMark.value?.correct, 2);
    await t.pump(AnswerFeedback.hold);
    await nextWait;
    await next.dispose();
    expect(AnswerFeedback.current.value, isNull);
  });
}
