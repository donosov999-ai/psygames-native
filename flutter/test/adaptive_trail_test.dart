import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail/adaptive_trail_controller.dart';
import 'package:psygames_flutter/shell/trail/adaptive_trail_skip.dart';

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
        taskIds: ['a', 'b', 'c', 'set-1', 'set-2', 'set-3', 'set-4', 'set-5'],
        gameOf: (id) => id.startsWith('set') ? 'set-game' : 'other',
      );
    });

    test('pickNext returns first unfinished task', () {
      final pick = controller.pickNext(
        stars: {},
        nextIndex: 0,
        canBuildShortSet: false,
      );
      expect(pick.index, 0);
      expect(pick.reason, contains('a'));
    });

    test('skipping advances queue and returns next task', () async {
      await controller.load();
      await controller.recordSkipped('a');
      final pick = controller.pickNext(
        stars: {},
        nextIndex: 0,
        canBuildShortSet: false,
      );
      expect(pick.index, 1);
    });

    test('passed task is removed from queue', () async {
      await controller.load();
      await controller.recordOutcome('a', passed: true, self: true);
      final pick = controller.pickNext(
        stars: {'a': 1},
        nextIndex: 1,
        canBuildShortSet: false,
      );
      expect(pick.index, 1);
    });

    test('records skip reason', () async {
      await controller.load();
      await controller.recordSkipped(
        'a',
        hasAttempt: true,
        reason: AdaptiveSkipReason.tooHard,
      );
      final signal = controller.signal(taskId: 'a', gameId: 'other');
      expect(signal.skipsAfterAttempt, 1);
      expect(signal.reasons['tooHard'], 1);
    });

    test('report includes only active signals', () async {
      await controller.load();
      await controller.recordShown('a');
      await controller.recordSkipped('a', reason: AdaptiveSkipReason.notNow);
      final report = controller.report();
      final signals = report['signals'] as List;
      expect(signals, hasLength(1));
      expect(signals.first['task_id'], 'a');
      expect(signals.first['skips_before_start'], 1);
    });

    test('pilot short set is not offered without enough skips', () {
      final pick = controller.pickNext(
        stars: {},
        nextIndex: 0,
        canBuildShortSet: true,
      );
      expect(pick.shortSetRounds, isNull);
    });

    test('pilot short set offered after 5 different SET shows with skips',
        () async {
      await controller.load();
      for (var i = 1; i <= 5; i++) {
        await controller.recordShown('set-$i');
        await controller.recordSkipped('set-$i');
      }
      final pick = controller.pickNext(
        stars: {},
        nextIndex: 0,
        canBuildShortSet: true,
      );
      expect(pick.shortSetRounds, 12);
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
}
