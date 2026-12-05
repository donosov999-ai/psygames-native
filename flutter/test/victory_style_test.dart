import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/reward_effects.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/victory_style.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final (profile, playful) in [('kids', true), ('nzt48', false)]) {
    testWidgets('$profile victory style survives an Aurora legacy field', (
      t,
    ) async {
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': profile,
      });
      final state = await SharedState.open();
      late VictoryStyle theme;
      await t.pumpWidget(
        MaterialApp(
          theme: appShellTheme(state, templateOverride: UiTemplate.aurora),
          home: AuroraGameScope(
            route: '/games/unmigrated',
            ready: const {},
            child: Builder(
              builder: (context) {
                theme = VictoryStyle.of(context);
                expect(Theme.of(context).extension<UiTemplateTheme>(), isNull);
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      expect(theme.playful, playful);
      expect(theme.sparkCount, playful ? 20 : 16);
      expect(theme.synapseLift(0), 0);
      expect(theme.synapseLift(.17), closeTo(playful ? 12 : 0, .001));
      expect(theme.synapseLift(.34), 0);
      expect(theme.synapseLift(1), 0);
    });
  }

  testWidgets('a child result respects reduced motion in the Classic theme', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({'psygames_active_profile': 'kids'});
    final state = await SharedState.open();
    await t.pumpWidget(
      MaterialApp(
        theme: appShellTheme(state, templateOverride: UiTemplate.classic),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: const Column(
          children: [RewardStar(enabled: true), VictorySparks(enabled: true)],
        ),
      ),
    );
    expect(VictoryStyle.of(t.element(find.byType(RewardStar))).playful, isTrue);
    expect(find.text('⭐'), findsOneWidget);
    expect(find.byKey(const Key('reward-lottie')), findsNothing);
    expect(
      find.descendant(
        of: find.byType(VictorySparks),
        matching: find.byType(IgnorePointer),
      ),
      findsNothing,
      reason: 'particles are not instantiated under reduced motion',
    );
  });
}
