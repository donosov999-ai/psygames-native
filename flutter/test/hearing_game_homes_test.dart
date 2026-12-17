import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/chinese_tones/screen.dart';
import 'package:psygames_flutter/games/dictation/screen.dart';
import 'package:psygames_flutter/games/hearing_common/setup_example.dart';
import 'package:psygames_flutter/games/languages/learning_profile.dart';
import 'package:psygames_flutter/games/phoneme_pairs/screen.dart';
import 'package:psygames_flutter/games/pseudoword_echo/screen.dart';
import 'package:psygames_flutter/games/rhythm_pitch/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/noise.dart';
import 'package:psygames_flutter/shell/setup_scroll.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/voice.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'phoneme_pairs_screen_test.dart' show FakeNoise, FakeVoice;
import 'rhythm_pitch_screen_test.dart' show FakeTones;

const _games = [
  ('phoneme-pairs', 'ph-start', 'ph-replay'),
  ('chinese-tones', 'ct-start', 'ct-replay'),
  ('pseudoword-echo', 'echo-start', 'echo-replay'),
  ('dictation', 'dict-start', 'dict-replay'),
  ('rhythm-pitch', 'rp-start', 'rp-play-calibration'),
];

const _answerCounts = {
  'phoneme-pairs': 2,
  'chinese-tones': 4,
  'pseudoword-echo': 4,
};

Widget _game(String slug, SharedState state, {FakeVoice? recorder}) {
  final voice = VoiceLayer(
    backend: recorder ?? FakeVoice(),
    soundOn: () => true,
  );
  final noise = NoiseLayer(backend: FakeNoise(), soundOn: () => true);
  return switch (slug) {
    'phoneme-pairs' => PhonemePairsScreen(
      state: state,
      voice: voice,
      noise: noise,
    ),
    'chinese-tones' => ChineseTonesScreen(
      state: state,
      voice: voice,
      noise: noise,
    ),
    'pseudoword-echo' => PseudowordEchoScreen(
      state: state,
      voice: voice,
      noise: noise,
    ),
    'dictation' => DictationScreen(state: state, voice: voice, noise: noise),
    'rhythm-pitch' => RhythmPitchScreen(state: state, backend: FakeTones()),
    _ => throw ArgumentError.value(slug),
  };
}

Future<void> _waitFor(WidgetTester tester, Finder finder) async {
  await tester.runAsync(() async {
    for (var i = 0; i < 80 && finder.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 25));
      await Future<void>.delayed(const Duration(milliseconds: 12));
    }
  });
  await tester.pumpAndSettle();
  expect(finder, findsOneWidget);
}

