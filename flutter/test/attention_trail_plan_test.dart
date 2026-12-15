import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/attention_trail/inventory.dart';
import 'package:psygames_flutter/games/attention_trail/plan.dart';
import 'package:psygames_flutter/games/roll_and_bank/model.dart' as risk;

void main() {
  const sync = bool.fromEnvironment('ATTENTION_TRAIL_SYNC');
  const write = bool.fromEnvironment('ATTENTION_TRAIL_WRITE');
  test('real game models create unique steps in three-level rounds', () {
    final p = AttentionPlan.fromSources(attentionSources);
    expect(attentionSources.length, greaterThanOrEqualTo(17));
    expect(p.steps.take(3).map((s) => s.key), [
      for (var i = 1; i <= 3; i++) '/games/stroop|regular|$i',
    ]);
    expect(p.steps.map((s) => s.key).toSet().length, p.steps.length);
    expect(p.steps.where((s) => s.route == '/games/targets'), isEmpty);
    expect(
      p.steps.where((s) => s.route == '/games/roll-and-bank').length,
      risk.rollAndBankSteps,
    );
    expect(AttentionPlan.decode(p.encode()).encode(), p.encode());
  });
  test('shared generator interleaves new levels and preserves the current profile step', () {
    List<AttentionSource> sources(int max) => [
      AttentionSource('/games/stroop', 'stroop', (n) => n, maxLevel: max),
      AttentionSource('/games/example', 'example', (n) => n, maxLevel: max),
    ];
    final old = AttentionPlan.fromSources(sources(6));
    final next = AttentionPlan.fromSources(sources(7), previous: old);
    expect(
      next.steps.where((s) => s.key == '/games/example|regular|7').length,
      1,
    );
    expect(
      () => AttentionPlan.fromSources(sources(6), previous: next),
      throwsStateError,
    );
    final profile = next.orderForProfile(old.steps, 5);
    expect(
      profile.take(5).map((s) => s.key),
      old.steps.take(5).map((s) => s.key),
    );
    expect(profile.map((s) => s.key).toSet().length, next.steps.length);
    expect(
      next.encode(),
      AttentionPlan.fromSources(sources(7), previous: next).encode(),
    );
  });
  test('an expanded first track cannot move a saved task or drop a result', () {
    final stroop = AttentionSource(
      '/games/stroop',
      'stroop',
      (n) => n,
      maxLevel: 3,
    );
    final proposed = AttentionSource(
      '/games/stroop',
      'stroop',
      (n) => n,
      maxLevel: 4,
    );
    final guest = AttentionSource(
      '/games/example',
      'example',
      (n) => n,
      maxLevel: 6,
    );
    final previous = AttentionPlan.fromSources([stroop, guest]);
    final next = AttentionPlan.fromSources([
      proposed,
      guest,
    ], previous: previous);
    const reached = 8;
    final current = previous.steps[reached - 1].key;
    expect(next.steps[reached - 1].key, isNot(current));
    final personal = next.orderForProfile(previous.steps, reached);
    expect(personal[reached - 1].key, current);
    expect(
      personal.take(reached).map((step) => step.key),
      previous.steps.take(reached).map((step) => step.key),
    );
    expect(
      personal.where(
        (step) => step.level == 4 && step.route == '/games/stroop',
      ),
      hasLength(1),
    );
  });
  if (!write) {
    test('bundled map matches actual game models', () {
      final file = File(AttentionPlan.asset);
      final generated = AttentionPlan.fromSources(attentionSources);
      expect(file.existsSync(), isTrue);
      expect(file.readAsStringSync(), generated.encode());
    });
  }
  if (sync) {
    test('sync actual source models to bundled map', () {
      final file = File(AttentionPlan.asset);
      final current = file.existsSync() ? file.readAsStringSync() : null;
      final generated = AttentionPlan.fromSources(
        attentionSources,
        previous: current == null ? null : AttentionPlan.decode(current),
      );
      if (write) {
        final next = generated.encode();
        if (current != next) {
          final temporary = File('${file.path}.tmp');
          temporary.writeAsStringSync(next, flush: true);
          temporary.renameSync(file.path);
        }
      } else {
        expect(current, generated.encode());
      }
    });
  }
}
