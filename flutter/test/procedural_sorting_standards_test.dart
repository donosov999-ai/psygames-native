import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/falling_blocks/model.dart';
import 'package:psygames_flutter/games/number_chains/model.dart';
import 'package:psygames_flutter/games/number_slide/model.dart';
import 'package:psygames_flutter/games/submarines/duel_model.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/answer_feedback.dart';
import 'package:psygames_flutter/shell/app_haptics.dart';
import 'package:psygames_flutter/shell/game_effect_audio.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder key(String name) => find.byKey(ValueKey(name));

class _RecordingAudio implements GameSoundBackend {
  final played = <GameSound>[];
  @override
  Future<void> play(GameSound sound, double volume, bool Function() current) async {
    if (current()) played.add(sound);
  }
  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {}
}

void main() {
  setUpAll(() => L.load('en'));

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    LevelLadder.newScreen();
    GamePreset.clear();
  });
  tearDown(() {
    GamePreset.clear();
    LevelLadder.onOutcome = null;
  });

  Future<(SharedState, SharedLevelStore)> open(
    WidgetTester t,
    String route,
  ) async {
    final state = await SharedState.open();
    await t.pumpWidget(MaterialApp(home: HybridApp.native[route]!(state)));
    await t.pumpAndSettle();
    return (state, SharedLevelStore(state));
  }

  testWidgets(
    'first number-chain goal unlocks level two via the shared ladder',
    (t) async {
      const mode = ChainDifficulty.medium;
      final (_, store) = await open(t, mode.route);
      final gesture = await t.startGesture(t.getCenter(key('chains-tile-0')));
      await gesture.moveTo(t.getCenter(key('chains-tile-1')));
      await t.pump();
      await gesture.up();
      await t.pumpAndSettle();
      expect(await store.readInt('${mode.gameId}.level'), 2);
      expect((await store.readStars(mode.gameId))[1], 3);
      expect(find.byType(LevelResult), findsOneWidget);
    },
  );

  testWidgets('a slide win records exactly once in the normal game', (t) async {
    const mode = SlideDifficulty.medium;
    final (_, store) = await open(t, mode.route);
    await t.drag(key('slide-board'), const Offset(-100, 0));
    await t.pumpAndSettle();
    expect(await store.readInt('${mode.gameId}.level'), 2);
    expect((await store.readStars(mode.gameId))[1], 3);
    expect(find.byType(LevelResult), findsOneWidget);
    await t.drag(key('slide-board'), const Offset(100, 0), warnIfMissed: false);
    await t.pumpAndSettle();
    expect(await store.readInt('${mode.gameId}.level'), 2);
  });

  for (final media in [true, false]) {
    testWidgets('real merge plays the victory cue once, respects settings and advances (media=$media)', (t) async {
      SharedPreferences.setMockInitialValues({
        hapticKey: '$media',
        '${SharedState.prefix}sound_enabled': '$media',
      });
      final audio = _RecordingAudio();
      final haptics = <String>[];
      final oldFactory = AnswerFeedback.backendFactory;
      final oldAuto = LevelResult.autoAdvance;
      AnswerFeedback.backendFactory = () => audio;
      LevelResult.autoAdvance = true;
      final messenger = t.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') haptics.add('${call.arguments}');
        return null;
      });
      addTearDown(() {
        AnswerFeedback.backendFactory = oldFactory;
        LevelResult.autoAdvance = oldAuto;
        messenger.setMockMethodCallHandler(SystemChannels.platform, null);
      });

      const mode = SlideDifficulty.medium;
      final (_, store) = await open(t, mode.route);
      await t.drag(key('slide-board'), const Offset(-100, 0));
      await t.pump();
      await t.pump(const Duration(milliseconds: 350));
      await t.pump();
      expect(find.byType(LevelResult), findsOneWidget);
      expect(await store.readStars(mode.gameId), {1: 3});
      expect(audio.played.where((sound) => sound == GameSound.victory),
          hasLength(media ? 1 : 0));
      expect(haptics.where((id) => id == 'HapticFeedbackType.mediumImpact'),
          hasLength(media ? 1 : 0));
      await t.pump(const Duration(seconds: 6));
      await t.pumpAndSettle();
      expect(find.byType(LevelResult), findsNothing);
      expect(key('slide-board'), findsOneWidget);
      expect(await store.readInt('${mode.gameId}.level'), 2);
    });
  }

  testWidgets(
    'one real falling merge advances the trail, not personal progress',
    (t) async {
      const mode = FallingMode.numbers;
      GamePreset.set({
        'auto': '1',
        'ladderGame': 'sorting_hub_trail',
        'ladderRun': 'standards',
        'ladderLevel': '11',
        'lvl': '1',
        'trailTask': 'playlist/v1${mode.route}/1',
      });
      var wins = 0;
      LevelLadder.onOutcome = (passed, lesson) {
        if (passed && !lesson) wins++;
      };
      final (state, store) = await open(t, mode.route);
      await t.tap(key('fall-lane-2'));
      await t.tap(key('fall-drop'));
      await t.pumpAndSettle();
      expect(wins, 1);
      expect(await store.readInt('${mode.id}.level'), isNull);
      expect(ResumeStore(state, mode.id, 1).peek(), isNull);
      await t.pump(const Duration(seconds: 1));
      expect(wins, 1);
    },
  );

  testWidgets('a resumed bot duel awards a real last-hit victory', (t) async {
    const opponent = SeaDuelOpponent.bot;
    final state = await SharedState.open();
    final duel = SeaDuel(opponent, Random(36))..ready();
    final hits = duel.target.ships.values.expand((ship) => ship).toList();
    final (r, c) = hits.removeLast();
    for (final hit in hits) {
      duel.fire(hit);
    }
    expect(duel.winner, isNull);
    await ResumeStore(state, opponent.gameId, 1).save({'match': duel.toJson()});
    await state.set('psygames_active_profile', 'kids');
    await t.pumpWidget(
      MaterialApp(home: HybridApp.native[opponent.route]!(state)),
    );
    await t.pumpAndSettle();
    final target = find.descendant(
      of: key('sea-duel-fleet-1'),
      matching: key('sub-cell-$r-$c'),
    );
    await t.tap(target);
    await t.pumpAndSettle();
    final store = SharedLevelStore(state);
    expect(await store.readInt('${opponent.gameId}.level'), 2);
    expect((await store.readStars(opponent.gameId))[1], 3);
    expect(find.byType(LevelResult), findsOneWidget);
  });
}
