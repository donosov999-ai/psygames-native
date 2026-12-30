import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/common_letters/model.dart';
import 'package:psygames_flutter/games/common_letters/screen.dart';
import 'package:psygames_flutter/games/word_search/restore_word_search.dart';
import 'package:psygames_flutter/games/word_search/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  for (final brightness in Brightness.values) {
    for (final restore in [true, false]) {
      final id = restore ? '295' : '064';
      testWidgets('WW-$id ${brightness.name} start, error and win', (
        tester,
      ) async {
        SharedPreferences.setMockInitialValues({'language': 'ru'});
        await L.load('ru');
        final state = await SharedState.open();
        LevelLadder.newScreen();
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: appShellTheme(
              state,
              brightness: brightness,
              templateOverride: UiTemplate.aurora,
            ),
            home: AuroraGameScope(
              route: restore ? restoreWordSearchRoute : commonLettersRoute,
              child: restore
                  ? WordSearchScreen(state: state, mode: WordSearchMode.restore)
                  : CommonLettersScreen(state: state),
            ),
          ),
        );
        await tester.pumpAndSettle();

        Future<void> capture(String phase) async {
          if (!Platform.isIOS) return;
          final name = 'ww$id-${brightness.name}-$phase';
          final bytes = await binding.takeScreenshot(name);
          await File('${Directory.systemTemp.path}/$name.png')
              .writeAsBytes(bytes, flush: true);
        }

        Future<void> tap(String key) async {
          final tile = find.byKey(ValueKey(key));
          await tester.ensureVisible(tile);
          await tester.tap(tile);
          await tester.pumpAndSettle();
        }

        await capture('entry');
        await tap('game-start');
        await capture('game');
        if (restore) {
          await tap('restore-word-cell-0');
          await tap('restore-word-cell-1');
          expect(find.byKey(const Key('restore-word-error')), findsOneWidget);
          await capture('error');
          final board = restoreWordSearchBanks['ru']!.first;
          final solution = board.solutions().single;
          for (final entry in solution.entries) {
            await tap('restore-word-cell-${entry.key}');
            await tap('word-search-letter-${entry.value}');
          }
          for (final word in board.words) {
            final cells = board.pathsWith(word, solution).single;
            await tap('restore-word-cell-${cells.first}');
            await tap('restore-word-cell-${cells.last}');
          }
        } else {
          final board = commonLettersBanks['ru']!.first;
          final solution = board.solutions().single;
          Future<void> place(int node, String word) async {
            await tap('common-letters-node-$node');
            await tap('common-letters-word-$word');
          }

          await place(0, solution[1]!);
          await place(1, solution[0]!);
          await place(2, solution[2]!);
          expect(find.byKey(const Key('level-result-next')), findsNothing);
          await capture('error');
          await place(0, solution[0]!);
          await place(1, solution[1]!);
        }
        final key = SharedState.levelKey(
          restore
              ? WordSearchMode.restore.progressId('ru')
              : 'common_letters_ru',
          state.activeProfile,
        );
        expect(state.get(key), '2');
        await capture('win');
      });
    }
  }
}
