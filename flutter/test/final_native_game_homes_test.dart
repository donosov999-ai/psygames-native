import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/languages/learning_profile.dart';
import 'package:psygames_flutter/games/listening_span/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/setup_scroll.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/voice.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'phoneme_pairs_screen_test.dart' show FakeVoice;

Future<void> _loaded(
  WidgetTester t,
  Finder finder, {
  Matcher count = findsOneWidget,
}) async {
  await t.runAsync(() async {
    for (var i = 0; i < 80 && finder.evaluate().isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 12));
      await t.pump(const Duration(milliseconds: 16));
    }
  });
  await t.pump(const Duration(milliseconds: 300));
  expect(finder, count);
}

void main() {
  setUpAll(() => L.load('ru'));
  setUp(rootBundle.clear);
  tearDown(GamePreset.clear);
  for (final (slug, startKey, liveKey, ranked) in [
    ('listening-span', 'lspan-start', 'lspan-listen-title', true),
    ('reading-span', 'rspan-start', 'rspan-sense', true),
    ('ospan', 'ospan-start', 'равенство', true),
    ('phonemic-fluency', 'pf-start', 'pf-input', false),
    ('rmet', 'rmet-start', '', false),
  ]) {
    testWidgets('$slug: native example stays passive until Start', (t) async {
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
      if (languageLearningPilot &&
          (slug == 'listening-span' || slug == 'phonemic-fluency')) {
        final store = LearningStore(state, now: DateTime.now);
        for (final language in ['ru', 'en']) {
          await store.setStart(language, 0);
        }
      }
      final recorder = FakeVoice();
      final before = state.snapshot();
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: slug == 'listening-span'
              ? ListeningSpanScreen(
                  state: state,
                  voice: VoiceLayer(backend: recorder, soundOn: () => true),
                )
              : HybridApp.native['/games/$slug']!(state),
        ),
      );
      final sample = find.byType(CompactGameExample);
      final preview = find.byType(GameSetupPreview);
      final start = find.byKey(Key(startKey));
      final live = liveKey.isNotEmpty
          ? find.byKey(Key(liveKey))
          : find.byWidgetPredicate(
              (w) =>
                  w.key is ValueKey<String> &&
                  (w.key! as ValueKey<String>).value.startsWith('rmet-option-'),
            );
      await _loaded(t, sample);
      expect(t.widget<GameSetupPreview>(preview).art, isNull);
      expect(start.hitTestable(), findsOneWidget);
      final trail = find.byType(LevelSetupTrail);
      expect(trail, ranked ? findsOneWidget : findsNothing);
      if (ranked) {
        expect(t.getRect(preview).bottom, lessThan(t.getRect(trail).top));
        expect(t.widget<LevelSetupTrail>(trail).current, 3);
      }
      expect(live, findsNothing);
      await t.pump(const Duration(seconds: 4));
      expect(recorder.said, isEmpty);
      expect(state.snapshot(), before);
      expect(sample, findsOneWidget);
      expect(live, findsNothing);
      final buttons = find.descendant(
        of: sample,
        matching: find.bySubtype<ButtonStyleButton>(),
      );
      expect(
        t
            .widgetList<ButtonStyleButton>(buttons)
            .every((b) => b.onPressed == null),
        isTrue,
      );
      await t.tap(start);
      await _loaded(t, live, count: findsWidgets);
      expect(preview, findsNothing);
      expect(state.get(levelKey), '3');
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }
}
