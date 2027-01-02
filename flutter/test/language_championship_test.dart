import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/dictation/screen.dart';
import 'package:psygames_flutter/games/language_championship/dictation_rounds.dart';
import 'package:psygames_flutter/games/language_championship/dictation_series.dart';
import 'package:psygames_flutter/games/language_championship/progress.dart';
import 'package:psygames_flutter/shell/asset_server.dart';
import 'package:psygames_flutter/shell/game_rules.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/games/language_championship/rounds.dart';
import 'package:psygames_flutter/games/language_championship/screen.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/voice.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart'
    as wv;

import 'hybrid_overlay_route_repro_test.dart'
    show FakeWebViewPlatform, resetHarnessSingletons;
import 'support/game_clock_fake.dart';

class TestVoice implements VoiceBackend {
  final spoken = <(String, String)>[];
  Completer<bool>? pending;
  bool available = true;

  @override
  Future<bool> hasSystemVoice(String bcp47) async => available;

  @override
  Future<bool> speakSystem(String text, String bcp47, double rate) {
    spoken.add((text, bcp47));
    return (pending = Completer<bool>()).future;
  }

  @override
  Future<bool> playUrl(String url, double rate) =>
      throw StateError('Listening must use the system voice');

  @override
  Future<void> cancel() async {
    final speech = pending;
    if (speech != null && !speech.isCompleted) speech.complete(false);
  }
}

