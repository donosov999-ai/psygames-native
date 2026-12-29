import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/number_slide/model.dart';
import 'package:psygames_flutter/games/number_slide/screen.dart';
import 'package:psygames_flutter/games/sorting_hub/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder key(String value) => find.byKey(ValueKey(value));

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'opens each difficulty from Sorting and merges tiles with a swipe',
    (t) async {
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
      });
      final state = await SharedState.open();
      await L.load('ru');
      const output = String.fromEnvironment('SLIDE_CAPTURE_OUTPUT');

      Future<void> frame() async {
        await t.pump(const Duration(milliseconds: 260));
        await t.pump(const Duration(milliseconds: 60));
      }

      Future<void> tap(String name) async {
        final finder = key(name);
        await t.ensureVisible(finder.last);
        await frame();
        await t.tap(finder.hitTestable().last);
        await frame();
      }

      Future<void> capture(String name) async {
        final bytes = await binding.takeScreenshot(name);
        if (output.isNotEmpty) {
          await File('$output/$name.png').writeAsBytes(bytes);
        }
      }

      Future<void> open(Widget child, Brightness brightness) async {
        await t.pumpWidget(const SizedBox.shrink());
        await frame();
        await t.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: appShellTheme(
              state,
              brightness: brightness,
              templateOverride: UiTemplate.aurora,
            ),
            home: child,
          ),
        );
        await frame();
      }

      for (final difficulty in SlideDifficulty.values) {
        final brightness = difficulty == SlideDifficulty.medium
            ? Brightness.dark
            : Brightness.light;
        await open(const Scaffold(), brightness);
        final nav = t.state<NavigatorState>(find.byType(Navigator));
        final pending = nav.push<HubCardTap>(
          MaterialPageRoute(
            builder: (_) => SortingHubScreen(
              state: state,
              isNative: HybridApp.native.containsKey,
            ),
          ),
        );
        for (var i = 0; i < 50 && key('hub-search').evaluate().isEmpty; i++) {
          await t.pump(const Duration(milliseconds: 40));
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        final card = key('hub-card-$numberSlideRoute');
        if (card.evaluate().isEmpty) {
          await t.scrollUntilVisible(
            card,
            140,
            scrollable: find.byType(Scrollable).first,
          );
        }
        await tap('hub-card-$numberSlideRoute');
        await tap('hub-mode-${difficulty.route}');
        expect(key('hub-mode-preview'), findsOneWidget);
        expect(key('hub-mode-${difficulty.route}'), findsOneWidget);
        await capture('${difficulty.name}-entry');
        await tap('hub-mode-play');
        await tap('hub-mode-home-start');
        expect((await pending)?.route, difficulty.route);

        final board = slideExample(difficulty);
        final store = ResumeStore(state, difficulty.gameId, 1);
        await store.save({'board': board.toJson()});
        await open(HybridApp.native[difficulty.route]!(state), brightness);
        await capture('${difficulty.name}-before');
        await t.drag(key('slide-board'), const Offset(-100, 0));
        await frame();
        final merged = SlideBoard.restore(difficulty, store.peek()?['board'])!;
        expect(merged.score, 4);
        expect(merged.cells.first, 4);
        await capture('${difficulty.name}-merged');
        await tap('slide-undo');
        expect(
          SlideBoard.restore(difficulty, store.peek()?['board'])!.cells,
          board.cells,
        );
      }
    },
  );
}
