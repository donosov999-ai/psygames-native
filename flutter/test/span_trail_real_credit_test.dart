import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/picture_pairs/model.dart';
import 'package:psygames_flutter/games/picture_pairs/progression_map.g.dart';
import 'package:psygames_flutter/games/picture_pairs/screen.dart';
import 'package:psygames_flutter/games/span_hub/trail_credit.dart';
import 'package:psygames_flutter/games/span_hub/trail_map.g.dart';
import 'package:psygames_flutter/games/span_hub/trail_screen.dart';
import 'package:psygames_flutter/shell/authored_hub_trail.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _id = 'picture-pairs/pictures/2/1';
const _profile = 'nzt48';
const _spanLevel = 'psygames_span_grid_trail_level___shared__';
const _personalLevel = 'psygames_picture_pairs_level___shared__';

PicturePairsScreen _screen(SharedState state) => PicturePairsScreen(
  state: state,
  theme: PairsTheme(
    sprites: List.filled(12, 'assets/pairs/brain/0.webp'),
    back: Colors.blue,
    icon: Icons.circle,
  ),
);

void main() {
  setUpAll(() async => L.load('ru'));

  void prepare(WidgetTester tester) {
    final resolve = LevelTransition.resolve;
    final delay = LevelTransition.closeDelay;
    final clock = gameWallMs;
    final effects = LevelResult.effects;
    GamePreset.clear();
    LevelTransition.closeDelay = const Duration(seconds: 30);
    LevelResult.effects = false;
    gameWallMs = () => tester.binding.clock.now().millisecondsSinceEpoch;
    addTearDown(() {
      GamePreset.clear();
      LevelTransition.resolve = resolve;
      LevelTransition.closeDelay = delay;
      LevelResult.effects = effects;
      gameWallMs = clock;
    });
  }

  Future<void> winWithOneMiss(WidgetTester tester) async {
    for (
      var i = 0;
      i < 12 && find.byType(PairCardView).evaluate().isEmpty;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    final cards = tester
        .widgetList<PairCardView>(find.byType(PairCardView))
        .toList();
    expect(cards, hasLength(4));
    final groups = <int, List<int>>{};
    for (final card in cards) {
      groups.putIfAbsent(card.card.symbol, () => []).add(card.index);
    }
    expect(groups, hasLength(2));
    await tester.pump(
      Duration(milliseconds: PairsCommonStep.of(1).config.previewMs + 50),
    );
    Future<void> tap(int index) async {
      await tester.tap(find.byKey(Key('карта$index')));
      await tester.pump();
    }

    await tap(groups.values.first.first);
    await tap(groups.values.last.first);
    await tester.pump(const Duration(milliseconds: 850));
    for (final pair in groups.values) {
      for (final index in pair) {
        await tap(index);
      }
      await tester.pump(const Duration(milliseconds: 450));
    }
    expect(find.byType(LevelResult), findsWidgets);
  }

  testWidgets(
    'ordinary victory on the fixed board records two stars in the trail ledger',
    (tester) async {
      prepare(tester);
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': _profile,
        'psygames_picture_pairs_level___shared__': '1',
        'psygames_picture_pairs_map___shared__': jsonEncode(pairsProgressionMap),
      });
      final state = await SharedState.open();
      await tester.pumpWidget(MaterialApp(home: _screen(state)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('pp-start')));
      await tester.pump();
      await winWithOneMiss(tester);
      expect(await SharedLevelStore(state).readStars('picture_pairs'), {1: 2});
      expect(spanCreditedTrailStars(state, _profile), {_id: 2});
      final index = spanTrailMap.indexOf(_id);
      expect(
        spanCreditProjection(state, _profile, fromIndex: index).nextIndex,
        index + 1,
      );
      final pending = ResumeStore(
        state,
        spanPairsResumeId(_id),
        pairsResumeVersion,
        profile: _profile,
      );
      await pending.save({'moves': 1});
      expect(
        spanCreditProjection(state, _profile, fromIndex: index).nextIndex,
        index,
      );
      expect(pending.peek(), {'moves': 1});
      await tester.pumpWidget(const SizedBox());
      await pending.clear();
      await state.set(_spanLevel, '${index + 1}');
      await tester.pumpWidget(MaterialApp(home: SpanTrailScreen(state: state)));
      await tester.pumpAndSettle();
      final map = tester.widget<LevelSetupTrail>(find.byType(LevelSetupTrail));
      expect(map.current, index + 2);
      expect(map.stars[index + 1], 2);
      expect(find.byKey(const Key('span-trail-start')), findsOneWidget);
    },
  );

  testWidgets(
    'a real guest result keeps its exact stars and leaves the personal attempt untouched',
    (tester) async {
      prepare(tester);
      final position = spanTrailMap.indexOf(_id) + 1;
      const resume = 'psygames_resume_picture_pairs_progression___shared__';
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': _profile,
        _spanLevel: '$position',
        _personalLevel: '1',
        'psygames_picture_pairs_map___shared__': jsonEncode(pairsProgressionMap),
      });
      final state = await SharedState.open();
      final personalGame = PairsGame.common(1, Random(17))..moves = 1;
      final pending = ResumeStore(
        state,
        pairsProgressionResumeId,
        pairsResumeVersion,
        profile: _profile,
      );
      await pending.save(
        pairsSnapshot(personalGame, free: false, score: 0, elapsed: 7),
      );
      final before = state.get(resume);
      LevelTransition.resolve = (route) =>
          Uri.parse(route).path == '/games/picture-pairs' ? _screen : null;
      await tester.pumpWidget(MaterialApp(home: SpanTrailScreen(state: state)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('span-trail-start')));
      await tester.pump();
      await winWithOneMiss(tester);
      Navigator.of(tester.element(find.byType(PicturePairsScreen))).pop();
      await tester.pumpAndSettle();
      final stars = SharedLevelStore(state, profile: _profile);
      expect(await stars.readStars('picture_pairs'), {1: 2});
      expect(AuthoredTrailProgress.read(state, _profile, spanCreditHub), containsPair(_id, 2));
      expect(spanCreditedTrailStars(state, _profile), {_id: 2});
      expect(state.get(_personalLevel), '1');
      expect(state.get(resume), before);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(MaterialApp(home: _screen(state)));
      await tester.pumpAndSettle();
      expect(state.get(_personalLevel), '1');
      expect(state.get(resume), before);
      await tester.pumpWidget(const SizedBox());
      await pending.clear(); // Test fixture represents closing the old attempt.
      await tester.pumpWidget(MaterialApp(home: _screen(state)));
      await tester.pumpAndSettle();
      expect(state.get(_personalLevel), '2');
      await tester.pumpWidget(const SizedBox());
    },
  );
}
