import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/authored_trails/registry.dart';
import 'package:psygames_flutter/games/chinese_tones/model.dart';
import 'package:psygames_flutter/games/chinese_tones/screen.dart';
import 'package:psygames_flutter/games/dictation/screen.dart';
import 'package:psygames_flutter/games/faces_names/model.dart';
import 'package:psygames_flutter/games/languages/learning_profile.dart';
import 'package:psygames_flutter/games/languages/trail/progress.dart';
import 'package:psygames_flutter/games/memory_palace/screen.dart';
import 'package:psygames_flutter/games/pause/breath_cues.dart';
import 'package:psygames_flutter/games/pause/screen.dart';
import 'package:psygames_flutter/games/phoneme_pairs/model.dart';
import 'package:psygames_flutter/games/phoneme_pairs/screen.dart';
import 'package:psygames_flutter/games/pseudoword_echo/screen.dart';
import 'package:psygames_flutter/games/rhythm_pitch/core.dart';
import 'package:psygames_flutter/games/rhythm_pitch/screen.dart';
import 'package:psygames_flutter/games/rhythm_pitch/tones.dart';
import 'package:psygames_flutter/games/rmet/model.dart';
import 'package:psygames_flutter/games/rmet/screen.dart';
import 'package:psygames_flutter/games/vocab_srs/screen.dart';
import 'package:psygames_flutter/games/vocab_srs/typing.dart';
import 'package:psygames_flutter/games/word_pairs/screen.dart';
import 'package:psygames_flutter/shell/authored_hub_trail.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail_checkpoint.dart';
import 'package:psygames_flutter/shell/trail/profile_schedule_store.dart';
import 'package:psygames_flutter/shell/voice.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/trail_settings.dart';

class _BreathRecorder implements BreathSound {
  final played = <BreathCue>[];

  @override
  Future<void> play(BreathCue cue) async => played.add(cue);

  @override
  Future<void> dispose() async {}
}

// The game picks the stimulus, and the test answers the word sent to audio.
class _VoiceRecorder implements VoiceBackend {
  final words = <String>[];

  @override
  Future<bool> speakSystem(String text, String bcp47, double rate) async {
    words.add(text);
    return true;
  }

  @override
  Future<void> cancel() async {}

  @override
  Future<bool> hasSystemVoice(String bcp47) async => true;

  @override
  Future<bool> playUrl(String url, double rate) async => false;
}

class _RhythmPlayback implements RpToneBackend {
  Completer<void>? pending;

  @override
  Future<void> load(Uint8List wav, double volume) async {}

  @override
  Future<void> start() => (pending = Completer<void>()).future;

  void finish() {
    final playing = pending;
    pending = null;
    playing?.complete();
  }

  @override
  Future<void> stop() async => finish();

  @override
  Future<void> dispose() async => finish();
}

const _start = Key('authored-trail-start');
const _journey = Key('level-advance-trail');
const _cat = Key('level-map-synapse');

Future<void> _ready(WidgetTester t, Finder finder) async {
  await t.runAsync(() async {
    for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 12));
      await t.pump(const Duration(milliseconds: 30));
    }
  });
  expect(finder, findsOneWidget);
}

Future<void> _tap(WidgetTester t, String key) async {
  await t.tap(find.byKey(ValueKey(key)));
  await t.pump();
}

