import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/anagrams/letter_grids/model.dart';
import 'package:psygames_flutter/games/anagrams/links/model.dart';
import 'package:psygames_flutter/games/semantic_sort/odd_word_glyphs.dart';
import 'package:psygames_flutter/games/word_connections/model.dart';
import 'package:psygames_flutter/games/word_puzzles/locale.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/arcade_announcer.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_rules.dart';
import 'package:psygames_flutter/shell/restart_scope.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/support/diogen_words_answers.dart';

const links = '/games/anagrams?mode=links';

Future<void> tap(WidgetTester t, String key) async {
  final finder = find.byKey(ValueKey(key));
  for (var i = 0; i < 120 && finder.evaluate().isEmpty; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  expect(finder, findsOneWidget);
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
  expect(finder.hitTestable(), findsOneWidget);
  await t.tap(finder);
  await t.pumpAndSettle();
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  Future<void> capture(String name) async {
    if (!Platform.isIOS) return;
    final bytes = await binding.takeScreenshot(name);
    await File('${Directory.systemTemp.path}/$name.png').writeAsBytes(bytes);
  }

  for (final language in ['ru', 'en']) {
    final russian = language == 'ru';
    for (final (id, group, route) in [
      ('052', '/games/anagrams', links),
      ('039', '/games/semantic-sort', '/games/semantic-sort?mode=odd-word'),
      ('028', '/games/word-connections', '/games/word-connections'),
      ('110', '/games/anagrams', '/games/anagrams?mode=linked-grid'),
      ('134', '/games/anagrams', '/games/anagrams?mode=honeycomb'),
    ]) {
      testWidgets('Words hub opens and plays $id ($language)', (t) async {
        final legacyOddWord = wordPuzzleProgressId(
          'semantic_sort_odd_word',
          language,
        );
        final legacyOddLevel = 'psygames_${legacyOddWord}_level___shared__';
        final legacyOddStars = 'psygames_${legacyOddWord}_stars___shared__';
        SharedPreferences.setMockInitialValues({
          'language': language,
          legacyOddLevel: '8',
          legacyOddStars: '{"1":3}',
        });
        await L.load(language);
        await GameRules.load();
        final state = await SharedState.open();
        final navKey = GlobalKey<NavigatorState>();
        await t.pumpWidget(
          MaterialApp(
            navigatorKey: navKey,
            debugShowCheckedModeBanner: false,
            theme: appShellTheme(state, templateOverride: UiTemplate.aurora),
            builder: (context, child) => AppStatusBarStyle(
              child: ArcadeAnnouncerHost(state: state, child: child!),
            ),
            home: const Scaffold(),
          ),
        );
        final nav = navKey.currentState!;
        final selection = nav.push<HubCardTap>(
          MaterialPageRoute(
            builder: (_) => HybridApp.native['/games/words-hub']!(state),
          ),
        );
        await t.pumpAndSettle();
        if (group != route) {
          await tap(t, 'hub-card-$group');
          await tap(t, 'hub-mode-$route');
          await capture('650-rules-$language-$id-entry');
          await tap(t, 'hub-mode-play');
        } else {
          final card = find.byKey(ValueKey('hub-card-$group'));
          await t.ensureVisible(card);
          await t.pumpAndSettle();
          expect(card.hitTestable(), findsOneWidget);
          await capture('650-rules-$language-$id-entry');
          await tap(t, 'hub-card-$group');
        }
        final chosen = (await selection)!;
        expect(chosen.route, route);
        GamePreset.set({
          ...HybridApp.queryOf(chosen.route),
          ...chosen.launchParams,
          'hubModePicked': '1',
        });
        GameRules.currentRoute = route;
        addTearDown(() {
          GamePreset.clear();
          GameRules.currentRoute = null;
        });
        LevelLadder.newScreen();
        nav.push(
          MaterialPageRoute(
            builder: (_) => RestartScope(
              builder: (_) => AuroraGameScope(
                route: route,
                child: HybridApp.native[route]!(state),
              ),
            ),
          ),
        );
        await t.pumpAndSettle();
        if (find.byKey(const Key('game-rules-close')).evaluate().isNotEmpty) {
          await tap(t, 'game-rules-close');
        }
        if (find.byKey(const Key('game-start')).evaluate().isNotEmpty) {
          await tap(t, 'game-start');
        }
        expect(find.byKey(const Key('game-header-aurora')), findsOneWidget);
        expect(
          find.byKey(const Key('game-pause')).hitTestable(),
          findsOneWidget,
        );
        String gameId;
        switch (id) {
          case '052':
            final puzzle =
                (russian ? russianWordLinkPuzzles : wordLinkPuzzles).first;
            final choices = puzzle.words.skip(puzzle.clueCount);
            await capture('650-rules-$language-$id-game');
            for (final word in choices) {
              await tap(t, 'links-word-$word');
            }
            await tap(t, 'links-check');
            gameId = 'anagrams_links';
          case '039':
            final board =
                (russian ? russianOddWordBoards : oddWordBoards).first;
            gameId = 'semantic_sort_odd_word_visual';
            final progressKey =
                'psygames_${wordPuzzleProgressId(gameId, language)}_level___shared__';
            final before = state.get(progressKey);
            await tap(
              t,
              'odd-word-${board.words.firstWhere(hasHorizontalGlyphSymmetry)}',
            );
            expect(find.text(L.t('oddWordRetry')), findsOneWidget);
            expect(state.get(progressKey), before);
            await capture('650-rules-$language-$id-game');
            await tap(t, 'odd-word-${board.words.singleWhere(board.accepts)}');
          case '028':
            final puzzle =
                (russian
                        ? russianWordConnectionsPuzzles
                        : wordConnectionsPuzzles)
                    .first;
            await capture('650-rules-$language-$id-game');
            for (var i = 1; i <= puzzle.alphabet.length; i++) {
              if (puzzle.clues.containsKey(i)) continue;
              await tap(t, 'connections-code-$i');
              await t.tap(find.text('$i · ${puzzle.alphabet[i - 1]}').last);
              await t.pumpAndSettle();
            }
            await tap(t, 'connections-check');
            gameId = 'word_connections';
          default:
            final mode = id == '110'
                ? LetterGridMode.linked
                : LetterGridMode.honeycomb;
            final puzzle =
                (mode == LetterGridMode.linked
                        ? (russian ? russianLinkedBoards : linkedBoards)
                        : (russian ? russianHoneycombBoards : honeycombBoards))
                    .first;
            final placement = solutions(
              puzzle,
              mode,
              0,
              puzzle.givens,
              puzzle.words,
            ).single;
            await capture('650-rules-$language-$id-game');
            for (final entry in placement.entries) {
              final cell = entry.key;
              if (puzzle.givens.containsKey(cell)) continue;
              await tap(t, 'letter-grid-${cell.x}-${cell.y}');
              final tile = find.widgetWithText(ActionChip, entry.value);
              await t.ensureVisible(tile);
              await t.tap(tile);
              await t.pumpAndSettle();
            }
            await tap(t, 'letter-grid-check');
            gameId = mode == LetterGridMode.linked
                ? 'anagrams_linked_grid'
                : 'anagrams_honeycomb';
        }
        final progressId = wordPuzzleProgressId(gameId, language);
        expect(state.get('psygames_${progressId}_level___shared__'), '2');
        expect(
          state.get('psygames_${progressId}_stars___shared__'),
          contains(id == '039' ? '"1":2' : '"1":3'),
        );
        final other = wordPuzzleProgressId(gameId, russian ? 'en' : 'ru');
        expect(state.get('psygames_${other}_level___shared__'), isNull);
        if (id == '039') {
          expect(state.get(legacyOddLevel), '8');
          expect(state.get(legacyOddStars), '{"1":3}');
        }
        await capture('650-rules-$language-$id-win');
      });
    }
  }
}
