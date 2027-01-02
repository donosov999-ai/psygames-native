import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/adaptive_trail_controller.dart';
import 'package:psygames_flutter/shell/trail/adaptive_trail_skip.dart';
import 'package:psygames_flutter/shell/ui_kit/aurora_button.dart';

class _FakeState implements SharedState {
  final _storage = <String, String>{};

  @override
  String? get(String key) => _storage[key];

  @override
  Future<void> set(String key, String value) async => _storage[key] = value;

  @override
  String get activeProfile => 'test';

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('AdaptiveTrailController', () {
    late _FakeState state;
    late AdaptiveTrailController controller;

    setUp(() {
      state = _FakeState();
      controller = AdaptiveTrailController(
        state: state,
        profile: 'test',
        hub: 'search_hub_trail',
        taskIds: ['A1', 'A2', 'B1'],
        earnedSteps: AdaptiveTrailController.starsOnly,
        gameOf: (id) => id.startsWith('A') ? 'A' : 'B',
      );
    });

    test('pickNext returns first unfinished task', () {
      final pick = controller.pickNext(stars: {}, nextIndex: 0);
      expect(pick.index, 0);
      expect(pick.reason, contains('A1'));
    });

    test('new equal games do not reorder the published opening', () async {
      final games = {'A', 'B', for (var i = 0; i < 70; i++) 'new-$i'};
      expect(controller.pickLocomotive(games), 'A');
      expect(controller.pickLocomotive(games, preferred: 'B'), 'B');
      expect(controller.pickLocomotive(games, preferred: 'disabled'), 'A');
      expect(controller.pickLocomotive({}), isNull);
      await controller.recordOutcome('B1', passed: true, self: true);
      expect(controller.pickLocomotive(games, preferred: 'A'), 'B');
    });

    test('skipping A1 returns B1 and defers all of game A', () async {
      await controller.load();
      await controller.recordSkipped('A1');
      final pick = controller.pickNext(stars: {}, nextIndex: 0);
      expect(pick.index, 2);
      expect(pick.reason, contains('B1'));
    });

    test('skipped game returns on the next round', () async {
      await controller.load();
      await controller.recordSkipped('A1');
      // B1 is offered next in the same round.
      final first = controller.pickNext(stars: {}, nextIndex: 0);
      expect(first.index, 2);
      expect(first.reason, contains('B1'));
      // B1 is played and passed.
      await controller.recordShown('B1');
      await controller.recordOutcome('B1', passed: true, self: true);
      // Next round starts with deferred A1.
      final second = controller.pickNext(stars: {'B1': 1}, nextIndex: 0);
      expect(second.index, 0);
      expect(second.reason, contains('A1'));
    });

    test('A2 does not appear in the same round after skipping A1', () async {
      await controller.load();
      await controller.recordSkipped('A1');
      // Next is B1.
      var pick = controller.pickNext(stars: {}, nextIndex: 0);
      expect(pick.index, 2);
      // Simulate restart: fresh controller, same storage.
      final restarted = AdaptiveTrailController(
        state: state,
        profile: 'test',
        hub: 'search_hub_trail',
        taskIds: ['A1', 'A2', 'B1'],
        earnedSteps: AdaptiveTrailController.starsOnly,
        gameOf: (id) => id.startsWith('A') ? 'A' : 'B',
      );
      await restarted.load();
      pick = restarted.pickNext(stars: {}, nextIndex: 0);
      expect(pick.index, 2);
      expect(pick.reason, isNot(contains('A2')));
    });

    test('resume keeps the displayed pending task when future order changes', () async {
      expect(controller.resumeAfterSkip(stars: {}, nextIndex: 0), isNull);
      controller.useTaskIds(['A1', 'B1', 'C1', 'A2']);
      await controller.recordSkipped('A1');
      expect(controller.pickNext(stars: {}, nextIndex: 0).index, 1);
      await controller.recordShown('B1');

      final reopened = AdaptiveTrailController(
        state: state,
        profile: 'test',
        hub: 'search_hub_trail',
        taskIds: ['A1', 'C1', 'B1'],
        earnedSteps: AdaptiveTrailController.starsOnly,
        gameOf: (id) => {'A1': 'A', 'B1': 'B', 'C1': 'C'}[id]!,
      );
      await reopened.load();
      reopened.useTaskIds(['A1', 'C1', 'B1']);
      expect(reopened.resumeAfterSkip(stars: {}, nextIndex: 0)?.index, 2);
      expect(reopened.resumeAfterSkip(stars: {'B1': 3}, nextIndex: 0)?.index, 1);
      await reopened.resetRound();
      expect(reopened.resumeAfterSkip(stars: {'B1': 3}, nextIndex: 0), isNull);
    });

    test('passed task is not offered again', () async {
      await controller.load();
      await controller.recordOutcome('A1', passed: true, self: true);
      final pick = controller.pickNext(stars: {'A1': 1}, nextIndex: 1);
      expect(pick.index, 1);
      expect(pick.reason, contains('A2'));
    });

    test('skip does not award stars or count as passed', () async {
      await controller.load();
      await controller.recordSkipped('A1', hasAttempt: true);
      final signal = controller.signal(taskId: 'A1', gameId: 'A');
      expect(signal.skipsAfterAttempt, 1);
      expect(signal.selfWins, 0);
    });

    test('double skip does not jump two tasks at once', () async {
      await controller.load();
      await controller.recordSkipped('A1');
      final first = controller.pickNext(stars: {}, nextIndex: 0);
      expect(first.index, 2);
      await controller.recordSkipped('B1');
      final second = controller.pickNext(stars: {}, nextIndex: 0);
      // Both games deferred, new round starts.
      expect(second.index, 0);
    });

    test('skip offers the next game at the same per-game level', () async {
      final ids = [
        for (var level = 1; level <= 5; level++) ...['A$level', 'B$level'],
        'B6',
      ];
      await state.set(
        AdaptiveTrailController.storageKey('test', 'search_hub_trail'),
        jsonEncode({
          'events': <Object?>[],
          'queue': ['A5', 'B6'],
          'deferred': <String>[],
          'round': 1,
        }),
      );
      controller = AdaptiveTrailController(
        state: state,
        profile: 'test',
        hub: 'search_hub_trail',
        taskIds: ids,
        earnedSteps: AdaptiveTrailController.starsOnly,
        gameOf: (id) => id.substring(0, 1),
      );
      await controller.load();

      await controller.recordSkipped('A5', hasAttempt: true);
      final pick = controller.pickNext(
        stars: {
          for (var level = 1; level <= 4; level++) ...{
            'A$level': 3,
            'B$level': 3,
          },
        },
        nextIndex: 8,
      );

      expect(ids[pick.index], 'B5');
    });

    test('skip without a reason does not lower the next level', () async {
      await controller.recordShown('B1');
      await controller.recordOutcome('B1', passed: true, self: true);
      await controller.recordShown('B1');
      await controller.recordOutcome('B1', passed: true, self: true);
      await controller.recordShown('B1');
      await controller.recordOutcome('B1', passed: true, self: true);
      await controller.recordShown('B1');
      await controller.recordOutcome('B1', passed: true, self: true);
      await controller.recordSkipped('B1', hasAttempt: true);

      expect(controller.mastery('B'), GameMastery.confident);
      expect(controller.pickLevel('B', 5, minLevel: 1, maxLevel: 10), 6);
    });

    test('records skip reason', () async {
      await controller.load();
      await controller.recordSkipped(
        'A1',
        hasAttempt: true,
        reason: AdaptiveSkipReason.tooHard,
      );
      final signal = controller.signal(taskId: 'A1', gameId: 'A');
      expect(signal.skipsAfterAttempt, 1);
      expect(signal.reasons['tooHard'], 1);
    });

    test('report includes only active signals', () async {
      await controller.load();
      await controller.recordShown('A1');
      await controller.recordSkipped('A1', reason: AdaptiveSkipReason.notNow);
      final report = controller.report();
      final signals = report['signals'] as List;
      expect(signals, hasLength(1));
      expect(signals.first['task_id'], 'A1');
      expect(signals.first['skips_before_start'], 1);
    });

    test('selectLocomotive picks strongest game and persists it', () async {
      await controller.load();
      await controller.recordOutcome('A1', passed: true, self: true);
      await controller.recordOutcome('A2', passed: true, self: true);
      await controller.recordOutcome('B1', passed: true, self: true);
      await controller.selectLocomotive({'A', 'B'});
      expect(controller.locomotive, 'A');
      final restarted = AdaptiveTrailController(
        state: state,
        profile: 'test',
        hub: 'search_hub_trail',
        taskIds: ['A1', 'A2', 'B1'],
        earnedSteps: AdaptiveTrailController.starsOnly,
        gameOf: (id) => id.startsWith('A') ? 'A' : 'B',
      );
      await restarted.load();
      expect(restarted.locomotive, 'A');
    });

    test('resetRound clears queue without losing events', () async {
      await controller.load();
      await controller.recordSkipped('A1');
      expect(controller.pickNext(stars: {}, nextIndex: 0).index, 2);
      await controller.resetRound();
      final pick = controller.pickNext(stars: {}, nextIndex: 0);
      expect(pick.index, 0);
      expect(pick.reason, contains('A1'));
      final signal = controller.signal(taskId: 'A1', gameId: 'A');
      expect(signal.skipsBeforeStart, 1);
    });
  });