Future<void> _showJourney(WidgetTester t) async {
  await t.pump(LevelTransition.closeDelay);
  await _ready(t, find.byKey(_journey));
  final cat = find.byKey(_cat);
  final before = t.getCenter(cat);
  await t.pump(VictoryTrailTiming.departure);
  await t.pump(const Duration(milliseconds: 300));
  expect(t.getCenter(cat), isNot(before));
  for (var i = 0; i < 45 && cat.evaluate().isNotEmpty; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  expect(find.byKey(_journey), findsNothing);
}

Future<void> _openPinnedCard(
  WidgetTester t,
  NavigatorState nav,
  SharedState state,
  String hub,
  HubTrailKind kind,
) async {
  final chosen = nav.push<HubCardTap>(
    MaterialPageRoute(builder: (_) => HybridApp.native[hub]!(state)),
  );
  final card = find.byKey(ValueKey('hub-card-${kind.route}'));
  await _ready(t, card);
  await t.pumpAndSettle();
  final cards = find.byWidgetPredicate(
    (w) => (w.key?.toString() ?? '').contains('hub-card-'),
  );
  expect(cards.evaluate().first.widget.key, ValueKey('hub-card-${kind.route}'));
  await t.tap(card);
  await t.pumpAndSettle();
  final route = (await chosen)!.route;
  expect(route, kind.route);
  nav.push<void>(
    MaterialPageRoute(builder: (_) => HybridApp.native[route]!(state)),
  );
  await _ready(t, find.byKey(_start));
  await t.pumpAndSettle();
}

Future<void> _checkOutcome(WidgetTester t, bool passed) async {
  final outcome = find.byType(LevelResult);
  await _ready(t, outcome);
  expect(t.widget<LevelResult>(outcome).report?.goalMet, passed);
}

Future<void> _playPhonemes(
  WidgetTester t,
  _VoiceRecorder voice,
  int level, {
  required bool win,
}) async {
  var previous = 0;
  for (var round = 0; round < phLevelParams(level).trials; round++) {
    final first = find.byKey(const Key('ph-word-0'));
    await _ready(
      t,
      find
          .byWidgetPredicate(
            (w) =>
                w is FilledButton &&
                w.key == const Key('ph-word-0') &&
                w.onPressed != null,
          )
          .hitTestable(),
    );
    await t.pump(const Duration(milliseconds: 450));
    if (round > 0) expect(voice.words, hasLength(previous + 1));
    previous = voice.words.length;
    final label = t
        .widgetList<Text>(
          find.descendant(of: first, matching: find.byType(Text)),
        )
        .first
        .data;
    final correct = label == voice.words.last ? 0 : 1;
    await _tap(t, 'ph-word-${win ? correct : 1 - correct}');
    await t.pump(const Duration(milliseconds: 1200));
  }
}

Future<void> _playFaces(WidgetTester t, int level) async {
  await _ready(t, find.byKey(const Key('fn-next')));
  await t.pumpAndSettle();
  final library = FacesNamesLibrary.fromJsonString(
    File('assets/faces-names.json').readAsStringSync(),
  );
  final board = generateFacesNamesPuzzle(library, 'faces-names-$level', level);
  for (final _ in board.studiedPersonIds) {
    await _tap(t, 'fn-next');
  }
  for (final problem in board.interferencePrompts) {
    await _tap(t, 'sum-${problem.answer}');
  }
  for (final trial in board.trials) {
    await _tap(t, 'face-${trial.targetPersonId}');
    await _tap(t, 'name-${trial.targetPersonId}');
  }
}

Future<void> _playPalace(WidgetTester t, {required bool win}) async {
  await _ready(t, find.byKey(const Key('mp-to-place')));
  await t.pumpAndSettle();
  await _tap(t, 'mp-to-place');
  final items = t.allWidgets
      .map((w) => w.key)
      .whereType<ValueKey<String>>()
      .map((k) => k.value)
      .where((key) => key.startsWith('item-'))
      .map((key) => key.substring('item-'.length))
      .toSet()
      .toList();
  expect(items.length, greaterThan(1));
  for (final (i, id) in items.indexed) {
    await t.ensureVisible(find.byKey(ValueKey('item-$id')));
    await t.pump();
    await _tap(t, 'item-$id');
    await _tap(t, 'locus-$i');
  }
  await _tap(t, 'mp-confirm');
  await _tap(t, 'mp-to-recall');
  final recalled = win ? items : [...items.skip(1), items.first];
  for (final id in recalled) {
    await _tap(t, 'candidate-$id');
  }
  await _tap(t, 'mp-to-reverse');
  for (final id in recalled.reversed) {
    await _tap(t, 'candidate-$id');
  }
}

void main() {
  late SharedState state;

  setUp(() async {
    rootBundle.evict('assets/faces-names.json');
    rootBundle.evict('assets/memory-palace.json');
    rootBundle.evict('assets/vocab/phoneme-pairs.json');
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'nzt48',
      'psygames_faces_names_level_nzt48': '8',
      'psygames_phoneme_pairs_level_nzt48': '6',
      'psygames_rhythm_pitch_level_nzt48': '7',
    });
    state = await SharedState.open();
    final resolve = LevelTransition.resolve;
    final delay = LevelTransition.closeDelay;
    final effects = LevelResult.effects;
    LevelResult.effects = true;
    LevelTransition.closeDelay = const Duration(milliseconds: 2000);
    LevelTransition.resolve = (route) =>
        HybridApp.native[HybridApp.routeOf(route)];
    addTearDown(() {
      LevelTransition.resolve = resolve;
      LevelTransition.closeDelay = delay;
      LevelResult.effects = effects;
      GamePreset.clear();
    });
  });

  Future<void> enter(WidgetTester t, HubTrailKind kind) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: kind.screen(state)));
    await _ready(t, find.byKey(_start));
    await t.pumpAndSettle();
    await t.tap(find.byKey(_start));
    await t.pump();
    await t.pump(const Duration(milliseconds: 350));
  }

  testWidgets('Hearing settings play and restore all three added native games', (
    t,
  ) async {
    const kind = HubTrailKind.hearing;
    const tones = 'chinese-tones/regular/l1';
    const echo = 'pseudoword-echo/regular/l1';
    const dictation = 'dictation/regular/l1';
    const input = Key('dict-input');
    final personal = {'chinese_tones': '6', 'pseudoword_echo': '8', 'dictation': '4'};
    for (final entry in personal.entries) {
      await state.set(SharedState.levelKey(entry.key, 'nzt48'), entry.value);
    }
    final backend = _VoiceRecorder();
    final voice = VoiceLayer(backend: backend, soundOn: () => true);
    LevelTransition.resolve = (route) => switch (Uri.parse(route).path) {
      '/games/chinese-tones' => (s) => ChineseTonesScreen(state: s, voice: voice),
      '/games/pseudoword-echo' => (s) => PseudowordEchoScreen(state: s, voice: voice),
      '/games/dictation' => (s) => DictationScreen(state: s, voice: voice, keyboard: false),
      _ => HybridApp.native[HybridApp.routeOf(route)],
    };
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    final key = GlobalKey<NavigatorState>();
    await t.pumpWidget(MaterialApp(navigatorKey: key, home: const Scaffold()));
    final nav = key.currentState!;
    await _openPinnedCard(t, nav, state, '/games/hearing-hub', kind);
    await _tap(t, 'hub-trail-settings');
    await t.pumpAndSettle();
    for (final slug in ['phoneme-pairs', 'chinese-tones', 'pseudoword-echo', 'dictation', 'rhythm-pitch']) {
      final option = find.byKey(ValueKey('trail-settings-game-/games/$slug'));
      await t.ensureVisible(option);
      expect(t.widget<CheckboxListTile>(option).value, isTrue);
      if (slug == 'phoneme-pairs' || slug == 'rhythm-pitch') {
        await t.tap(option);
        await t.pump();
        expect(t.widget<CheckboxListTile>(option).value, isFalse);
      }
    }
    // Три игры, добавленные в тропу 02.01.2027: здесь проверяются прежние три.
    for (final route in [
      '/games/listen-scene',
      '/games/dictation?mode=championship-facts',
      '/games/dictation?mode=championship-words',
    ]) {
      await setTrailGame(t, route, false);
    }
    await _tap(t, 'trail-settings-apply');
    await t.pumpAndSettle();
    expect(
      TrailProfileScheduleStore(state, hub: kind.host).read('nzt48')?.selectedGames,
      ['/games/chinese-tones', '/games/pseudoword-echo', '/games/dictation'],
    );
    TrailCheckpoint slot(String id) =>
        TrailCheckpoint.forTask(state, profile: 'nzt48', host: kind.host, id: id);
    Future<void> start() async {
      await _tap(t, 'authored-trail-start');
      await t.pump(const Duration(milliseconds: 380));
    }
    Future<void> resume() async {
      nav.pop();
      await t.pumpAndSettle();
      await start();
    }

    final bank = zhBankFromJson(
      jsonDecode(File('assets/vocab/zh-tone-bank.json').readAsStringSync()) as Map,
    );
    Future<void> answerTone() async {
      await _ready(t, find.byWidgetPredicate(
        (w) => w is FilledButton && w.key == const Key('ct-option-0') &&
            w.onPressed != null,
      ));
      final tone = bank.entries.firstWhere(
        (row) => row.value.any((syllable) => syllable.zh == backend.words.last),
      ).key;
      await _tap(t, 'ct-option-${tone - 1}');
      await t.pump(const Duration(milliseconds: 1200));
    }
    await start();
    expect(GamePreset.str('trailTask'), tones);
    await answerTone();
    expect(slot(tones).read()?['hits'], 1);
    await _ready(t, find.byKey(const Key('ct-option-0')));
    await t.pump(const Duration(milliseconds: 500));
    final secondTone = backend.words.last;
    await resume();
    for (var trial = 1; trial < 8; trial++) {
      if (trial == 1) {
        await _ready(t, find.byKey(const Key('ct-option-0')));
        await t.pump(const Duration(milliseconds: 500));
        expect(backend.words.last, secondTone);
      }
      await answerTone();
    }
    await _checkOutcome(t, true);
    await _showJourney(t);
    expect(GamePreset.str('trailTask'), echo);
    Future<void> answerEcho() async {
      await _ready(t, find.byWidgetPredicate(
        (w) => backend.words.isNotEmpty && w is FilledButton &&
            w.key == ValueKey('echo-option-${backend.words.last}') &&
            w.onPressed != null,
      ));
      await _tap(t, 'echo-option-${backend.words.last}');
      await t.pump(const Duration(milliseconds: 700));
    }
    await answerEcho();
    expect(slot(echo).read()?['hits'], 1);
    await resume();
    for (var trial = 1; trial < 8; trial++) {
      await answerEcho();
    }
    await _checkOutcome(t, true);
    await _showJourney(t);
    expect(GamePreset.str('trailTask'), dictation);
    Future<void> type(String letters) async {
      for (final ch in letters.split('')) {
        await t.enterText(find.byKey(input), '\u200b$ch');
        await t.pump();
      }
    }
    String heard() => backend.words.last
        .split('').where((ch) => !isPunct(ch)).join().trimLeft();
    await _ready(t, find.byKey(input));
    final firstPhrase = heard();
    await type(firstPhrase.substring(0, 3));
    final saved = slot(dictation).read();
    expect(saved?['cursor'], greaterThanOrEqualTo(3));
    await resume();
    await _ready(t, find.byKey(input));
    expect(heard(), firstPhrase);
    expect(slot(dictation).read()?['cursor'], saved?['cursor']);
    await type(firstPhrase.substring(3));
    for (var phrase = 1; phrase < 4; phrase++) {
      await _ready(t, find.byKey(input));
      await type(heard());
    }
    await _checkOutcome(t, true);
    await _showJourney(t);
    expect(GamePreset.str('trailTask'), 'chinese-tones/regular/l2');
    expect(AuthoredTrailProgress.read(state, 'nzt48', kind.host).keys,
        [tones, echo, dictation]);
    for (final entry in personal.entries) {
      expect(state.get(SharedState.levelKey(entry.key, 'nzt48')), entry.value);
    }
    for (final id in [tones, echo, dictation]) {
      expect(slot(id).read(), isNull);
    }
    nav.pop();
    await t.pumpAndSettle();
  });

  testWidgets('Mnemonics plays faces, walks the cat and starts Memory Palace', (
    t,
  ) async {
    const kind = HubTrailKind.mnemonics;
    await enter(t, kind);
    await _ready(t, find.byKey(const Key('fn-next')));
    expect(GamePreset.str('trailTask'), 'faces-names/regular/l1');
    final library = FacesNamesLibrary.fromJsonString(
      File('assets/faces-names.json').readAsStringSync(),
    );
    final board = generateFacesNamesPuzzle(library, 'faces-names-1', 1);
    for (final _ in board.studiedPersonIds) {
      await _tap(t, 'fn-next');
    }
    for (final problem in board.interferencePrompts) {
      await _tap(t, 'sum-${problem.answer}');
    }
    for (final trial in board.trials) {
      await _tap(t, 'face-${trial.targetPersonId}');
      await _tap(t, 'name-${trial.targetPersonId}');
    }
    final result = find.byType(LevelResult);
    await _ready(t, result);
    expect(t.widget<LevelResult>(result).report?.goalMet, true);
    await _showJourney(t);
    final palace = find.byType(MemoryPalaceScreen);
    await _ready(t, palace);
    await _ready(t, find.byKey(const Key('mp-to-place')));
    expect(GamePreset.str('trailTask'), 'memory-palace/regular/l1');
    expect(state.get(SharedState.levelKey('faces_names', 'nzt48')), '8');
    expect(AuthoredTrailProgress.read(state, 'nzt48', kind.host), {
      'faces-names/regular/l1': 3,
    });
    Navigator.of(t.element(palace)).pop();
    await t.pumpAndSettle();
    expect(t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).current, 2);
  });

  testWidgets('Mnemonics native emotion and word guests resume and win', (t) async {
    const kind = HubTrailKind.mnemonics;
    await TrailProfileScheduleStore(state, hub: kind.host).save(
      'nzt48',
      TrailProfileScheduleState(selectedGames: ['/games/rmet', '/games/word-pairs']),
    );
    const emotionId = 'mnemonics-native/v1/rmet/1-54001';
    const wordsId = 'mnemonics-native/v1/word-pairs/1-54101';
    TrailCheckpoint checkpoint(String id) => TrailCheckpoint.forTask(
      state, profile: 'nzt48', host: kind.host, id: id,
    );
    Future<void> reopen(Finder screen) async {
      Navigator.of(t.element(screen)).pop();
      await t.pumpAndSettle();
      await _ready(t, find.byKey(_start));
      await t.tap(find.byKey(_start));
      await t.pump();
      await t.pump(const Duration(milliseconds: 350));
    }
    await enter(t, kind);
    final emotion = find.byType(RmetScreen);
    final words = find.byType(WordPairsScreen);
    final library = RmetContent.fromJsonString(File('assets/rmet.json').readAsStringSync());
    final trial = RmetSession.start(library, L.locale == 'ru' ? 'ru' : 'en', 9, seed: 54001);
    Finder correct() => find.byKey(ValueKey('rmet-option-${trial.current.correctFor(trial.locale)}'));
    await _ready(t, correct());
    expect(GamePreset.str('trailTask'), emotionId);
    await t.tap(correct());
    await t.pump();
    await _ready(t, find.byKey(const Key('rmet-correct')));
    expect((checkpoint(emotionId).read()!['answers'] as List), hasLength(1));
    await reopen(emotion);
    await _ready(t, find.byKey(const Key('rmet-correct')));
    await _tap(t, 'rmet-next');
    trial.answer(trial.current.correctFor(trial.locale), 0);
    trial.next();
    while (!trial.finished) {
      await _ready(t, correct());
      await t.tap(correct());
      await t.pump();
      await _tap(t, 'rmet-next');
      trial.answer(trial.current.correctFor(trial.locale), 0);
      trial.next();
    }
    await _checkOutcome(t, true);
    await _showJourney(t);
    await _ready(t, words);
    await _ready(t, find.byKey(const Key('wp-check')));
    expect(GamePreset.str('trailTask'), wordsId);
    final initial = checkpoint(wordsId).read()!;
    final pairs = initial['pairs'] as List;
    final right = initial['right'] as List;
    await _tap(t, 'wp-check');
    await _tap(t, 'wp-left-0');
    await _tap(t, 'wp-right-${pairs.first[1]}');
    await _tap(t, 'wp-left-1');
    expect(checkpoint(wordsId).read()!['matched'], [0]);
    await reopen(words);
    await _ready(t, find.byKey(const Key('wp-left-1')));
    expect(checkpoint(wordsId).read()!['right'], right);
    expect(checkpoint(wordsId).read()!['matched'], [0]);
    expect(checkpoint(wordsId).read()!['selectedLeft'], 1);
    await _tap(t, 'wp-right-${pairs[1][1]}');
    for (var index = 2; index < pairs.length; index++) {
      await _tap(t, 'wp-left-$index');
      await _tap(t, 'wp-right-${pairs[index][1]}');
    }
    await _checkOutcome(t, true);
    await _showJourney(t);
    await _ready(t, emotion);
    expect(AuthoredTrailProgress.read(state, 'nzt48', kind.host).keys, [emotionId, wordsId]);
    expect(checkpoint(emotionId).read(), isNull);
    expect(checkpoint(wordsId).read(), isNull);
    expect(state.get(SharedState.levelKey('word_pairs', 'nzt48')), isNull);
    expect(state.get(SharedState.levelKey('rmet', 'nzt48')), isNull);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Relaxation settings replan future tasks, not the active task', (
    t,
  ) async {
    const kind = HubTrailKind.relaxation;
    rootBundle.evict('packages/practice_kit/assets/practices.json');
    rootBundle.evict('assets/pause/copy.json');
    final engine = await t.runAsync(loadPauseCatalog);
    final copy = await t.runAsync(loadPauseCopy);
    var now = 0;
    final fallback = LevelTransition.resolve;
    LevelTransition.resolve = (route) {
      final flavor = switch (Uri.parse(route).path) {
        '/games/eye-gym' => PauseFlavor.eyeGym,
        '/games/pause' => PauseFlavor.hub,
        _ => null,
      };
      if (flavor == null) return fallback(route);
      return (s) => PauseScreen(
        state: s,
        flavor: flavor,
        engine: engine,
        copy: copy,
        clock: () => now,
        breathSound: _BreathRecorder(),
      );
    };
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    final navigator = GlobalKey<NavigatorState>();
    await t.pumpWidget(
      MaterialApp(navigatorKey: navigator, home: const Scaffold()),
    );
    final nav = navigator.currentState!;
    Future<void> openCard() =>
        _openPinnedCard(t, nav, state, '/games/relaxation-hub', kind);
    Future<void> toggle(String route) async {
      final game = find.byKey(ValueKey('trail-settings-game-$route'));
      await t.ensureVisible(game);
      await t.tap(game);
      await t.pumpAndSettle();
    }

    final eye = find.byKey(const Key('pause-eye'));
    final gear = find.byKey(const Key('hub-trail-settings'));
    final apply = find.byKey(const Key('trail-settings-apply'));
    final preview = find.byKey(
      const ValueKey('hub-trail-preview-task-eye-gym/full/1'),
    );
    Future<void> choose() async {
      await t.tap(gear);
      await t.pumpAndSettle();
    }

    final pausePreview = find.byKey(
      const ValueKey('hub-trail-preview-task-pause/solo/1'),
    );
    Future<void> applyChoices(Finder next) async {
      await t.tap(apply);
      await t.pumpAndSettle();
      await _ready(t, next);
    }

    Future<void> startEye() async {
      await t.tap(find.byKey(_start));
      await t.pump();
      await t.pump(const Duration(milliseconds: 350));
      await _ready(t, eye);
      expect(GamePreset.str('trailTask'), 'eye-gym/full/1');
    }

    await openCard();
    await choose();
    await toggle('/games/breathing');
    await toggle('/games/pause');
    await applyChoices(preview);
    expect(t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).last, 15);
    expect(eye, findsNothing);
    await startEye();
    nav.pop();
    await t.pumpAndSettle();
    await choose();
    await toggle('/games/pause');
    await toggle('/games/eye-gym');
    // Открыл и вышел без попытки, потом выключил игру: дальше идёт включённая.
    await applyChoices(pausePreview);
    expect(t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).last, 2);
    expect(AuthoredTrailProgress.read(state, 'nzt48', kind.host), isEmpty);

    nav.pop();
    await t.pumpAndSettle();
    state = await SharedState.open();
    await openCard();
    expect(preview, findsNothing);
    expect(pausePreview, findsOneWidget);
    await choose();
    await toggle('/games/eye-gym');
    await applyChoices(preview);
    await startEye();
    now += const Duration(hours: 1).inMilliseconds;
    await t.pump(const Duration(milliseconds: 16));
    await _ready(t, find.byKey(const Key('pause-done')));
    await _showJourney(t);
    await _ready(t, find.byKey(const Key('pause-playing')));
    expect(GamePreset.str('trailTask'), 'pause/solo/1');
    expect(AuthoredTrailProgress.read(state, 'nzt48', kind.host), {
      'eye-gym/full/1': 3,
    });
    expect(state.get(SharedState.levelKey('eye_gym', 'nzt48')), isNull);
    expect(state.get(SharedState.levelKey('pause', 'nzt48')), isNull);
  });

  for (final returning in [false, true]) {
    testWidgets(
      'Languages from the pinned card: two wins and reopen (returning=$returning)',
      (t) async {
        const kind = HubTrailKind.languages;
        const profile = 'nzt48';
        final wordsKey = LanguageTrailProgress.keyFor(profile, 'ru', 'en');
        SharedPreferences.setMockInitialValues({
          'language': 'ru',
          'psygames_active_profile': profile,
          if (returning) 'psygames_phoneme_pairs_level_nzt48': '6',
        });
        state = await SharedState.open();
        if (returning) {
          await const LanguageTrailProgress(
            stars: {'vocab-srs/regular/market-intro': 2},
          ).save(state, wordsKey);
        }
        final personalWords = state.get(wordsKey);
        const testWords = <Map<String, String>>[
          {'en': 'house', 'ru': 'дом', 'es': 'casa', 'cat': 'home'},
          {'en': 'water', 'ru': 'вода', 'es': 'agua', 'cat': 'food'},
          {'en': 'dog', 'ru': 'собака', 'es': 'perro', 'cat': 'animals'},
          {'en': 'book', 'ru': 'книга', 'es': 'libro', 'cat': 'things'},
          {'en': 'table', 'ru': 'стол', 'es': 'mesa', 'cat': 'things'},
        ];
        final voice = _VoiceRecorder();
        LevelTransition.resolve = (route) => switch (Uri.parse(route).path) {
          '/games/vocab-srs' => (s) => VocabSrsScreen(
              state: s,
              vocabOverride: testWords,
            ),
          '/games/phoneme-pairs' => (s) => PhonemePairsScreen(
              state: s,
              voice: VoiceLayer(backend: voice, soundOn: () => true),
            ),
          _ => HybridApp.native[HybridApp.routeOf(route)],
        };
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(390, 844);
        addTearDown(t.view.reset);
        final key = GlobalKey<NavigatorState>();
        await t.pumpWidget(
          MaterialApp(navigatorKey: key, home: const Scaffold()),
        );
        final nav = key.currentState!;
        Future<void> openCard() =>
            _openPinnedCard(t, nav, state, '/games/languages-hub', kind);
        final steps = await kind.load();
        final ids = steps.take(2).map((step) => step.id).toList();
        const stimulus = Key('vocab-word');

        Future<void> playWords({required bool win}) async {
          final question = find.byKey(stimulus);
          await _ready(t, question);
          final answers = win ? testWords.length : 3;
          for (var i = 0; i < answers; i++) {
            final shown = t.widget<Text>(question).data!;
            final word = testWords.firstWhere((row) => row.values.contains(shown));
            final right = word[learningAnchor(state)] ?? word['en']!;
            final wrong = testWords.firstWhere((row) => row != word)[learningAnchor(state)]!;
            final answer = find.byKey(Key('vocab-option-${win ? right : wrong}'));
            await t.ensureVisible(answer);
            await t.tap(answer);
            await t.pump();
            await t.pump(Duration(milliseconds: win ? 500 : 1200));
            await t.pumpAndSettle();
          }
          await _ready(t, find.byType(LevelResult));
        }

        await openCard();
        expect(
          t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).current,
          1,
        );
        await t.tap(find.byKey(_start));
        await t.pump();
        await t.pump(const Duration(milliseconds: 350));
        await _ready(t, find.byKey(stimulus));
        expect(GamePreset.str('trailTask'), ids[0]);
        await playWords(win: true);
        await _showJourney(t);

        await _ready(t, find.byType(PhonemePairsScreen));
        expect(GamePreset.str('trailTask'), ids[1]);
        await _playPhonemes(t, voice, 1, win: true);
        await _checkOutcome(t, true);
        await _showJourney(t);

        nav.pop();
        await t.pumpAndSettle();
        nav.pop();
        await t.pumpAndSettle();
        state = await SharedState.open();
        await openCard();
        expect(
          t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).current,
          3,
        );
        expect(AuthoredTrailProgress.read(state, profile, kind.host), {
          for (final id in ids) id: 3,
        });
        expect(state.get(wordsKey), personalWords);
        expect(
          state.get(SharedState.levelKey('phoneme_pairs', profile)),
          returning ? '6' : null,
        );
      },
    );

    testWidgets(
      'Relaxation from the pinned card: early exit and three practices (returning=$returning)',
      (t) async {
        const kind = HubTrailKind.relaxation;
        const profile = 'nzt48';
        const personal = {'breathing': '6', 'eye_gym': '8', 'pause': '7'};
        SharedPreferences.setMockInitialValues({
          'psygames_active_profile': profile,
          if (returning)
            for (final entry in personal.entries)
              SharedState.levelKey(entry.key, profile): entry.value,
        });
        state = await SharedState.open();
        rootBundle.evict('packages/practice_kit/assets/practices.json');
        rootBundle.evict('assets/pause/copy.json');
        final engine = await t.runAsync(loadPauseCatalog);
        final copy = await t.runAsync(loadPauseCopy);
        final sound = _BreathRecorder();
        var now = 0;
        final fallback = LevelTransition.resolve;
        LevelTransition.resolve = (route) {
          final flavor = switch (Uri.parse(route).path) {
            '/games/breathing' => PauseFlavor.breathing,
            '/games/eye-gym' => PauseFlavor.eyeGym,
            '/games/pause' => PauseFlavor.hub,
            _ => null,
          };
          if (flavor == null) return fallback(route);
          return (s) => PauseScreen(
            state: s,
            flavor: flavor,
            engine: engine,
            copy: copy,
            clock: () => now,
            breathSound: sound,
          );
        };
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(390, 844);
        addTearDown(t.view.reset);
        final navigator = GlobalKey<NavigatorState>();
        await t.pumpWidget(
          MaterialApp(navigatorKey: navigator, home: const Scaffold()),
        );
        final nav = navigator.currentState!;
        Future<void> openCard() =>
            _openPinnedCard(t, nav, state, '/games/relaxation-hub', kind);
        Future<void> start() async {
          await t.tap(find.byKey(_start));
          await t.pump();
          await t.pump(const Duration(milliseconds: 350));
        }

        final outcome = find.byKey(const Key('pause-done'));
        final eye = find.byKey(const Key('pause-eye'));
        final lead = find.byKey(const Key('pause-lead'));
        final playing = find.byKey(const Key('pause-playing'));
        final progress = <String, int>{};
        void expectCredit() => expect(
          AuthoredTrailProgress.read(state, profile, kind.host),
          progress,
        );
        Future<void> complete(String task, Finder field) async {
          await _ready(t, field);
          expect(GamePreset.str('trailTask'), task);
          expect(outcome, findsNothing);
          expectCredit();
          // Advance the injected clock, not the game state: real exercise
          // completion still has to publish the result and report the win.
          now += const Duration(hours: 1).inMilliseconds;
          await t.pump(const Duration(milliseconds: 16));
          await _ready(t, outcome);
          expect(t.widget(outcome), isA<LevelResult>());
          await _showJourney(t);
          progress[task] = 3;
          expectCredit();
        }

        await openCard();
        await start();
        await _ready(t, lead);
        now += const Duration(seconds: 5).inMilliseconds;
        await t.pump(const Duration(milliseconds: 16));
        await _ready(t, playing);
        nav.pop();
        await t.pumpAndSettle();
        expectCredit();
        await _ready(t, find.byKey(_start));
        expect(sound.played, isNot(contains(BreathCue.win)));
        expect(
          t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).current,
          1,
        );

        await start();
        await complete('breathing/box/1', lead);
        await complete('eye-gym/full/1', eye);
        await complete('pause/solo/1', playing);
        await _ready(t, eye);
        expect(GamePreset.str('trailTask'), 'eye-gym/full/2');
        expect(sound.played.where((cue) => cue == BreathCue.win), hasLength(2));

        nav.pop();
        await t.pumpAndSettle();
        nav.pop();
        await t.pumpAndSettle();
        state = await SharedState.open();
        await openCard();
        expect(
          t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).current,
          4,
        );
        expectCredit();
        for (final entry in personal.entries) {
          expect(
            state.get(SharedState.levelKey(entry.key, profile)),
            returning ? entry.value : null,
          );
        }
      },
    );

    testWidgets(
      'Hearing from the pinned card: three wins, loss/retry and reopen (returning=$returning)',
      (t) async {
        const kind = HubTrailKind.hearing;
        SharedPreferences.setMockInitialValues({
          'psygames_active_profile': 'nzt48',
          if (returning) 'psygames_phoneme_pairs_level_nzt48': '6',
          if (returning) 'psygames_rhythm_pitch_level_nzt48': '7',
        });
        state = await SharedState.open();
        await TrailProfileScheduleStore(state, hub: kind.host).save(
          'nzt48',
          TrailProfileScheduleState(
            selectedGames: ['/games/phoneme-pairs', '/games/rhythm-pitch'],
          ),
        );
        final voice = _VoiceRecorder();
        final audio = _RhythmPlayback();
        var now = 0.0;
        LevelTransition.resolve = (route) => switch (Uri.parse(route).path) {
          '/games/phoneme-pairs' => (s) => PhonemePairsScreen(
            state: s,
            voice: VoiceLayer(backend: voice, soundOn: () => true),
          ),
          '/games/rhythm-pitch' => (s) => RhythmPitchScreen(
            state: s,
            clock: () => now,
            backend: audio,
          ),
          _ => HybridApp.native[HybridApp.routeOf(route)],
        };
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(390, 844);
        addTearDown(t.view.reset);
        final key = GlobalKey<NavigatorState>();
        await t.pumpWidget(
          MaterialApp(navigatorKey: key, home: const Scaffold()),
        );
        final nav = key.currentState!;
        Future<void> openCard() =>
            _openPinnedCard(t, nav, state, '/games/hearing-hub', kind);

        await openCard();
        expect(
          t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).current,
          1,
        );
        await t.tap(find.byKey(_start));
        await t.pump();
        await t.pump(const Duration(milliseconds: 350));
        expect(GamePreset.str('trailTask'), 'phoneme-pairs/regular/l1');
        await _playPhonemes(t, voice, 1, win: true);
        await _checkOutcome(t, true);
        await _showJourney(t);

        await _ready(t, find.byKey(const Key('rp-play-calibration')));
        await t.pumpAndSettle();
        expect(GamePreset.str('trailTask'), 'rhythm-pitch/regular/l1');
        now = 1000;
        await _tap(t, 'rp-play-calibration');
        expect(audio.pending, isNotNull);
        for (final time in [1100.0, 1550.0, 2000.0, 2450.0]) {
          now = time;
          await _tap(t, 'rp-calibration-tap');
        }
        audio.finish();
        await t.pump();
        await _tap(t, 'rp-continue');
        await _tap(t, 'rp-play');
        expect(find.byKey(const Key('rp-listening')), findsOneWidget);
        now = 5000;
        audio.finish();
        await t.pump();
        final rhythm = generateRhythmPitchRound(
          'rhythm-pitch-1',
          1,
          'rhythm-echo',
        ) as RhythmEchoRound;
        for (final beat in rhythm.beats) {
          now = 5000 + beat.onsetMs + 40;
          await _tap(t, 'rp-tap');
        }
        now = 9000;
        await _tap(t, 'rp-submit');
        await _checkOutcome(t, true);
        await _showJourney(t);

        await _ready(t, find.byKey(const Key('ph-word-0')));
        expect(GamePreset.str('trailTask'), 'phoneme-pairs/regular/l2');
        final failedRun = GamePreset.str('ladderRun');
        await _playPhonemes(t, voice, 2, win: false);
        await _checkOutcome(t, false);
        expect(find.byKey(_journey), findsNothing);
        expect(AuthoredTrailProgress.read(state, 'nzt48', kind.host), {
          'phoneme-pairs/regular/l1': 3,
          'rhythm-pitch/regular/l1': 3,
        });
        await _tap(t, 'level-result-next');
        await _ready(t, find.byKey(const Key('ph-word-0')));
        expect(GamePreset.str('trailTask'), 'phoneme-pairs/regular/l2');
        expect(GamePreset.str('ladderRun'), isNot(failedRun));
        await _playPhonemes(t, voice, 2, win: true);
        await _checkOutcome(t, true);
        await _showJourney(t);
        await _ready(t, find.byType(RhythmPitchScreen));
        expect(GamePreset.str('trailTask'), 'rhythm-pitch/regular/l2');

        nav.pop();
        await t.pumpAndSettle();
        nav.pop();
        await t.pumpAndSettle();
        state = await SharedState.open();
        await openCard();
        expect(
          t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).current,
          4,
        );
        expect(AuthoredTrailProgress.read(state, 'nzt48', kind.host), {
          'phoneme-pairs/regular/l1': 3,
          'rhythm-pitch/regular/l1': 3,
          'phoneme-pairs/regular/l2': 3,
        });
        expect(
          state.get(SharedState.levelKey('phoneme_pairs', 'nzt48')),
          returning ? '6' : null,
        );
        expect(
          state.get(SharedState.levelKey('rhythm_pitch', 'nzt48')),
          returning ? '7' : null,
        );
      },
    );

    testWidgets(
      'Mnemonics from the pinned card: three wins, loss/retry and reopen (returning=$returning)',
      (t) async {
        const kind = HubTrailKind.mnemonics;
        SharedPreferences.setMockInitialValues({
          'psygames_active_profile': 'nzt48',
          if (returning) 'psygames_faces_names_level_nzt48': '8',
          if (returning) 'psygames_memory_palace_level_nzt48': '4',
        });
        state = await SharedState.open();
        await TrailProfileScheduleStore(state, hub: kind.host).save(
          'nzt48',
          TrailProfileScheduleState(selectedGames: ['/games/faces-names', '/games/memory-palace']),
        );
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(390, 844);
        addTearDown(t.view.reset);
        final nav = GlobalKey<NavigatorState>();
        await t.pumpWidget(
          MaterialApp(navigatorKey: nav, home: const Scaffold()),
        );

        Future<void> openCard() => _openPinnedCard(
          t,
          nav.currentState!,
          state,
          '/games/mnemonics-hub',
          kind,
        );

        await openCard();
        expect(
          t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).current,
          1,
        );
        await t.tap(find.byKey(_start));
        await t.pump();
        await t.pump(const Duration(milliseconds: 350));
        expect(
          GamePreset.str('trailTask'),
          'faces-names/regular/l1',
          reason: 'the pinned route starts the first authored guest',
        );
        await _playFaces(t, 1);
        await _checkOutcome(t, true);
        await _showJourney(t);
        await _ready(t, find.byType(MemoryPalaceScreen));
        expect(GamePreset.str('trailTask'), 'memory-palace/regular/l1');
        final failedRun = GamePreset.str('ladderRun');
        await _playPalace(t, win: false);
        await _checkOutcome(t, false);
        expect(find.byKey(_journey), findsNothing);
        expect(AuthoredTrailProgress.read(state, 'nzt48', kind.host), {
          'faces-names/regular/l1': 3,
        });
        await _tap(t, 'level-result-next');
        await _ready(t, find.byKey(const Key('mp-to-place')));
        expect(GamePreset.str('trailTask'), 'memory-palace/regular/l1');
        expect(GamePreset.str('ladderRun'), isNot(failedRun));
        await _playPalace(t, win: true);
        await _checkOutcome(t, true);
        await _showJourney(t);
        await _ready(t, find.byKey(const Key('fn-next')));
        expect(GamePreset.str('trailTask'), 'faces-names/regular/l2');
        await _playFaces(t, 2);
        await _checkOutcome(t, true);
        await _showJourney(t);
        await _ready(t, find.byType(MemoryPalaceScreen));
        expect(GamePreset.str('trailTask'), 'memory-palace/regular/l2');
        expect(AuthoredTrailProgress.read(state, 'nzt48', kind.host).keys, [
          'faces-names/regular/l1',
          'memory-palace/regular/l1',
          'faces-names/regular/l2',
        ]);
        final navigator = nav.currentState!;
        navigator.pop();
        await t.pumpAndSettle();
        navigator.pop();
        await t.pumpAndSettle();
        state = await SharedState.open();
        await openCard();
        expect(
          t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).current,
          4,
        );
        expect(
          state.get(SharedState.levelKey('faces_names', 'nzt48')),
          returning ? '8' : null,
        );
        expect(
          state.get(SharedState.levelKey('memory_palace', 'nzt48')),
          returning ? '4' : null,
        );
      },
    );
  }
}
