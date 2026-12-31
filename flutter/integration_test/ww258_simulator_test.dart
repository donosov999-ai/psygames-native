import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/word_search/screen.dart';
import 'package:psygames_flutter/games/word_search/skip_word_search.dart';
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
    testWidgets('WW-258 ${brightness.name} entry and play', (tester) async {
      SharedPreferences.setMockInitialValues({'language': 'ru'});
      await L.load('ru');
      final state = await SharedState.open();
      LevelLadder.newScreen();
      await tester.pumpWidget(
        MaterialApp(
          theme: appShellTheme(
            state,
            brightness: brightness,
            templateOverride: UiTemplate.aurora,
          ),
          home: AuroraGameScope(
            route: skipWordSearchRoute,
            child: WordSearchScreen(state: state, mode: WordSearchMode.skip),
          ),
        ),
      );
      await tester.pumpAndSettle();

      Future<void> capture(String phase) async {
        final name = 'ww258-${brightness.name}-$phase';
        final bytes = await binding.takeScreenshot(name);
        await File('${Directory.systemTemp.path}/$name.png')
            .writeAsBytes(bytes, flush: true);
      }

      await capture('entry');
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pumpAndSettle();
      await capture('game');

      Future<void> tap(int cell) async {
        await tester.tap(find.byKey(ValueKey('skip-word-cell-$cell')));
        await tester.pumpAndSettle();
      }

      await tap(0);
      await tap(1);
      expect(find.byKey(const Key('skip-word-error')), findsOneWidget);
      await capture('error');
      final board = skipWordSearchBanks['ru']!.first;
      for (final word in board.words) {
        final path = board.solutions(word).single;
        await tap(path.first);
        await tap(path.last);
      }
      expect(find.byKey(const Key('level-result-next')), findsOneWidget);
      await capture('win');
    });
  }
}
