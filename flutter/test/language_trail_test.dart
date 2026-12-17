import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/authored_trails/existing_cards.dart';
import 'package:psygames_flutter/games/languages/json_asset.dart';
import 'package:psygames_flutter/games/languages/trail/course.dart';
import 'package:psygames_flutter/games/languages/trail/progress.dart';
import 'package:psygames_flutter/games/languages/trail/screen.dart';
import 'package:psygames_flutter/games/vocab_srs/model.dart';
import 'package:psygames_flutter/games/vocab_srs/screen.dart';
import 'package:psygames_flutter/shell/arcade_announcer.dart';
import 'package:psygames_flutter/shell/authored_hub_trail.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TrailVoice implements ArcadeVoicePlayer {
  final cues = <ArcadeCue>[];

  @override
  Future<void> play(
    ArcadeCue cue,
    double volume,
    bool Function() current,
  ) async {
    if (current()) cues.add(cue);
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}

void main() {
  setUpAll(() async {
    await L.load('ru');
  });

  test('every fixed stage compiles for four study languages', () async {
    final course = await LanguageTrailCourse.load();
    expect(course.stages.map((s) => s.mode).toSet(), TrailMode.values.toSet());
    for (final target in course.targets) {
      for (final base in course.targets.where((lang) => lang != target)) {
        for (final stage in course.stages) {
          final first = course.prompts(stage, target, base);
          final next = course.prompts(stage, target, base);
          expect(first.map((p) => p.toJson()), next.map((p) => p.toJson()));
          for (final prompt in first) {
            if (stage.mode == TrailMode.anagrams) {
              final a = prompt.options.toList()..sort();
              final b = prompt.answer.characters.toList()..sort();
              expect(a, b);
              expect(prompt.options.join(), isNot(prompt.answer));
              expect(prompt.text.toUpperCase(), isNot(prompt.answer));
            } else {
              expect(
                prompt.options.where((c) => c == prompt.answer),
                hasLength(1),
              );
            }
          }
        }
      }
    }
  });

  testWidgets(
    'the real SRS home launches a complete chapter through all five modes',
    (t) async {
      await t.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => t.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({
        'language': 'ru',
        'psygames_active_profile': 'nzt48',
        'psygames_anagrams_level_nzt48': '8',
        'psygames_cloze_stars_nzt48': '{"2":3}',
      });
      final state = await SharedState.open();
      final voice = _TrailVoice();
      final effects = LevelResult.effects;
      addTearDown(() => LevelResult.effects = effects);
      final course = await LanguageTrailCourse.load();
      final key = LanguageTrailProgress.keyFor('nzt48', 'ru', 'en');
      await t.pumpWidget(
        ArcadeAnnouncerHost(
          state: state,
          player: voice,
          child: MaterialApp(
            home: VocabSrsScreen(
              state: state,
              vocabOverride: course.vocabulary,
            ),
          ),
        ),
      );
      final trail = find.byKey(const Key('srs-mode-levels'));
      for (var i = 0; i < 80 && trail.evaluate().isEmpty; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 12)),
        );
        await t.pump(const Duration(milliseconds: 25));
      }
      expect(find.byKey(const Key('vocab-start')), findsOneWidget);
      expect(trail.hitTestable(), findsOneWidget);
      await t.tap(find.byKey(const Key('srs-mode-levels')));
      for (
        var i = 0;
        i < 80 &&
            find.byKey(const Key('language-trail-start')).evaluate().isEmpty;
        i++
      ) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 12)),
        );
        await t.pump(const Duration(milliseconds: 25));
      }
      await t.pumpAndSettle();
      for (final (index, stage) in course.stages.indexed) {
        LevelResult.effects = index == 0;
        await t.tap(find.byKey(const Key('language-trail-start')));
        await t.pumpAndSettle();
        var attempt = LanguageTrailProgress.read(state, key).attempt!;
        expect(attempt.key, stage.key);
        while (true) {
          final round = attempt.current;
          expect(
            t.widget<Text>(find.byKey(const Key('trail-stimulus'))).data,
            round.text,
          );
          if (stage.mode == TrailMode.anagrams) {
            final used = <int>{};
            for (final letter in round.answer.characters) {
              final tile = round.options
                  .asMap()
                  .entries
                  .firstWhere((e) => e.value == letter && !used.contains(e.key))
                  .key;
              used.add(tile);
              await t.tap(find.byKey(ValueKey('letter-$tile')));
              await t.pumpAndSettle();
            }
            await t.tap(find.byKey(const Key('trail-submit')));
          } else {
            await t.tap(
              find.byKey(
                ValueKey('trail-answer-${round.options.indexOf(round.answer)}'),
              ),
            );
          }
          await t.pumpAndSettle();
          final progress = LanguageTrailProgress.read(state, key);
          if (progress.attempt == null) {
            expect(progress.stars[stage.key], 3);
            expect(find.byType(LevelResult), findsOneWidget);
            final result = t.widget<LevelResult>(find.byType(LevelResult));
            expect(result.earnedStars, 3);
            expect(
              result.recordedJourney?.to,
              index + 1 == course.stages.length ? null : index + 2,
            );
            expect(
              voice.cues.where((cue) => cue == ArcadeCue.playerWins),
              hasLength(index + 1),
            );
            await t.tap(find.byKey(const Key('level-result-next')));
            if (index == 0) {
              const journey = Key('level-advance-trail');
              for (
                var i = 0;
                i < 15 && find.byKey(journey).evaluate().isEmpty;
                i++
              ) {
                await t.pump(const Duration(milliseconds: 40));
              }
              expect(find.byKey(journey), findsOneWidget);
              for (
                var i = 0;
                i < 110 && find.byKey(journey).evaluate().isNotEmpty;
                i++
              ) {
                await t.pump(const Duration(milliseconds: 40));
              }
            }
            await t.pumpAndSettle();
            expect(find.byType(LevelResult), findsNothing);
            break;
          }
          attempt = progress.attempt!;
        }
      }
      expect(
        LanguageTrailProgress.read(state, key).stars,
        hasLength(course.stages.length),
      );
      expect(state.get('psygames_anagrams_level_nzt48'), '8');
      expect(state.get('psygames_cloze_stars_nzt48'), '{"2":3}');
      expect(find.byKey(const Key('language-trail-start')), findsNothing);
      await t.tap(find.byKey(const Key('srs-mode-free')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('vocab-start')), findsOneWidget);
      expect(find.byKey(const Key('language-trail-start')), findsNothing);
      expect(state.get(SharedState.gamePreferenceKey('vocab_srs_home_mode')), 'free');

      if (!const bool.fromEnvironment('PSYGAMES_LANGUAGE_PILOT')) {
        expect(state.get(deckKeyFor('ru', 'en')), contains('v:bread'));
      }
    },
  );

  for (final returning in [false, true]) {
    testWidgets(
      'pinned Words retries, walks three times and resumes (returning=$returning)',
      (t) async {
        await t.binding.setSurfaceSize(const Size(430, 930));
        addTearDown(() => t.binding.setSurfaceSize(null));
        GamePreset.clear();
        SharedPreferences.setMockInitialValues({
          'language': 'ru',
          'psygames_active_profile': 'nzt48',
          if (returning) 'psygames_anagrams_level_nzt48': '8',
          if (returning) 'psygames_cloze_stars_nzt48': '{"2":3}',
        });
        var state = await SharedState.open();
        final course = await LanguageTrailCourse.load();
        final key = LanguageTrailProgress.keyFor('nzt48', 'ru', 'en');
        final effects = LevelResult.effects;
        final auto = LevelResult.autoAdvance;
        final resolve = LevelTransition.resolve;
        LevelTransition.resolve = (route) =>
            HybridApp.native[HybridApp.routeOf(route)];
        LevelResult.effects = true;
        LevelResult.autoAdvance = true;
        addTearDown(() {
          LevelResult.effects = effects;
          LevelResult.autoAdvance = auto;
          LevelTransition.resolve = resolve;
        });
        final narrator = _TrailVoice();
        final navigator = GlobalKey<NavigatorState>();
        await t.pumpWidget(
          ArcadeAnnouncerHost(
            state: state,
            player: narrator,
            child: MaterialApp(navigatorKey: navigator, home: const Scaffold()),
          ),
        );
        final nav = navigator.currentState!;
        final start = find.byKey(const Key('language-trail-start'));
        final levelMap = find.byType(LevelSetupTrail);
        Future<void> waitFor(Finder finder) async {
          for (var i = 0; i < 80 && finder.evaluate().isEmpty; i++) {
            await t.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 12)),
            );
            await t.pump(const Duration(milliseconds: 25));
          }
          expect(finder, findsOneWidget);
        }

        Future<void> openPinnedCard() async {
          final selected = nav.push<HubCardTap>(
            MaterialPageRoute(
              builder: (_) => HybridApp.native['/games/words-hub']!(state),
            ),
          );
          final cardKey = ValueKey('hub-card-${wordsTrailCard.route}');
          final card = find.byKey(cardKey);
          await waitFor(card);
          await t.pumpAndSettle();
          expect(
            find
                .byWidgetPredicate(
                  (w) => w.key.toString().contains('hub-card-'),
                )
                .evaluate()
                .first
                .widget
                .key,
            cardKey,
          );
          await t.tap(card);
          await t.pumpAndSettle();
          final route = (await selected)!.route;
          expect(route, wordsTrailCard.route);
          nav.push<void>(
            MaterialPageRoute(builder: (_) => HybridApp.native[route]!(state)),
          );
          await waitFor(start);
          await t.pumpAndSettle();
        }

        await openPinnedCard();
        expect(t.widget<LevelSetupTrail>(levelMap).current, 1);
        await t.tap(start);
        await waitFor(find.byKey(const Key('trail-answer-0')));
        await t.pumpAndSettle();
        const host = 'words_hub_trail_ru_en';
        LanguageTrailProgress read(String task) => LanguageTrailProgress.read(
          state,
          LanguageTrailProgress.guestKey('nzt48', 'ru', 'en', host, task),
        );
        final first = read(course.stages.first.key).attempt!;
        final wrong = first.current.options.indexWhere(
          (c) => c != first.current.answer,
        );
        for (var i = 0; i < 3; i++) {
          await t.tap(find.byKey(ValueKey('trail-answer-$wrong')));
          await t.pumpAndSettle();
        }
        final result = find.byType(LevelResult);
        expect(t.widget<LevelResult>(result).passed, false);
        expect(AuthoredTrailProgress.read(state, 'nzt48', host), isEmpty);
        expect(GamePreset.isTransit, isTrue);
        await t.tap(find.byKey(const Key('level-result-next')));
        await waitFor(find.byKey(const Key('trail-answer-0')));
        await t.pumpAndSettle();
        expect(read(first.key).attempt?.key, first.key);
        expect(
          read(first.key).attempt?.prompts.map((p) => p.toJson()),
          first.prompts.map((p) => p.toJson()),
        );
        final map = find.byKey(const Key('level-advance-trail'));
        for (final stage in course.stages.take(3)) {
          expect(read(stage.key).attempt?.key, stage.key);
          while (read(stage.key).attempt?.key == stage.key) {
            final prompt = read(stage.key).attempt!.current;
            if (stage.mode == TrailMode.anagrams) {
              final used = <int>{};
              for (final letter in prompt.answer.characters) {
                final tile = prompt.options
                    .asMap()
                    .entries
                    .firstWhere(
                      (item) =>
                          item.value == letter && !used.contains(item.key),
                    )
                    .key;
                used.add(tile);
                await t.tap(find.byKey(ValueKey('letter-$tile')));
                await t.pump();
              }
              await t.tap(find.byKey(const Key('trail-submit')));
            } else {
              await t.tap(
                find.byKey(
                  ValueKey(
                    'trail-answer-${prompt.options.indexOf(prompt.answer)}',
                  ),
                ),
              );
            }
            await t.pump();
          }
          final victory = t.widget<LevelResult>(result);
          expect(victory.passed, true);
          expect(victory.recordedJourney, isNull);
          for (var tick = 0; tick < 120 && map.evaluate().isEmpty; tick++) {
            await t.pump(const Duration(milliseconds: 50));
          }
          expect(map, findsOneWidget);
          final cat = find.byKey(const Key('level-map-synapse'));
          final before = t.getCenter(cat);
          await t.pump(VictoryTrailTiming.departure);
          await t.pump(const Duration(milliseconds: 300));
          expect(t.getCenter(cat), isNot(before));
          for (var tick = 0; tick < 110 && map.evaluate().isNotEmpty; tick++) {
            await t.pump(const Duration(milliseconds: 50));
          }
          await t.pumpAndSettle();
          expect(result, findsNothing);
        }
        expect(
          narrator.cues,
          containsAllInOrder([
            ArcadeCue.roundLost,
            ArcadeCue.roundTwo,
            ArcadeCue.comeback,
            ArcadeCue.playerWins,
            ArcadeCue.playerWins,
          ]),
        );
        final fourth = course.stages
            .firstWhere((stage) => stage.mode == TrailMode.lexical)
            .key;
        expect(read(fourth).attempt?.key, fourth);
        final partial = read(fourth).attempt!.toJson();
        nav.pop();
        await t.pumpAndSettle();
        state = await SharedState.open();
        await openPinnedCard();
        expect(t.widget<LevelSetupTrail>(levelMap).current, 4);
        expect(AuthoredTrailProgress.read(state, 'nzt48', host), {
          for (final stage in course.stages.take(3))
            'language-course/${stage.key}': 3,
        });
        await t.tap(start);
        await waitFor(find.byKey(const Key('trail-answer-0')));
        await t.pumpAndSettle();
        expect(read(fourth).attempt?.toJson(), partial);
        expect(
          state.get(key),
          isNull,
          reason: 'standalone trail never updates the SRS trail',
        );
        expect(
          state.get('psygames_anagrams_level_nzt48'),
          returning ? '8' : null,
        );
        expect(
          state.get('psygames_cloze_stars_nzt48'),
          returning ? '{"2":3}' : null,
        );
        nav.pop();
        await t.pumpAndSettle();
      },
    );
  }

  testWidgets(
    'added level changes position while the old wheel and stars resume by key',
    (t) async {
      SharedPreferences.setMockInitialValues({
        'language': 'ru',
        'psygames_active_profile': 'nzt48',
      });
      final state = await SharedState.open();
      final bank = await loadJsonAsset(
        'assets/vocab/language-trail-levels.json',
      ) as Map<String, dynamic>;
      final data = await loadJsonAsset(
        'assets/levels/language-trail.json',
      ) as Map<String, dynamic>;
      final vocab =
          await loadJsonAsset('assets/vocab/translation-vocab.json') as List;
      final course = LanguageTrailCourse.fromJson(bank, data, vocab);
      final oldStage = course.stages.firstWhere(
        (s) => s.mode == TrailMode.anagrams,
      );
      final first = course.stages.first;
      final saved = LanguageTrailProgress(
        stars: {first.key: 2},
        attempt: TrailAttempt(
          key: oldStage.key,
          prompts: course.prompts(oldStage, 'en', 'ru'),
          tiles: const [1],
        ),
      );
      final key = LanguageTrailProgress.keyFor('nzt48', 'ru', 'en');
      await saved.save(state, key);

      (bank['modes']['anagrams'] as List).add({
        'id': 'market-extra-labels',
        'block': 1,
        'order': 25,
        'words': ['apple', 'juice', 'cheese'],
      });
      const newKey = 'anagrams/regular/market-extra-labels';
      (data['stages'] as List).insert(2, {
        'key': newKey,
        'block': 1,
        'order': 25,
      });
      final updated = LanguageTrailCourse.fromJson(bank, data, vocab);
      Future<void> open() async {
        await t.pumpWidget(
          MaterialApp(
            home: LanguageTrailScreen(state: state, course: updated),
          ),
        );
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('language-trail-start')));
        await t.pumpAndSettle();
      }

      await open();
      expect(find.text('хлеб'), findsOneWidget);
      expect(LanguageTrailProgress.read(state, key).attempt!.tiles, [1]);
      expect(LanguageTrailProgress.read(state, key).stars[first.key], 2);
      await t.tap(find.byKey(const Key('trail-clear')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('letter-0')));
      await t.pumpAndSettle();
      await t.pumpWidget(const SizedBox.shrink());
      await open();
      expect(LanguageTrailProgress.read(state, key).attempt!.tiles, [0]);
      expect(
        LanguageTrailProgress.read(state, key).nextIn(updated)!.key,
        oldStage.key,
      );

      // Every older board already passed, so the inserted board is the next
      // real round offered by the same map.
      await t.pumpWidget(const SizedBox.shrink());
      await LanguageTrailProgress(
        stars: {for (final stage in course.stages) stage.key: 3},
      ).save(state, key);
      await open();
      expect(LanguageTrailProgress.read(state, key).attempt!.key, newKey);
      expect(find.text('яблоко'), findsOneWidget);
      expect(find.byKey(const Key('letter-0')), findsOneWidget);
    },
  );
  testWidgets(
    'a selected course and its previous translation language survive a reopen',
    (t) async {
      SharedPreferences.setMockInitialValues({
        'language': 'ru',
        'psygames_active_profile': 'nzt48',
      });
      final state = await SharedState.open();
      final course = await LanguageTrailCourse.load();
      Future<void> open() async {
        await t.pumpWidget(
          MaterialApp(
            home: LanguageTrailScreen(state: state, course: course),
          ),
        );
        await t.pumpAndSettle();
      }

      await open();
      final languagePicker = find.byKey(const ValueKey('trail-language-en'));
      // The shared preview can push settings below the fold on short screens.
      await t.ensureVisible(languagePicker);
      await t.pumpAndSettle();
      expect(languagePicker.hitTestable(), findsOneWidget);
      await t.tap(languagePicker);
      await t.pumpAndSettle();
      await t.tap(find.text('Deutsch').last);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('language-trail-start')));
      await t.pumpAndSettle();
      expect(find.text('Brot'), findsOneWidget);
      expect(
        LanguageTrailProgress.read(
          state,
          LanguageTrailProgress.keyFor('nzt48', 'ru', 'en'),
        ).attempt,
        isNull,
      );
      await t.pumpWidget(const SizedBox.shrink());
      await state.set('language', 'es');
      await open();
      await t.tap(find.byKey(const Key('language-trail-start')));
      await t.pumpAndSettle();
      expect(find.text('Brot'), findsOneWidget);
      expect(find.text('хлеб'), findsOneWidget);
    },
  );
}
