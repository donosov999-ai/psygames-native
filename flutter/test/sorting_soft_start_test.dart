import 'dart:collection';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/goods_sort/board.dart';
import 'package:psygames_flutter/games/goods_sort/model.dart';
import 'package:psygames_flutter/games/goods_sort/screen.dart';
import 'package:psygames_flutter/games/sort_tubes/board.dart';
import 'package:psygames_flutter/games/sort_tubes/model.dart';
import 'package:psygames_flutter/games/sort_tubes/screen.dart';
import 'package:psygames_flutter/games/sort_tubes/water_pour.dart';
import 'package:psygames_flutter/shell/lesson.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const captureDir = String.fromEnvironment('SORTING_CAPTURE_DIR');
const baseline = bool.fromEnvironment('SORTING_BASELINE');

Future<void> capture(WidgetTester tester, GlobalKey key, String name) async {
  if (captureDir.isEmpty) return;
  await tester.runAsync(() async {
    await Future.wait([
      for (final element in find.byType(Image).evaluate())
        precacheImage((element.widget as Image).image, element),
    ]).timeout(const Duration(seconds: 5));
    await tester.pump();
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!;
    File('$captureDir/$name.png').writeAsBytesSync(bytes.buffer.asUint8List());
    image.dispose();
  });
}

Future<void> boot(
  WidgetTester tester,
  GlobalKey key,
  Widget screen,
  Finder field, {
  double width = 390,
}) async {
  tester.view.physicalSize = Size(width * 2, 1688);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  await tester.runAsync(() async {
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            fontFamily: captureDir.isEmpty ? null : 'SortingCapture',
          ),
          home: screen,
        ),
      ),
    );
    for (var i = 0; i < 50 && field.evaluate().isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 15));
      await tester.pump(const Duration(milliseconds: 20));
    }
  });
  await tester.pumpAndSettle();
  expect(field, findsOneWidget);
}

List<TubeMove> shortestTubePath(TubeField start) {
  final queue = Queue<({TubeField field, List<TubeMove> path})>()
    ..add((field: start, path: []));
  final seen = {start.fieldKey()};
  while (queue.isNotEmpty) {
    final current = queue.removeFirst();
    if (current.field.isSolved) return current.path;
    for (var from = 0; from < current.field.length; from++) {
      for (var to = 0; to < current.field.length; to++) {
        final next = pour(current.field, from, to);
        if (next == null) continue;
        final sealed = sealDone(next).field;
        if (seen.add(sealed.fieldKey())) {
          queue.add((
            field: sealed,
            path: [...current.path, TubeMove(from, to)],
          ));
        }
      }
    }
  }
  throw StateError('The real first round has no solution');
}

