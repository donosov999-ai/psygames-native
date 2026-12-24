import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/cake_place/board.dart';
import 'package:psygames_flutter/games/cake_place/model.dart';
import 'package:psygames_flutter/games/cake_place/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Играем ПАЛЬЦЕМ: постановка тапом и перетаскиванием, отмена, победа.
void main() {
  setUpAll(() async => L.load('ru'));

  Future<void> boot(WidgetTester tester, {int level = 1, Size size = const Size(390, 844)}) async {
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    await state.set('psygames_cake_place_level_${SharedState.progressProfile(state.activeProfile)}', '$level');
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(home: CakePlaceScreen(state: state)));
      for (var i = 0; i < 40 && find.byType(PlaceTable).evaluate().isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump(const Duration(milliseconds: 50));
      }
    });
    await tester.pump();
  }

  PlaceGame game(WidgetTester tester) => tester.widget<PlaceTable>(find.byType(PlaceTable)).game;
  Finder hand(int i) => find.byKey(ValueKey('place-hand-$i'));
  Finder cell(int i) => find.byKey(ValueKey('place-cell-$i'));
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 260));
    }
  }

  testWidgets('тарелка ставится тапом и перетаскиванием, отмена возвращает её в руку', (tester) async {
    await boot(tester);
    final start = game(tester);
    await tester.tap(hand(1));
    await tester.pump();
    await tester.tap(cell(0));
    await settle(tester);
    expect(game(tester).table[0], start.handPlate(1));
    expect(game(tester).left, start.left - 1);

    final from = tester.getCenter(hand(0));
    final drag = await tester.startGesture(from);
    await drag.moveTo(from - const Offset(0, 40));
    await drag.moveTo(tester.getCenter(cell(8)));
    await tester.pump();
    await drag.up();
    await settle(tester);
    expect(game(tester).left, start.left - 2);

    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byIcon(Icons.undo).first);
      await tester.pump();
    }
    expect(game(tester).toJson(), start.toJson());
    expect(find.text('Расстановка'), findsOneWidget, reason: 'название из словаря, а не ключ');
  });

  testWidgets('разбор объясняет правило, цель, съезд кусков и торт', (tester) async {
    await boot(tester);
    final moves = game(tester).level.solution.length ~/ 2;
    await tester.tap(find.byIcon(Icons.school_outlined).first);
    await tester.pumpAndSettle();
    String text() => tester.widget<Text>(find.byKey(const Key('lesson-text'))).data!;
    PlaceGame shown() => tester.widgetList<PlaceTable>(find.byType(PlaceTable)).last.game;
    expect(text(), L.t('teachCakePlacePut'));
    await tester.tap(find.byKey(const Key('lesson-next')));
    await tester.pump();
    expect(text(), L.t('teachCakePlaceGoal'));
    var before = shown();
    var gathers = 0, cakes = 0;
    for (var i = 0; i < moves; i++) {
      await tester.tap(find.byKey(const Key('lesson-next')));
      await tester.pump();
      final cake = shown().done > before.done;
      expect(text().contains(L.t('teachCakePlaceSix')), cake, reason: 'ход ${i + 1}');
      if (cake) cakes++;
      if (text().contains(L.t('teachCakePlaceGather'))) gathers++;
      before = shown();
    }
    expect(before.won, isTrue);
    expect(gathers, greaterThan(0));
    expect(cakes, game(tester).level.goal);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('на занятую клетку не ставится, и это видно', (tester) async {
    await boot(tester);
    await tester.tap(cell(0));
    await settle(tester);
    final left = game(tester).left;
    await tester.tap(cell(0));
    await tester.pump();
    expect(find.byKey(const Key('answer-feedback-center-bad')), findsOneWidget);
    await settle(tester);
    expect(game(tester).left, left);
  });

  testWidgets('записанное прохождение, сыгранное пальцем, выигрывает уровень', (tester) async {
    await boot(tester);
    final way = game(tester).level.solution;
    for (var i = 0; i < way.length; i += 2) {
      await tester.tap(hand(way[i]));
      await tester.pump();
      await tester.tap(cell(way[i + 1]));
      if (i < way.length - 2) await settle(tester);
    }
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump();
    expect(find.byKey(const Key('level-result-next')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  for (final size in const [Size(320, 568), Size(360, 740), Size(844, 390), Size(1024, 1366)]) {
    testWidgets('стол 4×5 и рука целиком на экране ${size.width.round()}×${size.height.round()}', (tester) async {
      await boot(tester, level: 60, size: size);
      expect(game(tester).table, hasLength(20));
      expect(tester.takeException(), isNull);
      final field = tester.getRect(find.byType(PlaceTable));
      for (final f in [cell(0), cell(19), hand(0), hand(2)]) {
        final r = tester.getRect(f);
        expect(field.contains(r.topLeft) && field.contains(r.bottomRight - const Offset(0.1, 0.1)), isTrue);
        expect(r.width, greaterThanOrEqualTo(size.height < 400 ? 24 : 44));
      }
    });
  }
}