void main() {
  setUpAll(() => L.load('ru'));
  tearDown(GamePreset.clear);
  late SharedState state;

  setUp(() async {
    LevelLadder.newScreen();
    SharedPreferences.setMockInitialValues({
      'language': 'ru',
      'psygames_active_profile': 'nzt48',
      for (final (slug, _, _) in _games) ...{
        SharedState.levelKey(slug.replaceAll('-', '_'), 'nzt48'): '2',
        'psygames_${slug.replaceAll('-', '_')}_stars___shared__': '{"1":2}',
      },
    });
    state = await SharedState.open();
    if (languageLearningPilot) {
      final store = LearningStore(state, now: DateTime.now);
      for (final lang in ['en', 'zh']) {
        await store.setStart(lang, 0);
      }
    }
  });

  for (final (slug, startKey, playingKey) in _games) {
    final levelKey = SharedState.levelKey(slug.replaceAll('-', '_'), 'nzt48');
    testWidgets('$slug: preview, saved trail, and pinned Start on a phone', (
      t,
    ) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final route = '/games/$slug';
      expect(HybridApp.routeOf(route), route);
      final recorder = FakeVoice();
      final game = _game(slug, state, recorder: recorder);
      expect(HybridApp.native[route]!(state).runtimeType, game.runtimeType);
      final before = state.snapshot();
      await t.pumpWidget(MaterialApp(home: game));
      final start = find.byKey(Key(startKey));
      await _waitFor(t, start);
      final preview = find.byType(GameSetupPreview);
      final trail = find.byType(LevelSetupTrail);
      final art = t.widget<GameSetupPreview>(preview).art;
      if (_answerCounts[slug] case final count?) {
        expect(art, isNull);
        final example = find.byType(HearingSetupExample);
        expect(example, findsOneWidget);
        final answers = find.descendant(
          of: example,
          matching: find.byType(FilledButton),
        );
        expect(answers, findsNWidgets(count));
        expect(
          t.widgetList<FilledButton>(answers).every((w) => w.onPressed == null),
          isTrue,
        );
      } else {
        expect(art, isNull);
        expect(
          slug == 'dictation'
              ? find.byKey(const Key('dict-setup-field'))
              : find.byType(HearingSetupExample),
          findsOneWidget,
        );
      }
      await t.runAsync(() async {
        for (final theme in ['light', 'dark']) {
          expect(
            (await rootBundle.load('assets/hub_art/$theme/$slug.webp'))
                .lengthInBytes,
            greaterThan(0),
          );
        }
      });
      expect(t.getRect(preview).bottom, lessThan(t.getRect(trail).top));
      expect(t.widget<LevelSetupTrail>(trail).current, 2);
      expect(t.widget<LevelSetupTrail>(trail).stars, {1: 2});
      expect(find.byKey(Key(playingKey)), findsNothing);
      expect(
        state.snapshot(),
        before,
        reason: 'viewing setup must not create progress',
      );
      final pinned = t.getRect(start);
      await t.tap(find.byKey(const Key('level-node-1')));
      await t.pumpAndSettle();
      expect(t.widget<LevelSetupTrail>(trail).current, 1);
      expect(state.get(levelKey), '2');
      expect(recorder.said, isEmpty, reason: 'setup stays silent before Start');
      await t.drag(find.byType(Scrollable).first, const Offset(0, -180));
      await t.pumpAndSettle();
      expect(t.getRect(start), pinned);
      expect(start.hitTestable(), findsOneWidget);
      await t.tap(start);
      await _waitFor(t, find.byKey(Key(playingKey)));
      expect(preview, findsNothing);
      expect(start, findsNothing);
      expect(state.get(levelKey), '2');
    });

    for (final training in [false, true]) {
      testWidgets(
        '$slug: ${training ? 'progressive' : 'fixed'} workout starts directly',
        (t) async {
          final personalLanguage = switch (slug) {
            'phoneme-pairs' => 'psygames_phoneme_pairs_targetlang',
            'pseudoword-echo' => 'psygames_pseudoword_echo_targetlang',
            'dictation' => 'psygames_dictation_lang',
            _ => null,
          };
          if (personalLanguage != null) await state.set(personalLanguage, 'es');
          GamePreset.set({
            'wu': '1',
            if (training) 'progress': '1',
            'targetLang': 'en',
          });
          final recorder = FakeVoice();
          await t.pumpWidget(
            MaterialApp(home: _game(slug, state, recorder: recorder)),
          );
          await _waitFor(t, find.byKey(Key(playingKey)));
          expect(find.byKey(Key(startKey)), findsNothing);
          expect(find.byType(GameSetupPreview), findsNothing);
          expect(state.get(levelKey), '2');
          if (personalLanguage != null) {
            await t.pump(const Duration(milliseconds: 650));
            expect(recorder.said.first.$2, 'en-US');
            expect(state.get(personalLanguage), 'es');
          }
        },
      );
    }
  }

  testWidgets(
    'Chinese tones previews the actual option type for the selected level',
    (t) async {
      t.view.physicalSize = const Size(312, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await state.set(SharedState.levelKey('chinese_tones', 'nzt48'), '11');
      final voice = FakeVoice();
      final before = state.snapshot();
      await t.pumpWidget(
        MaterialApp(home: _game('chinese-tones', state, recorder: voice)),
      );
      await _waitFor(t, find.byKey(const Key('ct-setup-field-11')));
      final preview = find.byType(HearingSetupExample);
      expect(
        t.widget<HearingSetupExample>(preview).prompt,
        L.t('ctPickPinyin'),
      );
      expect(find.byKey(const Key('ct-option-line-1')), findsNothing);
      expect(find.byKey(const Key('ct-start')).hitTestable(), findsOneWidget);
      expect(voice.said, isEmpty);
      // Both samples reuse the actual game buttons. Level 10 renders four tone contours.
      final levelTen = find.byKey(const Key('level-node-10'));
      await t.ensureVisible(levelTen);
      await t.tap(levelTen);
      await t.pumpAndSettle();
      expect(t.widget<HearingSetupExample>(preview).prompt, L.t('ctPickTone'));
      expect(find.byKey(const Key('ct-option-line-1')), findsOneWidget);
      expect(voice.said, isEmpty);
      expect(state.snapshot(), before);
      expect(t.takeException(), isNull);
    },
  );

  testWidgets(
    'Rhythm & Pitch previews rhythm, direction and sequence without sound',
    (t) async {
      t.view.physicalSize = const Size(312, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await state.set(SharedState.levelKey('rhythm_pitch', 'nzt48'), '4');
      final backend = FakeTones();
      final before = state.snapshot();
      await t.pumpWidget(
        MaterialApp(
          home: RhythmPitchScreen(state: state, backend: backend),
        ),
      );
      await _waitFor(t, find.byKey(const Key('rp-setup-field-4')));
      final preview = find.byType(HearingSetupExample);
      for (final (level, key) in [
        (4, 'rp-sequence'),
        (2, 'rp-lower'),
        (1, 'rp-tap'),
      ]) {
        if (level != 4) {
          final node = find.byKey(Key('level-node-$level'));
          await t.ensureVisible(node);
          await t.tap(node);
          await t.pumpAndSettle();
        }
        expect(find.byKey(Key('rp-setup-field-$level')), findsOneWidget);
        expect(
          find.descendant(of: preview, matching: find.byKey(Key(key))),
          findsOneWidget,
        );
        expect(find.byKey(const Key('rp-start')).hitTestable(), findsOneWidget);
        expect(backend.loads, isEmpty);
        expect(state.snapshot(), before);
        expect(t.takeException(), isNull);
      }
    },
  );
}