  group('AdaptiveTrailEvent', () {
    test('roundtrips through json', () {
      final event = AdaptiveTrailEvent(
        taskId: 'x',
        kind: AdaptiveTrailEventKind.skipped,
        hasAttempt: true,
        reason: AdaptiveSkipReason.notNow,
      );
      final json = event.toJson();
      final restored = AdaptiveTrailEvent.fromJson(json);
      expect(restored.taskId, 'x');
      expect(restored.kind, AdaptiveTrailEventKind.skipped);
      expect(restored.hasAttempt, isTrue);
      expect(restored.reason, AdaptiveSkipReason.notNow);
    });
  });

  testWidgets('skip reason dialog uses the shared Aurora controls', (tester) async {
    await L.load('ru');
    await tester.pumpWidget(MaterialApp(
      theme: applyUiTemplate(
        classicShellTheme(Brightness.light),
        UiTemplate.aurora,
      ),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showAdaptiveSkipReasonDialog(context),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text(L.t('skipReasonTitle')), findsOneWidget);
    expect(find.byType(AuroraButton), findsNWidgets(3));
    await tester.tap(find.text(L.t('skipReasonTooHard')));
    await tester.pumpAndSettle();
    expect(find.text(L.t('skipReasonTitle')), findsNothing);
  });
}
