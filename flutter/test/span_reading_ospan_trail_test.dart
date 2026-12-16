import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/languages/fresh_pool.dart';
import 'package:psygames_flutter/games/reading_span/model.dart';
import 'package:psygames_flutter/games/span_hub/trail_map.g.dart';
import 'package:psygames_flutter/games/span_hub/trail_screen.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _progress = 'psygames_span_grid_trail_level_nzt48';
const _task = 'spanTrailTask';
const _start = Key('span-trail-start');

Future<void> _ready(WidgetTester t, String key) async {
  final finder = find.byKey(Key(key));
  await t.runAsync(() async {
    for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await t.pump(const Duration(milliseconds: 32));
    }
  });
  expect(finder, findsOneWidget);
}

Future<void> _tap(WidgetTester t, String key) async {
  await t.tap(find.byKey(Key(key)));
  await t.pump();
}

Future<void> _launch(WidgetTester t) async {
  await t.tap(find.byKey(_start));
  await t.pump();
  await t.pump(const Duration(milliseconds: 350));
}

Future<void> _wonAndWalked(WidgetTester t) async {
  final result = find.byType(LevelResult);
  expect(t.widget<LevelResult>(result).report?.goalMet, isTrue);
  await t.pump(LevelTransition.closeDelay);
  await _ready(t, 'level-advance-trail');
  final cat = find.byKey(const Key('level-map-synapse'));
  final before = t.getCenter(cat);
  await t.pump(VictoryTrailTiming.departure);
  await t.pump(const Duration(milliseconds: 300));
  expect(t.getCenter(cat), isNot(before));
  for (var i = 0; i < 48 && cat.evaluate().isNotEmpty; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  expect(cat, findsNothing);
}

void main() {
  setUpAll(() async => L.load('ru'));
  testWidgets(
    'Reading and OSPAN preserve native input and open the next trail board',
    (t) async {
      final resolve = LevelTransition.resolve;
      final clock = gameWallMs;
      final effects = LevelResult.effects;
      final seen = freshPoolKey('reading_span', 'nzt48');
      LevelResult.effects = true;
      gameWallMs = () => t.binding.clock.now().millisecondsSinceEpoch;
      LevelTransition.resolve = (route) =>
          HybridApp.native[HybridApp.routeOf(route)];
      addTearDown(() {
        LevelTransition.resolve = resolve;
        LevelResult.effects = effects;
        gameWallMs = clock;
        GamePreset.clear();
      });
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.reset);
      final navKey = GlobalKey<NavigatorState>();
      late SharedState state;
      Future<void> openAt(String id, {required String game}) async {
        final position = spanTrailMap.indexOf(id) + 1;
        expect(position, greaterThan(112));
        await t.pumpWidget(const SizedBox.shrink());
        await t.pump();
        SharedPreferences.setMockInitialValues({
          'psygames_active_profile': 'nzt48',
          _progress: '$position',
          'psygames_${game}_level_nzt48': '8',
          seen: '["personal only"]',
        });
        state = await SharedState.open();
        await t.pumpWidget(
          MaterialApp(
            navigatorKey: navKey,
            home: SpanTrailScreen(state: state),
          ),
        );
        await _ready(t, 'span-trail-start');
        await t.pumpAndSettle();
        await _launch(t);
        expect(GamePreset.str(_task), id);
      }

      Future<void> resume(String key) async {
        navKey.currentState!.pop();
        await t.pumpAndSettle();
        await _launch(t);
        await _ready(t, key);
      }

      String label(String key) => t.widget<Text>(find.byKey(Key(key))).data!;
      await openAt('reading-span/main/1', game: 'reading_span');
      final bank = [
        for (final row in jsonDecode(
          File('assets/reading_span/sentences.json').readAsStringSync(),
        ) as List)
          RspanSentence.fromJson((row as Map).cast<String, Object?>()),
      ];
      await _ready(t, 'rspan-sentence');
      final recalled = <String>[];
      Future<void> judge() async {
        final sentence = bank.firstWhere(
          (row) => row.ru == label('rspan-sentence'),
        );
        recalled.add(sentence.lastRu);
        await _tap(t, sentence.ok ? 'rspan-sense' : 'rspan-nonsense');
      }

      await judge();
      final second = label('rspan-sentence');
      await resume('rspan-sentence');
      expect(label('rspan-sentence'), second);
      await judge();
      await judge();
      final input = find.byKey(const Key('rspan-input'));
      await t.enterText(input, recalled.take(2).join(' '));
      await t.pump();
      await resume('rspan-input');
      expect(
        t.widget<TextField>(input).controller!.text,
        recalled.take(2).join(' '),
      );
      await t.enterText(input, recalled.join(' '));
      await _tap(t, 'rspan-check');
      await t.pump();
      await _wonAndWalked(t);
      expect(GamePreset.str(_task), 'reading-span/main/2');
      expect(state.get('psygames_reading_span_level_nzt48'), '8');
      expect(state.get(seen), '["personal only"]');
      navKey.currentState!.pop();
      await t.pumpAndSettle();
      expect(GamePreset.isTransit, isFalse);

      await openAt('ospan/main/1', game: 'ospan');
      await _ready(t, 'равенство');
      final letters = <String>[];
      Future<void> solve() async {
        final terms = label('равенство').split(' ');
        final a = int.parse(terms[0]), b = int.parse(terms[2]);
        final correct =
            (terms[1] == '+' ? a + b : a - b) == int.parse(terms[4]);
        await _tap(t, correct ? 'верно' : 'неверно');
        letters.add(label('буква'));
      }

      await solve();
      await t.pump(const Duration(milliseconds: 300));
      final storage =
          'psygames_resume_span_timed_${base64Url.encode(utf8.encode('ospan/main/1')).replaceAll('=', '')}_nzt48';
      expect(state.get(storage), contains('"phase":"letter"'));
      navKey.currentState!.pop();
      await t.pumpAndSettle();
      expect(state.get(storage), contains('"phase":"letter"'));
      await _tap(t, 'span-trail-start');
      await _ready(t, 'буква');
      expect(label('буква'), letters.first);
      await t.pump(const Duration(milliseconds: 1150));
      for (var i = 0; i < 2; i++) {
        await solve();
        await t.pump(const Duration(milliseconds: 1150));
      }
      final recall = find.byKey(const Key('ввод'));
      await t.enterText(recall, letters.take(2).join());
      await t.pump();
      await resume('ввод');
      expect(
        t.widget<TextField>(recall).controller!.text,
        letters.take(2).join(),
      );
      await t.enterText(recall, letters.join());
      await _tap(t, 'проверить');
      await t.pump();
      await _wonAndWalked(t);
      expect(GamePreset.str(_task), 'ospan/main/2');
      expect(state.get('psygames_ospan_level_nzt48'), '8');
      navKey.currentState!.pop();
      await t.pumpAndSettle();
    },
  );
}
