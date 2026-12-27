import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/diogen/logic_game.dart';
import 'package:psygames_flutter/games/diogen/logic_model.dart';
import 'package:psygames_flutter/games/diogen/logic_pieces.dart';
import 'package:psygames_flutter/games/diogen/logic_shapes.dart';
import 'package:psygames_flutter/games/diogen/screen.dart';
import 'package:psygames_flutter/main.dart' as app;
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

const hub = '/games/sudoku-hub';
const capture = bool.fromEnvironment('DIOGEN_CAPTURE');

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  final output = Directory('${Directory.systemTemp.path}/psygames-diogen-644');

  Future<void> waitFor(WidgetTester t, Finder f) async {
    for (var i = 0; i < 125; i++) {
      await t.pump(const Duration(milliseconds: 110));
      if (f.evaluate().isNotEmpty) return;
    }
    expect(f, findsWidgets);
  }

  Future<void> tap(WidgetTester t, String key) async {
    final widget = find.byKey(Key(key)).hitTestable();
    expect(widget, findsOneWidget);
    await t.tap(widget);
    await t.pump(const Duration(milliseconds: 25));
  }

  Future<void> shot(WidgetTester t, String name) async {
    if (!capture) return;
    await t.pump(const Duration(milliseconds: 450));
    output.createSync(recursive: true);
    final bytes = await binding.takeScreenshot(name);
    await File('${output.path}/$name.png').writeAsBytes(bytes);
    debugPrint('DIOGEN_SCREENSHOT $name ${bytes.length}');
  }

  Future<void> openGame(
    WidgetTester t,
    DiogenLogicGame game, {
    required bool entry,
  }) async {
    final mode = find.byKey(Key('hub-mode-${game.route}'));
    if (mode.evaluate().isEmpty) {
      final card = find.byKey(Key('hub-card-${game.parent ?? game.route}'));
      await waitFor(t, card);
      await t.ensureVisible(card);
      await t.pump(const Duration(milliseconds: 300));
      if (entry && game.parent == null && !_family(game)) {
        final search = find.byKey(const Key('hub-search'));
        if (search.evaluate().isNotEmpty) {
          await t.enterText(search, L.t(game.nameKey));
          FocusManager.instance.primaryFocus?.unfocus();
          await t.pump(const Duration(milliseconds: 300));
          await t.ensureVisible(card);
        }
        await shot(t, '${game.slug}-entry');
      }
      await t.tap(card.hitTestable());
    }
    if (game.parent != null || _family(game)) {
      await waitFor(t, mode);
      await t.ensureVisible(mode);
      await t.pump(const Duration(milliseconds: 300));
      await t.tap(mode.hitTestable());
      await t.pump(const Duration(milliseconds: 250));
      if (entry) await shot(t, '${game.slug}-entry');
      await tap(t, 'hub-mode-play');
    }
    await waitFor(t, find.byType(DiogenScreen));
    await waitFor(t, find.byKey(const Key('diogen-logic-cell-0')));
  }

  Future<void> move(WidgetTester t, LogicPuzzle puzzle, (int, int) move) async {
    final (cell, v) = move;
    await tap(
      t,
      'diogen-logic-cell-${puzzle is MagicPiecesPuzzle ? puzzle.slots[cell].first : cell}',
    );
    if (puzzle is RibbonPuzzle) {
      await tap(t, 'diogen-logic-cell-$v');
      return;
    }
    if (puzzle.domain.length > 12) {
      await tap(t, 'diogen-logic-palette');
      await t.pump(const Duration(milliseconds: 360));
    }
    await tap(t, 'diogen-logic-value-$v');
    if (puzzle.domain.length > 12) {
      await t.pump(const Duration(milliseconds: 300));
    }
  }

  for (final game in diogenLogicGames) {
    testWidgets(
      '${game.id} PsyGames ${game.slug}: hub, save, restore and victory',
      (t) async {
        SharedPreferences.setMockInitialValues({
          'language': 'ru',
          'psygames_active_profile': 'free',
          'psygames_first_run_done': '1',
          'psygames_ui_template_id': 'aurora_v1',
          'psygames_sound_enabled': 'false',
          'psygames_rules_seen_$hub': '1',
          'psygames_rules_seen_${game.route}': '1',
          if (game.parent != null) 'psygames_rules_seen_${game.parent}': '1',
          'psygames_sudoku_towers_step___shared__': '7',
        });
        await app.main();
        await waitFor(t, find.byType(HybridApp));
        HybridApp.open!(hub);
        await waitFor(t, find.byType(HubScreen));
        await openGame(t, game, entry: true);
        final onScreen = t.widget<DiogenScreen>(find.byType(DiogenScreen));
        final state = onScreen.state;
        final store = SharedLevelStore(state);
        final resume = ResumeStore(
          state,
          game.gameId,
          1,
          profile: state.activeProfile,
        );
        final puzzle = game.puzzle;
        final toolbarRules = find.byTooltip(L.t('btn_rules')).hitTestable();
        await t.tap(
          toolbarRules.evaluate().isNotEmpty
              ? toolbarRules.first
              : find.byIcon(Icons.school_outlined).hitTestable().first,
        );
        await waitFor(t, find.byKey(const Key('diogen-rules-dialog')));
        expect(find.text(L.t(game.ruleKey)), findsWidgets);
        await t.tap(find.text(L.t('close')));
        await t.pump(const Duration(milliseconds: 380));

        final moves = _moves(puzzle);
        await move(t, puzzle, moves.first);
        await shot(t, '${game.slug}-play');
        final saved = resume.peek();
        expect(saved, isNotNull);
        expect(saved!['values'], isNot(puzzle.givens));
        expect(await store.readStars(game.gameId), isEmpty);
        await tap(t, 'diogen-check');
        expect(await store.readStars(game.gameId), isEmpty);

        final nav = Navigator.of(t.element(find.byType(DiogenScreen)));
        nav.pop();
        await t.pump(const Duration(milliseconds: 610));
        await openGame(t, game, entry: false);
        expect(resume.peek(), saved);
        for (final next in moves.skip(1)) {
          await move(t, puzzle, next);
        }
        await tap(t, 'diogen-check');
        await waitFor(t, find.byType(LevelResult));
        expect(await store.readStars(game.gameId), {1: 3});
        expect(state.get('psygames_sudoku_towers_step___shared__'), '7');
        if (puzzle is MagicPiecesPuzzle ||
            puzzle is RibbonPuzzle ||
            game.id == '016') {
          await shot(t, '${game.slug}-result');
        }
        expect(t.takeException(), isNull);
      },
      timeout: const Timeout(Duration(minutes: 7)),
    );
  }
}

bool _family(DiogenLogicGame game) =>
    diogenLogicGames.any((g) => g.parent == game.route);

List<(int, int)> _moves(LogicPuzzle puzzle) {
  if (puzzle is RibbonPuzzle) {
    return [
      for (final id in puzzle.domain)
        if (puzzle.solution.contains(id))
          (puzzle.solution.indexOf(id), puzzle.solution.lastIndexOf(id)),
    ];
  }
  return [
    for (final (i, v) in puzzle.givens.indexed)
      if (v == unentered) (i, puzzle.solution[i]),
  ];
}
