import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/object_tracker/circle.dart';
import 'package:psygames_flutter/games/object_tracker/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/tracker_play.dart';

String ballLabel(WidgetTester tester, int index) => tester
    .widget<Semantics>(
      find
          .descendant(
            of: find.byKey(Key('шарик$index')),
            matching: find.byType(Semantics),
          )
          .first,
    )
    .properties
    .label!;

// Оба круга сыграны нажатиями; возвращает последний выбранный шарик.
Future<int> selectRound(WidgetTester tester, {required bool passed, int level = 1}) async {
  await playTracker(tester, level: level, passed: passed);
  return trackerPicks(
    TrackerCircle.deal('object-tracker-$level', level, trackerCirclesToWin - 1),
    right: passed,
  ).last;
}

/// Ответ держится на поле чуть больше секунды — часы идут только по явному pump.
Future<void> settle(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 1300));
  await tester.pumpAndSettle();
}

Future<void> boot(WidgetTester tester, SharedState state) async {
  tester.view.physicalSize = const Size(780, 1688);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: ObjectTrackerScreen(state: state)));
  await tester.pumpAndSettle();
  final start = find.byKey(const Key('game-start'));
  if (start.evaluate().isNotEmpty) {
    await tester.tap(start);
    await tester.pumpAndSettle();
  }
  expect(find.byKey(const Key('поехали')), findsOneWidget);
}

void launch(String kind) {
  if (kind == 'wu') {
    GamePreset.set({
      'wu': '1',
      'level': '1',
      'diff': 'tracker-step',
      'mode': 'tracker-mode',
    });
  } else if (kind == 'transit') {
    GamePreset.set({'ladderGame': 'sudoku', 'ladderLevel': '77', 'lvl': '1'});
  }
}

void checkReport(Map<String, dynamic> report, String kind) {
  expect(report['game_type'], 'object_tracker');
  // Keep the existing reporting contract; this fix does not invent metrics.
  expect(report['score'], 0);
  expect(report['time_seconds'], 0);
  if (kind == 'wu') {
    expect(report['difficulty'], 'tracker-step');
    expect(report['mode'], 'tracker-mode');
  }
  if (kind == 'transit') {
    expect(report['details']['ladderGame'], 'sudoku');
    expect(report['details']['ladderLevel'], 77);
  }
}

