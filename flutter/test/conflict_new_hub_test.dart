import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/conflict_new/model.dart';
import 'package:psygames_flutter/games/conflict_new/screen.dart';
import 'package:psygames_flutter/games/attention_trail/extra_cards.dart';
import 'package:psygames_flutter/games/attention_trail/families.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('усложнённые режимы и новые игры стоят в семьях раздела', () {
    final routes = {for (final family in attentionFamilies) ...family.routes};
    expect(routes, containsAll([for (final card in attentionExtraCards) card.route]));
    expect(attentionExtraCards, hasLength(8));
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
      expect(find.byKey(ValueKey('hub-card-$route')), findsNothing);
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
    for (final route in [
      '/games/stroop-extended',
      '/games/conflict-number-size',
      '/games/conflict-nested-shapes',
    ]) {
      expect(find.byKey(Key('hub-mode-$route')), findsOneWidget, reason: route);
    }
  });
}
