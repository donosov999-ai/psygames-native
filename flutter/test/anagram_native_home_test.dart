import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/all_words_board.dart';
import 'package:psygames_flutter/games/anagrams/board.dart';
import 'package:psygames_flutter/games/anagrams/crossword_board.dart';
import 'package:psygames_flutter/games/anagrams/mode_switch.dart';
import 'package:psygames_flutter/games/anagrams/mode_thumbs.dart';
import 'package:psygames_flutter/games/anagrams/ring_board.dart';
import 'package:psygames_flutter/games/anagrams/word_lang.dart';
import 'package:psygames_flutter/games/languages/learning_profile.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hub_mode_picker.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/setup_scroll.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _classic = '/games/anagrams';
const _preview = Key('setup-level-trail');
const _start = Key('game-start');

String _route(AnagramMode mode) =>
    mode == AnagramMode.classic ? _classic : anagramModeRoute(mode);

String _id(AnagramMode mode) =>
    mode == AnagramMode.classic ? 'anagrams' : 'anagrams_${mode.name}';

Type _board(AnagramMode mode) => switch (mode) {
  AnagramMode.classic => AnagramBoard,
  AnagramMode.square => RingBoard,
  AnagramMode.all => AllWordsBoard,
  AnagramMode.cross => CrosswordBoard,
};

Future<void> _waitFor(
  WidgetTester tester,
  Finder finder, {
  bool settle = true,
}) async {
  await tester.runAsync(() async {
    for (var i = 0; i < 80 && finder.evaluate().isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 12));
      await tester.pump(const Duration(milliseconds: 35));
    }
  });
  if (settle) await tester.pumpAndSettle();
  expect(finder, findsOneWidget);
}

