import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/pseudoword_echo/model.dart';
import 'package:psygames_flutter/games/chinese_tones/model.dart';
import 'package:psygames_flutter/games/languages/json_asset.dart';
import 'package:psygames_flutter/games/languages/learning_profile.dart';
import 'package:psygames_flutter/games/pseudoword_echo/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/noise.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/voice.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ПАРТИЯ «ЭХА» НА ПОДСТАВНОМ ГОЛОСЕ И ШУМЕ. Верный ответ — ровно то, что
/// прозвучало (записано подставным устройством), а не то, что знает модель.
class FakeVoice implements VoiceBackend {
  FakeVoice({this.hasVoice = true});
  final bool hasVoice;
  bool plays = true;
  final said = <(String, String, double)>[];
  bool canSpeak = true;
  @override
  Future<bool> playUrl(String url, double rate) async => false;
  @override
  Future<bool> speakSystem(String text, String bcp47, double rate) async {
    said.add((text, bcp47, rate));
    return plays && canSpeak;
  }

  @override
  Future<bool> hasSystemVoice(String bcp47) async => hasVoice;
  @override
  Future<void> cancel() async {}
}

class FakeNoise implements NoiseBackend {
  final log = <String>[];
  @override
  Future<void> start(double gain) async => log.add('start $gain');
  @override
  Future<void> stop() async => log.add('stop');
}

