import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/hub_group.dart';
import 'package:psygames_flutter/games/anagrams/board.dart';
import 'package:psygames_flutter/games/anagrams/screen.dart';
import 'package:psygames_flutter/games/cloze/screen.dart';
import 'package:psygames_flutter/games/languages/trail/course.dart';
import 'package:psygames_flutter/games/languages/trail/progress.dart';
import 'package:psygames_flutter/games/languages/trail/words_sources.dart';
import 'package:psygames_flutter/games/languages/trail/words_steps.dart';
import 'package:psygames_flutter/games/lexical_decision/screen.dart';
import 'package:psygames_flutter/games/semantic_sort/basket_field.dart';
import 'package:psygames_flutter/games/semantic_sort/screen.dart';
import 'package:psygames_flutter/games/vocab_srs/model.dart' show deckKeyFor;
import 'package:psygames_flutter/games/vocab_srs/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/authored_hub_trail.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_rules.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail_checkpoint.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _words = 'words_hub_trail_ru_en';
const _profile = 'nzt48';
const _story = 'story-recall/standard/l1';
const _fluency = 'phonemic-fluency/letter/60s';
const _captureDir = String.fromEnvironment('PSYGAMES_WORDS_CAPTURE_DIR');

Future<void> _capture(WidgetTester t, GlobalKey frame, String name) async {
  if (_captureDir.isEmpty) return;
  await t.runAsync(() async {
    await Future.wait([
      for (final element in find.byType(Image).evaluate())
        if ((element.widget as Image).image is AssetImage ||
            (element.widget as Image).image is ExactAssetImage)
          precacheImage((element.widget as Image).image, element),
    ]);
    await t.pump();
    final boundary =
        frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('$_captureDir/$name.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(data!.buffer.asUint8List());
    } finally {
      image.dispose();
    }
  });
}

Future<void> _until(WidgetTester t, String key) async {
  final widget = find.byKey(Key(key));
  await t.runAsync(() async {
    for (var i = 0; i < 100 && widget.evaluate().isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await t.pump(const Duration(milliseconds: 30));
    }
  });
  expect(widget, findsOneWidget);
}

Future<void> _tap(WidgetTester t, String key) async {
  await t.tap(find.byKey(Key(key)));
  await t.pump();
}

