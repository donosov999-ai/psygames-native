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
  test('new source level is added once; deletion fails and profile keeps current identity', () {
    final old = AttentionPlan.fromSources([
      AttentionSource('/games/stroop', 'stroop', (n) => n, maxLevel: 3),
      AttentionSource('/games/example', 'example', (n) => n, maxLevel: 3),
    ]);
    final next = AttentionPlan.fromSources([
      AttentionSource('/games/stroop', 'stroop', (n) => n, maxLevel: 4),
      AttentionSource('/games/example', 'example', (n) => n, maxLevel: 4),
    ]);
    next.requireExisting(old);
    expect(
      next.steps.where((s) => s.key == '/games/example|regular|4').length,
      1,
    );
    expect(() => old.requireExisting(next), throwsStateError);
    final profile = next.orderForProfile(old.steps, 5);
    expect(
      profile.take(5).map((s) => s.key),
      old.steps.take(5).map((s) => s.key),
    );
    expect(profile.map((s) => s.key).toSet().length, next.steps.length);
    expect(
      next.encode(),
      AttentionPlan.fromSources([
        AttentionSource('/games/stroop', 'stroop', (n) => n, maxLevel: 4),
        AttentionSource('/games/example', 'example', (n) => n, maxLevel: 4),
      ]).encode(),
    );
  });
  if (!write) {
    test('bundled map matches actual game models', () {
      final file = File(AttentionPlan.asset);
      final generated = AttentionPlan.fromSources(attentionSources);
      expect(file.existsSync(), isTrue);
      generated.requireExisting(AttentionPlan.decode(file.readAsStringSync()));
      expect(file.readAsStringSync(), generated.encode());
    });
  }
  if (sync) {
    test('sync actual source models to bundled map', () {
      final file = File(AttentionPlan.asset);
      final generated = AttentionPlan.fromSources(attentionSources);
      if (file.existsSync()) {
        generated.requireExisting(
          AttentionPlan.decode(file.readAsStringSync()),
        );
      }
      if (write) {
        file.writeAsStringSync(generated.encode());
      } else {
        expect(file.existsSync(), isTrue);
        expect(file.readAsStringSync(), generated.encode());
      }
    });
  }
}
