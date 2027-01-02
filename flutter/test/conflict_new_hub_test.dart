import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/conflict_new/model.dart';
import 'package:psygames_flutter/games/conflict_new/screen.dart';
import 'package:psygames_flutter/games/attention_trail/families.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('advanced modes appear in hub families but not trail settings', () {
    final hub = {
      for (final family in attentionDisplayFamilies) ...family.routes,
    };
    final trail = {for (final family in attentionFamilies) ...family.routes};
    for (final route in [
      '/games/stroop-extended',
      '/games/flanker-extended',
      '/games/simon-extended',
      '/games/switching-extended',
    ]) {
      expect(hub, contains(route));
      expect(trail, isNot(contains(route)));
    }
  });
  testWidgets('the attention hub exposes four separate native games', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    await L.load('ru');
    await tester.runAsync(
      () => tester.pumpWidget(
        MaterialApp(
          home: HybridApp.native['/games/attention-conflict']!(state),
        ),
      ),
    );
    await tester.runAsync(() async {
      for (var i = 0; i < 80 && find.byType(ListView).evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 30));
        await Future<void>.delayed(const Duration(milliseconds: 15));
      }
    });
    await tester.pump();
    for (final game in ConflictGame.values) {
      final route = conflictGameRoutes[game]!;
      expect(HybridApp.native.containsKey(route), isTrue);
      final card = find.byKey(ValueKey('hub-card-$route'));
      await tester.scrollUntilVisible(
        card,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      expect(card, findsOneWidget);
      expect(find.text(L.t(conflictGameKeys[game]!)), findsWidgets);
    }
    expect(find.byType(HubScreen), findsOneWidget);
    await tester.fling(
      find.byType(Scrollable).first,
      const Offset(0, 3000),
      5000,
    );
    await tester.pumpAndSettle();
    final stroop = find.byKey(const ValueKey('hub-card-/games/stroop'));
    await tester.scrollUntilVisible(
      stroop,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(stroop);
    await tester.pump();
    await tester.tap(stroop);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('hub-mode-/games/stroop-extended')),
      findsOneWidget,
    );
  });
}
