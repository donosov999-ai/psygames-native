import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/counter/number_groups.dart';
import 'package:psygames_flutter/games/counter/growth_grid.dart';
import 'package:psygames_flutter/games/counter/number_star.dart';
import 'package:psygames_flutter/games/counter/shooting_gallery.dart';
import 'package:psygames_flutter/games/diogen/modal_routes.dart';
import 'package:psygames_flutter/games/diogen/modal_catalog.dart';
import 'package:psygames_flutter/games/diogen/segment_multiplication.dart';
import 'package:psygames_flutter/games/math_slider/arithmetic_grid.dart';
import 'package:psygames_flutter/games/math_slider/bracket_extrema.dart';
import 'package:psygames_flutter/games/math_slider/expression_challenges.dart';
import 'package:psygames_flutter/games/spatial_hub/course_setup.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/spatial_frame_capture.dart';

const _frames = String.fromEnvironment('DIOGEN_LESSON_FRAME_DIR');

void main() {
  for (final mode in diogenModalModes) {
    testWidgets(
      '${mode.id}: passive preview, all authored steps, no progress writes',
      (t) async {
        SharedPreferences.setMockInitialValues({});
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(360, 780);
        addTearDown(t.view.reset);
        final create = diogenModalRoutes[mode.route]!;
        final capture = _frames.isEmpty
            ? null
            : SpatialFrameCapture(t, _frames);
        if (capture != null) {
          await capture.prepare();
          await capture.open(
            mode.route,
            Brightness.light,
            create: create,
            autoStart: false,
            initialPrefs: const {
              'language': 'ru',
              'psygames_first_run_done': '1',
              'psygames_sound_enabled': 'false',
            },
          );
        } else {
          final state = await SharedState.open();
          await t.runAsync(() => L.load('en'));
          await t.pumpWidget(MaterialApp(home: create(state)));
          await t.pumpAndSettle();
        }
        final setup = t.widget<SpatialCourseSetup>(
          find.byType(SpatialCourseSetup),
        );
        final preview = find.byWidget(setup.preview!);
        expect(preview, findsOneWidget);
        expect(
          find.descendant(
            of: preview,
            matching: find.byWidgetPredicate(
              (w) =>
                  w is ButtonStyleButton ||
                  w is IconButton ||
                  w is ChoiceChip ||
                  (w is InkWell && w.onTap != null) ||
                  (w is GestureDetector && w.onTap != null),
            ),
          ),
          findsNothing,
        );
        final prefs = await SharedPreferences.getInstance();
        Map<String, Object?> storage() => {
          for (final key in prefs.getKeys()) key: prefs.get(key),
        };
        final before = storage();
        await capture?.save('${mode.id}-preview');
        setup.onLesson!();
        await t.pumpAndSettle();
        for (var i = 0; i < (mode.id == 'shooting_gallery' ? 3 : 2); i++) {
          await t.tap(find.byKey(const Key('lesson-next')));
          await t.pumpAndSettle();
          final text = t.widget<Text>(find.byKey(const Key('lesson-text')));
          expect(
            text.data ?? text.textSpan!.toPlainText(),
            isNot(contains('diogenTeach')),
          );
          expect(
            find.byKey(const Key('spatial-lesson-native-field')),
            findsOneWidget,
          );
          expect(t.takeException(), isNull);
          await capture?.save('${mode.id}-step-${i + 1}');
        }
        await t.tap(find.byKey(const Key('lesson-close')));
        await t.pumpAndSettle();
        expect(storage(), before);
        expect(find.byType(SpatialCourseSetup), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );
  }
  test('growth, display and brackets demonstrate valid puzzle operations', () {
    final growth = GrowthGrid.stages.first;
    expect(GrowthGrid.validNumber(460), isTrue);
    expect(GrowthGrid.validNumber(406), isFalse);
    expect(growth.rowTotals.first, GrowthGrid.sum([8, 15, 460, 2379]));
    final segments = SegmentMultiplication.puzzles.first;
    expect(
      [
        for (var n = 0; n <= 9; n++)
          if (segments.fits(0, 1, n)) n,
      ],
      [8],
    );
    final round = BracketRound(BracketPuzzle.boards.first, BracketGoal.minimum);
    expect(round.choice(1), '6 ÷ 3');
    expect(round.group(1), BracketMove.grouped);
    expect(round.expression, contains('(6 ÷ 3)'));
  });
  test('gallery sample selects two valid cells and rejects a row conflict', () {
    final board = ShootingGallery.stages.first;
    expect(board.canSelect({1}, 2), isFalse);
    expect(board.canSelect({1}, 6), isTrue);
    expect(board.total({1}), 24);
    expect(board.total({1, 6}), 70);
    expect(board.target, 100);
  });

  test('the partial prime example follows the actual checker', () {
    final check = ExpressionChallenges.check(
      ExpressionChallenge.consecutivePrimes,
      '-1997+1999',
    );
    expect(check.outcome, ChallengeOutcome.wrongValue);
    expect(check.value.toString(), '2');
    expect(check.spread, 2);
  });

  test('number lesson moves satisfy the specific group, line and equation', () {
    final hex = NumberGroups.honeycombs.first;
    final hexBefore = List<int?>.generate(
      hex.cells.length,
      (i) => hex.givens[i],
    );
    expect(hex.groups[1].matches(hexBefore), isFalse);
    expect(hex.groups[1].matches([...hexBefore]..[5] = 2), isTrue);
    final polygons = NumberGroups.polygons.first;
    final polygonBefore = List<int?>.generate(
      polygons.cells.length,
      (i) => polygons.givens[i],
    )..[1] = 5;
    expect(polygons.groups[0].matches(polygonBefore), isFalse);
    expect(polygons.groups[0].matches([...polygonBefore]..[4] = 6), isTrue);
    final star = NumberStar.board(0)..put(4, 1);
    expect(star.lineCorrect(0), isFalse);
    expect(star.put(5, 7), isTrue);
    expect(star.lineCorrect(0), isTrue);
    final grid = ArithmeticGrid.board(0)..put(5, 1);
    expect(grid.lineCorrect(1, vertical: false), isFalse);
    expect(grid.put(4, 4), isTrue);
    expect(grid.lineCorrect(1, vertical: false), isTrue);
  });

  const cases = [
    (
      route: '/games/counter?mode=shooting-gallery',
      captions: [
        'diogenTeachGallerySelect',
        'diogenTeachGalleryConflict',
        'diogenTeachGalleryAdd',
      ],
      diagramKey: 'gallery-example-total',
      frames: ['24 / 100', '24 / 100', '70 / 100'],
    ),
    (
      route: '/games/math-slider?mode=approximate-pi',
      captions: ['diogenTeachPiStart', 'diogenTeachPiDivide'],
      diagramKey: 'challenge-example-expression',
      frames: ['3', '3+1÷7'],
    ),
    (
      route: '/games/math-slider?mode=arithmetic-target',
      captions: ['diogenTeachPrimesStart', 'diogenTeachPrimesNext'],
      diagramKey: 'challenge-example-expression',
      frames: ['−1997', '−1997+1999'],
    ),
  ];

  Finder key(String value) => find.byKey(Key(value));
  String textAt(WidgetTester t, Finder finder) {
    final widget = t.widget<Text>(finder);
    return widget.data ?? widget.textSpan!.toPlainText();
  }

  for (final (id, mode, answer) in [
    ('approximate_pi', 'approximate-pi', '(0+5)/(482-369)*71'),
    ('arithmetic_target', 'arithmetic-target', '-1997+1999+2003'),
  ]) {
    testWidgets('$mode credits the last keystroke without a check button', (
      t,
    ) async {
      SharedPreferences.setMockInitialValues({});
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.reset);
      final state = await SharedState.open();
      await t.runAsync(() => L.load('en'));
      await t.pumpWidget(
        MaterialApp(
          home: diogenModalRoutes['/games/math-slider?mode=$mode']!(state),
        ),
      );
      await t.pumpAndSettle();
      t.widget<SpatialCourseSetup>(find.byType(SpatialCourseSetup)).onStart();
      await t.pumpAndSettle();
      expect(key('challenge-check'), findsNothing);
      final zero = t.getCenter(key('challenge-token-0'));
      final erase = t.getCenter(key('challenge-erase'));
      expect(zero.dy, erase.dy);
      expect(zero.dx, lessThan(erase.dx));
      final store = SharedLevelStore(state);
      for (final token in answer.substring(0, answer.length - 1).split('')) {
        final digit = key('challenge-token-$token');
        await t.ensureVisible(digit);
        await t.tap(digit);
        await t.pumpAndSettle();
      }
      expect(await store.readStars(id), isEmpty);
      final last = key('challenge-token-${answer[answer.length - 1]}');
      await t.ensureVisible(last);
      await t.tap(last);
      await t.pumpAndSettle();
      expect(await store.readStars(id), {1: 3});
      expect(t.takeException(), isNull);
    });
  }

  for (final mode in cases) {
    testWidgets(
      '${mode.route} shows authored board frames without changing play',
      (t) async {
        SharedPreferences.setMockInitialValues({});
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(390, 844);
        addTearDown(t.view.reset);
        final state = await SharedState.open();
        await t.runAsync(() => L.load('en'));
        await t.pumpWidget(
          MaterialApp(home: diogenModalRoutes[mode.route]!(state)),
        );
        await t.pumpAndSettle();
        final setup = t.widget<SpatialCourseSetup>(
          find.byType(SpatialCourseSetup),
        );
        final preview = find.byWidget(setup.preview!);
        expect(preview, findsOneWidget);
        for (final control in [
          FilledButton,
          OutlinedButton,
          TextButton,
          IconButton,
        ]) {
          expect(
            find.descendant(of: preview, matching: find.byType(control)),
            findsNothing,
          );
        }

        setup.onLesson!();
        await t.pumpAndSettle();
        for (final (i, caption) in mode.captions.indexed) {
          await t.tap(key('lesson-next'));
          await t.pump(const Duration(milliseconds: 320));
          expect(t.takeException(), isNull);
          expect(textAt(t, key('lesson-text')), L.t(caption));
          expect(L.has(caption), isTrue);
          expect(textAt(t, key(mode.diagramKey)), endsWith(mode.frames[i]));
        }
        await t.tap(key('lesson-close'));
        await t.pumpAndSettle();
        expect(find.byType(SpatialCourseSetup), findsOneWidget);
        t.widget<SpatialCourseSetup>(find.byType(SpatialCourseSetup)).onStart();
        await t.pumpAndSettle();
        if (mode.route.contains('shooting')) {
          expect(
            find.descendant(of: key('gallery-total'), matching: find.text('0')),
            findsOneWidget,
          );
        } else {
          expect(textAt(t, key('challenge-expression')), '…');
          final firstRow = [
            for (var n = 1; n <= 5; n++) t.getCenter(key('challenge-token-$n')),
          ];
          final secondRow = [
            for (final n in [6, 7, 8, 9, 0])
              t.getCenter(key('challenge-token-$n')),
          ];
          expect(firstRow.map((p) => p.dy).toSet(), hasLength(1));
          expect(secondRow.map((p) => p.dy).toSet(), hasLength(1));
          expect(secondRow.first.dy, greaterThan(firstRow.first.dy));
          expect(secondRow.last.dx, greaterThan(secondRow[3].dx));
          await t.tap(key('challenge-token-0'));
          await t.pump();
          expect(textAt(t, key('challenge-expression')), '0');
        }
      },
    );
  }

  for (final (route, cellKey, value) in [
    ('/games/counter?mode=number-groups-hex', 'groups-cell-5', '2'),
    ('/games/counter?mode=number-groups-polygons', 'groups-cell-4', '6'),
    ('/games/counter?mode=number-star', 'number-star-cell-5', '7'),
    ('/games/math-slider?mode=arithmetic-grid', 'arithmetic-grid-cell-4', '4'),
  ]) {
    testWidgets('$route demonstrates an actual change in a board cell', (
      t,
    ) async {
      SharedPreferences.setMockInitialValues({});
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.reset);
      final state = await SharedState.open();
      await t.runAsync(() => L.load('en'));
      await t.pumpWidget(MaterialApp(home: diogenModalRoutes[route]!(state)));
      await t.pumpAndSettle();
      final setup = t.widget<SpatialCourseSetup>(
        find.byType(SpatialCourseSetup),
      );
      final preview = find.byWidget(setup.preview!);
      expect(preview, findsOneWidget);
      expect(
        find.descendant(of: preview, matching: find.byType(TextButton)),
        findsNothing,
      );
      setup.onLesson!();
      await t.pumpAndSettle();
      await t.tap(key('lesson-next'));
      await t.pump(const Duration(milliseconds: 320));
      Finder valueAt(String text) =>
          find.descendant(of: key(cellKey), matching: find.text(text));
      expect(valueAt('·'), findsOneWidget);
      await t.tap(key('lesson-next'));
      await t.pump(const Duration(milliseconds: 320));
      expect(valueAt(value), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.tap(key('lesson-close'));
      await t.pumpAndSettle();
      expect(valueAt('·'), findsOneWidget);
    });
  }
}
