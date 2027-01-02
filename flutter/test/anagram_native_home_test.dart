import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/all_words_board.dart';
import 'package:psygames_flutter/games/anagrams/board.dart';
import 'package:psygames_flutter/games/anagrams/crossword_board.dart';
import 'package:psygames_flutter/games/anagrams/model.dart';
import 'package:psygames_flutter/games/anagrams/mode_switch.dart';
import 'package:psygames_flutter/games/anagrams/mode_thumbs.dart';
import 'package:psygames_flutter/games/anagrams/options.dart';
import 'package:psygames_flutter/games/anagrams/ring.dart';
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

import 'support/victory_probe.dart';

import 'package:psygames_flutter/shell/setup_scroll.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/games/anagrams/course/model.dart'
    show anagramCourseContentVersion;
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
  // Не в [anagramModesInOrder]: карточка раздела его не показывает (своя настройка без лестницы).
  AnagramMode.guess => throw StateError('guess is not a hub-card mode'),
};

Finder _example(AnagramMode mode, String lang, int level) =>
    find.byKey(Key('anagram-example-${mode.name}-$lang-$level'));

// Changing the preview can start an asset read. Yield to real IO while pumping
// frames so an animated loading state cannot trap a fake-clock settle on CI.
Future<void> _settle(WidgetTester tester, String action) async {
  final settled = await tester.runAsync(() async {
    for (var i = 0; i < 160; i++) {
      await tester.pump(const Duration(milliseconds: 35));
      if (!tester.binding.hasScheduledFrame) return true;
      await Future<void>.delayed(const Duration(milliseconds: 15));
    }
    return false;
  });
  expect(settled, isTrue, reason: 'Anagram screen did not settle: $action');
}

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
  if (settle) await _settle(tester, 'waiting for $finder');
  expect(finder, findsOneWidget);
}

Future<void> _tap(WidgetTester tester, Finder control) async {
  await tester.ensureVisible(control);
  await _settle(tester, 'scrolling to $control');
  expect(control.hitTestable(), findsOneWidget);
  await tester.tap(control);
  await _settle(tester, 'tapping $control');
}

void main() => _registerAnagramHomeTests(hubRoundTrips: false);

// Keep the eight full hub/preview/start round trips in a separate
// flutter_tester process. Linux CI reached the next case and then the test
// device died with SIGSEGV on two consecutive runs. The same cases still
// run in the default suite, with their own real bundled assets and state.
void anagramHubEntryTests() => _registerAnagramHomeTests(hubRoundTrips: true);