void main() {
  setUpAll(() async {
    await L.load('ru');
    if (captureDir.isNotEmpty) {
      final font = File('/System/Library/Fonts/Supplemental/Arial.ttf')
          .readAsBytesSync();
      await (FontLoader(
        'SortingCapture',
      )..addFont(Future.value(font.buffer.asByteData()))).load();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    }
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final (skin, id, label) in [
    (TubeSkin.balls, 'ball_sort', 'Сортировка шариков'),
    (TubeSkin.water, 'water_sort', 'Пробирки'),
  ]) {
    testWidgets('$id: две ступени → штатный первый раунд', (tester) async {
      final state = await SharedState.open();
      final key = GlobalKey();
      final finder = find.byType(TubesField);
      await boot(
        tester,
        key,
        SortTubesScreen(state: state, gameId: id, title: label, skin: skin),
        finder,
      );
      TubeField field() => tester.widget<TubesField>(finder).field;
      final start = field();
      expect(start.tubes.expand((tube) => tube).toSet().length, 3);
      expect(start.tubes.where((tube) => tube.isEmpty).length, 2);
      expect(find.text(L.t('sortGoalOneColour')), findsOneWidget);
      await capture(tester, key, '$id-before');
      if (!baseline) {
        final before = state.snapshot();
        await tester.tap(find.byKey(const Key('tube-first-rounds')));
        await tester.pumpAndSettle();
        final dialog = find.byType(AlertDialog);
        final board = find.descendant(of: dialog, matching: finder);
        TubeField practice() => tester.widget<TubesField>(board).field;
        for (var step = 1; step <= 2; step++) {
          final initial = practice();
          expect(initial.tubes.expand((tube) => tube).toSet().length, step);
          expect(initial.tubes.where((tube) => tube.isEmpty).length, 2);
          expect(initial.isSolved, isFalse);
          await capture(tester, key, '$id-practice-$step');
          for (final move in shortestTubePath(initial)) {
            await tester.tap(
              find.descendant(
                of: dialog,
                matching: find.byKey(ValueKey('tube-${move.from}')),
              ),
            );
            await tester.pump();
            await tester.tap(
              find.descendant(
                of: dialog,
                matching: find.byKey(ValueKey('tube-${move.to}')),
              ),
            );
            await tester.pump();
            if (skin != TubeSkin.balls) await tester.pump(TubeTransfer.duration + const Duration(milliseconds: 20));
          }
          expect(practice().isSolved, isTrue);
          expect(state.snapshot(), before);
          expect(LessonUsed.inRound, isFalse);
          await tester.tap(find.byKey(const Key('tube-starter-next')));
          await tester.pumpAndSettle();
        }
        expect(dialog, findsNothing);
        expect(field().fieldKey(), start.fieldKey());
      }
      final path = shortestTubePath(start);
      expect(path.length, 8);
      for (final (i, move) in path.indexed) {
        await tester.tap(find.byKey(ValueKey('tube-${move.from}')));
        await tester.pump();
        await tester.tap(find.byKey(ValueKey('tube-${move.to}')));
        await tester.pump();
        if (skin != TubeSkin.balls) await tester.pump(TubeTransfer.duration + const Duration(milliseconds: 20));
        if (i == 0) await capture(tester, key, '$id-first-pour');
      }
      expect(field().isSolved, isTrue);
      await capture(tester, key, '$id-solved');
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets(
    'goods: показ, три самостоятельных ступени и штатный первый раунд',
    (tester) async {
      final state = await SharedState.open();
      final key = GlobalKey();
      final finder = find.byType(GoodsField);
      await boot(tester, key, GoodsSortScreen(state: state), finder);
      GoodsField field() => tester.widget<GoodsField>(finder);
      final start = field().board.cells;
      final before = state.snapshot();
      expect(start.expand((cell) => cell).toSet().length, 4);
      expect(start.where((cell) => cell.isEmpty).length, 4);
      await capture(tester, key, baseline ? 'goods-before' : 'goods-after');
      if (!baseline) {
        await tester.tap(find.byKey(const Key('goods-first-triple')));
        await tester.pumpAndSettle();
        final demo = find.descendant(
          of: find.byType(AlertDialog),
          matching: finder,
        );
        GoodsField example() => tester.widget<GoodsField>(demo);
        expect(example().board.cells, [
          [2, 2],
          [2],
          [],
        ]);
        await capture(tester, key, 'goods-demo-before');
        await tester.tap(find.byKey(const Key('goods-demo-step')));
        await tester.pumpAndSettle();
        expect(example().board.cells, [[], [], []]);
        expect(example().board.isCleared, isTrue);
        await capture(tester, key, 'goods-demo-triple');
        expect(state.snapshot(), before);
        expect(LessonUsed.inRound, isFalse);
        const next = Key('goods-starter-next');
        await tester.tap(find.byKey(next));
        await tester.pumpAndSettle();
        for (var step = 1; step <= 3; step++) {
          expect(
            example().board.cells.expand((cell) => cell).toSet().length,
            step,
          );
          await capture(tester, key, 'goods-practice-$step');
          for (var pair = 0; pair < step; pair++) {
            final dialog = find.byType(AlertDialog);
            await tester.tap(
              find.descendant(
                of: dialog,
                matching: find.byKey(ValueKey('item-${pair * 2 + 1}-0')),
              ),
            );
            await tester.pump();
            await tester.tap(
              find.descendant(
                of: dialog,
                matching: find.byKey(ValueKey('niche-${pair * 2}')),
              ),
            );
            await tester.pump();
          }
          expect(example().board.isCleared, isTrue);
          expect(state.snapshot(), before);
          expect(LessonUsed.inRound, isFalse);
          await tester.tap(find.byKey(next));
          await tester.pumpAndSettle();
        }
        expect(find.byType(AlertDialog), findsNothing);
        expect(field().board.cells, start);
      }
      for (final (from, index, to) in [
        (7, 1, 0),
        (5, 0, 2),
        (5, 0, 3),
        (7, 0, 9),
      ]) {
        await tester.tap(find.byKey(ValueKey('item-$from-$index')));
        await tester.pump();
        await tester.tap(find.byKey(ValueKey('niche-$to')));
        await tester.pump();
      }
      expect(levelWon(field().board.cells, field().level.goal), isTrue);
      await capture(
        tester,
        key,
        baseline ? 'goods-before-solved' : 'goods-after-solved',
      );
      await tester.pumpWidget(const SizedBox());
    },
  );
}
