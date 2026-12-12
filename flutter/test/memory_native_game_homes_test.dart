import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/languages/learning_profile.dart';
import 'package:psygames_flutter/games/memory_palace/screen.dart';
import 'package:psygames_flutter/games/picture_pairs/model.dart';
import 'package:psygames_flutter/games/picture_pairs/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/setup_scroll.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _loaded(WidgetTester t, Finder finder) async {
  await t.runAsync(() async {
    for (var i = 0; i < 80 && finder.evaluate().isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 12));
      await t.pump(const Duration(milliseconds: 16));
    }
  });
  await t.pump(const Duration(milliseconds: 300));
  expect(finder, findsOneWidget);
}

void main() {
  setUpAll(() => L.load('ru'));
  setUp(rootBundle.clear);
  tearDown(GamePreset.clear);
  const games = [
    ('faces-names', 'fn-start', 'fn-next', 'faces-names-setup-field-3'),
    ('memory-palace', 'mp-start', 'locus-0', 'memory-palace-setup-field-3'),
    (
      'mnemonics',
      'mnemonics-start',
      'mnemonics-item-0',
      'mnemonics-setup-field-words-3',
    ),
    ('picture-pairs', 'pp-start', 'карта0', 'picture-pairs-setup-field'),
    (
      'story-recall',
      'story-start',
      'story-text',
      'story-recall-setup-field-ru-3',
    ),
  ];

  for (final (slug, startKey, liveKey, sampleKey) in games) {
    testWidgets(
      '$slug: saved level example is visible and passive until Start',
      (t) async {
        t.view.physicalSize = const Size(312, 650);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        LevelLadder.newScreen();
        final levelKey = 'psygames_${slug.replaceAll('-', '_')}_level_nzt48';
        SharedPreferences.setMockInitialValues({
          'psygames_active_profile': 'nzt48',
          'language': 'ru',
          levelKey: '3',
        });
        final state = await SharedState.open();
        if (slug == 'story-recall' && languageLearningPilot) {
          await LearningStore(state, now: DateTime.now).setStart('ru', 0);
        }
        final route = '/games/$slug';
        final before = state.snapshot();
        await t.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(),
            home: HybridApp.native[route]!(state),
          ),
        );
        final sample = find.byKey(Key(sampleKey));
        final start = find.byKey(Key(startKey));
        final live = find.byKey(Key(liveKey));
        await _loaded(t, sample);
        final preview = find.byType(GameSetupPreview);
        final trail = find.byType(LevelSetupTrail);
        expect(t.widget<GameSetupPreview>(preview).art, isNull);
        expect(t.getRect(preview).bottom, lessThan(t.getRect(trail).top));
        expect(t.widget<LevelSetupTrail>(trail).current, 3);
        expect(start.hitTestable(), findsOneWidget);
        expect(live, findsNothing);
        if (slug == 'picture-pairs') {
          final cards = find.descendant(
            of: sample,
            matching: find.byType(PairCardView),
          );
          expect(cards, findsNWidgets(8)); // Personal level 3: four picture pairs.
          expect(
            t.widgetList<PairCardView>(cards).every((c) => c.onTap == null),
            isTrue,
          );
        }
        if (slug == 'memory-palace') {
          final tiles = find.descendant(
            of: sample,
            matching: find.byType(PalaceLocusTile),
          );
          expect(tiles.evaluate(), isNotEmpty);
          expect(
            t
                .widgetList<PalaceLocusTile>(tiles)
                .every((tile) => tile.onTap == null && tile.item == null),
            isTrue,
          );
        }
        await t.pump(const Duration(seconds: 5));
        expect(sample, findsOneWidget);
        expect(state.snapshot(), before);
        expect(live, findsNothing);
        await t.tap(start);
        await _loaded(t, live);
        expect(preview, findsNothing);
        expect(state.get(levelKey), '3');
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'the memory example follows the Mnemonics mode without starting it',
    (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      LevelLadder.newScreen();
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
        'language': 'ru',
        'psygames_mnemonics_level_nzt48': '3',
      });
      final state = await SharedState.open();
      final before = state.snapshot();
      await t.pumpWidget(
        MaterialApp(home: HybridApp.native['/games/mnemonics']!(state)),
      );
      await _loaded(t, find.byKey(const Key('mnemonics-setup-field-words-3')));
      final numbers = find.byKey(const Key('mnemonics-mode-numbers'));
      await t.ensureVisible(numbers);
      await t.tap(numbers);
      await t.pump(const Duration(milliseconds: 300));
      expect(
        find.byKey(const Key('mnemonics-setup-field-numbers-3')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('mnemonics-setup-peg-word-0')),
        findsOneWidget,
      );
      final pegs = find.byKey(const Key('mnemonics-mode-pegs'));
      await t.ensureVisible(pegs);
      await t.tap(pegs);
      await t.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('mnemonics-setup-peg')), findsOneWidget);
      expect(find.byKey(const Key('mnemonics-peg-prompt')), findsNothing);
      expect(
        find.byKey(const Key('mnemonics-start')).hitTestable(),
        findsOneWidget,
      );
      expect(state.snapshot(), before);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets('Picture Pairs setup always reflects the chosen deck type', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    LevelLadder.newScreen();
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'nzt48',
      'language': 'ru',
      'psygames_picture_pairs_level_nzt48': '19',
    });
    final state = await SharedState.open();
    final before = state.snapshot();
    await t.pumpWidget(
      MaterialApp(home: HybridApp.native['/games/picture-pairs']!(state)),
    );
    final board = find.byKey(const Key('picture-pairs-setup-field'));
    await _loaded(t, board);
    final cards = find.descendant(
      of: board,
      matching: find.byType(PairCardView),
    );
    for (final mode in PairsMode.values) {
      final chip = find.byKey(Key('pp-mode-${mode.name}'));
      await t.ensureVisible(chip);
      await t.tap(chip);
      await t.pump(const Duration(milliseconds: 300));
      final actual = t.widgetList<PairCardView>(cards).toList();
      final bySymbol = <int, int>{};
      for (final card in actual) {
        bySymbol.update(card.card.symbol, (n) => n + 1, ifAbsent: () => 1);
        expect(card.onTap, isNull);
      }
      expect(bySymbol.values, isNotEmpty);
      expect(bySymbol.values, everyElement(mode == PairsMode.levels ? 3 : 2));
      expect(
        actual.map((c) => c.faces),
        everyElement(mode == PairsMode.levels ? PairsFaces.numbers : PairsFaces.pictures),
      );
      expect(find.byKey(const Key('pp-start')).hitTestable(), findsOneWidget);
      expect(state.snapshot(), before);
      expect(t.takeException(), isNull);
    }
  });
}
