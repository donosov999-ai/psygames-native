import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/card_layout/course.dart';
import 'package:psygames_flutter/games/card_layout/model.dart';
import 'package:psygames_flutter/games/card_layout/screen.dart';
import 'package:psygames_flutter/games/pentomino/course.dart';
import 'package:psygames_flutter/games/pentomino/letter_tiles.dart';
import 'package:psygames_flutter/games/pentomino/model.dart';
import 'package:psygames_flutter/games/pentomino/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder keyed(String key) => find.byKey(ValueKey(key));

Future<void> tap(WidgetTester t, Finder finder) async {
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
  await t.tap(finder.hitTestable());
  await t.pumpAndSettle();
}

Future<void> open(WidgetTester t, Widget screen) async {
  await t.pumpWidget(const SizedBox.shrink());
  LevelLadder.newScreen();
  await t.pumpWidget(MaterialApp(home: screen));
  await t.pumpAndSettle();
}

void pickMode<T>(WidgetTester t, T value) => t
    .widget<DropdownButton<T>>(find.byType(DropdownButton<T>))
    .onChanged!(value);

void main() {
  setUpAll(() async {
    await PentominoLetterTiles.load();
    await L.load('ru');
  });

  late SharedState state;
  setUp(() async {
    GamePreset.clear();
    SharedPreferences.setMockInitialValues({});
    state = SharedState(await SharedPreferences.getInstance());
  });

  void viewport(WidgetTester t) {
    t.view.physicalSize = const Size(440, 960);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  const placementIds = {
    PlacementGoal.maximal: '009',
    PlacementGoal.sieve: '032',
    PlacementGoal.snake: '040',
    PlacementGoal.rhombi: '048',
    PlacementGoal.halves: '101',
    PlacementGoal.drop: '114',
    PlacementGoal.sums: '123',
    PlacementGoal.letters: '127',
    PlacementGoal.packing: '128',
    PlacementGoal.diogen: '129',
  };

  for (final entry in placementIds.entries) {
    testWidgets('${entry.value}: win, keep credit and restore the next board', (
      t,
    ) async {
      viewport(t);
      final screen = PentominoScreen(state: state);
      await open(t, screen);
      pickMode(t, entry.key);
      await t.pumpAndSettle();
      expect(keyed('setup-level-trail'), findsOneWidget);
      await tap(t, keyed('sorting-ranked-start'));

      Future<void> place(PlacementMove move) async {
        for (var i = 0; i < move.turns; i++) {
          await tap(t, find.byTooltip(L.t('pentoRotate')));
        }
        if (move.mirror) await tap(t, find.byTooltip(L.t('pentoMirror')));
        await tap(t, keyed('pento-cell-${move.cell.x}-${move.cell.y}'));
      }

      final levels = placementCourse[entry.key]!;
      for (final move in levels.first.solution) {
        await place(move);
      }
      final key = pentominoLevelKey(entry.key);
      final store = SharedLevelStore(state);
      expect(await store.readStars(key), {1: 3});
      expect(await store.readInt('$key.level'), 2);
      expect(keyed('sorting-course-next'), findsNothing);
      final move = levels[1].solution.first;
      final next = PlacementBoard(levels[1].puzzle)
          .place(0, move.cell, turns: move.turns, mirror: move.mirror)!;
      await place(move);
      final credited = {1: 3, if (next.solved) 2: 3};
      expect(await store.readStars(key), credited);
      final resume = ResumeStore(state, key, 1);
      expect(resume.peek()?['level'], next.solved ? null : 2);

      await open(t, screen);
      await tap(t, keyed('sorting-ranked-start'));
      if (!next.solved) {
        expect(keyed('pento-piece-0'), findsNothing);
        await tap(t, find.byTooltip(L.t('btn_undo')));
        expect(keyed('pento-piece-0'), findsOneWidget);
      } else {
        expect(LevelLadder.current?.level, 3);
      }
      expect(await store.readStars(key), credited);
    });
  }

  testWidgets(
    '129 keeps old stars and index, and only restores current geometry',
    (t) async {
      viewport(t);
      const goal = PlacementGoal.diogen;
      final key = pentominoLevelKey(goal);
      final store = SharedLevelStore(state);
      final resume = ResumeStore(state, key, 1);
      final screen = PentominoScreen(state: state);
      await store.writeInt('$key.level', 10);
      await store.writeStars(key, {9: 3, 10: 2});
      await resume.save({
        'level': 10,
        'board': [
          [0, 0, 0, 0, 0],
        ],
      });
      GamePreset.set({'mode': 'diogen'});
      addTearDown(GamePreset.clear);
      await open(t, screen);
      await tap(t, keyed('sorting-ranked-start'));
      expect(keyed('pento-piece-0'), findsOneWidget);
      expect(LevelLadder.current?.level, 10);
      expect(await store.readStars(key), {9: 3, 10: 2});
      await tap(t, keyed('pento-cell-0-0'));
      expect(keyed('pento-piece-0'), findsNothing);
      expect(resume.peek()?['board'], [
        'letter-shapes-v1',
        [0, 0, 0, 0, 0],
      ]);

      await open(t, screen);
      await tap(t, keyed('sorting-ranked-start'));
      expect(keyed('pento-piece-0'), findsNothing);
      await tap(t, find.byTooltip(L.t('btn_undo')));
      expect(keyed('pento-piece-0'), findsOneWidget);
      expect(await store.readStars(key), {9: 3, 10: 2});
    },
  );

  for (final level in [10, 20, 21, 22]) {
    testWidgets('129 solves level $level and credits it once', (t) async {
      viewport(t);
      const goal = PlacementGoal.diogen;
      final key = pentominoLevelKey(goal);
      final store = SharedLevelStore(state);
      await store.writeInt('$key.level', level);
      GamePreset.set({'mode': 'diogen'});
      addTearDown(GamePreset.clear);
      final screen = PentominoScreen(state: state);
      await open(t, screen);
      await tap(t, keyed('sorting-ranked-start'));
      final board = placementCourse[goal]![level - 1];
      for (final move in board.solution) {
        for (var i = 0; i < move.turns; i++) {
          await tap(t, find.byTooltip(L.t('pentoRotate')));
        }
        await tap(t, keyed('pento-cell-${move.cell.x}-${move.cell.y}'));
      }
      expect(await store.readStars(key), {level: 3});
      expect(await store.readInt('$key.level'), level == 22 ? 22 : level + 1);
      expect(ResumeStore(state, key, 1).peek(), isNull);
      await open(t, screen);
      expect(await store.readStars(key), {level: 3});
    });
  }

  const cardIds = {
    CardLayoutMode.patience: '084',
    CardLayoutMode.neighbors: '109',
    CardLayoutMode.poker: '117',
  };

  for (final entry in cardIds.entries) {
    testWidgets('${entry.value}: win, keep credit and restore the next deal', (
      t,
    ) async {
      viewport(t);
      final screen = CardLayoutScreen(state: state);
      await open(t, screen);
      pickMode(t, entry.key);
      await t.pumpAndSettle();
      expect(keyed('setup-level-trail'), findsOneWidget);
      await tap(t, keyed('sorting-ranked-start'));

      // Patience has interchangeable cards, so the menu exposes the first
      // unused copy of a given rank.
      final levels = cardLayoutCourse[entry.key]!;
      final used = <int>{};
      Future<void> place(int level, MapEntry<int, int> move) async {
        final deck = levels[level].puzzle.deck;
        final card = deck.indexed
            .firstWhere(
              (item) => item.$2 == deck[move.value] && !used.contains(item.$1),
            )
            .$1;
        await tap(t, keyed('layout-deck-$card'));
        await tap(t, keyed('layout-cell-${move.key}'));
        used.add(card);
      }

      for (final move in levels.first.solution.entries) {
        await place(0, move);
      }
      final key = cardLayoutLevelKey(entry.key);
      final store = SharedLevelStore(state);
      expect(await store.readStars(key), {1: 3});
      expect(await store.readInt('$key.level'), 2);
      expect(keyed('sorting-course-next'), findsNothing);
      used.clear();
      await place(1, levels[1].solution.entries.first);
      final saved = ResumeStore(state, key, 1).peek();
      expect(saved?['level'], 2);
      expect(saved?['board'], hasLength(2));
      expect(await store.readStars(key), {1: 3});

      await open(t, screen);
      await tap(t, keyed('sorting-ranked-start'));
      expect(keyed('layout-deck-${used.single}'), findsNothing);
      await tap(t, find.byTooltip(L.t('btn_undo')));
      expect(keyed('layout-deck-${used.single}'), findsOneWidget);
      expect(await store.readStars(key), {1: 3});
    });
  }

  test(
    'credits are unique, remain after restarts, and cannot bleed between modes',
    () async {
      final store = SharedLevelStore(state);
      final a = pentominoLevelKey(PlacementGoal.maximal);
      final b = pentominoLevelKey(PlacementGoal.sieve);
      final ladder = LevelLadder(gameId: a, store: store, maxLevel: 10);
      await ladder.load();
      await ladder.win(stars: 3);
      await ladder.pick(1);
      await ladder.win(stars: 1);
      expect(await store.readStars(b), isEmpty);
      expect(await store.readStars(a), {1: 3});
      expect(await store.readInt('$a.level'), 2);
    },
  );
}
