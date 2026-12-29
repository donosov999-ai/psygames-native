import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/anagrams/letter_grids/model.dart';
import 'package:psygames_flutter/games/anagrams/authored_bank.dart';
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
  registerWordScenarios(
    capture: (name) async {
      if (!Platform.isIOS) return;
      final bytes = await binding.takeScreenshot(name);
      await File('${Directory.systemTemp.path}/$name.png')
          .writeAsBytes(bytes, flush: true);
    },
  );
}

void registerWordScenarios({
  required Future<void> Function(String) capture,
  bool hostMatrix = false,
}) {
  final expanded =
      hostMatrix || const bool.fromEnvironment('PSYGAMES_WORDS_POLISH_STAGES');
  final localized =
      hostMatrix ||
      const bool.fromEnvironment('PSYGAMES_WORDS_LOCALIZED_BANKS');
  const localizedAnagrams = bool.fromEnvironment(
    'PSYGAMES_WORDS_ANAGRAM_CANDIDATES',
  );
  const allModes = bool.fromEnvironment('PSYGAMES_WORDS_ALL_MODES');
  const largeText = bool.fromEnvironment('PSYGAMES_WORDS_LARGE_TEXT');
  final languages = localized
      ? [
          ...L.locales.where(
            (language) => language != 'ru' && language != 'en',
          ),
          ...L.beta.keys,
        ]
      : ['ru', 'en'];
  final capturePrefix = largeText
      ? '671-large'
      : localized
      ? '671-localized'
      : '650-polish';
  for (final level in expanded ? [1, 11, 20] : [1]) {
    for (final language in languages) {
      final russian = language == 'ru';
      for (final (id, group, route) in [
        ('052', '/games/anagrams', links),
        ('039', '/games/semantic-sort', '/games/semantic-sort?mode=odd-word'),
        ('028', '/games/word-connections', '/games/word-connections'),
        ('110', '/games/anagrams', '/games/anagrams?mode=linked-grid'),
        ('134', '/games/anagrams', '/games/anagrams?mode=honeycomb'),
      ]) {
        if (localized && !hostMatrix && !allModes) {
          final selected = localizedAnagrams
              ? id == '052' || id == '134' || id == '110'
              : id == '028' || id == '039';
          if (!selected) continue;
        }
        testWidgets('Words hub opens and plays $id ($language) L$level', (
          t,
        ) async {
          final legacyOddWord = wordPuzzleProgressId(
            'semantic_sort_odd_word',
            russian ? 'ru' : 'en',
          );
          final legacyOddLevel = 'psygames_${legacyOddWord}_level___shared__';
          final legacyOddStars = 'psygames_${legacyOddWord}_stars___shared__';
          final seedId = wordPuzzleProgressId(switch (id) {
            '028' => 'word_connections',
            '039' => 'semantic_sort_odd_word_visual',
            '052' => 'anagrams_links',
            '110' => 'anagrams_linked_grid',
            _ => 'anagrams_honeycomb',
          }, language);
          SharedPreferences.setMockInitialValues({
            'language': language,
            if (level > 1) ...{
              'psygames_${seedId}_level___shared__': '$level',
              'psygames_${seedId}_best___shared__': '$level',
              'psygames_${seedId}_stars___shared__': '{"1":3,"10":2}',
            },
            legacyOddLevel: '8',
            legacyOddStars: '{"1":3}',
          });
          if (hostMatrix) {
            await t.binding.setSurfaceSize(const Size(430, 900));
            addTearDown(() => t.binding.setSurfaceSize(null));
            await t.runAsync(() async {
              await L.load(language);
              await GameRules.load();
            });
          } else {
            await L.load(language);
            await GameRules.load();
          }
          final state = await SharedState.open();
          final navKey = GlobalKey<NavigatorState>();
          await t.pumpWidget(
            MaterialApp(
              navigatorKey: navKey,
              debugShowCheckedModeBanner: false,
              theme: appShellTheme(state, templateOverride: UiTemplate.aurora),
              builder: (context, child) {
                final content = AppStatusBarStyle(
                  child: ArcadeAnnouncerHost(state: state, child: child!),
                );
                if (!largeText) return content;
                return MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(1.4)),
                  child: content,
                );
              },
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
            if (level == 1) await capture('$capturePrefix-$language-$id-entry');
            await tap(t, 'hub-mode-play');
          } else {
            final card = find.byKey(ValueKey('hub-card-$group'));
            await t.ensureVisible(card);
            await t.pumpAndSettle();
            expect(card.hitTestable(), findsOneWidget);
            if (level == 1) await capture('$capturePrefix-$language-$id-entry');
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
          Future<void> openGame() async {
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
            if (hostMatrix) {
              // Bundle reads can complete between frames on the host test binding.
              final loading = find.byType(CircularProgressIndicator);
              await t.pump();
              await t.pump(const Duration(milliseconds: 350));
              for (
                var frame = 0;
                frame < 40 && loading.evaluate().isNotEmpty;
                frame++
              ) {
                await t.runAsync(
                  () => Future<void>.delayed(const Duration(milliseconds: 15)),
                );
                await t.pump(const Duration(milliseconds: 50));
              }
            }
            await t.pumpAndSettle();
            if (find
                .byKey(const Key('game-rules-close'))
                .evaluate()
                .isNotEmpty) {
              await tap(t, 'game-rules-close');
            }
            if (find.byKey(const Key('game-start')).evaluate().isNotEmpty) {
              await tap(t, 'game-start');
            }
          }

          Future<void> reopenGame() async {
            if (!hostMatrix) return;
            nav.pop();
            await t.pumpAndSettle();
            await openGame();
          }

          await openGame();
          expect(find.byKey(const Key('game-header-aurora')), findsOneWidget);
          expect(
            find.byKey(const Key('game-pause')).hitTestable(),
            findsOneWidget,
          );
          String gameId;
          switch (id) {
            case '052':
              final puzzle = (await AuthoredAnagramBank.load(language))
                  .links[level - 1];
              final choices = puzzle.words.skip(puzzle.clueCount).toList();
              if (level == 1) {
                await capture('$capturePrefix-$language-$id-game');
              }
              for (final (i, word) in choices.indexed) {
                if (i == choices.length - 1) await reopenGame();
                await tap(t, 'links-word-$word');
              }
              expect(find.byKey(const Key('links-check')), findsNothing);
              gameId = 'anagrams_links';
            case '039':
              final glyphs = await loadOddWordGlyphs();
              final board = (await loadOddWordBoards(
                language,
                glyphs,
              ))[level - 1];
              gameId = 'semantic_sort_odd_word_visual';
              final progressKey =
                  'psygames_${wordPuzzleProgressId(gameId, language)}_level___shared__';
              final before = state.get(progressKey);
              await tap(
                t,
                'odd-word-${board.words.firstWhere((word) => board.isSymmetric(word))}',
              );
              expect(find.text(L.t('oddWordRetry')), findsOneWidget);
              expect(state.get(progressKey), before);
              if (level == 1) {
                await capture('$capturePrefix-$language-$id-game');
              }
              await reopenGame();
              expect(find.text(L.t('oddWordRetry')), findsOneWidget);
              await tap(
                t,
                'odd-word-${board.words.singleWhere(board.accepts)}',
              );
            case '028':
              final puzzle = (await loadWordConnections(language))[level - 1];
              if (level == 1) {
                await capture('$capturePrefix-$language-$id-game');
              }
              final codes = [
                for (var i = 1; i <= puzzle.symbols.length; i++)
                  if (!puzzle.clues.containsKey(i)) i,
              ];
              for (final i in codes) {
                if (i == codes.last) await reopenGame();
                await tap(t, 'connections-code-$i');
                final option = find.text('$i · ${puzzle.symbols[i - 1]}');
                if (option.evaluate().isEmpty) {
                  await t.scrollUntilVisible(
                    option,
                    120,
                    scrollable: find.byType(Scrollable).last,
                    maxScrolls: 12,
                  );
                }
                await t.ensureVisible(option.last);
                await t.tap(option.last);
                await t.pumpAndSettle();
              }
              expect(find.byKey(const Key('connections-check')), findsNothing);
              gameId = 'word_connections';
            default:
              final mode = id == '110'
                  ? LetterGridMode.linked
                  : LetterGridMode.honeycomb;
              final bank = await AuthoredAnagramBank.load(language);
              final puzzle = (mode == LetterGridMode.linked
                  ? bank.linked
                  : bank.honeycomb)[level - 1];
              final placement = solutions(
                puzzle,
                mode,
                0,
                puzzle.givens,
                puzzle.words,
              ).single;
              if (level == 1) {
                await capture('$capturePrefix-$language-$id-game');
              }
              final moves = placement.entries
                  .where((entry) => !puzzle.givens.containsKey(entry.key))
                  .toList();
              for (final (i, entry) in moves.indexed) {
                if (i == moves.length - 1) await reopenGame();
                final cell = entry.key;
                await tap(t, 'letter-grid-${cell.x}-${cell.y}');
                final tile = find.widgetWithText(ActionChip, entry.value);
                await t.ensureVisible(tile);
                await t.tap(tile);
                await t.pumpAndSettle();
              }
              expect(find.byKey(const Key('letter-grid-check')), findsNothing);
              gameId = mode == LetterGridMode.linked
                  ? 'anagrams_linked_grid'
                  : 'anagrams_honeycomb';
          }
          final progressId = wordPuzzleProgressId(gameId, language);
          expect(
            state.get('psygames_${progressId}_level___shared__'),
            level == 20 ? '20' : '${level + 1}',
          );
          expect(
            state.get('psygames_${progressId}_stars___shared__'),
            contains(id == '039' ? '"$level":2' : '"$level":3'),
          );
          final other = wordPuzzleProgressId(gameId, russian ? 'en' : 'ru');
          expect(state.get('psygames_${other}_level___shared__'), isNull);
          if (id == '039') {
            expect(state.get(legacyOddLevel), '8');
            expect(state.get(legacyOddStars), '{"1":3}');
          }
          if (level == 1) await capture('$capturePrefix-$language-$id-win');
          if (hostMatrix) {
            await tap(t, 'level-result-next');
            expect(
              find.byKey(const Key('game-header-aurora')),
              level == 20 ? findsNothing : findsOneWidget,
            );
          }
        });
      }
    }
  }
}