Future<void> _tap(WidgetTester tester, Finder control) async {
  await tester.ensureVisible(control);
  await tester.pumpAndSettle();
  expect(control.hitTestable(), findsOneWidget);
  await tester.tap(control);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => L.load('ru'));
  tearDown(GamePreset.clear);
  late SharedState state;

  setUp(() async {
    LevelLadder.newScreen();
    SharedPreferences.setMockInitialValues({
      'language': 'ru',
      'psygames_active_profile': 'kids',
      for (final (index, mode) in anagramModesInOrder.indexed) ...{
        'psygames_${_id(mode)}_level_kids': '2',
        'psygames_${_id(mode)}_stars_kids': '{"1":${1 + index % 3}}',
      },
    });
    state = await SharedState.open();
    if (languageLearningPilot) {
      final learning = LearningStore(state, now: DateTime.now);
      for (final lang in ['ru', 'en']) {
        await learning.setStart(lang, 0);
      }
    }
  });

  testWidgets(
    'one Words card, four mode settings and direct starts with distinct art and stars',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final navKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        MaterialApp(navigatorKey: navKey, home: const Scaffold()),
      );
      final nav = navKey.currentState!;
      final before = state.snapshot();
      for (final (index, mode) in anagramModesInOrder.indexed) {
        final route = _route(mode);
        for (final quick in [false, true]) {
          final beforeEntry = state.snapshot();
          final chosen = nav.push<HubCardTap>(
            MaterialPageRoute(
              builder: (_) => HybridApp.native['/games/words-hub']!(state),
            ),
          );
          final card = find.byKey(const Key('hub-card-$_classic'));
          await _waitFor(tester, card);
          for (final other in anagramModesInOrder.skip(1)) {
            expect(find.byKey(Key('hub-card-${_route(other)}')), findsNothing);
          }
          await _tap(tester, card);
          final picker = tester.widget<HubModePicker>(
            find.byType(HubModePicker),
          );
          expect(
            picker.options.map((o) => o.route),
            anagramModesInOrder.map(_route),
          );
          expect(
            picker.options.map((o) => o.levelKey),
            anagramModesInOrder.map(_id),
          );
          expect(picker.options[index].art, anagramModeThumb(mode, 'kids'));
          if (quick) {
            await _tap(tester, find.byKey(Key('hub-mode-$route')));
            await _tap(tester, find.byKey(const Key('hub-mode-play')));
          } else {
            await _tap(tester, find.byKey(Key('hub-mode-settings-$route')));
          }
          final entry = (await chosen)!;
          expect(entry.route, route);
          expect(entry.resumeMode, quick ? route : _classic);
          expect(entry.launchParams, quick ? {'auto': '1'} : isEmpty);
          GamePreset.set({
            ...HybridApp.queryOf(entry.route),
            ...entry.launchParams,
            'hubModePicked': '1',
          });
          LevelLadder.newScreen();
          final builder = HybridApp.native[HybridApp.routeOf(entry.route)]!;
          nav.push<void>(MaterialPageRoute(builder: (_) => builder(state)));
          final board = find.byType(_board(mode));
          if (quick) {
            await _waitFor(tester, board);
            expect(find.byKey(_start), findsNothing);
            expect(find.byType(GameSetupPreview), findsNothing);
            expect(find.byKey(const Key('anagram-mode-switch')), findsNothing);
          } else {
            final start = find.byKey(_start);
            await _waitFor(tester, start);
            final preview = find.byType(GameSetupPreview);
            final trail = find.byType(LevelSetupTrail);
            expect(board, findsNothing);
            expect(
              tester.widget<GameSetupPreview>(preview).art,
              anagramModeThumb(mode, 'kids'),
            );
            expect(tester.widget<LevelSetupTrail>(trail).current, 2);
            expect(tester.widget<LevelSetupTrail>(trail).stars, {
              1: 1 + index % 3,
            });
            expect(
              tester.getRect(preview).bottom,
              lessThan(tester.getRect(trail).top),
            );
            expect(
              find.byKey(const Key('anagram-setup-mode-classic')),
              findsNothing,
            );
            final startRect = tester.getRect(start);
            await tester.ensureVisible(
              find.byKey(const Key('anagram-setup-lang-en')),
            );
            await tester.pumpAndSettle();
            expect(tester.getRect(start), startRect);
            expect(start.hitTestable(), findsOneWidget);
            expect(state.snapshot(), beforeEntry, reason: 'gear is read-only');
          }
          nav.pop();
          await tester.pumpAndSettle();
          GamePreset.clear();
        }
      }
      expect(state.get(anagramWordLangKey('kids')), isNull);
      for (final mode in anagramModesInOrder) {
        for (final kind in ['level', 'stars']) {
          final key = 'psygames_${_id(mode)}_${kind}_kids';
          expect(
            state.get(key),
            before[key],
            reason: 'opening does not write $key',
          );
        }
      }
    },
  );

  for (final mode in anagramModesInOrder) {
    testWidgets(
      '${mode.name}: level and language choices stay a draft until Start',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(home: HybridApp.native[_route(mode)]!(state)),
        );
        final start = find.byKey(_start);
        await _waitFor(tester, start);
        await _tap(tester, find.byKey(const Key('level-node-1')));
        final trail = find.byType(LevelSetupTrail);
        expect(tester.widget<LevelSetupTrail>(trail).current, 1);
        await _tap(tester, find.byKey(const Key('anagram-setup-lang-en')));
        expect(state.get(anagramWordLangKey('kids')), isNull);
        expect(state.get('psygames_${_id(mode)}_level_kids'), '2');
        expect(find.byKey(_preview), findsOneWidget);

        await _tap(tester, start);
        await _waitFor(tester, find.byType(_board(mode)));
        expect(state.get(anagramWordLangKey('kids')), 'en');
        expect(state.get('psygames_${_id(mode)}_level_kids'), '2');
        expect(find.byKey(_preview), findsNothing);
      },
    );
  }

  for (final revealLast in [false, true]) {
    testWidgets(
      'square: ${revealLast ? 'revealed last word does not unlock' : 'solved words unlock after saving'}',
      (tester) async {
        LevelResult.effects = true;
        addTearDown(() => LevelResult.effects = false);
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final route = _route(AnagramMode.square);
        await tester.pumpWidget(
          MaterialApp(home: HybridApp.native[route]!(state)),
        );
        final start = find.byKey(_start);
        await _waitFor(tester, start);
        await _tap(tester, start);
        final board = find.byType(RingBoard);
        await _waitFor(tester, board);
        final deal = tester.widget<RingBoard>(board);
        for (final word in deal.ring.words.take(revealLast ? 3 : 4)) {
          final used = <int>{};
          for (final letter in word.toUpperCase().characters) {
            final index = deal.letters.indexed
                .firstWhere(
                  (tile) =>
                      tile.$2.toUpperCase() == letter &&
                      !used.contains(tile.$1),
                )
                .$1;
            used.add(index);
            await tester.tap(find.byKey(ValueKey('letter-$index')));
            await tester.pump();
          }
          await tester.tap(find.byKey(const Key('ring-check')));
          await tester.runAsync(() async {
            for (
              var i = 0;
              i < 50 && tester.widget<RingBoard>(board).picked.isNotEmpty;
              i++
            ) {
              await Future<void>.delayed(const Duration(milliseconds: 12));
              await tester.pump();
            }
          });
          await tester.pump();
        }
        if (revealLast) {
          final hint = find.byTooltip(L.t('btn_hint')).hitTestable();
          expect(hint, findsOneWidget);
          await tester.tap(hint);
        }
        final outcome = find.byType(LevelResult);
        await _waitFor(tester, outcome, settle: false);
        final result = tester.widget<LevelResult>(outcome);
        final trail = find.byKey(const Key('level-advance-trail'));
        if (revealLast) {
          expect(result.report, isNotNull);
          expect(state.get('psygames_anagrams_square_level_kids'), '2');
          expect(state.get('psygames_anagrams_square_stars_kids'), '{"1":2}');
          expect(trail, findsNothing);
          await _tap(tester, find.byKey(const Key('level-result-next')));
          expect(tester.widget<RingBoard>(board).solved, isEmpty);
          expect(state.get('psygames_anagrams_square_level_kids'), '2');
        } else {
          expect(result.passed, isTrue);
          expect(result.advanceLadder!.lastUnlock?.from, 2);
          expect(result.advanceLadder!.lastUnlock?.to, 3);
          expect(state.get('psygames_anagrams_square_level_kids'), '3');
          expect(
            jsonDecode(state.get('psygames_anagrams_square_stars_kids')!)['2'],
            greaterThan(0),
          );
          expect(
            find.byKey(const Key('level-victory-overlay')),
            findsOneWidget,
          );
          await tester.pump(const Duration(seconds: 1));
          expect(
            find.byKey(const Key('level-victory-overlay')),
            findsOneWidget,
          );
          await tester.pump(VictoryTrailTiming.result);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          expect(trail, findsOneWidget);
          expect(find.byKey(const Key('level-map-synapse')), findsOneWidget);
        }
      },
    );
  }
}
