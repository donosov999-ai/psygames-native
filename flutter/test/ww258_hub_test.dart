import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/letter_grids/hexa_bank.dart';
import 'package:psygames_flutter/games/letter_walk/screen.dart';
import 'package:psygames_flutter/games/word_search/screen.dart';
import 'package:psygames_flutter/games/word_crossword/screen.dart';
import 'package:psygames_flutter/games/word_fill/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/sudoku_hub.dart';

void main() {
  for (final (family, variants) in [
    (
      restoreWordSearchRoute,
      [for (final mode in WordSearchMode.values) mode.route],
    ),
    (
      LetterWalkMode.boggle.route,
      [for (final mode in LetterWalkMode.values) mode.route],
    ),
    (
      WordCrosswordMode.diagramless.route,
      [
        for (final mode in WordCrosswordMode.values) mode.route,
        WordFillMode.jumping.route,
        WordFillMode.doubleCrossword.route,
        WordFillMode.scrabbleSnakes.route,
      ],
    ),
  ]) {
    for (final locale in ['ru', 'en', 'de']) {
      testWidgets('hub exposes $family only with a bank for $locale', (
        tester,
      ) async {
        SharedPreferences.setMockInitialValues({'language': locale});
        await tester.runAsync(() => L.load(locale));
        final state = await SharedState.open();
        final navigator = GlobalKey<NavigatorState>();
        await tester.binding.setSurfaceSize(const Size(402, 874));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          MaterialApp(
            navigatorKey: navigator,
            theme: appShellTheme(state, templateOverride: UiTemplate.aurora),
            home: const Scaffold(),
          ),
        );
        final selected = navigator.currentState!.push<HubCardTap>(
          MaterialPageRoute(
            builder: (_) => HybridApp.native['/games/words-hub']!(state),
          ),
        );
        await tester.pumpAndSettle();
        final card = hubCard(family);
        if (locale == 'de') {
          // Игры без банка нет ни карточкой, ни строкой: своей семьи у неё теперь нет.
          expect(find.byKey(ValueKey('hub-card-$family')), findsNothing);
          for (final route in variants) {
            expect(find.byKey(ValueKey('hub-card-$route')), findsNothing);
          }
          navigator.currentState!.pop();
          await tester.pumpAndSettle();
          expect(await selected, isNull);
        } else {
          expect(card, findsOneWidget);
          await tester.ensureVisible(card);
          await tester.pumpAndSettle();
          await tester.tap(card);
          await tester.pumpAndSettle();
          for (final route in variants) {
            expect(find.byKey(ValueKey('hub-mode-$route')), findsOneWidget);
            expect(HybridApp.native[route], isNotNull);
          }
          final route = locale == 'ru' ? variants.first : variants.last;
          final option = find.byKey(ValueKey('hub-mode-$route'));
          await Scrollable.ensureVisible(tester.element(option), alignment: .5);
          await tester.pumpAndSettle();
          expect(option.hitTestable(), findsOneWidget);
          await tester.tap(option);
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('hub-mode-play')));
          await tester.pumpAndSettle();
          expect((await selected)?.route, route);
        }
      });
    }
  }

  for (final locale in ['ru', 'en', 'de']) {
    testWidgets('anagrams hub selects WW-133 only for $locale with a bank', (
      t,
    ) async {
      SharedPreferences.setMockInitialValues({'language': locale});
      await t.runAsync(() => L.load(locale));
      final state = await SharedState.open();
      final nav = GlobalKey<NavigatorState>();
      await t.binding.setSurfaceSize(const Size(402, 874));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(
        MaterialApp(
          navigatorKey: nav,
          theme: appShellTheme(state, templateOverride: UiTemplate.aurora),
          home: const Scaffold(),
        ),
      );
      final choice = nav.currentState!.push<HubCardTap>(
        MaterialPageRoute(
          builder: (_) => HybridApp.native['/games/words-hub']!(state),
        ),
      );
      await t.pumpAndSettle();

      Future<void> tap(Finder target) async {
        await Scrollable.ensureVisible(t.element(target), alignment: .45);
        await t.pumpAndSettle();
        for (var i = 0; i < 6 && target.hitTestable().evaluate().isEmpty; i++) {
          final up = t.getCenter(target).dy > 437;
          await t.dragFrom(const Offset(201, 437), Offset(0, up ? -300 : 300));
          await t.pumpAndSettle();
        }
        expect(target.hitTestable(), findsOneWidget);
        await t.tap(target);
        await t.pumpAndSettle();
      }

      await tap(find.byKey(const ValueKey('hub-card-/games/anagrams')));
      final option = find.byKey(const ValueKey('hub-mode-$hexaWordsRoute'));
      if (locale == 'de') {
        expect(option, findsNothing);
        expect(
          find.byKey(const ValueKey('hub-mode-/games/anagrams?mode=honeycomb')),
          findsOneWidget,
        );
        nav.currentState!.pop();
        await t.pumpAndSettle();
        nav.currentState!.pop();
        await t.pumpAndSettle();
        expect(await choice, isNull);
        return;
      }
      await tap(option);
      await t.scrollUntilVisible(
        find.byKey(const ValueKey('hub-family-trail-$hexaWordsRoute')),
        -200,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('hub-family-setup-scroll')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await t.tap(find.byKey(const Key('hub-mode-play')));
      await t.pumpAndSettle();
      expect((await choice)?.route, hexaWordsRoute);
    });
  }
}
