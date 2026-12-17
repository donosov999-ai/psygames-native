import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:psygames_flutter/games/attention_trail/credit_sources.dart';
import 'package:psygames_flutter/games/attention_trail/plan.dart';
import 'package:psygames_flutter/games/iowa/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/shared_state.dart';

void main() {
  testWidgets(
    'a real standalone 60-card completion writes stars but no mode evidence',
    (tester) async {
      GamePreset.clear();
      LevelRules.debugSetTable({});
      addTearDown(() {
        GamePreset.clear();
        LevelRules.debugSetTable(null);
      });
      SharedPreferences.setMockInitialValues({
        'psygames_sound_enabled': 'false',
      });
      final state = await SharedState.open();
      await L.load('ru');
      await tester.pumpWidget(MaterialApp(home: IowaScreen(state: state)));
      await tester.pumpAndSettle();
      await tester.tap(find.text(L.t('start')));
      await tester.pump();
      for (var i = 0; i < 60; i++) {
        await tester.tap(find.byKey(const Key('iowa-deck-d')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 10));
        await tester.pump(const Duration(milliseconds: iowaFeedbackMs + 50));
      }
      await tester.pumpAndSettle();
      final raw = state.get('psygames_iowa_stars___shared__');
      expect(raw, isNotNull);
      final stars = jsonDecode(raw!) as Map;
      expect(stars['1'], greaterThanOrEqualTo(1));
      expect(state.get(SharedState.levelKey('iowa', 'nzt48')), '2');
      final plan = AttentionPlan.decode(
        await DefaultAssetBundle.of(tester.element(find.byType(IowaScreen)))
            .loadString(AttentionPlan.asset),
      );
      final task = describeAttentionSources(plan)
          .firstWhere((s) => s.gameId == 'iowa' && s.step.level == 1);
      expect(task.policy, AttentionCreditPolicy.conditionalShared);
      expect(task.toJson()['legacyStarsProveEquivalence'], isFalse);
      // Reading the source mapping must never rewrite the personal stars.
      expect(state.get('psygames_iowa_stars___shared__'), raw);
    },
  );
}