void main() {
  late SharedState state;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'language': 'ru',
      'psygames_active_profile': 'nzt48',
    });
    state = await SharedState.open();
    if (languageLearningPilot) {
      final store = LearningStore(state, now: DateTime.now);
      for (final lang in const ['en', 'ru']) {
        await store.setStart(lang, 0);
      }
    }
    await L.load('ru');
  });
  tearDown(() {
    GamePreset.clear();
    SessionReport.sink = null;
  });

  Future<(FakeVoice, FakeNoise)> boot(
    WidgetTester tester, {
    bool sound = true,
    bool hasVoice = true,
    bool canSpeak = true,
  }) async {
    final v = FakeVoice(hasVoice: hasVoice)..canSpeak = canSpeak;
    final n = FakeNoise();
    final voice = VoiceLayer(backend: v, soundOn: () => sound);
    final noise = NoiseLayer(backend: n, soundOn: () => sound);
    await tester.pumpWidget(
      MaterialApp(
        home: PseudowordEchoScreen(
          state: state,
          random: Random(4).nextDouble,
          voice: voice,
          noise: noise,
        ),
      ),
    );
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    return (v, n);
  }

  testWidgets(
    '🔴 партия целиком: выбрано то, что прозвучало, — уровень вырос, отчёт один',
    (tester) async {
      final sent = <Map<String, dynamic>>[];
      SessionReport.sink = (j) async =>
          sent.add(jsonDecode(j) as Map<String, dynamic>);
      final (voice, noise) = await boot(tester);
      await tester.tap(find.byKey(const Key('echo-start')));
      await tester.pump();
      final p = echoLevelParams(1);
      for (var i = 0; i < p.trials; i += 1) {
        await tester.pump();
        final (word, bcp47, rate) = voice.said.last;
        expect(bcp47, 'en-US', reason: 'русскому интерфейсу — английский');
        expect(rate, p.rate);
        await tester.tap(find.byKey(Key('echo-option-$word')));
        await tester.pump(const Duration(milliseconds: 700));
      }
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byKey(const Key('level-result-score')), findsOneWidget);
      expect(
        voice.said.length,
        p.trials,
        reason: 'каждое слово прозвучало один раз',
      );
      expect(
        noise.log.where((l) => l.startsWith('start')),
        isEmpty,
        reason: 'на первом уровне тишина',
      );
      expect(sent, hasLength(1));
      final s = sent.single;
      expect(s['game_type'], 'pseudoword_echo');
      expect(s['score'], p.trials * 120);
      expect(s['difficulty'], 'en · L1');
      expect((s['details'] as Map)['word_len'], '4-5');
      expect(state.get(SharedState.levelKey('pseudoword_echo', 'nzt48')), '2');
    },
  );

  testWidgets(
    '🔴 с десятого уровня слово звучит поверх шума нужной громкости, и шум гаснет',
    (tester) async {
      await state.set(SharedState.levelKey('pseudoword_echo', 'nzt48'), '12');
      final (_, noise) = await boot(tester);
      await tester.tap(find.byKey(const Key('echo-start')));
      await tester.pump();
      await tester.pump();
      final gain = noiseGainFor(echoLevelParams(12).snrDb!);
      expect(noise.log, ['start $gain', 'stop']);
    },
  );

  testWidgets(
    'failed echo hides the answer style and leaves the same prompt available',
    (tester) async {
      final (voice, _) = await boot(tester);
      voice.plays = false;
      await tester.tap(find.byKey(const Key('echo-start')));
      await tester.pump();
      final word = voice.said.single.$1;
      final answer = find.byKey(Key('echo-option-$word'));
      final disabled = tester.widget<FilledButton>(answer);
      expect(disabled.onPressed, isNull);
      expect(
        disabled.style!.backgroundColor!.resolve({WidgetState.disabled}),
        isNull,
      );
      expect(find.byKey(const Key('listening-prompt-error')), findsOneWidget);
      voice.plays = true;
      await tester.tap(find.byKey(const Key('echo-replay')));
      await tester.pump();
      expect(voice.said.map((entry) => entry.$1), [word, word]);
      expect(tester.widget<FilledButton>(answer).onPressed, isNotNull);
    },
  );

  testWidgets('повтор звука не штрафуется и говорит то же слово', (
    tester,
  ) async {
    final (voice, _) = await boot(tester);
    await tester.tap(find.byKey(const Key('echo-start')));
    await tester.pump();
    final first = voice.said.last.$1;
    final before = voice.said.length;
    await tester.tap(find.byKey(const Key('echo-replay')));
    await tester.pump();
    // Счёт произнесений, а не последнее слово: без повтора последнее то же самое
    // (так проба сперва и зеленела при молчащей кнопке).
    expect(voice.said.length, before + 1, reason: 'повтор прозвучал');
    expect(voice.said.last.$1, first);
    expect(find.text('0'), findsWidgets, reason: 'ошибок не прибавилось');
  });

  testWidgets('🔴 звук выключен — упражнение говорит об этом, а не молчит', (
    tester,
  ) async {
    await boot(tester, sound: false);
    expect(find.byKey(const Key('echo-voice-warning')), findsOneWidget);
    expect(find.text(L.t('voiceSoundOff')), findsOneWidget);
  });

  testWidgets('выбор языка сохраняется в ключ веба только после старта', (
    tester,
  ) async {
    if (languageLearningPilot) {
      await LearningStore(state, now: DateTime.now).setStart('de', 0);
    }
    await boot(tester);
    // Язык выбирается выпадающей строкой (общий LangDropdown): открыть, выбрать пункт.
    await tester.scrollUntilVisible(
      find.byKey(const Key('echo-lang')),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('echo-lang')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final german = find.byKey(const Key('echo-lang-de')).last;
    await tester.ensureVisible(german);
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: german, matching: find.byType(Text)).hitTestable(),
    );
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(state.get('psygames_pseudoword_echo_targetlang'), isNull);
    await tester.tap(find.byKey(const Key('echo-start')));
    await tester.pumpAndSettle();
    expect(state.get('psygames_pseudoword_echo_targetlang'), 'de');
  });

  testWidgets(
    '🔴 русскоязычный выбирает «Русский» — псевдослова звучат по-русски (d0ad03d9)',
    (tester) async {
      final sent = <Map<String, dynamic>>[];
      SessionReport.sink = (j) async =>
          sent.add(jsonDecode(j) as Map<String, dynamic>);
      final (voice, _) = await boot(tester);
      await tester.scrollUntilVisible(
        find.byKey(const Key('echo-lang')),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const Key('echo-lang')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.byKey(const Key('echo-lang-ru')),
        findsWidgets,
        reason: 'родной язык — тоже язык задания',
      );
      final russian = find.byKey(const Key('echo-lang-ru')).last;
      await tester.ensureVisible(russian);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(of: russian, matching: find.byType(Text)).hitTestable(),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      await tester.tap(find.byKey(const Key('echo-start')));
      await tester.pump();
      final p = echoLevelParams(1);
      for (var i = 0; i < p.trials; i += 1) {
        await tester.pump();
        final (word, bcp47, _) = voice.said.last;
        expect(
          bcp47,
          'ru-RU',
          reason: 'проба ${i + 1}: выбран русский — без подмены на en/es',
        );
        await tester.tap(find.byKey(Key('echo-option-$word')));
        await tester.pump(const Duration(milliseconds: 700));
      }
      await tester.pump(const Duration(milliseconds: 100));
      expect(sent.single['difficulty'], 'ru · L1');
    },
  );

  // Демо-карточку сменил разбор по шагам (`lesson.dart`, раздел «Память и слух»); его шаги меряет
  // `pseudoword_echo_lesson_test.dart`, здесь — что до партии он открывается с четырьмя написаниями.
  testWidgets('разбор до партии — четыре написания', (tester) async {
    await boot(tester);
    await tester.tap(find.byKey(const Key('game-lesson')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const ValueKey('echo-lesson-option-3')), findsOneWidget);
    await tester.tap(find.byKey(const Key('lesson-close')));
    await tester.pumpAndSettle();
  });
  testWidgets(
    'pilot Mandarin echo speaks hanzi, checks pinyin and preserves vocabulary',
    (tester) async {
      final profile = LearningStore(state, now: DateTime.now);
      await profile.setStart('zh', 1);
      expect(await profile.show((lang: 'zh', id: 'v:water')), isTrue);
      final before = profile.read('zh').toJson();
      GamePreset.set({'targetLang': 'zh'});
      final (voice, _) = await boot(tester, canSpeak: false);
      final start = find.byKey(const Key('echo-start'));
      await tester.ensureVisible(start);
      await tester.tap(start);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('listening-prompt-error')), findsOneWidget);
      expect(voice.said.first.$2, 'zh-CN');
      expect(voice.said.first.$1, startsWith('水'));
      final bank = zhBankFromJson(
        await loadJsonAsset('assets/vocab/zh-tone-bank.json') as Map,
      );
      final pinyin = {
        for (final row in bank.values.expand((items) => items))
          row.zh: row.pinyin,
      };
      final answer = voice.said.first.$1.runes
          .map((r) => pinyin[String.fromCharCode(r)]!)
          .join(' ');
      final choice = find.byKey(Key('echo-option-$answer'));
      expect(tester.widget<FilledButton>(choice).onPressed, isNull);
      voice.canSpeak = true;
      await tester.tap(find.byKey(const Key('echo-replay')));
      await tester.pumpAndSettle();
      await tester.tap(choice);
      await tester.pump();
      expect(find.byKey(const Key('listening-prompt-error')), findsNothing);
      expect(profile.read('zh').toJson(), before);
    },
    skip: !languageLearningPilot,
  );
}
