import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/runner/catalogue.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/pilot_screen.dart';
import 'package:psygames_flutter/games/runner/schulte_runner.dart';
import 'package:psygames_flutter/games/runner/schulte_runner_hud.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 🔴 НИ ОДИН ЗАБЕГ НЕ ПОКАЗЫВАЕТ МЁРТВЫЕ КНОПКИ БЕЗ ОБЪЯСНЕНИЯ (отчёт b1262c1f, 01.01.2027: «висят все,
/// не реагирует»). Большой ряд внизу либо работает, либо говорит, что сначала — панель вверху.
/// Проба открывает каждый забег каталога, поэтому новый попадает под правило сам.
void main() {
  final library = '${Directory.current.path}/build/tatham/${TathamEngine.libraryName}';
  final hasEngine = File(library).existsSync();
  setUpAll(() async {
    await L.load('ru');
    if (hasEngine) TathamEngine.debugLibraryPath = library;
  });
  tearDownAll(() => TathamEngine.debugLibraryPath = null);

  Widget bar(LanePilotRun run) => MaterialApp(
        home: Scaffold(body: RunnerLaneBar(gates: run, buttons: const Text('кнопки', key: Key('lane-buttons')))),
      );
  final hint = find.byKey(const Key('runner-panel-first'));

  testWidgets('каждый забег: кнопки работают или объясняют, что делать', (t) async {
    final waiting = <String>[], itself = <String>[], skipped = <String>[];
    var opened = 0;
    for (final entry in runnerCatalogue) {
      SharedPreferences.setMockInitialValues({'language': 'ru', 'psygames_active_profile': 'nzt48'});
      final state = await SharedState.open();
      await t.pumpWidget(MaterialApp(key: UniqueKey(), home: entry.screen(state)));
      final screen = find.byType(RunnerPilotScreen);
      for (var i = 0; i < 60 && screen.evaluate().isEmpty; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
        await t.pump(const Duration(milliseconds: 30));
      }
      final make = screen.evaluate().isEmpty ? null : t.widget<RunnerPilotScreen>(screen).boardRun;
      if (make == null) {
        skipped.add(entry.route); // полёт и слова: полос с кнопками нет
        continue;
      }
      final LanePilotRun run;
      try {
        run = make();
      } catch (_) {
        skipped.add(entry.route);
        continue;
      }
      run.resume();
      opened++;
      if (run.question == null) continue; // своё управление: весы, дыхание, глаза
      if (run case RunnerInputGate(inputUnlocked: false)) continue; // человек запоминает: экран ряд не рисует
      await t.pumpWidget(bar(run));
      final works = Iterable<int>.generate(run.question!.choices.length).any((lane) => laneButtonLive(run, lane));
      expect(hint, works ? findsNothing : findsOneWidget, reason: entry.route);
      if (works) continue;
      waiting.add(entry.route);
      // Подсказка зовёт к панели, значит, само по себе ничего не включится: 10 секунд без нажатий.
      for (var step = 0; step < 200; step++) {
        run.advance(.05);
      }
      if (run.question != null && !runnerWaitsForPanel(run)) itself.add(entry.route);
    }
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
    expect(itself, isEmpty, reason: 'кнопки ожили сами — подсказка к панели звала зря');
    expect(waiting, hasLength(greaterThan(40)));
    expect(opened, greaterThan(110), reason: 'пропущены: $skipped');
  }, skip: !hasEngine);

  test('забег Шульте: большие кнопки сначала выбирают строку, потом столбец', () {
    final run = SchulteRunner(7)..resume();
    expect([for (var lane = 0; lane < 5; lane++) laneButtonLive(run, lane)], everyElement(isTrue));
    expect(run.canChoose, isFalse);
    run.selectRow(2);
    expect(run.canChoose, isTrue);
    expect(run.question!.choices, SchulteRunner.columns);
  });

  testWidgets('забег Шульте: строку выбирает и нажатие на само число, подсказка на месте', (t) async {
    final run = SchulteRunner(7)..resume();
    int? row;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: SchulteRunnerHud(run: run, ink: Colors.black, onRow: (r) => row = r))));
    expect(find.text(L.t('runnerNativeChooseRow')), findsOneWidget);
    await t.tap(find.text('${run.cells[3 * 5 + 1]}'));
    expect(row, 3);
  });
}
