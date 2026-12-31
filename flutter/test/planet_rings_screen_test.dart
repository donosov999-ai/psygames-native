import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/pentomino/model.dart';
import 'package:psygames_flutter/games/pentomino/neptune_course.dart';
import 'package:psygames_flutter/games/pentomino/planet_rings_screen.dart';
import 'package:psygames_flutter/games/pentomino/planet_rings_view.dart';
import 'package:psygames_flutter/games/pentomino/venus_course.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() => L.load('ru'));
  for (final mode in PlanetMode.values) {
    testWidgets(
      '${mode.slug} restores ring positions and credits one solved board',
      (tester) async {
        tester.view.physicalSize = const Size(312, 730);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({});
        final state = await SharedState.open();
        final store = SharedLevelStore(state);
        final draft = ResumeStore(state, mode.gameId, 1);
        final solution = mode == PlanetMode.neptune
            ? neptuneCourse.first.solution
            : venusCourse.first.solution;
        expect(HybridApp.routeOf('${mode.route}&auto=1'), mode.route);

        Future<void> start() async {
          await tester.pumpWidget(
            MaterialApp(home: HybridApp.native[mode.route]!(state)),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('sorting-ranked-start')));
          await tester.pumpAndSettle();
        }

        await start();
        for (final ring in [1, 2]) {
          await tester.tap(
            find.text(L.t(ring == 1 ? 'wwPlanetMiddle' : 'wwPlanetOuter')),
          );
          await tester.pumpAndSettle();
          for (var i = 0; i < solution.offsets[ring]; i++) {
            await tester.tap(find.byKey(const Key('planet-turn-right')));
            await tester.pumpAndSettle();
          }
        }
        expect(
          draft.peek()?['board'],
          hasLength(solution.offsets[1] + solution.offsets[2]),
        );
        expect(await store.readStars(mode.gameId), isEmpty);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await start();
        expect(
          tester
              .widget<PlanetRingsField>(find.byType(PlanetRingsField))
              .rings
              .offsets,
          solution.offsets,
        );

        Future<void> select(Cell local) async {
          final finder = find.byKey(const Key('planet-rings-field'));
          final size = tester.getSize(finder);
          final center = tester.getCenter(finder);
          final aligned = solution.aligned(local);
          final heading =
              -pi / 2 + (aligned.x + .5) * 2 * pi / solution.sectors;
          final radius =
              size.shortestSide * .48 * (.19 + (aligned.y + .5) * .27);
          await tester.tapAt(center + Offset.fromDirection(heading, radius));
          await tester.pumpAndSettle();
        }

        if (mode == PlanetMode.neptune) {
          for (final cell in neptuneCourse.first.shaded) {
            await select(cell);
          }
        } else {
          for (final region in venusCourse.first.regions) {
            final selected = <Cell>[];
            final remaining = region.toSet();
            while (remaining.isNotEmpty) {
              final cell = remaining.firstWhere(
                (cell) =>
                    selected.isEmpty ||
                    selected.any((other) => solution.touches(cell, other)),
              );
              await select(cell);
              selected.add(cell);
              remaining.remove(cell);
            }
          }
        }
        expect(await store.readStars(mode.gameId), {1: 3});
        expect(draft.peek(), isNull);
      },
    );
  }
}
