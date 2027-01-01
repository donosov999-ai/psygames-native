import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/search_hub/screen.dart';
import 'package:psygames_flutter/games/sorting_hub/screen.dart';
import 'package:psygames_flutter/games/spatial_hub/screen.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/sudoku_hub.dart';

Finder key(String value) => find.byKey(ValueKey(value));

void main() {
  const groups = <List<String>>[
    [
      '/games/goods-sort',
      '/games/goods-sort-daily',
      '/games/goods-sort-workshop',
    ],
    [
      '/games/dots-connect',
      '/games/dots-connect?mode=block-fill',
      '/games/dots-connect?mode=multi-fill',
    ],
    [
      '/games/submarines',
      '/games/submarines?duel=bot',
      '/games/submarines?duel=friend',
    ],
  ];

  for (final (index, routes) in groups.indexed) {
    testWidgets(
      '${routes.first}: every mode previews a passive board above the list',
      (t) async {
        await L.load('ru');
        t.view.physicalSize = const Size(312, 700);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        SharedPreferences.setMockInitialValues({});
        final state = await SharedState.open();
        final hub = switch (index) {
          0 => SortingHubScreen(state: state),
          1 => SpatialHubScreen(state: state),
          _ => SearchHubScreen(state: state),
        };

        Future<void> waitFor(Finder finder) async {
          for (var i = 0; i < 75 && finder.evaluate().isEmpty; i++) {
            await t.pump(const Duration(milliseconds: 35));
            await t.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 10)),
            );
          }
          expect(finder, findsOneWidget);
        }

        Future<void> tap(Finder finder) async {
          if (finder.evaluate().isEmpty) {
            await t.scrollUntilVisible(
              finder,
              100,
              scrollable: find.byType(Scrollable).first,
            );
          }
          await Scrollable.ensureVisible(t.element(finder), alignment: .5);
          await t.pumpAndSettle();
          expect(finder.hitTestable(), findsOneWidget);
          await t.tap(finder);
          await t.pumpAndSettle();
        }

        await t.pumpWidget(MaterialApp(home: hub));
        await waitFor(key('hub-search'));
        await tap(hubCard(routes.first));
        // «Соедини точки» лежит в «Линиях и петлях»: до режима ещё раздел внутри семьи.
        if (index == 1) {
          await showHubMode(t, routes.first);
          await tap(key('hub-mode-${routes.first}'));
          t
              .state<ScrollableState>(
                find
                    .descendant(
                      of: key('hub-family-setup-scroll'),
                      matching: find.byType(Scrollable),
                    )
                    .first,
              )
              .position
              .jumpTo(0);
          await t.pumpAndSettle();
        }
        final first = routes.first;
        await waitFor(key('hub-mode-field-$first'));
        final snapshot = state.snapshot();
        for (final route in routes) {
          final row = key('hub-mode-$route');
          if (route != first) await tap(row);
          final board = key('hub-mode-field-$route');
          final family = key('hub-family-setup-scroll');
          if (family.evaluate().isNotEmpty) {
            t
                .state<ScrollableState>(
                  find
                      .descendant(of: family, matching: find.byType(Scrollable))
                      .first,
                )
                .position
                .jumpTo(0);
            await t.pump();
          }
          await waitFor(board);
          final viewport = key('hub-mode-preview');
          final scroll = find
              .ancestor(of: viewport, matching: find.byType(Scrollable))
              .first;
          t.state<ScrollableState>(scroll).position.jumpTo(0);
          await t.pumpAndSettle();
          expect(viewport.hitTestable(), findsOneWidget);
          expect(
            t.getBottomLeft(viewport).dy,
            lessThan(t.getTopLeft(key('hub-mode-$first')).dy),
          );
          expect(
            find.ancestor(of: board, matching: find.byType(IgnorePointer)),
            findsWidgets,
          );
          final shell = find.byType(GameShell);
          expect(shell, findsOneWidget);
          expect(
            t.widget<GameShell>(shell).startAction?.key,
            const Key('hub-mode-play'),
          );
          expect(find.byKey(const Key('hub-mode-home-start')), findsNothing);
          expect(state.snapshot(), snapshot);
          expect(t.takeException(), isNull);
        }
      },
    );
  }
}
