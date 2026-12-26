import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/runner/pilot_screen.dart';
import 'package:psygames_flutter/runner_pilot_preview.dart' as app;
import 'package:psygames_flutter/shell/l10n.dart';

import 'runner_pilot_native_test.dart' show key, until;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'all 122 levels and the separate demo open, pause and resume in native 3D',
    (tester) async {
      await app.main();
      final picker = find.byType(ListView);
      await until(tester, picker);
      final actual =
          tester.widget<ListView>(picker).childrenDelegate
              as SliverChildListDelegate;
      final roster = actual.children
          .whereType<app.RunnerPreviewCard>()
          .toList();
      expect(roster, hasLength(123));
      expect(roster.map((card) => card.entry).toSet(), hasLength(123));

      final route = find.byType(RunnerPilotScreen);
      final scene = find.byWidgetPredicate(
        (w) =>
            w.key == const Key('runner-flight-3d') ||
            w.key == const Key('nr-road-3d'),
      );
      final noWebView = find.byWidgetPredicate(
        (w) => w.runtimeType.toString().contains('WebView'),
      );
      final start = key('runner-pilot-start').hitTestable();
      final pause = find.byIcon(Icons.pause_rounded).hitTestable();
      final resume = find.text(L.t('runnerPilotResume')).hitTestable();

      for (final (i, card) in roster.indexed) {
        // Evidence names the actual catalogue route exercised, not a fixture ID.
        debugPrint('RUNNER_SMOKE opening ${i + 1}/123 ${card.entry}');
        final tile = find.byKey(card.key!);
        await tester.scrollUntilVisible(
          tile,
          180,
          maxScrolls: 12,
          scrollable: find.byType(Scrollable),
        );
        await tester.pumpAndSettle();
        await tester.tap(tile.hitTestable());
        await until(tester, scene);
        await until(tester, start);
        expect(noWebView, findsNothing, reason: card.entry);
        await tester.tap(start);
        await until(tester, pause);
        await tester.tap(pause);
        await until(tester, resume);
        await tester.tap(start);
        await until(tester, pause);
        expect(tester.takeException(), isNull, reason: card.entry);
        Navigator.of(tester.element(route)).pop();
        await tester.pumpAndSettle();
        expect(route, findsNothing, reason: card.entry);
        debugPrint('RUNNER_SMOKE passed ${i + 1}/123 ${card.entry}');
      }
    },
    timeout: const Timeout(Duration(minutes: 18)),
  );
}
