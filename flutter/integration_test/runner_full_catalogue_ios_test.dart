import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/runner/catalogue.dart';
import 'package:psygames_flutter/games/runner/pilot_screen.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'runner_pilot_native_test.dart' show key, until;
import 'runner_shell_review_ios_test.dart' as review;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  if (const bool.fromEnvironment('RUNNER_CAPTURE')) review.main();

  testWidgets(
    'all 122 levels and the separate demo open, pause and resume in native 3D',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await L.load('ru');
      final state = await SharedState.open();
      addTearDown(state.dispose);
      final nav = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(navigatorKey: nav, home: const Scaffold()),
      );
      final roster = runnerCatalogue.map((entry) => entry.route).toList();
      expect(roster, hasLength(123));
      expect(roster.toSet(), hasLength(123));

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
      final pause = key('field-only-pause').hitTestable();
      final resume = key('pause-resume').hitTestable();

      for (final (i, address) in roster.indexed) {
        // Evidence names the actual catalogue route exercised, not a fixture ID.
        debugPrint('RUNNER_SMOKE opening ${i + 1}/123 $address');
        final build = HybridApp.native[address];
        expect(build, isNotNull, reason: address);
        nav.currentState!.push<void>(
          MaterialPageRoute<void>(builder: (_) => build!(state)),
        );
        try {
          await until(tester, route);
          await until(tester, scene);
        } catch (_) {
          debugPrint(
            'RUNNER_SMOKE visible: ${tester.widgetList<Text>(find.byType(Text)).map((widget) => widget.data).whereType<String>().take(12).join(' · ')}',
          );
          rethrow;
        }
        await until(tester, start);
        expect(noWebView, findsNothing, reason: address);
        await tester.tap(start);
        await tester.pump();
        await until(tester, pause);
        await tester.tap(pause);
        await until(tester, resume);
        expect(isGameHeld(), isTrue, reason: address);
        await tester.tap(resume);
        await tester.pump(const Duration(milliseconds: 320));
        await until(tester, pause);
        expect(isGameHeld(), isFalse, reason: address);
        expect(tester.takeException(), isNull, reason: address);
        Navigator.of(tester.element(route)).pop();
        await tester.pumpAndSettle();
        expect(route, findsNothing, reason: address);
        debugPrint('RUNNER_SMOKE passed ${i + 1}/123 $address');
      }
    },
    timeout: const Timeout(Duration(minutes: 18)),
  );
}
