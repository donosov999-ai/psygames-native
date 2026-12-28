import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/block_puzzles/board.dart';
import 'package:psygames_flutter/games/falling_blocks/fruit.dart';
import 'package:psygames_flutter/games/falling_blocks/fruit_screen.dart';
import 'package:psygames_flutter/games/falling_blocks/model.dart';
import 'package:psygames_flutter/games/falling_blocks/screen.dart';
import 'package:psygames_flutter/games/sorting_hub/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder key(String value) => find.byKey(ValueKey(value));

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized()
    ..framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.onlyPumps;
  testWidgets(
    'Sorting route selects all falling modes and previews a 9×9 clear',
    (t) async {
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
      });
      final state = await SharedState.open();
      await L.load('ru');
      const output = String.fromEnvironment('FALL_CAPTURE_OUTPUT');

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

      for (final mode in FallingMode.values) {
        final brightness = mode == FallingMode.numbers
            ? Brightness.light
            : Brightness.dark;
        await open(const Scaffold(body: SizedBox.shrink()), brightness);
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
        final card = key('hub-card-/games/falling-blocks');
        if (card.evaluate().isEmpty) {
          await t.scrollUntilVisible(
            card,
            140,
            scrollable: find.byType(Scrollable).first,
          );
        }
        await tap('hub-card-/games/falling-blocks');
        await tap('hub-mode-${mode.route}');
        expect(key('hub-mode-preview'), findsOneWidget);
        expect(key('hub-mode-${mode.route}'), findsOneWidget);
        await capture('${mode.name}-modes');
        await tap('hub-mode-play');
        await tap('hub-mode-home-start');
        final entry = await pending;
        expect(entry?.route, mode.route);

        if (mode == FallingMode.fruit) {
          final saved = fruitSample();
          await SharedLevelStore(state).writeInt('${mode.id}.level', 4);
          await ResumeStore(state, mode.id, 1).save({...saved.toJson(), 'level': 4});
          await open(HybridApp.native[mode.route]!(state), brightness);
          await capture('fruit-field');
          await tap('fruit-drop');
          await t.pumpAndSettle();
          final field = t.widget<FruitField>(key('fruit-board'));
          expect(field.board.score, greaterThan(0));
          expect(
            FruitBoard.restore(ResumeStore(state, mode.id, 1).peek())?.score,
            field.board.score,
          );
          await capture('fruit-merged');
          continue;
        }

        final saved = fallingSample(mode);
        await ResumeStore(state, mode.id, 1).save(saved.toJson());
        await open(HybridApp.native[mode.route]!(state), brightness);
        await tap('fall-lane-${mode == FallingMode.numbers ? 2 : 3}');
        await capture('${mode.name}-field');
        await tap('fall-drop');
        await t.pumpAndSettle();
        final field = t.widget<FallingField>(find.byType(FallingField));
        expect(field.board.seed, isNot(saved.seed));
        expect(field.board.score, greaterThan(0));
        await capture('${mode.name}-dropped');
      }

      const mode = BlockMode.squares;
      await SharedLevelStore(state).writeInt('${mode.gameId}.level', 5);
      for (final brightness in Brightness.values) {
        await ResumeStore(state, mode.gameId, 1).save({
          'level': 5,
          'board': BlockBoard(
            mode: mode,
            occupied: {
              for (var x = 0; x < 9; x++) Point(x, 0),
              for (var y = 1; y < 3; y++)
                for (var x = 0; x < 3; x++) Point(x, y),
            }..remove(const Point(0, 0)),
            tray: [0, 3, 5],
            seed: 1,
          ).toJson(),
        });
        LevelLadder.newScreen();
        GamePreset.set({'auto': '1'});
        await open(HybridApp.native[mode.route]!(state), brightness);
        final drag = await t.startGesture(t.getCenter(key('block-piece-0')));
        await drag.moveBy(const Offset(18, 0));
        await t.pump();
        await drag.moveTo(t.getCenter(key('block-cell-0-0')));
        await t.pump();
        expect(key('block-clear-preview-8-0'), findsOneWidget);
        expect(key('block-clear-preview-2-2'), findsOneWidget);
        await capture('squares-${brightness.name}-preview');
        await drag.up();
        await t.pump(const Duration(milliseconds: 360));
        await t.pumpAndSettle();
        await capture('squares-${brightness.name}-cleared');
      }
    },
  );
}
