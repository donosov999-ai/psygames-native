import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/freecell/deals.dart';
import 'package:psygames_flutter/games/freecell/model.dart';
import 'package:psygames_flutter/games/freecell/screen.dart';
import 'package:psygames_flutter/games/sorting_hub/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder key(String value) => find.byKey(ValueKey(value));

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Sorting hub FreeCell settings, lesson, resume and victory', (
    t,
  ) async {
    const output = String.fromEnvironment('FREECELL_CAPTURE_OUTPUT');
    await L.load('ru');
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'nzt48',
    });
    final state = await SharedState.open();
    final levels = SharedLevelStore(state);
    await levels.writeInt('card_solitaire.level', 3);
    await levels.writeInt('card_solitaire.best', 3);
    final resume = ResumeStore(state, freeCellId, 1);

    Future<void> frame() async {
      await t.pump(const Duration(milliseconds: 280));
      await t.pump(const Duration(milliseconds: 60));
    }

    Future<void> tap(Finder finder) async {
      if (finder.evaluate().isEmpty) {
        await t.scrollUntilVisible(
          finder,
          120,
          scrollable: find.byType(Scrollable).first,
        );
      }
      await t.ensureVisible(finder.last);
      await frame();
      await t.tap(finder.hitTestable().last);
      await frame();
    }

    Future<void> capture(String name) async {
      await frame();
      final bytes = await binding.takeScreenshot(name);
      if (output.isNotEmpty) {
        await File('$output/$name.png').writeAsBytes(bytes);
      }
    }

    await t.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: appShellTheme(
          state,
          brightness: Brightness.dark,
          templateOverride: UiTemplate.aurora,
        ),
        home: const Scaffold(),
      ),
    );
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    final landing = nav.push<HubCardTap>(
      MaterialPageRoute(
        builder: (_) => SortingHubScreen(state: state, isNative: (_) => true),
      ),
    );
    await frame();
    final card = key('hub-card-/games/card-solitaire');
    if (card.evaluate().isEmpty) {
      await t.scrollUntilVisible(
        card,
        125,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await t.ensureVisible(card);
    await capture('hub');
    await tap(card);
    expect(key('hub-mode-/games/card-solitaire'), findsOneWidget);
    await tap(key('hub-mode-$freeCellRoute'));
    expect(
      t.getBottomLeft(key('hub-mode-preview')).dy,
      lessThan(t.getTopLeft(key('hub-mode-$freeCellRoute')).dy),
    );
    await capture('modes');
    await tap(key('hub-mode-play'));
    expect(key('hub-field-/games/card-solitaire-1'), findsOneWidget);
    final ladder = t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail));
    expect(ladder.last, 10);
    await capture('entry');
    await tap(key('hub-mode-home-start'));
    final entry = (await landing)!;
    expect(entry.route, freeCellRoute);

    void launch() {
      GamePreset.set(entry.launchParams);
      LevelLadder.newScreen();
      nav.push(
        MaterialPageRoute(
          builder: (_) => AuroraGameScope(
            route: entry.route,
            child: HybridApp.native[entry.route]!(state),
          ),
        ),
      );
    }

    launch();
    await frame();
    await capture('field');
    await tap(key('game-lesson'));
    if (key('lesson-play').evaluate().isNotEmpty) await tap(key('lesson-play'));
    for (var i = 0; i < 3; i++) {
      await capture('lesson-$i');
      if (i < 2) await tap(key('lesson-next'));
    }
    nav.pop();
    await t.pumpAndSettle();

    final first = FreeCell.deal(1).columns[0].last;
    final hand = key('freecell-card-$first');
    final origin = t.getCenter(hand);
    final target = t.getCenter(key('freecell-target-8').hitTestable().last);
    final drag = await t.startGesture(origin);
    await drag.moveBy(const Offset(0, 20));
    await frame();
    await drag.moveTo(target);
    await frame();
    await drag.up();
    await frame();
    expect(resume.peek()?['moves'], [8]);
    nav.pop();
    await t.pumpAndSettle();
    launch();
    await t.pumpAndSettle();
    expect(
      find.descendant(
        of: key('freecell-target-8').hitTestable().last,
        matching: hand,
      ),
      findsOneWidget,
    );
    await capture('resume');
    nav.pop();
    await t.pumpAndSettle();

    final witness = freeCellWitnesses.first;
    final almost = witness.take(witness.length - 1).toList();
    await resume.save({'level': 1, 'moves': almost});
    launch();
    await t.pumpAndSettle();
    var board = FreeCell.deal(1);
    for (final code in almost) {
      board = board.play(FreeCell.decode(code))!;
    }
    final move = FreeCell.decode(witness.last);
    final id = move.from < 8
        ? board.columns[move.from].last
        : board.cells[move.from - 8]!;
    await tap(key('freecell-card-$id'));
    await tap(key('freecell-target-${move.to}'));
    expect(await levels.readInt('freecell.best'), 2);
    expect((await levels.readStars('freecell'))[1], 3);
    expect(await levels.readInt('card_solitaire.level'), 3);
    await capture('victory');
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpAndSettle();
    LevelLadder.newScreen();
    GamePreset.set({'auto': '1'});
    await t.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: appShellTheme(
          state,
          brightness: Brightness.light,
          templateOverride: UiTemplate.aurora,
        ),
        home: AuroraGameScope(
          route: freeCellRoute,
          child: FreeCellScreen(state: state),
        ),
      ),
    );
    await frame();
    await capture('field-light');
    expect(t.takeException(), isNull);
  }, timeout: const Timeout(Duration(minutes: 8)));
}
