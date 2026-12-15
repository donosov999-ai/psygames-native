import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/attention_trail/credit_sources.dart';
import 'package:psygames_flutter/games/attention_trail/plan.dart';
import 'package:psygames_flutter/games/iowa/model.dart' as iowa;
import 'package:psygames_flutter/games/roll_and_bank/model.dart' as risk;
import 'package:psygames_flutter/shell/trail_checkpoint.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AttentionPlan plan;
  late List<AttentionCreditSource> sources;
  setUpAll(() async {
    plan = AttentionPlan.decode(
      await rootBundle.loadString(AttentionPlan.asset),
    );
    sources = describeAttentionSources(plan);
  });
  test('all authored IDs keep their order and explicit source identity', () {
    expect(sources.map((s) => s.step.key), plan.steps.map((s) => s.key));
    expect(sources.map((s) => s.step.key).toSet().length, sources.length);
    expect(sources.map((s) => s.step.route).toSet().length, 17);
    expect(
      sources.where((s) => s.gameId == 'roll_and_bank').length,
      risk.rollAndBankSteps,
    );
    expect(sources.any((s) => s.step.route == '/games/targets'), isFalse);
    for (final source in sources) {
      expect(source.gameId, isNotEmpty);
      expect(source.modeId, isNotEmpty);
      expect(source.condition, isNotEmpty);
      expect(source.toJson()['legacyStarsProveEquivalence'], isFalse);
      expect(source.projectionTask.id, source.step.key);
      expect(source.projectionTask.source, source.proposedSourceKey);
      if (source.policy == AttentionCreditPolicy.trailOnly) {
        expect(source.proposedSourceKey, isNull);
      } else {
        expect(source.proposedSourceKey?.gameId, 'iowa');
        expect(source.proposedSourceKey?.sourceLevelId, '${source.step.level}');
      }
      if (source.deal == AttentionDealKind.taskSeeded) {
        expect(source.taskSeed, TrailCheckpoint.seedForTask(source.step.key));
      } else {
        expect(source.taskSeed, isNull);
      }
    }
  });
  test('reviewed mode fixtures match the existing authored IDs', () {
    final rows = jsonDecode(
      File('test/fixtures/attention_credit_cases.json').readAsStringSync(),
    ) as List;
    for (final raw in rows) {
      final row = (raw as Map).cast<String, dynamic>();
      final source = sources.singleWhere((s) => s.step.key == row['task']);
      expect(source.gameId, row['game']);
      expect(source.modeId, row['mode']);
      expect(source.policy.name, row['policy']);
      expect(source.reason, row['reason']);
    }
  });
  test('mode, adaptive history and legacy evidence do not alias', () {
    final cases = {
      '/games/stroop': ('stroop', 'ink', AttentionCreditPolicy.trailOnly),
      '/games/switching-task': (
        'switching_task',
        'mix',
        AttentionCreditPolicy.trailOnly,
      ),
      '/games/inhibition?mode=mixed': (
        'inhibition',
        'mixed',
        AttentionCreditPolicy.trailOnly,
      ),
      '/games/stop-signal': (
        'stop_signal',
        'levels',
        AttentionCreditPolicy.trailOnly,
      ),
      '/games/roll-and-bank': (
        'roll_and_bank',
        'levels',
        AttentionCreditPolicy.trailOnly,
      ),
      '/games/iowa': (
        'iowa',
        'levels_60',
        AttentionCreditPolicy.conditionalShared,
      ),
    };
    for (final e in cases.entries) {
      final source = sources.firstWhere((s) => s.step.route == e.key);
      expect(
        (source.gameId, source.modeId, source.policy),
        e.value,
        reason: e.key,
      );
    }
    expect(
      sources.firstWhere((s) => s.gameId == 'stop_signal').deal,
      AttentionDealKind.adaptive,
    );
  });
  test('Iowa requires the same level, length and payout-bank condition', () {
    final source = sources.firstWhere(
      (s) => s.gameId == 'iowa' && s.step.level == 3,
    );
    expect(
      sameIowaConditions(
        source,
        level: 3,
        trials: 60,
        recordedCondition: iowaSourceCondition(3, trials: 60),
      ),
      isTrue,
    );
    expect(
      sameIowaConditions(
        source,
        level: 3,
        trials: 40,
        recordedCondition: iowaSourceCondition(3, trials: 40),
      ),
      isFalse,
    );
    expect(
      sameIowaConditions(
        source,
        level: 4,
        trials: 60,
        recordedCondition: iowaSourceCondition(3, trials: 60),
      ),
      isFalse,
    );
    expect(
      sameIowaConditions(source, level: 3, trials: 60, recordedCondition: '{}'),
      isFalse,
    );
    final changed = jsonDecode(source.condition) as Map<String, dynamic>;
    (changed['losses']['b'] as List)[5] = -1200;
    expect(
      sameIowaConditions(
        source,
        level: 3,
        trials: 60,
        recordedCondition: jsonEncode(changed),
      ),
      isFalse,
    );
  });
  test('ordinary and trail Iowa engines return the same fixed payouts for identical picks', () {
    final standalone = iowa.IowaGame(level: 3, trials: 60)..begin();
    final trail = iowa.IowaGame(level: 3, trials: 60)..begin();
    for (var n = 0; n < 60; n++) {
      final deck = iowa.Deck.values[n % iowa.Deck.values.length];
      final a = standalone.pick(deck)!;
      final b = trail.pick(deck)!;
      expect((a.deck, a.win, a.loss), (b.deck, b.win, b.loss));
      standalone.revealPending();
      trail.revealPending();
      expect(standalone.bank, trail.bank);
      standalone.closeTrial();
      trail.closeTrial();
    }
    expect(standalone.finished, isTrue);
    expect(trail.finished, isTrue);
  });
  test('unknown tasks are refused instead of receiving a guessed match', () {
    expect(
      () => describeAttentionSources(
        const AttentionPlan([
          AttentionStep('/games/inhibition?mode=go_no_go', 1),
        ]),
      ),
      throwsFormatException,
    );
    expect(
      () => describeAttentionSources(
        const AttentionPlan([
          AttentionStep('/games/stroop', 1),
          AttentionStep('/games/stroop', 1),
        ]),
      ),
      throwsFormatException,
    );
  });
  const output = String.fromEnvironment('ATTENTION_CREDIT_EXPORT');
  if (output.isNotEmpty) {
    test('export source mapping for coordinator review', () {
      File(output).writeAsStringSync(
        '${const JsonEncoder.withIndent('  ').convert({
          'base': '3d6c5ff1a18d3c575a7e06566174964636364f99',
          'sources': [for (final source in sources) source.toJson()],
        })}\n',
      );
    });
  }
}
