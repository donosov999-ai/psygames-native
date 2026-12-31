import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/anagrams/letter_grids/hexa_bank.dart';
import 'package:psygames_flutter/games/anagrams/letter_grids/model.dart';
import 'package:psygames_flutter/games/word_crossword/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/support/diogen_words_answers.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  for (final brightness in Brightness.values) {
    for (final (id, mode) in [
      ('075', WordCrosswordMode.diagramless),
      ('243', WordCrosswordMode.scrabble),
      ('133', null),
    ]) {
      testWidgets('WW-$id ${brightness.name} hub, board and win', (t) async {
        final locale = brightness == Brightness.light ? 'ru' : 'en';
        SharedPreferences.setMockInitialValues({'language': locale});
        await L.load(locale);
        final state = await SharedState.open();
        final nav = GlobalKey<NavigatorState>();
        GamePreset.clear();
        await t.pumpWidget(
          MaterialApp(
            navigatorKey: nav,
            debugShowCheckedModeBanner: false,
            theme: appShellTheme(
              state,
              brightness: brightness,
              templateOverride: UiTemplate.aurora,
            ),
            home: const Scaffold(),
          ),
        );

        Future<void> capture(String phase) async {
          if (!Platform.isIOS) return;
          final name = 'ww$id-${brightness.name}-$phase';
          final screenshot = await binding.takeScreenshot(name);
          await File('${Directory.systemTemp.path}/$name.png')
              .writeAsBytes(screenshot, flush: true);
        }

        Future<void> tap(String key) async {
          final target = find.byKey(ValueKey(key));
          await Scrollable.ensureVisible(t.element(target), alignment: .45);
          await t.pumpAndSettle();
          if (target.hitTestable().evaluate().isEmpty &&
              key.startsWith('hub-')) {
            final viewport = MediaQuery.sizeOf(
              t.element(find.byType(Scaffold).last),
            );
            for (
              var i = 0;
              i < 6 && target.hitTestable().evaluate().isEmpty;
              i++
            ) {
              final up = t.getCenter(target).dy > viewport.height / 2;
              await t.dragFrom(
                Offset(viewport.width / 2, viewport.height / 2),
                Offset(0, up ? -300 : 300),
              );
              await t.pumpAndSettle();
            }
          }
          expect(target.hitTestable(), findsOneWidget);
          await t.tap(target);
          await t.pumpAndSettle();
        }

        final selection = nav.currentState!.push<HubCardTap>(
          MaterialPageRoute(
            builder: (_) => HybridApp.native['/games/words-hub']!(state),
          ),
        );
        await t.pumpAndSettle();
        final hubRoute = mode == null
            ? '/games/anagrams'
            : WordCrosswordMode.diagramless.route;
        final route = mode?.route ?? hexaWordsRoute;
        await tap('hub-card-$hubRoute');
        await tap('hub-mode-$route');
        await capture('picker');
        await tap('hub-mode-play');
        expect((await selection)?.route, route);
        LevelLadder.newScreen();
        nav.currentState!.push<void>(
          MaterialPageRoute(
            builder: (_) => AuroraGameScope(
              route: route,
              child: HybridApp.native[route]!(state),
            ),
          ),
        );
        await t.pumpAndSettle();
        await capture('entry');
        await tap('game-start');
        await capture('game');

        if (mode == null) {
          final board = hexaWordBanks[locale]!.first;
          final answer = solutions(
            board,
            LetterGridMode.hexa,
            0,
            board.givens,
            board.words,
          ).single;
          for (final entry in answer.entries) {
            if (board.givens.containsKey(entry.key)) continue;
            await tap('letter-grid-${entry.key.x}-${entry.key.y}');
            final letter = find.widgetWithText(ActionChip, entry.value);
            await t.ensureVisible(letter);
            await t.tap(letter);
            await t.pumpAndSettle();
          }
        } else {
          final board = mode.bank(locale)!.first;
          var down = false;
          for (final run in board.runs(board.solutions().single)) {
            await tap('word-crossword-word-${run.text}');
            if (run.down != down) {
              await tap('word-crossword-direction');
              down = !down;
            }
            await tap(
              'word-crossword-cell-${run.start.row}-${run.start.column}',
            );
          }
        }
        final gameId =
            mode?.progressId(locale) ??
            (locale == 'ru' ? '${hexaWordsGameId}_ru' : hexaWordsGameId);
        expect(
          state.get(SharedState.levelKey(gameId, state.activeProfile)),
          '2',
        );
        await capture('win');
      });
    }
  }
}
