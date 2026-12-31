import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/letter_grids/hexa_bank.dart';
import 'package:psygames_flutter/games/anagrams/letter_grids/model.dart';

import 'package:psygames_flutter/games/anagrams/hub_group.dart';
import 'package:psygames_flutter/games/anagrams/letter_grids/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/diogen_words_answers.dart';

void main() {
  test(
    'WW-133 is a separate native mode with a map only for matching banks',
    () {
      for (final language in ['ru', 'en']) {
        final family = anagramHubGroup('profile', language: language);
        expect(family.routes, contains(hexaWordsRoute));
        expect(family.setupLevelLimits[hexaWordsRoute], 5);
        expect(family.routes, contains('/games/anagrams?mode=honeycomb'));
        expect(
          anagramHubGroup(
            'profile',
            language: language,
            includeHexa: false,
          ).routes,
          isNot(contains(hexaWordsRoute)),
        );
      }
      expect(
        anagramHubGroup('profile', language: 'de').routes,
        isNot(contains(hexaWordsRoute)),
      );
    },
  );

  for (final bank in hexaWordBanks.entries) {
    test('${bank.key} WW-133 has a unique filling with both directions', () {
      for (final board in bank.value) {
        final answer = solutions(
          board,
          LetterGridMode.hexa,
          0,
          board.givens,
          board.words,
        ).single;
        expect(board.accepts(answer, LetterGridMode.hexa), isTrue);
        expect(board.accepts(answer, LetterGridMode.honeycomb), isFalse);
      }
    });

    testWidgets('${bank.key} WW-133 credits a reversed ring on its own map', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({'language': bank.key});
      await L.load(bank.key);
      final state = await SharedState.open();
      GamePreset.clear();
      await tester.binding.setSurfaceSize(const Size(402, 874));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: LetterGridScreen(state: state, mode: LetterGridMode.hexa),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(L.t('hexaWordsTitle')), findsOneWidget);
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pumpAndSettle();
      final board = bank.value.first;
      final solution = solutions(
        board,
        LetterGridMode.hexa,
        0,
        board.givens,
        board.words,
      ).single;
      for (final entry in solution.entries) {
        if (board.givens.containsKey(entry.key)) continue;
        final cell = find.byKey(
          Key('letter-grid-${entry.key.x}-${entry.key.y}'),
        );
        await tester.tap(cell);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ActionChip, entry.value));
        await tester.pumpAndSettle();
      }
      final progressId = bank.key == 'ru'
          ? '${hexaWordsGameId}_ru'
          : hexaWordsGameId;
      expect(state.get('psygames_${progressId}_level___shared__'), '2');
      expect(state.get('psygames_anagrams_honeycomb_level___shared__'), isNull);
    });
  }
}
