import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/memory_matrix/screen.dart';
import 'package:psygames_flutter/games/schulte/trail_table.dart';
import 'package:psygames_flutter/games/targets/screen.dart';
import 'package:psygames_flutter/shell/authored_hub_trail.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/trail_grid_morph_preview.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/game_clock_fake.dart';

Finder block(int index) => find.byKey(Key('corsi-block-$index'));

Future<void> frameUntil(WidgetTester tester, bool Function() ready) async {
  for (var i = 0; i < 240 && !ready(); i++) {
    await tester.pump(const Duration(milliseconds: 32));
  }
  expect(ready(), isTrue);
}

void main() {
  testWidgets('actual boards and wins carry one field across all five games', (
    tester,
  ) async {
    useFakeGameClock(tester);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    await L.load('ru');

    await tester.pumpWidget(TrailGridMorphPreview(state: state));
    final start = find.byKey(const Key('authored-trail-start')).hitTestable();
    await frameUntil(tester, () => start.evaluate().isNotEmpty);
    await tester.tap(start);
    await frameUntil(tester, () => block(0).evaluate().isNotEmpty);

    final morph = find.byKey(const Key('trail-board-morph'));
    for (var round = 0; round < 12 && morph.evaluate().isEmpty; round++) {
      final sequence = <int>[];
      int? previous;
      for (var tick = 0; tick < 200; tick++) {
        if (morph.evaluate().isNotEmpty || block(0).evaluate().isEmpty) break;
        if (tester.widget<InkWell>(block(0)).onTap != null) break;
        int? lit;
        for (var i = 0; i < 9; i++) {
          final material = tester.widget<Material>(
            find.ancestor(of: block(i), matching: find.byType(Material)).first,
          );
          if (material.color ==
              Theme.of(tester.element(block(i))).colorScheme.primary) {
            lit = i;
            break;
          }
        }
        if (lit != null && lit != previous) sequence.add(lit);
        previous = lit;
        await tester.pump(const Duration(milliseconds: 32));
      }
      if (morph.evaluate().isNotEmpty || block(0).evaluate().isEmpty) break;
      expect(sequence, isNotEmpty, reason: 'Corsi round $round');
      for (final cell in sequence) {
        await tester.tap(block(cell));
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 30));
      if (morph.evaluate().isEmpty &&
          block(0).evaluate().isNotEmpty &&
          tester.widget<InkWell>(block(0)).onTap != null) {
        // Wait for the next round to enter its presentation phase.
        await frameUntil(
          tester,
          () =>
              morph.evaluate().isNotEmpty ||
              block(0).evaluate().isEmpty ||
              tester.widget<InkWell>(block(0)).onTap == null,
        );
      }
    }
    Future<void> handoff(Finder nextBoard) async {
      await frameUntil(tester, () => morph.evaluate().isNotEmpty);
      final gameTime = gameNow();
      expect(isGameHeld(), isTrue);
      await frameUntil(tester, () => nextBoard.evaluate().isNotEmpty);
      expect(
        morph,
        findsOneWidget,
        reason: 'the new field exists under the morph',
      );
      expect(
        gameNow(),
        gameTime,
        reason: 'the next game does not run under the handoff',
      );
      await frameUntil(tester, () => morph.evaluate().isEmpty);
      expect(isGameHeld(), isFalse);
    }

    Finder matrix(int index) => find.byKey(Key('mm-cell-$index'));
    await handoff(matrix(0));
    final pairs = find.byKey(const Key('карта0'));
    for (var round = 0; round < 12 && morph.evaluate().isEmpty; round++) {
      List<int> lit() => [
        for (final cell in tester.widgetList<MatrixCellView>(
          find.byType(MatrixCellView),
        ))
          if (cell.keyPrefix == 'mm-cell-' && cell.state.name == 'lit')
            cell.index,
      ];
      bool matrixAcceptsInput() => find
          .byType(MatrixGridView)
          .evaluate()
          .any((element) => (element.widget as MatrixGridView).onTap != null);
      await frameUntil(
        tester,
        () => morph.evaluate().isNotEmpty || lit().isNotEmpty,
      );
      if (morph.evaluate().isNotEmpty) break;
      final pattern = lit();
      await frameUntil(tester, matrixAcceptsInput);
      for (final index in pattern) {
        await tester.tap(matrix(index));
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 32));
    }
    await handoff(pairs);

    Finder face(int index) => find.byKey(Key('лицо$index'));
    Finder card(int index) => find.byKey(Key('карта$index'));
    final groups = <String, List<int>>{};
    for (var i = 0; i < 9; i++) {
      final image = tester.widget<Image>(
        find.descendant(of: face(i), matching: find.byType(Image)),
      );
      (groups[(image.image as AssetImage).assetName] ??= []).add(i);
    }
    expect(groups.values.map((group) => group.length), everyElement(3));
    await frameUntil(tester, () => face(0).evaluate().isEmpty);
    for (final group in groups.values) {
      for (final index in group) {
        await tester.tap(card(index));
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 400));
    }
    final schulteCell = find.byKey(const Key('клетка0'));
    await handoff(schulteCell);

    final table = SchulteTrailTable.byId['schulte/intro-3']!.deal();
    for (var n = 1; n <= 9; n++) {
      final index = table.items.indexOf(n);
      await tester.tap(find.byKey(Key('клетка$index')));
      await tester.pump();
    }
    final targets = find.byKey(const Key('targets-grid-4'));
    await handoff(targets);

    Map<String, int> stars() => AuthoredTrailProgress.read(
      state,
      state.activeProfile,
      'trail_grid_morph_pilot',
    );
    final verdict = find.byKey(const Key('targets-verdict'));
    final grid = find.byType(TargetsGrid);
    TargetsGrid? previousRound;
    Object? previousStimulus;
    for (var attempt = 0; attempt < 10; attempt++) {
      await frameUntil(tester, () {
        if (grid.evaluate().isEmpty) return false;
        previousRound = tester.widget<TargetsGrid>(grid);
        return !identical(previousRound!.round, previousStimulus);
      });
      final round = previousRound!.round;
      previousStimulus = round;
      if (round.isTarget) {
        await tester.tap(find.byKey(const Key('targets-press')));
        await tester.pump();
      }
    }
    await frameUntil(tester, () => verdict.evaluate().isNotEmpty);
    await frameUntil(tester, () => stars().length == 5);
    expect(stars()['targets/field/16'], 3);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