Future<void> _walk(WidgetTester t) async {
  final victory = find.byWidgetPredicate(
    (widget) =>
        widget is LevelResult && (widget.report?.goalMet ?? widget.passed),
  );
  for (var i = 0; i < 30 && victory.evaluate().isEmpty; i++) {
    await t.pump(const Duration(milliseconds: 20));
  }
  expect(victory, findsOneWidget);
  await t.pump(LevelTransition.closeDelay);
  await _until(t, 'level-advance-trail');
  final cat = find.byKey(const Key('level-map-synapse'));
  final origin = t.getCenter(cat);
  await t.pump(VictoryTrailTiming.departure);
  await t.pump(const Duration(milliseconds: 300));
  expect(t.getCenter(cat), isNot(origin));
  for (var i = 0; i < 48 && cat.evaluate().isNotEmpty; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  expect(cat, findsNothing);
}

void main() {
  setUpAll(() async {
    await L.load('ru');
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    final font = File('/System/Library/Fonts/Supplemental/Arial.ttf');
    if (font.existsSync()) {
      final bytes = (await font.readAsBytes()).buffer.asByteData();
      for (final family in ['Roboto', '.SF Pro Text']) {
        await (FontLoader(family)..addFont(Future.value(bytes))).load();
      }
    }
  });

  Future<NavigatorState> open(
    WidgetTester t,
    SharedState s,
    String hub,
    String route, {
    GlobalKey? captureFrame,
  }) async {
    final resolve = LevelTransition.resolve;
    final time = gameWallMs;
    final effects = LevelResult.effects;
    LevelTransition.resolve = (url) => HybridApp.native[HybridApp.routeOf(url)];
    LevelResult.effects = true;
    gameWallMs = () => t.binding.clock.now().millisecondsSinceEpoch;
    addTearDown(() {
      LevelTransition.resolve = resolve;
      LevelResult.effects = effects;
      gameWallMs = time;
      GamePreset.clear();
    });
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final key = GlobalKey<NavigatorState>();
    final frame = captureFrame ?? GlobalKey();
    await t.pumpWidget(
      RepaintBoundary(
        key: frame,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          navigatorKey: key,
          home: const Scaffold(),
        ),
      ),
    );
    final nav = key.currentState!;
    final tapped = nav.push<HubCardTap>(
      MaterialPageRoute(builder: (_) => HybridApp.native[hub]!(s)),
    );
    final card = 'hub-card-$route';
    await _until(t, card);
    await t.pumpAndSettle();
    expect(
      t.allWidgets
          .firstWhere((w) => (w.key?.toString() ?? '').contains('hub-card-'))
          .key,
      Key(card),
    );
    await _tap(t, card);
    await t.pumpAndSettle();
    expect((await tapped)?.route, route);
    nav.push<void>(
      MaterialPageRoute(builder: (_) => HybridApp.native[route]!(s)),
    );
    await _until(t, 'hub-trail-settings');
    await t.pumpAndSettle();
    await _capture(
      t,
      frame,
      route == '/games/words-trail' ? 'words-map' : 'languages-map',
    );
    return nav;
  }

  testWidgets(
    'Words launches timed fluency and story, restores drafts and advances via Synapse',
    (t) async {
      final source = LanguageTrailProgress.keyFor(_profile, 'ru', 'en');
      final deck = deckKeyFor('ru', 'en');
      SharedPreferences.setMockInitialValues({
        'language': 'ru',
        'psygames_active_profile': _profile,
        'psygames_story_recall_level_nzt48': '12',
        'psygames_phonemic_fluency_level_nzt48': '6',
        deck: 'keep exact SRS bytes',
      });
      final state = await SharedState.open();
      final frame = GlobalKey();
      final nav = await open(
        t,
        state,
        '/games/words-hub',
        '/games/words-trail',
        captureFrame: frame,
      );
      Future<void> start(String key) async {
        await _tap(t, 'language-trail-start');
        await _until(t, key);
        await t.pumpAndSettle();
      }

      Future<void> resume(String key) async {
        nav.pop();
        await t.pumpAndSettle();
        await start(key);
      }

      await _tap(t, 'hub-trail-settings');
      await t.pumpAndSettle();
      await _capture(t, frame, 'words-settings-default');
      // Список строится по мере прокрутки, а без Arial (Linux) строки выше и последняя
      // игра остаётся за краем. Высокое окно показывает состав целиком на любой машине.
      final phone = t.view.physicalSize;
      t.view.physicalSize = Size(phone.width, phone.height * 6);
      await t.pumpAndSettle();
      final options = t
          .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
          .toList();
      // Семь прежних игр и каждая словесная игра, у которой есть банк для этого языка.
      expect(
        options,
        hasLength(7 + wordsHubCards('ru', trailLanguage: 'ru').length),
      );
      expect(
        options.map((option) => option.key),
        contains(const ValueKey('trail-settings-game-/games/word-connections')),
      );
      bool typingGame(CheckboxListTile option) {
        final id = option.key.toString();
        return id.contains('/games/story-recall') ||
            id.contains('/games/phonemic-fluency');
      }

      for (final option in options) {
        expect(option.value, typingGame(option) ? isFalse : isTrue);
      }
      for (final option in options.where(typingGame)) {
        final item = find.byKey(option.key!);
        await t.ensureVisible(item);
        await t.tap(item);
        await t.pump();
      }
      for (final option in options.where((option) => !typingGame(option))) {
        final item = find.byKey(option.key!);
        await t.ensureVisible(item);
        await t.tap(item);
        await t.pump();
      }
      expect(
        t
            .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
            .where((option) => option.value == true)
            .map((option) => option.key.toString()),
        unorderedEquals([
          contains('/games/story-recall'),
          contains('/games/phonemic-fluency'),
        ]),
      );
      await _tap(t, 'trail-settings-apply');
      t.view.physicalSize = phone;
      await t.pumpAndSettle();
      await start('pf-input');
      expect(GamePreset.str('trailTask'), _fluency);
      TrailCheckpoint saved(String id) => TrailCheckpoint.forTask(
        state,
        profile: _profile,
        host: _words,
        id: id,
      );
      final letter = saved(_fluency).read()!['letter'] as String;
      final word = '${letter.toLowerCase()}ace';
      await t.enterText(find.byKey(const Key('pf-input')), word);
      await _tap(t, 'pf-add');
      await t.pump(const Duration(seconds: 20));
      await t.enterText(find.byKey(const Key('pf-input')), 'draft');
      await t.pump();
      await resume('pf-input');
      expect(
        t.widget<TextField>(find.byKey(const Key('pf-input'))).controller!.text,
        'draft',
      );
      expect(saved(_fluency).read()?['words'], [
        [word, isA<int>()],
      ]);
      expect(saved(_fluency).read()!['elapsed'], greaterThanOrEqualTo(20000));
      await t.pump(const Duration(seconds: 42));
      await t.pump();
      await _walk(t);
      await _until(t, 'story-read-done');
      await t.pumpAndSettle();
      expect(GamePreset.str('trailTask'), _story);
      await _tap(t, 'story-read-done');
      await _tap(t, 'story-ready');
      await t.enterText(find.byKey(const Key('story-recall1')), 'first draft');
      await t.pump();
      await resume('story-recall1');
      expect(
        t
            .widget<TextField>(find.byKey(const Key('story-recall1')))
            .controller!
            .text,
        'first draft',
      );
      await _tap(t, 'story-done');
      await _tap(t, 'story-ready');
      await t.enterText(find.byKey(const Key('story-recall2')), 'second draft');
      await _tap(t, 'story-done');
      await t.pump();
      await _walk(t);
      expect(GamePreset.str('trailTask'), 'phonemic-fluency/letter/90s');
      expect(AuthoredTrailProgress.read(state, _profile, _words).keys, [
        _fluency,
        _story,
      ]);
      expect(saved(_fluency).read(), isNull);
      expect(saved(_story).read(), isNull);
      expect(state.get(source), isNull);
      expect(state.get(deck), 'keep exact SRS bytes');
      expect(state.get('psygames_story_recall_level_nzt48'), '12');
      expect(state.get('psygames_phonemic_fluency_level_nzt48'), '6');
      nav.pop();
      await t.pumpAndSettle();
    },
  );

  testWidgets(
    'Words saves a bilingual pair and passes it to the running game',
    (t) async {
      SharedPreferences.setMockInitialValues({
        'language': 'ru',
        'psygames_active_profile': _profile,
      });
      final state = await SharedState.open();
      final frame = GlobalKey();
      await open(
        t,
        state,
        '/games/words-hub',
        '/games/words-trail',
        captureFrame: frame,
      );
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await t.pump();
      final toggle = find.byKey(const Key('words-trail-bilingual'));
      await t.ensureVisible(toggle);
      await t.pumpAndSettle();
      expect(t.widget<SwitchListTile>(toggle).value, isFalse);
      await t.tap(toggle);
      await t.pumpAndSettle();
      expect(t.widget<SwitchListTile>(toggle).value, isTrue);
      expect(
        state.get(SharedState.gamePreferenceKey('words_trail_bilingual_v1')),
        '1',
      );
      final second = find.byKey(const Key('words-trail-lang2-es'));
      await t.ensureVisible(second);
      await t.pumpAndSettle();
      await t.tap(second.hitTestable());
      await t.pumpAndSettle();
      await t.tap(find.text('DE').last);
      await t.pumpAndSettle();
      expect(
        state.get(SharedState.gamePreferenceKey('words_trail_second_v1')),
        'de',
      );
      await _capture(t, frame, 'words-map-bilingual-en-de');
      await _tap(t, 'language-trail-start');
      await t.pumpAndSettle();
      await _capture(t, frame, '01b-vocab-srs-bilingual-en-de');
      expect(find.byType(VocabSrsScreen), findsOneWidget);
      expect(GamePreset.str('sourceLang'), 'ru');
      expect(GamePreset.str('targetLang'), 'en');
      expect(GamePreset.str('lang2'), 'de');
      expect(GamePreset.str('bilingual'), '1');
    },
  );

  testWidgets(
    'Words completes the legacy anagram on level 3 and switches game at batch 1',
    (t) async {
      SharedPreferences.setMockInitialValues({
        'language': 'ru',
        'psygames_active_profile': _profile,
        'sound': '0',
      });
      final state = await SharedState.open();
      final course = await LanguageTrailCourse.load();
      final stage = course.stages[2];
      final task = languageCourseTaskId(stage.key);
      final prompts = course.prompts(stage, 'en', 'ru');
      final legacyKey = LanguageTrailProgress.keyFor(_profile, 'ru', 'en');
      await LanguageTrailProgress(
        stars: {course.stages[0].key: 2, course.stages[1].key: 3},
        attempt: TrailAttempt(key: stage.key, prompts: prompts, index: 1),
      ).save(state, legacyKey);
      final snapshot = state.get(legacyKey);
      final nav = await open(
        t,
        state,
        '/games/words-hub',
        '/games/words-trail',
      );
      final map = find.byType(LevelSetupTrail);
      expect(t.widget<LevelSetupTrail>(map).current, 3);
      await _tap(t, 'language-trail-start');
      await _until(t, 'letter-0');
      expect(GamePreset.str('trailTask'), task);
      for (final prompt in prompts) {
        expect(find.text(prompt.text), findsOneWidget);
        final board = t.widget<AnagramBoard>(find.byType(AnagramBoard));
        expect(board.target, prompt.answer);
        final used = <int>{};
        for (final letter in prompt.answer.characters) {
          final index = board.letters.indexed
              .firstWhere((e) => e.$2 == letter && !used.contains(e.$1))
              .$1;
          used.add(index);
          await _tap(t, 'letter-$index');
        }
        await t.pumpAndSettle();
      }
      await _walk(t);
      await t.pumpAndSettle();
      final stars = AuthoredTrailProgress.read(state, _profile, _words);
      expect(stars[task], greaterThan(0));
      expect(GamePreset.str('trailTask'), isNot(task));
      expect(
        find.byType(AnagramsScreen),
        findsNothing,
        reason: 'One level per game: a different enabled game is next',
      );
      expect(find.byType(LexicalDecisionScreen), findsOneWidget);
      nav.pop();
      await t.pumpAndSettle();
      expect(
        t.widget<LevelSetupTrail>(map).current,
        4,
        reason: 'Imported attempt must not send Start back to finished #3',
      );
      expect(state.get(legacyKey), snapshot);
    },
  );

  testWidgets(
    'Words continues beyond the old map with a longer anagram and real next game level',
    (t) async {
      SharedPreferences.setMockInitialValues({
        'language': 'ru',
        'psygames_active_profile': _profile,
        'sound': '0',
      });
      final state = await SharedState.open();
      final course = await LanguageTrailCourse.load();
      final oldStars = {
        for (final (index, stage) in course.stages.indexed)
          languageCourseTaskId(stage.key): index.isEven ? 2 : 3,
      };
      await state.set(
        AuthoredTrailProgress.key(_profile, _words),
        jsonEncode(oldStars),
      );
      final nav = await open(
        t,
        state,
        '/games/words-hub',
        '/games/words-trail',
      );
      final setup = t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail));
      expect(setup.last, greaterThan(50));
      expect(setup.current, 9);
      expect(setup.stars.values, oldStars.values);
      await _tap(t, 'language-trail-start');
      await _until(t, 'letter-0');
      final board = wordsAnagramBoards.first;
      final task = languageCourseTaskId(board.key);
      expect(GamePreset.str('trailTask'), task);
      final prompts = course.prompts(board, 'en', 'ru');
      expect(prompts, hasLength(4));
      for (final p in prompts) {
        final view = t.widget<AnagramBoard>(find.byType(AnagramBoard));
        expect(view.target, p.answer);
        final used = <int>{};
        for (final letter in p.answer.characters) {
          final index = view.letters.indexed
              .firstWhere((e) => e.$2 == letter && !used.contains(e.$1))
              .$1;
          used.add(index);
          await _tap(t, 'letter-$index');
        }
        await t.pumpAndSettle();
      }
      await _walk(t);
      for (var i = 0; i < 10 && GamePreset.str('lvl').isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(AnagramsScreen), findsNothing);
      expect(GamePreset.str('trailTask'), startsWith('words-native-v1/'));
      expect(
        GamePreset.str('lvl'),
        '1',
        reason: 'load the next game’s own starting rule, not position 10',
      );
      final saved = AuthoredTrailProgress.read(state, _profile, _words);
      expect(saved[task], greaterThan(0));
      for (final entry in oldStars.entries) {
        expect(saved[entry.key], entry.value);
      }
      nav.pop();
      await t.pumpAndSettle();
      expect(
        t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).current,
        10,
      );
    },
  );

  testWidgets(
    'Words copies a reached legacy board without changing SRS progress',
    (t) async {
      SharedPreferences.setMockInitialValues({
        'language': 'ru',
        'psygames_active_profile': _profile,
      });
      final state = await SharedState.open();
      final course = await LanguageTrailCourse.load();
      final board = course.stages[2];
      final key = LanguageTrailProgress.keyFor(_profile, 'ru', 'en');
      final progress = LanguageTrailProgress(
        stars: {course.stages[0].key: 2, course.stages[1].key: 3},
        attempt: TrailAttempt(
          key: board.key,
          prompts: course.prompts(board, 'en', 'ru'),
          index: 1,
        ),
      );
      await progress.save(state, key);
      final before = state.get(key);
      final nav = await open(
        t,
        state,
        '/games/words-hub',
        '/games/words-trail',
      );
      final map = t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail));
      expect(map.current, 3);
      expect(map.stars, {1: 2, 2: 3});
      final guest = LanguageTrailProgress.guestKey(
        _profile,
        'ru',
        'en',
        _words,
        board.key,
      );
      expect(
        LanguageTrailProgress.read(state, guest).attempt?.toJson(),
        progress.attempt?.toJson(),
      );
      expect(state.get(key), before);
      nav.pop();
      await t.pumpAndSettle();
    },
  );

  testWidgets(
    'Languages shows both child rosters and owns a different attempt',
    (t) async {
      SharedPreferences.setMockInitialValues({
        'language': 'ru',
        'psygames_active_profile': _profile,
      });
      final state = await SharedState.open();
      final nav = await open(
        t,
        state,
        '/games/languages-hub',
        '/games/languages-trail',
      );
      await _tap(t, 'hub-trail-settings');
      await t.pumpAndSettle();
      for (final slug in [
        'vocab-srs',
        'semantic-sort',
        'cloze',
        'lexical-decision',
        'anagrams',
        'phonemic-fluency',
        'story-recall',
        'phoneme-pairs',
        'chinese-tones',
        'pseudoword-echo',
        'dictation',
        'rhythm-pitch',
      ]) {
        final finder = find.byKey(Key('trail-settings-game-/games/$slug'));
        if (finder.evaluate().isEmpty) {
          await t.scrollUntilVisible(
            finder,
            210,
            scrollable: find
                .descendant(
                  of: find.byType(BottomSheet),
                  matching: find.byType(Scrollable),
                )
                .first,
          );
        }
        await t.ensureVisible(finder);
        expect(t.widget<CheckboxListTile>(finder).value, isTrue);
        if (slug != 'story-recall') {
          await t.tap(finder);
          await t.pump();
        }
      }
      await _tap(t, 'trail-settings-apply');
      await t.pumpAndSettle();
      await _tap(t, 'authored-trail-start');
      await _until(t, 'story-read-done');
      await t.pumpAndSettle();
      expect(GamePreset.str('ladderGame'), 'languages_hub_trail');
      expect(GamePreset.str('trailTask'), _story);
      expect(
        TrailCheckpoint.forTask(
          state,
          profile: _profile,
          host: _words,
          id: _story,
        ).read(),
        isNull,
      );
      expect(
        TrailCheckpoint.forTask(
          state,
          profile: _profile,
          host: 'languages_hub_trail',
          id: _story,
        ).read()?['phase'],
        'reading',
      );
      nav.pop();
      await t.pumpAndSettle();
    },
  );

  testWidgets('каждый шаг курса слов открывает обычную игру с общим footer', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({
      'language': 'ru',
      'psygames_active_profile': _profile,
    });
    final state = await SharedState.open();
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    addTearDown(() {
      GameRules.currentRoute = null;
      GamePreset.clear();
    });
    final course = await LanguageTrailCourse.load();
    final screens = <TrailMode, Type>{
      TrailMode.vocabulary: VocabSrsScreen,
      TrailMode.sorting: SemanticSortScreen,
      TrailMode.anagrams: AnagramsScreen,
      TrailMode.lexical: LexicalDecisionScreen,
      TrailMode.cloze: ClozeScreen,
    };
    expect(
      course.stages.map((stage) => stage.mode).toSet(),
      screens.keys.toSet(),
    );
    final frame = GlobalKey();
    final captured = <TrailMode>{};
    for (final (index, stage) in course.stages.indexed) {
      final route = wordCourseGameRoute(stage, base: 'ru', target: 'en');
      final uri = Uri.parse(route);
      GameRules.currentRoute = route;
      GamePreset.set({
        ...uri.queryParameters,
        'auto': '1',
        'ladderGame': _words,
        'trailTask': languageCourseTaskId(stage.key),
      });
      await t.pumpWidget(
        RepaintBoundary(
          key: frame,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: applyUiTemplate(
              classicShellTheme(Brightness.light),
              UiTemplate.aurora,
            ),
            home: HybridApp.native[HybridApp.routeOf(route)]!(state),
          ),
        ),
      );
      await t.pumpAndSettle();
      if (captured.add(stage.mode)) {
        await _capture(
          t,
          frame,
          '${(index + 1).toString().padLeft(2, '0')}-${stage.mode.id}',
        );
      }
      expect(
        find.byType(screens[stage.mode]!),
        findsOneWidget,
        reason: stage.key,
      );
      expect(uri.path, '/games/${stage.mode.id}', reason: stage.key);
      expect(find.byKey(const Key('trail-stimulus')), findsNothing);
      expect(find.byKey(const Key('game-bar-aurora')), findsOneWidget);
      expect(find.byKey(const Key('game-pause')), findsOneWidget);
      if (stage.mode == TrailMode.sorting) {
        expect(find.byType(SemanticBasketField), findsOneWidget);
        expect(find.byKey(const Key('semantic-card-0')), findsOneWidget);
        expect(find.byKey(const Key('game-favorite')), findsNothing);
      }
      if (stage.mode == TrailMode.anagrams) {
        final prompt = course.prompts(stage, 'en', 'ru').first;
        expect(
          find.byKey(const Key('anagram-translation-hint')),
          findsOneWidget,
          reason: stage.key,
        );
        expect(find.text(prompt.text), findsOneWidget, reason: stage.key);
        final board = t.widget<AnagramBoard>(find.byType(AnagramBoard));
        expect(board.target, prompt.answer, reason: stage.key);
        expect(board.letters, prompt.options, reason: stage.key);
        final used = <int>{};
        for (final letter in prompt.answer.characters) {
          final index = board.letters.indexed
              .firstWhere(
                (entry) => entry.$2 == letter && !used.contains(entry.$1),
              )
              .$1;
          used.add(index);
          await t.tap(find.byKey(ValueKey('letter-$index')));
          await t.pump();
        }
        await t.pumpAndSettle();
        final next = course.prompts(stage, 'en', 'ru')[1].text;
        expect(find.text(next), findsOneWidget, reason: stage.key);
      }
      await t.pumpWidget(const SizedBox.shrink());
    }
    final additional =
        <({String route, String task, String name, String ready})>[
          (
            route: '/games/anagrams?sourceLang=ru&targetLang=en&lang2=de&bilingual=1',
            task: 'language-course/anagrams/regular/market-labels',
            name: '03b-anagrams-bilingual-en-de',
            ready: 'anagram-translation-hint',
          ),
          (
            route: '/games/phonemic-fluency?pfMode=letter&duration=60&targetLang=en',
            task: _fluency,
            name: '09-phonemic-fluency',
            ready: 'pf-input',
          ),
          (
            route: '/games/story-recall?targetLang=en',
            task: _story,
            name: '10-story-recall',
            ready: 'story-read-done',
          ),
        ];
    for (final item in additional) {
      final uri = Uri.parse(item.route);
      GameRules.currentRoute = item.route;
      GamePreset.set({
        ...uri.queryParameters,
        'auto': '1',
        'ladderGame': _words,
        'trailTask': item.task,
      });
      await t.pumpWidget(
        RepaintBoundary(
          key: frame,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: applyUiTemplate(
              classicShellTheme(Brightness.light),
              UiTemplate.aurora,
            ),
            home: HybridApp.native[HybridApp.routeOf(item.route)]!(state),
          ),
        ),
      );
      await _until(t, item.ready);
      await t.pumpAndSettle();
      await _capture(t, frame, item.name);
      if (item.name == '03b-anagrams-bilingual-en-de') {
        final board = t.widget<AnagramBoard>(find.byType(AnagramBoard));
        expect(board.target, 'BREAD');
        expect(board.hint, 'хлеб');
      }
      expect(find.byKey(const Key('game-bar-aurora')), findsOneWidget);
      expect(find.byKey(const Key('game-pause')), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    }
  });
}
