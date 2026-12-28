import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/falling_blocks/fruit.dart';
import 'package:psygames_flutter/games/falling_blocks/fruit_screen.dart';
import 'package:psygames_flutter/games/falling_blocks/model.dart';
import 'package:psygames_flutter/shell/aux_action.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const fruitId = 'falling_blocks_fruit';
  Finder control(String name) => find.byKey(ValueKey('fruit-$name'));
  AuxAction button(WidgetTester t, String name) =>
      t.widget<AuxAction>(control(name));
  FruitBoard field(WidgetTester t) =>
      t.widget<FruitField>(control('board')).board;
  Future<void> open(WidgetTester t, SharedState state) async {
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();
    await t.pumpWidget(MaterialApp(home: FruitScreen(state: state)));
    await t.pumpAndSettle();
  }

  test('matching fruit merge exactly once and produce a larger fruit', () {
    final sample = fruitSample();
    final turn = sample.drop(150)!;
    expect(turn.board.score, greaterThan(0));
    expect(turn.board.fruits, hasLength(sample.fruits.length));
    expect(
      turn.board.fruits.any((fruit) => fruit.kind == sample.ready + 1),
      isTrue,
    );
    expect(turn.frames.first, hasLength(sample.fruits.length + 1));
    expect(turn.board.ready, sample.upcoming.first);
    expect(
      FruitBoard.restore(turn.board.toJson())!.toJson(),
      turn.board.toJson(),
    );
  });

  test('an unmatched fruit rolls away from the fruit underneath it', () {
    final initial = fruitSample();
    final kind = (initial.ready + 1) % 4;
    final board = FruitBoard(
      initial.seed,
      fruits: [
        (
          id: 1,
          kind: kind,
          x: 150,
          y: fruitHeight - fruitRadii[kind],
          angle: 0,
        ),
      ],
    );
    final turn = board.drop(157)!;
    expect(turn.board.score, 0);
    final dropped = turn.board.fruits.last;
    expect((dropped.x - 157).abs(), greaterThan(10));
    expect(dropped.y + fruitRadii[dropped.kind], closeTo(fruitHeight, 1));
  });

  test('repeated drops remain bounded and can end a full round', () {
    var board = const FruitBoard(11);
    for (var i = 0; i < 160 && !board.over; i++) {
      board = board.drop(i % 2 == 0 ? 9 : 61)!.board;
      for (final fruit in board.fruits) {
        final r = fruitRadii[fruit.kind];
        expect(fruit.x, inInclusiveRange(r, fruitWidth - r));
        expect(fruit.y + r, lessThanOrEqualTo(fruitHeight + .001));
      }
    }
    expect(board.over, isTrue);
    expect(board.drop(130), isNull);
  });

  test(
    'two touching kiwis make the final watermelon, almost half the crate',
    () {
      final board = FruitBoard(
        93,
        fruits: [
          (id: 1, kind: 7, x: 82, y: fruitHeight - fruitRadii[7], angle: 0),
          (id: 2, kind: 7, x: 199, y: fruitHeight - fruitRadii[7], angle: 0),
        ],
      );
      final next = board.drop(270)!.board;
      expect(next.fruits.where((fruit) => fruit.kind == 8), hasLength(1));
      expect(fruitRadii[8] * 2 / fruitWidth, closeTo(.47, .01));
    },
  );

  testWidgets('the nine-fruit chain is one scrolling row on a narrow phone', (
    t,
  ) async {
    await L.load('ru');
    t.view.physicalSize = const Size(312, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    await t.pumpWidget(MaterialApp(home: FruitScreen(state: state)));
    await t.pumpAndSettle();
    final chain = find.byKey(const Key('fruit-evolution'));
    final target = find.descendant(of: chain, matching: find.text('Арбуз'));
    expect(target, findsOneWidget);
    expect(
      find.descendant(of: chain, matching: find.byType(Image)),
      findsNWidgets(9),
    );
    expect(t.getSize(chain).height, lessThanOrEqualTo(48));
    final scroll = find.descendant(
      of: find.byKey(const Key('fruit-evolution-scroll')),
      matching: find.byType(Scrollable),
    );
    final position = t.state<ScrollableState>(scroll).position;
    expect(position.maxScrollExtent, greaterThan(0));
    await t.drag(scroll, const Offset(-120, 0));
    await t.pumpAndSettle();
    expect(position.pixels, greaterThan(0));
    expect(target.hitTestable(), findsOneWidget);
    expect(
      t.getBottomRight(target).dy,
      lessThan(t.getTopRight(find.byKey(const Key('fruit-drop'))).dy),
    );
    expect(t.takeException(), isNull);
  });

  test('sweep removes only the three small tiers and never adds points', () {
    final crowded = FruitBoard(
      93,
      score: 12,
      moves: 8,
      over: true,
      fruits: [
        (id: 1, kind: 0, x: 20, y: 45, angle: 0),
        (id: 2, kind: 1, x: 150, y: 80, angle: 0),
        (id: 3, kind: 2, x: 255, y: 95, angle: 0),
        (id: 4, kind: 4, x: 150, y: 225, angle: 0),
        (id: 5, kind: 4, x: 150, y: 300, angle: 0),
      ],
    );
    final attempt = FruitAttempt(crowded);
    final settled = crowded.sweep()!.board;
    expect(settled.fruits.map((fruit) => fruit.id), [4, 5]);
    expect(settled.fruits.map((fruit) => fruit.kind), [4, 4]);
    expect(settled.score, crowded.score);
    expect(settled.moves, crowded.moves);
    expect(settled.seed, crowded.seed);
    expect(settled.upcoming, crowded.upcoming);
    expect(settled.over, isFalse);
    final swept = FruitAttempt.restore(attempt.afterSweep(settled)!.toJson())!;
    expect(swept.canSweep, isFalse);
    expect(swept.canUndo, isTrue);
    final undone = swept.undo()!;
    expect(undone.board.toJson(), crowded.toJson());
    expect(undone.undo(), isNull);
    expect(
      undone.sweepUsed,
      isTrue,
      reason: 'undo cannot refund another helper',
    );
  });

  testWidgets(
    'undo restores a real drop across a reopen, without refilling its charge',
    (t) async {
      await L.load('ru');
      SharedPreferences.setMockInitialValues({
        'psygames_${fruitId}_level___shared__': '7',
      });
      final state = await SharedState.open();
      final resume = ResumeStore(state, fruitId, 1);
      final before = fruitSample();
      await resume.save({...before.toJson(), 'level': 7});
      await open(t, state);
      expect(button(t, 'undo').onPressed, isNull);
      expect(button(t, 'undo').count, 1);
      await t.tap(control('drop'));
      await t.pumpAndSettle();
      expect(field(t).score, greaterThan(before.score));
      await open(t, state);
      expect(button(t, 'undo').onPressed, isNotNull);
      await t.tap(control('undo'));
      await t.pumpAndSettle();
      expect(field(t).toJson(), before.toJson());
      expect(field(t).upcoming, before.upcoming);
      expect(button(t, 'undo').count, 0);
      await t.tap(control('drop'));
      await t.pumpAndSettle();
      await open(t, state);
      expect(button(t, 'undo').count, 0);
      expect(button(t, 'undo').onPressed, isNull);
      expect(FruitAttempt.restore(resume.peek())!.undoUsed, isTrue);
    },
  );

  testWidgets(
    'a full crate can be swept before defeat; both charges survive reopen',
    (t) async {
      await L.load('ru');
      SharedPreferences.setMockInitialValues({
        'psygames_${fruitId}_level___shared__': '7',
      });
      final state = await SharedState.open();
      final resume = ResumeStore(state, fruitId, 1);
      const full = FruitBoard(
        45,
        score: 12,
        moves: 8,
        over: true,
        fruits: [
          (id: 1, kind: 1, x: 150, y: 56, angle: 0),
          (id: 2, kind: 6, x: 150, y: 327, angle: 0),
        ],
      );
      await resume.save({...full.toJson(), 'level': 7});
      await open(t, state);
      expect(
        find.text('Ящик полон. Используй помощник или закончи партию.'),
        findsOneWidget,
      );
      expect(find.byType(LevelResult), findsNothing);
      expect(button(t, 'drop').label, L.t('abilityLifeDecline'));
      expect(button(t, 'sweep').label, 'Очистка');
      await t.tap(control('sweep'));
      await t.pumpAndSettle();
      expect(field(t).over, isFalse);
      expect(field(t).fruits.map((fruit) => fruit.kind), [6]);
      expect(field(t).score, 12);
      await open(t, state);
      expect(button(t, 'sweep').count, 0);
      expect(button(t, 'sweep').onPressed, isNull);
      expect(button(t, 'undo').onPressed, isNotNull);
      await t.tap(control('undo'));
      await t.pumpAndSettle();
      expect(find.byType(LevelResult), findsOneWidget);
      expect(button(t, 'undo').count, 0);
      expect(button(t, 'sweep').count, 0);
    },
  );

  testWidgets(
    'fruit opens from its exact route and records a real merge as a level win',
    (t) async {
      const mode = FallingMode.fruit;
      SharedPreferences.setMockInitialValues({});
      final state = await SharedState.open();
      final resume = ResumeStore(state, mode.id, 1);
      await L.load('ru');
      await resume.save(fruitSample().toJson());
      expect(HybridApp.routeOf(mode.route), mode.route);
      await t.pumpWidget(
        MaterialApp(home: HybridApp.native[mode.route]!(state)),
      );
      await t.pumpAndSettle();
      final board = find.byKey(const Key('fruit-board'));
      expect(board, findsOneWidget);
      await t.tap(find.byKey(const Key('fruit-drop')));
      await t.pumpAndSettle();
      final levels = SharedLevelStore(state);
      expect(await levels.readInt('${mode.id}.level'), 2);
      expect((await levels.readStars(mode.id))[1], 3);
    },
  );
}
