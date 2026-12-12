import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:psygames_flutter/games/attention_trail/plan.dart';
import 'package:psygames_flutter/games/attention_trail/screen.dart';
import 'package:psygames_flutter/games/roll_and_bank/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/shared_state.dart';

void main() {
  testWidgets('the risk game opens its real first level from the trail', (
    tester,
  ) async {
    GamePreset.clear();
    LevelRules.debugSetTable({});
    addTearDown(() {
      GamePreset.clear();
      LevelRules.debugSetTable(null);
      LevelTransition.resolve = (_) => null;
    });
    final plan = AttentionPlan.decode(
      await rootBundle.loadString(AttentionPlan.asset),
    );
    final pos =
        plan.steps.indexWhere(
          (s) => s.key == '/games/roll-and-bank|regular|1',
        ) +
        1;
    expect(pos, greaterThan(3));
    SharedPreferences.setMockInitialValues({
      'psygames_attention_trail_level_nzt48': '$pos',
      'psygames_attention_trail_best_nzt48': '$pos',
      'psygames_sound_enabled': 'false',
    });
    final state = await SharedState.open();
    await L.load('ru');
    LevelTransition.resolve = (route) => route == '/games/roll-and-bank'
        ? (s) => RollAndBankScreen(state: s, seed: 4)
        : null;
    await tester.pumpWidget(
      MaterialApp(home: AttentionTrailScreen(state: state)),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const Key('attention-trail-game'))).data,
      L.t('rollAndBank'),
    );
    await tester.tap(find.text(L.t('start')).last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(RollAndBankScreen), findsOneWidget);
    expect(find.byKey(const Key('rb-roll')), findsOneWidget);
    expect(GamePreset.num('lvl', 0), 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
