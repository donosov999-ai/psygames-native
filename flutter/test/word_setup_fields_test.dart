import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/dictation/screen.dart';
import 'package:psygames_flutter/games/languages/learning_profile.dart';
import 'package:psygames_flutter/games/semantic_sort/basket_field.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/noise.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/setup_scroll.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/voice.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dictation_screen_test.dart' show FakeNoise, FakeVoice;

void main() {
  setUpAll(() async {
    await L.load('ru');
    LevelRules.debugSetTable({});
  });
  tearDownAll(() => LevelRules.debugSetTable(null));
  tearDown(() {
    GamePreset.clear();
    SessionReport.sink = null;
  });

  for (final (slug, setup, start, live, params) in [
    (
      'cloze',
      'cloze-setup-field',
      'cloze-start',
      'cloze-text',
      <String, String>{},
    ),
    (
      'dictation',
      'dict-setup-field',
      'dict-start',
      'dict-input',
      <String, String>{},
    ),
    (
      'lexical-decision',
      'ld-setup-field',
      'ld-start',
      'ld-word',
      <String, String>{},
    ),
    (
      'lexical-decision',
      'ld-setup-field',
      'ld-start',
      'ld-word',
      {'ldMode': 'norm'},
    ),
    (
      'semantic-sort',
      'semantic-setup-baskets',
      'semantic-start',
      'semantic-basket-',
      <String, String>{},
    ),
    (
      'semantic-sort',
      'semantic-setup-single',
      'semantic-start',
      'semantic-word',
      {'mode': 'single'},
    ),
    (
      'proofreading',
      'proof-setup-letters',
      'game-start',
      'proof-cell-0',
      <String, String>{},
    ),
    (
      'proofreading',
      'proof-setup-fillwords',
      'game-start',
      'fw-cell-0',
      {'taskMode': 'fillwords'},
    ),
  ]) {
    testWidgets('$slug ${params.values.join()} setup stays passive at 312 px', (
      t,
    ) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(312, 650);
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
        'language': 'ru',
        if (setup == 'semantic-setup-single')
          SharedState.gamePreferenceKey('semantic_sort_mode'): 'single',
      });
      LevelLadder.newScreen();
      GamePreset.set(params);
      final state = await SharedState.open();
      if (languageLearningPilot) {
        final learning = LearningStore(state, now: DateTime.now);
        for (final lang in ['en', 'es', 'ru']) {
          await learning.setStart(lang, 0);
        }
      }
      var reports = 0;
      SessionReport.sink = (_) async {
        reports++;
      };
      final voice = FakeVoice();
      final noise = FakeNoise();
      final Widget widget = slug == 'dictation'
          ? DictationScreen(
              state: state,
              voice: VoiceLayer(backend: voice, soundOn: () => true),
              noise: NoiseLayer(backend: noise, soundOn: () => true),
            )
          : HybridApp.native['/games/$slug']!(state);
      final preview = find.byKey(Key(setup));
      final button = find.byKey(Key(start));
      final active = live == 'semantic-basket-'
          ? find.byWidgetPredicate((w) => w is SemanticBasketField && w.enabled)
          : find.byKey(Key(live));
      await t.runAsync(() async {
        await t.pumpWidget(MaterialApp(home: widget));
        for (var i = 0; i < 80 && preview.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 8));
          await t.pump(const Duration(milliseconds: 30));
        }
      });
      await t.pump();
      expect(preview, findsOneWidget);
      final frame = find.byType(GameSetupPreview);
      expect(t.widget<GameSetupPreview>(frame).art, isNull);
      expect(t.getSize(preview).shortestSide, greaterThan(10));
      expect(
        find.ancestor(of: preview, matching: find.byType(IgnorePointer)),
        findsWidgets,
      );
      expect(
        t.getRect(frame).bottom,
        lessThan(t.getRect(find.byKey(const Key('setup-level-trail'))).top),
      );
      if (slug == 'cloze') {
        expect(
          t.widget<Text>(find.byKey(const Key('cloze-setup-text'))).data,
          contains('___'),
        );
      }
      if (slug == 'dictation') {
        final mask = find.descendant(of: preview, matching: find.byType(Text));
        expect(mask, findsWidgets);
        expect(
          t
              .widgetList<Text>(mask)
              .every((w) => const {'·', ' '}.contains(w.data)),
          isTrue,
        );
        expect(find.byType(TextField), findsNothing);
      }
      if (setup == 'semantic-setup-baskets') {
        final field = t.widget<SemanticBasketField>(preview);
        expect(field.party.visibleIds, hasLength(2));
        expect(field.party.rounds.first.cats, hasLength(2));
        expect(field.enabled, isFalse);
      }
      expect(active, findsNothing);
      final before = state.snapshot();
      await t.tapAt(t.getCenter(preview));
      await t.pump(const Duration(seconds: 20));
      expect(state.snapshot(), before);
      expect(reports, 0);
      expect(voice.said, isEmpty);
      expect(noise.log, isEmpty);
      expect(active, findsNothing);
      expect(button.hitTestable(), findsOneWidget);
      await t.tap(button);
      for (var i = 0; i < 40 && active.evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 60));
      }
      expect(preview, findsNothing);
      expect(active, findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }
}