const start = Key('language-champ-start');
const play = Key('language-champ-play');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('authored language exercises have all primary glosses', () async {
    final bank = await LanguageChampionshipContent.load();
    expect(bank.rules, hasLength(32));
    expect(bank.meanings, hasLength(9));
    final glosses = [
      for (final round in bank.rules) ...[
        round.prompt,
        round.rule,
        for (final example in round.examples) example.meaning,
      ],
      for (final round in bank.meanings) ...[round.a, round.b],
    ];
    for (final gloss in glosses) {
      for (final locale in L.locales) {
        expect(gloss[locale], isNotEmpty, reason: '$locale: ${gloss['en']}');
        if (locale == 'en' ||
            const {'ma', 'ti', 'lu', 'tima'}.contains(gloss['en']) ||
            int.tryParse(gloss['en']!) != null) {
          continue;
        }
        expect(
          gloss[locale],
          isNot(gloss['en']),
          reason: '$locale: ${gloss['en']}',
        );
      }
    }
  });
  late SharedState state;
  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'language': 'ru',
      'psygames_first_run_done': '1',
      'psygames_haptic_enabled': 'false',
      'psygames_active_profile': 'nzt48',
    });
    state = await SharedState.open();
    await L.load('ru');
  });

  Future<void> tap(WidgetTester tester, Key key) async {
    final finder = find.byKey(key);
    if (key == start || key == const Key('dictation-series-start')) {
      final ready = find.byWidgetPredicate(
        (widget) =>
            widget is GameShell &&
            widget.startAction?.key == key &&
            widget.startAction?.onTap != null,
      );
      await tester.runAsync(() async {
        for (var i = 0; i < 50 && ready.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await tester.pump(const Duration(milliseconds: 20));
        }
      });
      expect(ready, findsOneWidget, reason: 'the real game bank is ready');
    }
    await Scrollable.ensureVisible(tester.element(finder), alignment: .5);
    await tester.pumpAndSettle();
    expect(
      finder.hitTestable(),
      findsOneWidget,
      reason: '$key must be tappable',
    );
    await tester.tap(finder.hitTestable());
    await tester.pumpAndSettle();
  }

  Future<void> mount(WidgetTester t, Widget screen) async {
    useFakeGameClock(t);
    t.view.physicalSize = const Size(312, 680);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: screen));
    await t.pumpAndSettle();
  }

  Future<void> advanceAfterReview(WidgetTester t) async {
    expect(find.byKey(const Key('language-champ-next')), findsNothing);
    await t.pump(const Duration(seconds: 2));
    await t.pumpAndSettle();
  }

  Future<void> dismissRules(WidgetTester t) async {
    final dialog = find.byType(AlertDialog);
    if (dialog.evaluate().isEmpty) return;
    final close = find
        .descendant(
          of: dialog,
          matching: find.widgetWithText(TextButton, L.t('close')),
        )
        .hitTestable();
    expect(close, findsOneWidget);
    await t.tap(close);
    await t.pumpAndSettle();
  }

  test('cards have one owner and open distinct native routes', () {
    final languageHub =
        HybridApp.native['/games/languages-hub']!(state) as HubScreen;
    final hearingHub =
        HybridApp.native['/games/hearing-hub']!(state) as HubScreen;
    expect(languageHub.additionalCards.map((c) => c.route), [
      ChampionshipGame.rule.route,
      ChampionshipGame.meaning.route,
    ]);
    expect(hearingHub.additionalCards.map((c) => c.route), [
      ChampionshipGame.scene.route,
      ...DictationSeriesKind.values.map((kind) => kind.route),
    ]);
    for (final game in ChampionshipGame.values) {
      final screen =
          HybridApp.native[game.route]!(state) as LanguageChampionshipScreen;
      expect(screen.game, game);
    }
  });

  testWidgets('assemble all rule sentences with feedback and retry', (t) async {
    await mount(t, HybridApp.native[ChampionshipGame.rule.route]!(state));
    await tap(t, start);
    expect(find.byKey(const Key('language-champ-next')), findsNothing);
    await tap(t, const Key('language-rule-vek'));
    expect(find.text(L.t('incorrect')), findsOneWidget);
    expect(LanguageSeriesProgress(state, 'rule').read(32), 0);
    for (final round in (await LanguageChampionshipContent.load()).rules) {
      for (final token in round.answer) {
        await tap(t, ValueKey('language-rule-$token'));
      }
      expect(
        t.widget<Text>(find.byKey(const Key('language-rule-response'))).data,
        round.answer.join('  '),
      );
      await advanceAfterReview(t);
    }
    expect(find.text('32 / 32'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('feedback emits one outcome haptic and respects OFF', (t) async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <String>[];
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        calls.add(call.arguments as String);
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await state.set('psygames_haptic_enabled', 'true');
    await mount(t, HybridApp.native[ChampionshipGame.meaning.route]!(state));
    await tap(t, start);
    calls.clear();
    await tap(t, const Key('language-meaning-apart'));
    expect(calls, ['HapticFeedbackType.heavyImpact']);
    calls.clear();
    await tap(t, const Key('language-meaning-inside'));
    expect(calls, ['HapticFeedbackType.mediumImpact']);
    expect(
      t
          .widget<OutlinedButton>(
            find.byKey(const Key('language-meaning-inside')),
          )
          .onPressed,
      isNull,
    );
    final release = holdGame();
    addTearDown(release);
    await t.pump(const Duration(seconds: 2));
    expect(find.text('A · Синие мячи'), findsOneWidget);
    release();
    await state.set('psygames_haptic_enabled', 'false');
    await advanceAfterReview(t);
    calls.clear();
    await tap(t, const Key('language-meaning-apart'));
    expect(calls, isEmpty);
  });

  testWidgets('complete every set relation on a small display', (t) async {
    await mount(t, HybridApp.native[ChampionshipGame.meaning.route]!(state));
    await tap(t, start);
    await tap(t, const Key('language-meaning-apart'));
    expect(find.text(L.t('incorrect')), findsOneWidget);
    for (final round in (await LanguageChampionshipContent.load()).meanings) {
      expect(round.choices.toSet(), hasLength(round.choices.length));
      await tap(t, ValueKey('language-meaning-${round.answer.name}'));
      await advanceAfterReview(t);
    }
    expect(find.text('9 / 9'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  for (final (lang, languageName, locale) in [
    ('en', 'English', 'en-US'),
    ('de', 'Deutsch', 'de-DE'),
    ('es', 'Español', 'es-ES'),
  ]) {
    testWidgets('audio opens after playback and finishes $lang', (t) async {
      final voice = TestVoice();
      await mount(
        t,
        LanguageChampionshipScreen(
          state: state,
          game: ChampionshipGame.scene,
          voice: VoiceLayer(backend: voice, soundOn: () => true),
        ),
      );
      if (lang != 'en') await t.tap(find.text(languageName));
      await tap(t, start);
      final rounds = sceneRounds[lang]!;
      for (final round in rounds) {
        final answer = find.byKey(
          ValueKey('language-scene-${round.answer.name}'),
        );
        expect(t.widget<OutlinedButton>(answer).onPressed, isNull);
        await t.tap(find.byKey(play));
        await t.pump();
        expect(voice.spoken.last, (round.phrase, locale));
        expect(t.widget<OutlinedButton>(answer).onPressed, isNull);
        expect(find.text(round.phrase), findsNothing);
        voice.pending!.complete(true);
        await t.pumpAndSettle();
        expect(find.text(round.phrase), findsNothing);
        await tap(t, ValueKey('language-scene-${round.answer.name}'));
        expect(find.text(round.phrase), findsOneWidget);
        await advanceAfterReview(t);
      }
      expect(find.text('4 / 4'), findsOneWidget);
      expect(voice.spoken, hasLength(4));
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('unavailable voice and failed playback keep answers disabled', (
    t,
  ) async {
    final voice = TestVoice()..available = false;
    await mount(
      t,
      LanguageChampionshipScreen(
        state: state,
        game: ChampionshipGame.scene,
        voice: VoiceLayer(backend: voice, soundOn: () => true),
      ),
    );
    await tap(t, start);
    const answer = ValueKey('language-scene-redCup');
    await tap(t, play);
    expect(voice.spoken, isEmpty);
    expect(find.byKey(const Key('listening-prompt-error')), findsOneWidget);
    expect(t.widget<OutlinedButton>(find.byKey(answer)).onPressed, isNull);
    voice.available = true;
    await t.tap(find.byKey(play));
    await t.pump();
    voice.pending!.complete(false);
    await t.pumpAndSettle();
    expect(find.byKey(const Key('listening-prompt-error')), findsOneWidget);
    expect(t.widget<OutlinedButton>(find.byKey(answer)).onPressed, isNull);
  });

  testWidgets('pausing a prompt cancels it and still requires playback', (
    t,
  ) async {
    final backend = TestVoice();
    await mount(
      t,
      LanguageChampionshipScreen(
        state: state,
        game: ChampionshipGame.scene,
        voice: VoiceLayer(backend: backend, soundOn: () => true),
      ),
    );
    await tap(t, start);
    await t.tap(find.byKey(play));
    await t.pump();
    final pending = backend.pending!;
    final release = holdGame();
    addTearDown(release);
    await t.pumpAndSettle();
    expect(pending.isCompleted, isTrue);
    release();
    await t.pumpAndSettle();
    final answer = find.byKey(const ValueKey('language-scene-redCup'));
    expect(t.widget<OutlinedButton>(answer).onPressed, isNull);
    await t.tap(find.byKey(play));
    await t.pump();
    backend.pending!.complete(true);
    await t.pumpAndSettle();
    expect(t.widget<OutlinedButton>(answer).onPressed, isNotNull);
  });

  testWidgets('standalone series resumes from the first unsolved round', (
    t,
  ) async {
    final route = HybridApp.native[ChampionshipGame.meaning.route]!;
    await mount(t, route(state));
    await tap(t, start);
    await tap(t, const Key('language-meaning-inside'));
    expect(LanguageSeriesProgress(state, 'meaning').read(9), 1);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(MaterialApp(home: route(await SharedState.open())));
    await t.pumpAndSettle();
    await tap(t, start);
    expect(find.text('A · Вторники'), findsOneWidget);
    expect(find.text('A · Синие мячи'), findsNothing);
  });

  testWidgets('HybridApp opens each new card and returns to the same hub', (
    t,
  ) async {
    resetHarnessSingletons();
    addTearDown(resetHarnessSingletons);
    final server = (await t.runAsync(AssetServer.startOfflineTest))!;
    addTearDown(server.stop);
    final web = FakeWebViewPlatform();
    wv.WebViewPlatform.instance = web;
    await L.load('ru');
    await GameRules.load();
    await LevelRules.load();
    t.view.physicalSize = const Size(402, 874);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        home: HybridApp(state: state, server: server),
      ),
    );
    await t.pump(const Duration(milliseconds: 400));

    Future<void> waitFor(Finder finder) async {
      for (var i = 0; i < 60 && finder.evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 50));
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 8)),
        );
      }
      expect(finder, findsOneWidget);
      await t.pump(const Duration(milliseconds: 400));
    }

    final page = web.controllers.first;
    for (final (hub, games) in [
      (
        '/games/languages-hub',
        [ChampionshipGame.rule, ChampionshipGame.meaning],
      ),
      ('/games/hearing-hub', [ChampionshipGame.scene]),
    ]) {
      page.emit(SharedState.channel, {
        'op': 'route',
        'url': '${server.origin}$hub',
      });
      final parent = find.byWidgetPredicate(
        (w) => w is HubScreen && w.hubRoute == hub,
      );
      await waitFor(parent);
      for (final game in games) {
        final card = find.byKey(ValueKey('hub-card-${game.route}'));
        await waitFor(card);
        await t.ensureVisible(card);
        await t.pump(const Duration(milliseconds: 200));
        expect(card.hitTestable(), findsOneWidget);
        await t.tap(card);
        final screen = find.byWidgetPredicate(
          (w) => w is LanguageChampionshipScreen && w.game == game,
        );
        await waitFor(screen);
        await dismissRules(t);
        final levelIntro = find.byKey(const Key('level-rule-ok')).hitTestable();
        if (levelIntro.evaluate().isNotEmpty) {
          await t.tap(levelIntro);
          await t.pumpAndSettle();
        }
        final back = find.byKey(const Key('game-back')).hitTestable();
        expect(back, findsOneWidget, reason: game.route);
        await t.tap(back);
        await t.pumpAndSettle();
        for (var i = 0; i < 12 && screen.evaluate().isNotEmpty; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        await waitFor(parent);
        expect(screen, findsNothing);
      }
      await t.binding.handlePopRoute();
      await t.pump(const Duration(milliseconds: 400));
    }
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
  });

  for (final kind in DictationSeriesKind.values) {
    testWidgets(
      'Dictation opens ${kind.name}, waits for audio and saves a win',
      (t) async {
        final fake = TestVoice();
        final voice = VoiceLayer(backend: fake, soundOn: () => true);
        await mount(t, DictationScreen(state: state, voice: voice));
        final choices = find.descendant(
          of: find.byKey(const Key('dictation-setup-scroll')),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.down,
          ),
        );
        await t.scrollUntilVisible(
          find.byKey(ValueKey('dictation-series-${kind.name}')),
          100,
          scrollable: choices,
        );
        await tap(t, ValueKey('dictation-series-${kind.name}'));
        expect(find.byType(DictationSeriesScreen), findsOneWidget);
        await dismissRules(t);
        await tap(t, const Key('dictation-series-start'));
        final field = find.byKey(const Key('dictation-series-input'));
        final stimulus = kind == DictationSeriesKind.facts
            ? factDictation['en']!.first
            : (spoken: 'book', answers: ['book']);
        expect(t.widget<TextField>(field).enabled, isFalse);
        await t.tap(find.byKey(const Key('dictation-series-play')));
        await t.pump();
        expect(fake.spoken.last, (stimulus.spoken, 'en-US'));
        expect(t.widget<TextField>(field).enabled, isFalse);
        fake.pending!.complete(true);
        await t.pumpAndSettle();
        expect(find.text(stimulus.spoken), findsNothing);
        await t.enterText(field, 'wrong');
        expect(find.text(L.t('incorrect')), findsNothing);
        await t.testTextInput.receiveAction(TextInputAction.done);
        await t.pumpAndSettle();
        expect(find.text(L.t('incorrect')), findsOneWidget);
        await t.enterText(
          field,
          kind == DictationSeriesKind.facts ? '08:40' : 'BOOK',
        );
        await t.pumpAndSettle();
        expect(find.byKey(const Key('dictation-series-check')), findsNothing);
        expect(
          find.byWidgetPredicate((w) => w is Text && w.data == stimulus.spoken),
          findsOneWidget,
        );
        expect(
          LanguageSeriesProgress(state, 'dictation_${kind.name}_en').read(20),
          1,
        );
        await advanceAfterReview(t);
        expect(
          t.widget<TextField>(field).enabled,
          isFalse,
          reason: 'the next prompt needs fresh playback',
        );
        await t.binding.handlePopRoute();
        await t.pumpAndSettle();
        expect(find.byType(DictationScreen), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );
  }
}
