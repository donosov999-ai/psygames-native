import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/setup_controls.dart';
import 'package:psygames_flutter/games/spatial_span/model.dart';
import 'package:psygames_flutter/games/spatial_span/screen.dart';
import 'package:psygames_flutter/shell/ability_wallet.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ПАРТИЯ ИГРАЕТСЯ ТЫЧКАМИ — И ПРОБА СМОТРИТ НА ВСПЫШКИ, КАК ЧЕЛОВЕК.
///
/// Ряд проба не знает заранее: она собирает его с экрана, шагая по кадрам показа, и отвечает
/// В ОБРАТНОМ ПОРЯДКЕ. Поэтому она ловит обе половины правила сразу — и то, что вспыхивают
/// именно клетки ряда, и то, что ответ принимается задом наперёд.
void main() {
  late SharedState state;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    state = await SharedState.open();
    await L.load('ru');
  });

  Future<void> boot(WidgetTester tester, {Random? random, Size size = const Size(390, 844)}) async {
    final oldClock = gameWallMs;
    gameWallMs = () => tester.binding.clock.now().millisecondsSinceEpoch;
    addTearDown(() => gameWallMs = oldClock);
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(home: SpatialSpanScreen(state: state, random: random)),
    );
    await tester.pump();
    await tester.pump();
  }

  /// Какая клетка горит сейчас: та, что залита основным цветом темы.
  int? litCell(WidgetTester tester, int cells) {
    for (var i = 0; i < cells; i++) {
      final f = find.byKey(Key('клетка$i'));
      if (f.evaluate().isEmpty) continue;
      final m = tester.widget<Material>(f);
      if (m.color == Theme.of(tester.element(f)).colorScheme.primary) return i;
    }
    return null;
  }

  bool recallOpen(WidgetTester tester) {
    final f = find.byKey(const Key('подсказка'));
    if (f.evaluate().isEmpty) return false;
    return (tester.widget<Text>(f).data ?? '').startsWith('Повтори');
  }

  /// Пройти показ и вернуть ряд в порядке вспышек.
  Future<List<int>> watchFlashes(WidgetTester tester, int cells) async {
    final seen = <int>[];
    for (var step = 0; step < 80; step++) {
      await tester.pump(const Duration(milliseconds: 100));
      final lit = litCell(tester, cells);
      if (lit != null && (seen.isEmpty || seen.last != lit)) seen.add(lit);
      if (recallOpen(tester)) break;
    }
    return seen;
  }

  testWidgets('a passive sample matches the level grid without consuming the live deal', (tester) async {
    await boot(tester, random: Random(42), size: const Size(320, 568));
    final params = levelParams(1);
    final sample = SpatialSpanGame(level: 1, random: Random(113))..deal(params.startSpan);
    final preview = find.byKey(const Key('spatial-span-setup-1'));
    final first = find.byKey(Key('spatial-span-setup-cell-${sample.sequence.first}'));
    final tile = tester.widget<Material>(first);
    expect(preview, findsOneWidget);
    expect(tile.color, Theme.of(tester.element(first)).colorScheme.primary);
    expect(tester.widget<InkWell>(find.descendant(of: first, matching: find.byType(InkWell))).onTap, isNull);
    await tester.pump(const Duration(seconds: 5));
    expect(tester.widget<Material>(first).color, tile.color);
    expect(find.byKey(const Key('клетка0')), findsNothing);
    await tester.tap(find.byKey(const Key('показать-ряд')));
    await tester.pump();
    expect(preview, findsNothing);
    final live = SpatialSpanGame(level: 1, random: Random(42))..deal(params.startSpan);
    expect(await watchFlashes(tester, params.cells), live.sequence);
  });

  testWidgets('🔴 ряд вспыхивает, ответ задом наперёд растит длину', (tester) async {
    await boot(tester, random: Random(42));
    expect(find.text(L.t('spatialSpan')), findsOneWidget);
    expect(L.t('spatialSpan'), startsWith('Пространственный ряд'), reason: 'имя из словаря, а не голый ключ');
    await tester.tap(find.byKey(const Key('показать-ряд')));
    await tester.pump();

    final first = await watchFlashes(tester, 16);
    expect(recallOpen(tester), isTrue, reason: 'после показа открывается ввод');
    expect(first.length, 2, reason: 'на первом уровне ряд из двух клеток');

    // Тот же ряд, что и у правил: экран не рисует «что-то своё».
    final model = SpatialSpanGame(level: 1, random: Random(42))..deal(2);
    expect(first, model.sequence, reason: 'вспыхивают ровно клетки ряда, в его порядке');

    for (final c in first.reversed) {
      await tester.tap(find.byKey(Key('клетка$c')));
      await tester.pump();
    }
    expect(find.text('2'), findsWidgets, reason: 'спан стал равен двум');

    // Длина выросла — следующий ряд из трёх.
    await tester.pump(const Duration(milliseconds: 700));
    final second = await watchFlashes(tester, 16);
    expect(second.length, 3, reason: 'пройденный ряд удлиняется на клетку');
    await tester.pumpAndSettle(const Duration(seconds: 3));
  });

  testWidgets('🔴 прямой порядок — ошибка, две ошибки на длине кончают партию', (tester) async {
    await boot(tester, random: Random(7));
    await tester.tap(find.byKey(const Key('показать-ряд')));
    await tester.pump();

    final row = await watchFlashes(tester, 16);
    expect(row.length, 2);
    // Прямой порядок: первая клетка ряда — заведомо не та, что ждут первой.
    await tester.tap(find.byKey(Key('клетка${row.first}')));
    await tester.pump();
    expect(find.text('${L.t('incorrect')} · ${L.t('retry')}'), findsOneWidget,
        reason: 'вердикт виден сразу, а не после следующего показа');

    // Тот же ряд ещё раз — и вторая ошибка на той же длине заканчивает партию.
    await tester.pump(const Duration(milliseconds: 800));
    final again = await watchFlashes(tester, 16);
    await tester.tap(find.byKey(Key('клетка${again.first}')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.byKey(const Key('level-result')), findsOneWidget,
        reason: 'две ошибки на одной длине — конец партии');
    // Непройденная ступень: «охват / планка ступени» дробью.
    // Ни одного верного ряда: охват 0 при планке первой ступени 2.
    expect(find.text('${L.t('hud_span')}: 0 / 2'), findsOneWidget);
  });

  /// Партия «первый ряд верно задом наперёд → следующий дважды мимо»: охват взят, уровень пройден.
  Future<void> playPassedRound(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('показать-ряд')));
    await tester.pump();
    final first = await watchFlashes(tester, 16);
    for (final c in first.reversed) {
      await tester.tap(find.byKey(Key('клетка$c')));
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 700));
    for (var i = 0; i < 2; i++) {
      final row = await watchFlashes(tester, 16);
      await tester.tap(find.byKey(Key('клетка${row.first}')));   // прямой порядок — заведомо мимо
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
    }
  }

  testWidgets('🔴 партия уходит в статистику с охватом, очками, временем и ошибками', (tester) async {
    final sent = <Map<String, dynamic>>[];
    SessionReport.sink = (json) async => sent.add(jsonDecode(json) as Map<String, dynamic>);
    addTearDown(() => SessionReport.sink = null);
    await boot(tester, random: Random(42));
    await playPassedRound(tester);
    await tester.pumpAndSettle(const Duration(seconds: 3));
    final report = sent.single;
    expect(report['game_type'], 'spatial_span');
    expect(report['score'], 2 * 250 - 2 * 50, reason: 'охват 2, две ошибки');
    expect(report['time_seconds'], greaterThan(2), reason: 'показ трёх рядов идёт секунды');
    expect(report['errors'], 2);
    expect(report['difficulty'], 'medium');
    expect(report['mode'], '4x4-backward');
    expect(report['details'], {'level': 1, 'span': 2, 'grid': 4});
    // Две последние ошибки — способ закончить партию, звёзды за них не снимаются.
    expect(state.get('psygames_spatial_span_stars___shared__'), contains('3'));
  });

  Future<void> reboot(WidgetTester tester, Map<String, Object> prefs) async {
    SharedPreferences.setMockInitialValues({'psygames_active_profile': 'nzt48', ...prefs});
    state = await SharedState.open();
    await boot(tester, random: Random(42));
  }

  final wallet = jsonEncode({'nzt48': {'practice_run': 2}});

  testWidgets('🔴 пробный заход: уровень пройден, но не засчитан; списана одна штука; подпись «никуда не записана»',
      (tester) async {
    await reboot(tester, {AbilityWallet.key: wallet});
    expect(find.byKey(const Key('practice-run-switch')), findsOneWidget);
    await tapSetupControl(tester, find.byKey(const Key('practice-run-switch')));
    await tester.pump();
    await playPassedRound(tester);
    expect(find.byKey(const Key('level-result')), findsOneWidget, reason: 'партия кончилась');
    expect(find.byKey(const Key('practice-run-spent')), findsOneWidget);
    expect(state.get('psygames_spatial_span_level___shared__'), anyOf(isNull, '1'), reason: 'уровень не поднят');
    expect(AbilityWallet(state).count('practice_run'), 1);
  });

  testWidgets('без пробного захода та же партия двигает уровень, штуки целы', (tester) async {
    await reboot(tester, {AbilityWallet.key: wallet});
    await playPassedRound(tester);
    expect(find.byKey(const Key('practice-run-spent')), findsNothing);
    expect(state.get('psygames_spatial_span_level___shared__'), '2', reason: 'уровень взят');
    expect(AbilityWallet(state).count('practice_run'), 2);
  });

  testWidgets('🔴 доска берёт сторону у поля: на 360×640 сетка целиком в кадре', (tester) async {
    await boot(tester, random: Random(3), size: const Size(360, 640));
    expect(find.byKey(const Key('клетка0')), findsNothing);
    await tester.tap(find.byKey(const Key('показать-ряд')));
    await tester.pump();
    expect(tester.takeException(), isNull);
    final first = tester.getRect(find.byKey(const Key('клетка0')));
    final last = tester.getRect(find.byKey(const Key('клетка15')));
    expect(first.top, greaterThanOrEqualTo(0));
    expect(last.bottom, lessThanOrEqualTo(640), reason: 'нижний ряд клеток не уходит за экран');
    expect(last.right, lessThanOrEqualTo(360));
  });

  testWidgets('🔴 уход с экрана гасит показ', (tester) async {
    await boot(tester, random: Random(1));
    await tester.tap(find.byKey(const Key('показать-ряд')));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.pump(const Duration(seconds: 5));
    expect(tester.takeException(), isNull);
  });
}
