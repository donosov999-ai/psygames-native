/// «ДВОРЕЦ ПАМЯТИ» НА ЭКРАНЕ: СВЕРНУЛ ПОСРЕДИ РАСКЛАДКИ — ВЕРНУЛСЯ В НЕЁ ЖЕ.
///
/// Ядро снимка сверено с вебом отдельно (`memory_palace_resume_test.dart`). Здесь — доходит ли
/// это до человека нажатиями: запись после хода, подъём при входе, веб-запись в ОБЩЕМ ключе,
/// шаг зарядки не поднимает старую партию, «Заново» стирает запись.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/memory_palace/model.dart';
import 'package:psygames_flutter/games/memory_palace/screen.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _key = 'psygames_resume_memory_palace___shared__';

void main() {
  late SharedState state;
  late MemoryPalaceContent content;

  setUpAll(() {
    content = MemoryPalaceContent.fromJsonString(File('assets/memory-palace.json').readAsStringSync());
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    state = await SharedState.open();
  });

  tearDown(() {
    GamePreset.clear();
    resetGameClock();
    gameWallMs = () => DateTime.now().millisecondsSinceEpoch;
  });

  Future<MemoryPalaceSession> boot(WidgetTester tester, {String tag = 'a', bool dark = false}) async {
    // Отложенная запись идёт по часам партии — ведём их поддельным временем пробы.
    gameWallMs = () => tester.binding.clock.now().millisecondsSinceEpoch;
    await tester.pumpWidget(MaterialApp(
      theme: dark ? ThemeData.dark() : null,
      home: MemoryPalaceScreen(key: ValueKey(tag), state: state, content: content),
    ));
    await tester.pump();
    await tester.pump();
    return (tester.state(find.byType(MemoryPalaceScreen)) as dynamic).session as MemoryPalaceSession;
  }

  Future<void> tap(WidgetTester tester, String key) async {
    final f = find.byKey(ValueKey(key));
    await tester.ensureVisible(f);
    await tester.tap(f);
    await tester.pump();
  }

  MemoryPalaceSession session(WidgetTester tester) =>
      (tester.state(find.byType(MemoryPalaceScreen)) as dynamic).session as MemoryPalaceSession;

  testWidgets('🔴 два предмета разложены → экран закрыли → открыли: та же расстановка и фаза', (tester) async {
    var s = await boot(tester);
    await tap(tester, 'mp-start');
    await tap(tester, 'mp-to-place');
    final t = [for (final i in s.round.targetItems) i.id];
    await tap(tester, 'item-${t[0]}');
    await tap(tester, 'locus-0');
    await tap(tester, 'item-${t[1]}');
    await tap(tester, 'locus-1');
    await tester.pump(const Duration(milliseconds: 500));   // отложенная запись
    expect(state.get(_key), isNotNull, reason: 'после хода партия обязана лечь в общий ключ');
    final seed = s.round.seed;

    await tester.pumpWidget(const SizedBox());   // экран снесли
    s = await boot(tester, tag: 'b');
    final saved = state.snapshot();
    expect(s.phase, MemoryPalacePhase.rules);
    expect(s.startedAt, isNull);
    for (var i = 0; i < 2; i++) {
      final tile = tester.widget<PalaceLocusTile>(find.byKey(ValueKey('setup-locus-$i')));
      expect(tile.item?.id, t[i]);
      expect(tile.onTap, isNull);
    }
    await tap(tester, 'mp-resume-choice');
    expect(tester.widget<PalaceLocusTile>(find.byKey(const ValueKey('setup-locus-0'))).item, isNull);
    await tap(tester, 'mp-resume-choice');
    await tester.pump(const Duration(seconds: 3));
    expect(session(tester).startedAt, isNull);
    expect(state.snapshot(), saved);
    await tap(tester, 'mp-start');
    s = session(tester);
    expect(s.round.seed, seed, reason: 'поднята та же раскладка');
    expect(s.phase, MemoryPalacePhase.place);
    expect(s.placements.take(2), [t[0], t[1]]);
  });

  testWidgets('🔴 запись веб-половины в общем ключе поднимается нативно', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final ref = jsonDecode(File('test/fixtures/memory-palace-resume-reference.json').readAsStringSync()) as Map;
    final web = (ref['cases'] as List).cast<Map>().firstWhere((c) => c['name'] == 'recall-forward' && c['level'] == 4);
    await state.set(_key, jsonEncode({'v': 1, 'savedAt': DateTime.now().millisecondsSinceEpoch, 'state': web['snapshot']}));
    final home = await boot(tester, dark: true);
    expect(home.phase, MemoryPalacePhase.rules);
    expect(find.byType(PalaceLocusTile), findsNothing, reason: 'recall preview never shows the placements');
    final previewChoice = find.byWidgetPredicate(
      (w) => w.key is ValueKey<String> && (w.key as ValueKey<String>).value.startsWith('setup-candidate-'),
    );
    expect(previewChoice, findsWidgets);
    final inks = tester.widgetList<InkWell>(find.descendant(of: previewChoice, matching: find.byType(InkWell)));
    expect(inks, isNotEmpty);
    expect(inks.every((ink) => ink.onTap == null), isTrue);
    await tap(tester, 'mp-start');
    final s = session(tester);
    expect(s.round.seed, web['seed']);
    expect(s.phase, MemoryPalacePhase.recallForward);
    expect(s.forwardResponses, hasLength(2));
    expect(find.byKey(ValueKey('candidate-${s.round.recallCandidates.first.id}')), findsOneWidget,
        reason: 'после одного нажатия открывается тот же выбор ответа');
    expect(tester.takeException(), isNull);
  });

  testWidgets('шаг зарядки не поднимает и не перезаписывает личную партию', (tester) async {
    final ref = jsonDecode(File('test/fixtures/memory-palace-resume-reference.json').readAsStringSync()) as Map;
    final web = (ref['cases'] as List).cast<Map>().firstWhere((c) => c['name'] == 'study' && c['level'] == 9);
    final saved = jsonEncode({'v': 1, 'savedAt': DateTime.now().millisecondsSinceEpoch, 'state': web['snapshot']});
    await state.set(_key, saved);
    GamePreset.set({'wu': '1', 'level': '5'});
    final s = await boot(tester);
    expect(s.round.seed, isNot(web['seed']));
    expect(s.round.level, 5, reason: 'уровень из адреса важнее сохранённого');
    expect(s.phase, MemoryPalacePhase.route, reason: 'шаг зарядки стартует сам');
    await tap(tester, 'mp-to-place');
    await tap(tester, 'item-${s.round.targetItems.first.id}');
    await tap(tester, 'locus-0');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(state.get(_key), saved);
  });

  testWidgets('«Заново» — новая раскладка и запись стёрта; две партии подряд не повторяют раскладку', (tester) async {
    final s = await boot(tester);
    await tap(tester, 'mp-start');
    await tap(tester, 'mp-to-place');
    await tap(tester, 'item-${s.round.targetItems.first.id}');
    await tap(tester, 'locus-0');
    await tester.pump(const Duration(milliseconds: 500));
    expect(state.get(_key), isNotNull);
    final before = s.round.seed;
    await tester.tap(find.byIcon(Icons.refresh).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final after = (tester.state(find.byType(MemoryPalaceScreen)) as dynamic).session as MemoryPalaceSession;
    expect(after.round.seed, isNot(before), reason: 'зерно свежее на каждый заход (как в вебе)');
    expect(after.phase, MemoryPalacePhase.route);
    expect(state.get(_key), isNull, reason: '«Заново» стирает недоигранную партию');
  });
}