void main() {
  setUpAll(() async => L.load('ru'));
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'psygames_object_tracker_level___shared__': '1',
      'psygames_object_tracker_best___shared__': '1',
    });
    GamePreset.clear();
  });
  tearDown(() {
    SessionReport.sink = null;
    LevelLadder.onOutcome = null;
    GamePreset.clear();
  });

  for (final kind in ['ordinary', 'wu', 'transit']) {
    for (final passed in [true, false]) {
      testWidgets(
        '$kind passed=$passed: double submit, frozen selection, actual result and replay',
        (tester) async {
          launch(kind);
          final state = await SharedState.open();
          final gate = Completer<void>();
          final reports = <Map<String, dynamic>>[];
          final outcomes = <bool>[];
          SessionReport.sink = (body) async {
            reports.add(jsonDecode(body) as Map<String, dynamic>);
            await gate.future;
          };
          LevelLadder.onOutcome = (result, lesson) {
            expect(lesson, isFalse);
            outcomes.add(result);
          };
          await boot(tester, state);
          final selected = await selectRound(tester, passed: passed);
          final before = ballLabel(tester, selected);
          await settle(tester);
          expect(
            outcomes,
            isEmpty,
            reason: 'outcome follows the existing save contract',
          );
          await tester.tap(find.byKey(Key('шарик$selected')));
          await settle(tester);
          final after = ballLabel(tester, selected);
          expect(find.byKey(const Key('level-result-next')), findsNothing);
          gate.complete();
          await settle(tester);
          expect(
            reports,
            hasLength(1),
            reason: 'one report for one submitted attempt',
          );
          expect(outcomes, [
            passed,
          ], reason: 'one actual outcome, including frozen presets');
          expect(after, before, reason: 'selection is frozen while saving');
          checkReport(reports.single, kind);
          expect(
            state.get('psygames_object_tracker_level___shared__'),
            kind == 'ordinary' && passed ? '2' : '1',
          );
          expect(
            tester.widget<Text>(find.byKey(const Key('level-result-score'))).data,
            L.f('trkResultWin', {
              'hits': passed ? '2' : '0',
              'total': '2',
              'extra': passed ? '0' : '2',
            }),
          );
          expect(
            passed ? find.textContaining(L.t('nextLabel')) : find.text(L.t('retry')),
            findsOneWidget,
          );
          await tester.tap(find.byKey(const Key('level-result-next')));
          await tester.pumpAndSettle();
          // Личная победа ведёт на следующий уровень, остальное — повтор того же.
          await selectRound(tester, passed: passed, level: kind == 'ordinary' && passed ? 2 : 1);
          await settle(tester);
          expect(
            reports,
            hasLength(2),
            reason: 'explicit replay is a new attempt',
          );
          expect(outcomes, [passed, passed]);
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );

      testWidgets(
        '$kind passed=$passed: restart survives late old save and new attempt still reports',
        (tester) async {
          launch(kind);
          final state = await SharedState.open();
          final gate = Completer<void>();
          final reports = <Map<String, dynamic>>[];
          final outcomes = <bool>[];
          SessionReport.sink = (body) async {
            reports.add(jsonDecode(body) as Map<String, dynamic>);
            await gate.future;
          };
          LevelLadder.onOutcome = (result, lesson) => outcomes.add(result);
          await boot(tester, state);
          await selectRound(tester, passed: passed);
          await settle(tester);
          expect(reports, hasLength(1));
          expect(outcomes, isEmpty);
          await tester.tap(find.bySemanticsLabel(L.t('restart')).first);
          await settle(tester);
          expect(find.byKey(const Key('поехали')), findsOneWidget);
          gate.complete();
          await settle(tester);
          expect(outcomes, [
            passed,
          ], reason: 'submitted old attempt still finishes its report');
          expect(
            find.byKey(const Key('поехали')),
            findsOneWidget,
            reason:
                'late old completion must not replace the restarted preview',
          );
          expect(find.byKey(const Key('level-result-next')), findsNothing);
          await selectRound(tester, passed: !passed);
          await settle(tester);
          expect(reports, hasLength(2));
          expect(outcomes, [passed, !passed]);
          expect(
            passed ? find.text(L.t('retry')) : find.textContaining(L.t('nextLabel')),
            findsOneWidget,
          );
          await tester.pumpWidget(const SizedBox.shrink());
        },
      );
    }
  }

  testWidgets('an explicit play level cannot overwrite the personal tracker ladder', (tester) async {
    GamePreset.set({'auto': '1', 'level': '2'});
    final state = await SharedState.open();
    var reports = 0;
    SessionReport.sink = (_) async { reports += 1; };
    await boot(tester, state);
    await selectRound(tester, passed: true, level: 2);
    await settle(tester);
    final outcome = tester.widget<LevelResult>(find.byType(LevelResult));
    expect(outcome.report, isNotNull);
    expect(find.byKey(const Key('level-result-stars')), findsNothing);
    expect(LevelLadder.current!.lastUnlock, isNull);
    expect(await LevelLadder.current!.stars(), isEmpty);
    expect(state.get('psygames_object_tracker_level___shared__'), '1');
    expect(reports, 1);
  });

  testWidgets('unmounted screen ignores delayed completion', (tester) async {
    final state = await SharedState.open();
    final gate = Completer<void>();
    var reports = 0;
    final outcomes = <bool>[];
    SessionReport.sink = (_) async {
      reports += 1;
      await gate.future;
    };
    LevelLadder.onOutcome = (result, lesson) => outcomes.add(result);
    await boot(tester, state);
    await selectRound(tester, passed: false);
    await settle(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    gate.complete();
    await settle(tester);
    expect(reports, 1);
    expect(outcomes, [false]);
    expect(tester.takeException(), isNull);
  });
}
