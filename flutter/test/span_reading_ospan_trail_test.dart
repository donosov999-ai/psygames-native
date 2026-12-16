import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/digit_span/model.dart' as digit;
import 'package:psygames_flutter/games/digit_span/screen.dart'
    show dsPersonalBestKey;
import 'package:psygames_flutter/games/languages/fresh_pool.dart';
import 'package:psygames_flutter/games/listening_span/screen.dart';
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
import 'package:psygames_flutter/shell/voice.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _progress = 'psygames_span_grid_trail_level_nzt48';
const _task = 'spanTrailTask';
const _start = Key('span-trail-start');

class _ListeningVoice implements VoiceBackend {
  final words = <(String, String)>[];

  @override
  Future<void> cancel() async {}

  @override
  Future<bool> hasSystemVoice(String bcp47) async => true;

  @override
  Future<bool> playUrl(String url, double rate) async => false;

  @override
  Future<bool> speakSystem(String text, String bcp47, double rate) async {
    words.add((text, bcp47));
    return true;
  }
}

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
  testWidgets('Listening Span resumes unheard words and selected tiles', (
    t,
  ) async {
    const id = 'listening-span/main/1';
    const personal = 'psygames_listening_span_level_nzt48';
    final position = spanTrailMap.indexOf(id) + 1;
    final seen = freshPoolKey('listening_span', 'nzt48');
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'nzt48',
      _progress: '$position',
      personal: '13',
      lspanTargetLangKey: 'es',
      seen: '["personal only"]',
    });
    final state = await SharedState.open();
    final resolve = LevelTransition.resolve;
    final clock = gameWallMs;
    final effects = LevelResult.effects;
    final backend = _ListeningVoice();
    final voice = VoiceLayer(backend: backend, soundOn: () => true);
    LevelResult.effects = true;
    gameWallMs = () => t.binding.clock.now().millisecondsSinceEpoch;
    LevelTransition.resolve = (route) =>
        Uri.parse(route).path == '/games/listening-span'
        ? (s) => ListeningSpanScreen(state: s, voice: voice)
        : HybridApp.native[HybridApp.routeOf(route)];
    addTearDown(() {
      LevelTransition.resolve = resolve;
      gameWallMs = clock;
      LevelResult.effects = effects;
      GamePreset.clear();
    });
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(
      MaterialApp(
        navigatorKey: nav,
        home: SpanTrailScreen(state: state),
      ),
    );
    await _ready(t, 'span-trail-start');
    await _launch(t);
    await _ready(t, 'lspan-word-counter');
    for (var i = 0; i < 50 && backend.words.isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 25));
    }
    expect(backend.words, hasLength(1));
    final storage =
        'psygames_resume_span_timed_${base64Url.encode(utf8.encode(id)).replaceAll('=', '')}_nzt48';
    final saved = (jsonDecode(state.get(storage)!) as Map)['state'] as Map;
    expect(saved['stage'], 'gap');
    expect(saved['word'], 1);
    Future<void> reopen() async {
      nav.currentState!.pop();
      await t.pumpAndSettle();
      await _tap(t, 'span-trail-start');
    }

    await reopen();
    await _ready(t, 'lspan-word-0');
    List<String> words() => backend.words.map((word) => word.$1).toList();
    expect(words(), saved['spoken']);
    expect(backend.words.every((word) => word.$2.startsWith('en')), isTrue);
    LspanWordGrid field() =>
        t.widget<LspanWordGrid>(find.byType(LspanWordGrid));
    final before = field().grid;
    final first = before.indexOf(words().first);
    await _tap(t, 'lspan-word-$first');
    expect(field().order, {first: 1});
    await reopen();
    await _ready(t, 'lspan-word-0');
    expect(field().grid, before);
    expect(field().order, {first: 1});
    expect(words(), hasLength(3));
    for (final word in words().skip(1)) {
      await _tap(t, 'lspan-word-${field().grid.indexOf(word)}');
    }
    await t.pump(const Duration(milliseconds: 610));
    await _ready(t, 'lspan-word-0');
    expect(words(), hasLength(6));
    for (final word in words().skip(3)) {
      await _tap(t, 'lspan-word-${field().grid.indexOf(word)}');
    }
    await t.pump(const Duration(milliseconds: 610));
    await _wonAndWalked(t);
    expect(GamePreset.str(_task), 'listening-span/main/2');
    expect(state.get(personal), '13');
    expect(state.get(lspanTargetLangKey), 'es');
    expect(state.get(seen), '["personal only"]');
    expect(state.get(storage), isNull);
    nav.currentState!.pop();
    await t.pumpAndSettle();
  });
  testWidgets(
    'Digit Span restores the row and keypad and scores only the trail',
    (t) async {
      const id = 'digit-span/all/1';
      const personal = 'psygames_digit_span_all_level_nzt48';
      final position = spanTrailMap.indexOf(id) + 1;
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
        _progress: '$position',
        personal: '13',
        dsPersonalBestKey: '9',
      });
      final state = await SharedState.open();
      final resolve = LevelTransition.resolve;
      final clock = gameWallMs;
      final effects = LevelResult.effects;
      LevelResult.effects = true;
      gameWallMs = () => t.binding.clock.now().millisecondsSinceEpoch;
      LevelTransition.resolve = (route) =>
          HybridApp.native[HybridApp.routeOf(route)];
      addTearDown(() {
        LevelTransition.resolve = resolve;
        gameWallMs = clock;
        LevelResult.effects = effects;
        GamePreset.clear();
      });
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.reset);
      final nav = GlobalKey<NavigatorState>();
      await t.pumpWidget(
        MaterialApp(
          navigatorKey: nav,
          home: SpanTrailScreen(state: state),
        ),
      );
      await _ready(t, 'span-trail-start');
      await _launch(t);
      await _ready(t, 'ds-digit');
      String label(String key) => t.widget<Text>(find.byKey(Key(key))).data!;
      final first = label('ds-digit');
      final firstDigits = first.split(' ').map(int.parse).toList();
      expect(GamePreset.str(_task), id);
      expect(firstDigits, hasLength(digit.LevelParams.of(1).startLen));
      final ms = digit.allAtOnceMs(
        firstDigits.length,
        digit.LevelParams.of(1).gapMs,
      );
      await t.pump(Duration(milliseconds: ms ~/ 2));
      final storage =
          'psygames_resume_span_timed_${base64Url.encode(utf8.encode(id)).replaceAll('=', '')}_nzt48';
      Map checkpoint() =>
          (jsonDecode(state.get(storage)!) as Map)['state'] as Map;
      Future<void> reopen(String key) async {
        nav.currentState!.pop();
        await t.pumpAndSettle();
        await _tap(t, 'span-trail-start');
        await _ready(t, key);
      }

      await reopen('ds-digit');
      expect(label('ds-digit'), first);
      expect(checkpoint()['left'], lessThan(ms ~/ 2 + 200));
      await t.pump(Duration(milliseconds: ms + 500));
      await _ready(t, 'ds-typed');
      for (final d in firstDigits.take(2)) {
        await _tap(t, 'ds-key-$d');
      }
      await reopen('ds-typed');
      await t.pumpAndSettle();
      expect(label('ds-typed'), '${firstDigits.take(2).join()}••');
      for (var d = 0; d < 10; d++) {
        expect(find.byKey(Key('ds-key-$d')).hitTestable(), findsOneWidget);
      }
      for (final d in firstDigits.skip(2)) {
        await _tap(t, 'ds-key-$d');
      }
      await t.pump(const Duration(milliseconds: 250));
      for (var i = 0; i < 2; i++) {
        await t.pump(const Duration(milliseconds: 620));
        final row = label('ds-digit').split(' ').map(int.parse).toList();
        await t.pump(Duration(milliseconds: ms + 600));
        for (final (index, d) in row.indexed) {
          await _tap(t, 'ds-key-${index == 0 ? (d + 1) % 10 : d}');
        }
        await t.pump(const Duration(milliseconds: 250));
      }
      await _wonAndWalked(t);
      expect(GamePreset.str(_task), 'digit-span/all/2');
      expect(state.get(personal), '13');
      expect(state.get(dsPersonalBestKey), '9');
      expect(state.get(storage), isNull);
      nav.currentState!.pop();
      await t.pumpAndSettle();
    },
  );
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
