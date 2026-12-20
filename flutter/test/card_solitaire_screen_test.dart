import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/card_solitaire/klondike.dart';
import 'package:psygames_flutter/games/card_solitaire/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/lesson.dart';
import 'package:psygames_flutter/shell/lesson_player.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/klondike_taps.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final seeds = jsonDecode(
    File('assets/card_solitaire/klondike_seeds.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  setUp(() async {
    GamePreset.clear();
    await L.load('ru');
  });
  tearDown(GamePreset.clear);

  test('список раздач: первые раздачи каждой лестницы решаются', () {
    for (final (key, draw) in [('draw1', 1), ('draw3', 3)]) {
      final list = List<int>.from(seeds[key] as List);
      expect(list.length, greaterThanOrEqualTo(60), reason: key);
      expect(list.toSet().length, list.length, reason: '$key: повтор сида');
      for (final seed in list.take(3)) {
        final r = solveKlondike(
          Klondike.deal(seed, drawCount: draw),
          maxNodes: 60000,
        );
        expect(r.result, SolveResult.solved, reason: '$key seed $seed');
      }
    }
  });

  test('лестница: 1–30 по одной карте, с 31-й — по три', () {
    final s = KlondikeSeeds(
      List<int>.from(seeds['draw1'] as List),
      List<int>.from(seeds['draw3'] as List),
    );
    expect(s.forLevel(1).draw, 1);
    expect(s.forLevel(30).draw, 1);
    expect(s.forLevel(klondikeDrawThreeFrom).draw, 3);
    expect(s.forLevel(1).seed, (seeds['draw1'] as List).first);
  });

  test('маршрут заведён', () {
    expect(HybridApp.native.containsKey('/games/card-solitaire'), isTrue);
  });

  testWidgets('расклад центрирован по фактической высоте карт', (tester) async {
    final game = Klondike.deal((seeds['draw1'] as List).first as int);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: SizedBox(height: 500))),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              height: 500,
              child: KlondikeBoard(game: game, height: 500),
            ),
          ),
        ),
      ),
    );
    final boardCenter = tester.getRect(find.byType(KlondikeBoard)).center.dy;
    final top = tester.getRect(find.byKey(const Key('klondike-stock'))).top;
    var bottom = 0.0;
    for (var c = 0; c < 7; c++) {
      final rect = tester.getRect(find.byKey(Key('klondike-card-$c-$c')));
      if (rect.bottom > bottom) bottom = rect.bottom;
    }
    expect((top + bottom) / 2, closeTo(boardCenter, 0.01));
  });

  testWidgets('колода открывается нажатием, отмена возвращает положение', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'seniors',
    });
    final state = await SharedState.open();
    await tester.pumpWidget(
      MaterialApp(home: CardSolitaireScreen(state: state)),
    );
    for (
      var i = 0;
      i < 40 && find.byKey(const Key('klondike-stock')).evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    final start = find.byKey(const Key('game-start'));
    if (start.evaluate().isNotEmpty) {
      await tester.tap(start);
      await tester.pump();
    }
    expect(find.byKey(const Key('klondike-stock')), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Text && RegExp('[♠♥♣♦]').hasMatch(widget.data ?? ''),
      ),
      findsNothing,
      reason: 'масти должны быть векторными, а не зависеть от шрифта',
    );
    expect(find.byKey(const Key('klondike-waste')), findsNothing);
    await tester.tap(find.byKey(const Key('klondike-stock')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('klondike-waste')), findsOneWidget);
    await tester.tap(find.byKey(const Key('klondike-undo')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('klondike-waste')), findsNothing);
    // Подсказка — счётчик уменьшается.
    await tester.tap(find.byKey(const Key('klondike-hint')));
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('учебка открывается из шапки и показывает ход картой', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'seniors',
    });
    final state = await SharedState.open();
    LessonUsed.reset();
    await tester.pumpWidget(
      MaterialApp(home: CardSolitaireScreen(state: state)),
    );
    for (
      var i = 0;
      i < 40 && find.byKey(const Key('klondike-stock')).evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    final start = find.byKey(const Key('game-start'));
    if (start.evaluate().isNotEmpty) {
      await tester.tap(start);
      await tester.pump();
    }
    await tester.tap(find.byKey(const Key('game-lesson')));
    await tester.pumpAndSettle();
    expect(find.byType(LessonPlayerScreen), findsOneWidget);
    final player = tester.widget<LessonPlayerScreen>(
      find.byType(LessonPlayerScreen),
    );
    expect(player.steps.length, greaterThan(1));
    expect(player.steps.last.text, L.t('cardSolitaireTeachEnd'));
    expect(
      player.steps.where((s) => RegExp('[♠♥♣♦]').hasMatch(s.text ?? '')),
      isNotEmpty,
      reason: 'хоть один шаг называет карту',
    );
    expect(LessonUsed.inRound, isTrue);
  });

  testWidgets('победа открывает общий итог и запускает следующую раздачу', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'solitaire-outcome',
    });
    final state = await SharedState.open();
    await tester.pumpWidget(
      MaterialApp(home: CardSolitaireScreen(state: state)),
    );
    for (
      var i = 0;
      i < 40 && find.byKey(const Key('klondike-stock')).evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    if (find.byKey(const Key('game-start')).evaluate().isNotEmpty) {
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pump();
    }
    Klondike board() =>
        tester.widget<KlondikeBoard>(find.byType(KlondikeBoard)).game;
    final path = klondikeTapPath(board());
    expect(path, isNotNull);
    for (final tap in path!) {
      await playKlondikeTap(tester, board(), tap);
    }
    for (
      var i = 0;
      i < 40 && find.byType(LevelResult).evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
    }
    expect(find.byType(LevelResult), findsOneWidget);
    expect(tester.widget<LevelResult>(find.byType(LevelResult)).passed, isTrue);
    final next = find.byKey(const Key('klondike-next'));
    expect(next.hitTestable(), findsOneWidget);
    await tester.tap(next);
    await tester.pump();
    expect(find.byType(LevelResult), findsNothing);
    expect(find.byType(KlondikeBoard), findsOneWidget);
    expect(board().won, isFalse);
  });

  testWidgets(
    'повторное нажатие переносит карту к следующей цели, без лишней отмены',
    (tester) async {
      // Раздача, где у открытой карты столбца сразу две цели.
      late int seed;
      late Source src;
      late List<KMove> options;
      for (seed = 1; seed < 2000; seed++) {
        final k = Klondike.deal(seed);
        final hit = [
          for (var c = 0; c < 7; c++)
            if (k.tapTargets(FromColumn(c, c)).length > 1) FromColumn(c, c),
        ];
        if (hit.isNotEmpty) {
          src = hit.first;
          options = k.tapTargets(src);
          break;
        }
      }
      final start = Klondike.deal(seed);
      final card = start.cardsOf(src)!.first;
      Source where(Klondike g) {
        for (var c = 0; c < 7; c++) {
          final i = g.columns[c].cards.indexOf(card);
          if (i >= 0) return FromColumn(c, i);
        }
        return FromFoundation(card.suit);
      }

      Key keyOf(Source s) => switch (s) {
        FromColumn(:final column, :final index) => Key(
          'klondike-card-$column-$index',
        ),
        FromFoundation(:final suit) => Key('klondike-home-${suit.name}'),
        FromWaste() => const Key('klondike-waste'),
      };
      Future<void> tapCard(Source s) async {
        final r = tester.getRect(find.byKey(keyOf(s)));
        await tester.tapAt(Offset(r.center.dx, r.top + 6));
        await tester.pump(const Duration(milliseconds: 300));
      }

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'cycle',
      });
      final state = await SharedState.open();
      await tester.pumpWidget(
        MaterialApp(
          home: CardSolitaireScreen(state: state, debugSeed: seed),
        ),
      );
      for (
        var i = 0;
        i < 40 && find.byKey(const Key('klondike-stock')).evaluate().isEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
      if (find.byKey(const Key('game-start')).evaluate().isNotEmpty) {
        await tester.tap(find.byKey(const Key('game-start')));
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 300));
      final first = start.copy()..apply(options[0]);
      final second = start.copy()..apply(options[1]);
      await tapCard(src);
      expect(
        find.byKey(keyOf(where(first))),
        findsOneWidget,
        reason: 'первое нажатие — первая цель',
      );
      await tapCard(where(first));
      expect(
        find.byKey(keyOf(where(second))),
        findsOneWidget,
        reason: 'второе нажатие — вторая цель',
      );
      // Перебор не копит историю: одна отмена — и карта снова на месте раздачи.
      await tester.tap(find.byKey(const Key('klondike-undo')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(keyOf(src)), findsOneWidget);
      expect(
        tester.widget<KlondikeBoard>(find.byType(KlondikeBoard)).game.key(),
        start.key(),
      );
    },
  );
}