void _registerAnagramHomeTests({required bool hubRoundTrips}) {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await L.load('ru');
    // Load the real packaged dictionaries before entering the widget test's
    // fake-clock zone. Cold parsing is checked by the separate asset tests.
    for (final language in ['ru', 'en']) {
      await WordBank.load(language);
      await AnagramWordThemes.load(language);
      await RingPacks.load(language);
    }
  });
  tearDown(GamePreset.clear);
  late SharedState state;

  setUp(() async {
    LevelLadder.newScreen();
    SharedPreferences.setMockInitialValues({
      'language': 'ru',
      'psygames_active_profile': 'kids',
      for (final (index, mode) in anagramModesInOrder.indexed) ...{
        'psygames_${_id(mode)}_level___shared__': '2',
        'psygames_${_id(mode)}_stars___shared__': '{"1":${1 + index % 3}}',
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

  if (hubRoundTrips) {
    testWidgets(
      'one Words card, original passive mode fields, stars and direct starts',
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
              expect(
                find.byKey(Key('hub-card-${_route(other)}')),
                findsNothing,
              );
            }
            await _tap(tester, card);
            final picker = tester.widget<HubModePicker>(
              find.byType(HubModePicker),
            );
            expect(
              picker.options.map((o) => o.route),
              unorderedEquals([
                ...anagramModesInOrder.map(_route),
                '/games/anagrams?mode=links',
                '/games/anagrams?mode=linked-grid',
                '/games/anagrams?mode=honeycomb',
                '/games/anagrams?mode=hexa',
                '/games/anagrams?course=native',
                '/games/anagrams?course=foreign',
                '/games/anagrams?mode=shared-rack',
                '/games/anagrams?mode=twin-guess',
                '/games/anagrams?mode=clue-bank',
                '/games/anagrams?mode=link-bank',
                '/games/anagrams?mode=spare-tile',
                '/games/anagrams?mode=repeat-edit',
              ]),
            );
            expect(
              picker.options.map((o) => o.levelKey),
              unorderedEquals([
                ...anagramModesInOrder.map(_id),
                // This profile uses Russian assignments. Classic keeps its
                // historical IDs; the authored modes have isolated RU banks.
                'anagrams_links_ru',
                'anagrams_linked_grid_ru',
                'anagrams_honeycomb_ru',
                'anagrams_hexa_words_ru',
                'anagrams-course-native-ru-ru-none-$anagramCourseContentVersion',
                'anagrams-course-foreign-ru-en-none-$anagramCourseContentVersion',
                'words_championship_sharedRack_ru',
                'words_championship_twinGuess_ru',
                'words_championship_classicBank_ru',
                'words_championship_linksBank_ru',
                'words_championship_spareTile_ru',
                'words_championship_repeatedEdit_ru',
              ]),
            );
            expect(
              picker.options.singleWhere((option) => option.route == route).art,
              anagramModeThumb(mode, 'kids'),
            );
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
              expect(
                find.byKey(const Key('anagram-mode-switch')),
                findsNothing,
              );
            } else {
              final start = find.byKey(_start);
              await _waitFor(tester, start);
              final preview = find.byType(GameSetupPreview);
              final sample = _example(mode, 'ru', 2);
              await _waitFor(tester, sample);
              final trail = find.byType(LevelSetupTrail);
              expect(
                find.descendant(of: sample, matching: board),
                findsOneWidget,
              );
              expect(tester.widget<GameSetupPreview>(preview).art, isNull);
              expect(
                find.ancestor(of: sample, matching: find.byType(IgnorePointer)),
                findsWidgets,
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
              await _settle(tester, 'scrolling to language settings');
              expect(tester.getRect(start), startRect);
              expect(start.hitTestable(), findsOneWidget);
              expect(
                state.snapshot(),
                beforeEntry,
                reason: 'gear is read-only',
              );
            }
            nav.pop();
            await _settle(tester, 'returning from the game');
            GamePreset.clear();
          }
        }
        expect(state.get(anagramWordLangKey('kids')), isNull);
        for (final mode in anagramModesInOrder) {
          for (final kind in ['level', 'stars']) {
            final key = 'psygames_${_id(mode)}_${kind}___shared__';
            expect(
              state.get(key),
              before[key],
              reason: 'opening does not write $key',
            );
          }
        }
      },
    );
    return;
  }

  for (final mode in anagramModesInOrder) {
    testWidgets(
      '${mode.name}: level and language choices stay a draft until Start',
      (tester) async {
        tester.view.physicalSize = const Size(312, 650);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          MaterialApp(home: HybridApp.native[_route(mode)]!(state)),
        );
        final start = find.byKey(_start);
        await _waitFor(tester, start);
        final initial = _example(mode, 'ru', 2);
        await _waitFor(tester, initial);
        final before = state.snapshot();
        await tester.tapAt(tester.getCenter(initial));
        await tester.pump(const Duration(seconds: 20));
        expect(state.snapshot(), before);
        expect(initial, findsOneWidget);
        await _tap(tester, find.byKey(const Key('level-node-1')));
        final trail = find.byType(LevelSetupTrail);
        expect(tester.widget<LevelSetupTrail>(trail).current, 1);
        await _tap(tester, find.byKey(const Key('anagram-setup-lang-en')));
        expect(state.get(anagramWordLangKey('kids')), isNull);
        expect(state.get('psygames_${_id(mode)}_level___shared__'), '2');
        expect(find.byKey(_preview), findsOneWidget);
        final changed = _example(mode, 'en', 1);
        await _waitFor(tester, changed);
        expect(initial, findsNothing);

        await _tap(tester, start);
        await _waitFor(
          tester,
          find.byElementPredicate(
            (e) =>
                e.widget.runtimeType == _board(mode) &&
                e.findAncestorWidgetOfExactType<GameSetupPreview>() == null,
          ),
        );
        expect(state.get(anagramWordLangKey('kids')), 'en');
        expect(state.get('psygames_${_id(mode)}_level___shared__'), '2');
        expect(find.byKey(_preview), findsNothing);
      },
    );
  }

  if (languageLearningPilot) {
    for (final (mode, lang) in [
      (AnagramMode.classic, 'ja'),
      for (final lang in ['zh', 'hi']) (AnagramMode.all, lang),
      for (final lang in ['ar', 'zh', 'hi']) (AnagramMode.cross, lang),
      for (final lang in ['ar', 'ja', 'zh', 'hi']) (AnagramMode.square, lang),
    ]) {
      testWidgets(
        '${mode.name} has a generated $lang sample without a course',
        (tester) async {
          GamePreset.set({'targetLang': lang});
          final before = state.snapshot();
          await tester.pumpWidget(
            MaterialApp(home: HybridApp.native[_route(mode)]!(state)),
          );
          final field = _example(mode, lang, 2);
          await _waitFor(tester, field);
          expect(
            find.descendant(of: field, matching: find.byType(_board(mode))),
            findsOneWidget,
          );
          expect(state.snapshot(), before);
          expect(tester.takeException(), isNull);
        },
      );
    }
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
          expect(state.get('psygames_anagrams_square_level___shared__'), '2');
          expect(
            state.get('psygames_anagrams_square_stars___shared__'),
            '{"1":2}',
          );
          expect(trail, findsNothing);
          await _tap(tester, find.byKey(const Key('level-result-next')));
          expect(tester.widget<RingBoard>(board).solved, isEmpty);
          expect(state.get('psygames_anagrams_square_level___shared__'), '2');
        } else {
          expect(result.passed, isTrue);
          expect(result.advanceLadder!.lastUnlock?.from, 2);
          expect(result.advanceLadder!.lastUnlock?.to, 3);
          expect(state.get('psygames_anagrams_square_level___shared__'), '3');
          expect(
            jsonDecode(
              state.get('psygames_anagrams_square_stars___shared__')!,
            )['2'],
            greaterThan(0),
          );
          await finishVictoryCelebration(tester);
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
