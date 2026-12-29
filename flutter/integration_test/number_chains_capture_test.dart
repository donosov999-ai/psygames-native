import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/number_chains/model.dart';
import 'package:psygames_flutter/games/number_chains/screen.dart';
import 'package:psygames_flutter/games/sorting_hub/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder key(String value) => find.byKey(ValueKey(value));

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('opens each difficulty from Sorting and plays a diagonal chain', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'nzt48',
    });
    final state = await SharedState.open();
    await L.load('ru');
    const output = String.fromEnvironment('CHAINS_CAPTURE_OUTPUT');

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

    for (final difficulty in ChainDifficulty.values) {
      final brightness = difficulty == ChainDifficulty.medium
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
      final card = key('hub-card-$numberChainsRoute');
      if (card.evaluate().isEmpty) {
        await t.scrollUntilVisible(
          card,
          140,
          scrollable: find.byType(Scrollable).first,
        );
      }
      await tap('hub-card-$numberChainsRoute');
      await tap('hub-mode-${difficulty.route}');
      expect(key('hub-mode-preview'), findsOneWidget);
      expect(key('hub-mode-${difficulty.route}'), findsOneWidget);
      await capture('${difficulty.name}-entry');
      await tap('hub-mode-play');
      await tap('hub-mode-home-start');
      expect((await pending)?.route, difficulty.route);

      final board = numberChainsSample(difficulty);
      final store = ResumeStore(state, difficulty.gameId, 1);
      await SharedLevelStore(state).writeInt('${difficulty.gameId}.level', 3);
      await store.save({'level': 3, 'board': board.toJson()});
      await open(HybridApp.native[difficulty.route]!(state), brightness);
      final drag = await t.startGesture(t.getCenter(key('chains-tile-0')));
      await drag.moveTo(t.getCenter(key('chains-tile-1')));
      await frame();
      await drag.moveTo(
        t.getCenter(key('chains-tile-${difficulty.columns + 2}')),
      );
      await frame();
      expect(find.text('→ 16'), findsOneWidget);
      await capture('${difficulty.name}-chain');
      await drag.up();
      await frame();
      expect(ChainBoard.restore(difficulty, store.peek()?['board'])!.score, 16);
      await capture('${difficulty.name}-merged');
      await tap('chains-undo');
      expect(
        ChainBoard.restore(difficulty, store.peek()?['board'])!.tiles,
        board.tiles,
      );
    }
  });
}
