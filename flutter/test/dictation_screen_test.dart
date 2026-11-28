import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/dictation/model.dart';
import 'package:psygames_flutter/games/dictation/screen.dart';
import 'package:psygames_flutter/games/languages/learning_profile.dart';
import 'package:psygames_flutter/games/vocab_srs/typing.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/noise.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/voice.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ДИКТАНТ НАБОРОМ НА ПОДСТАВНОМ ГОЛОСЕ. Набирается ровно то, что прозвучало
/// (записано устройством), а не то, что знает модель экрана.
///
/// ⚠️ Экран поднимается БЕЗ `runAsync`: пауза перед вводом и задержка речи должны
/// идти `pump`-ом.
class FakeVoice implements VoiceBackend {
  final said = <String>[];
  bool plays = true;
  bool canSpeak = true;
  final languages = <String>[];
  @override
  Future<bool> playUrl(String url, double rate) async => false;
  @override
  Future<bool> speakSystem(String text, String bcp47, double rate) async {
    said.add(text);
    languages.add(bcp47);
    return plays && canSpeak;
  }

  @override
  Future<bool> hasSystemVoice(String bcp47) async => true;
  @override
  Future<void> cancel() async {}
}

class FakeNoise implements NoiseBackend {
  final log = <String>[];
  @override
  Future<void> start(double gain) async => log.add('start');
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
      for (final lang in const ['en', 'es']) {
        await store.setStart(lang, 0);
      }
    }
    await L.load('ru');
  });
  tearDown(() {
    GamePreset.clear();
    SessionReport.sink = null;
  });

  Future<FakeVoice> boot(WidgetTester tester, {bool keyboard = true}) async {
    final v = FakeVoice();
    await tester.pumpWidget(
      MaterialApp(
        home: DictationScreen(
          state: state,
          random: Random(3).nextDouble,
          keyboard: keyboard,
          voice: VoiceLayer(backend: v, soundOn: () => true),
          noise: NoiseLayer(backend: FakeNoise(), soundOn: () => true),
        ),
      ),
    );
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
    return v;
  }

  /// Набрать фразу по одному знаку, как клавиатура: поле-приёмник держит служебный знак.
  /// ⚠️ Знаки препинания не набираются: диктант идёт с послаблением, и движок
  /// проскакивает их сам — лишняя точка ушла бы уже в следующую фразу.
  Future<void> type(WidgetTester tester, String text) async {
    for (final ch in text.split('').where((c) => !isPunct(c))) {
      await tester.enterText(find.byKey(const Key('dict-input')), '​$ch');
      await tester.pump();
    }
  }

  testWidgets(
    '🔴 партия целиком: набрано прозвучавшее — уровень вырос, отчёт один',
    (tester) async {
      final sent = <Map<String, dynamic>>[];
      SessionReport.sink = (j) async =>
          sent.add(jsonDecode(j) as Map<String, dynamic>);
      final voice = await boot(tester);
      await tester.tap(find.byKey(const Key('dict-start')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final count = dictationLevelParams(1).count;
      for (var i = 0; i < count; i += 1) {
        final phrase = voice.said.last;
        // Ненабранное скрыто: на экране точки, а не текст фразы.
        final shown = tester.widget<Text>(
          find.descendant(
            of: find.byKey(const Key('dict-char-0')),
            matching: find.byType(Text),
          ),
        );
        expect(
          shown.data == phrase[0] && phrase[0] != ' ',
          isFalse,
          reason: 'первая буква не подсказана',
        );
        // Одна намеренная опечатка в первой фразе: счёт опечаток обязан её донести
        // (без неё мутация «опечатки не копятся» выживала).
        if (i == 0) {
          await type(tester, phrase[0].toLowerCase() == 'q' ? 'z' : 'q');
        }
        await type(tester, phrase);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
      }
      expect(
        find.byKey(const Key('level-result')),
        findsOneWidget,
        reason: 'итог — общий каркаса',
      );
      expect(sent, hasLength(1));
      final d = sent.single['details'] as Map;
      expect(sent.single['game_type'], 'dictation');
      expect(d['typos'], 1);
      expect(sent.single['errors'], 1);
      expect(
        d['weak_keys'],
        isEmpty,
        reason: 'как в вебе: слабые знаки не считаются',
      );
      expect(state.get(SharedState.levelKey('dictation', 'nzt48')), '2');
    },
  );

  testWidgets('🔴 три ошибки подряд на знаке — открывается слог', (
    tester,
  ) async {
    final voice = await boot(tester);
    await tester.tap(find.byKey(const Key('dict-start')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final phrase = voice.said.last;
    final wrong = phrase[0].toLowerCase() == 'q' ? 'z' : 'q';
    for (var k = 0; k < dictationErrorsBeforeHint; k += 1) {
      await type(tester, wrong);
    }
    final first = tester.widget<Text>(
      find.descendant(
        of: find.byKey(const Key('dict-char-0')),
        matching: find.byType(Text),
      ),
    );
    expect(first.data, phrase[0], reason: 'после трёх ошибок знак открыт');
  });

  testWidgets(
    'failed phrase stays closed; only successful replay starts the input delay',
    (tester) async {
      await state.set(SharedState.levelKey('dictation', 'nzt48'), '8');
      final voice = await boot(tester);
      voice.plays = false;
      await tester.tap(find.byKey(const Key('dict-start')));
      await tester.pump(const Duration(milliseconds: 500));
      final delay = Duration(milliseconds: dictationLevelParams(8).delayMs);
      await tester.pump(delay);
      expect(find.byKey(const Key('listening-prompt-error')), findsOneWidget);
      expect(find.byKey(const Key('dict-input')), findsNothing);
      final original = voice.said.single;
      voice.plays = true;
      await tester.tap(find.byKey(const Key('dict-replay')));
      await tester.pump();
      expect(voice.said, [original, original]);
      expect(find.byKey(const Key('dict-input')), findsNothing);
      await tester.pump(delay);
      expect(find.byKey(const Key('dict-input')), findsOneWidget);
    },
  );

  testWidgets('с восьмого уровня ввод открывается после паузы', (tester) async {
    await state.set(SharedState.levelKey('dictation', 'nzt48'), '8');
    await boot(tester);
    await tester.tap(find.byKey(const Key('dict-start')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(
      find.byKey(const Key('dict-wait')),
      findsOneWidget,
      reason: 'сразу после фразы — пауза',
    );
    await tester.pump(
      Duration(milliseconds: dictationLevelParams(8).delayMs + 50),
    );
    expect(find.byKey(const Key('dict-input')), findsOneWidget);
  });

  testWidgets('без настоящей клавиатуры — сказано словом', (tester) async {
    await boot(tester, keyboard: false);
    expect(find.byKey(const Key('dict-keyboard-warning')), findsOneWidget);
  });

  testWidgets(
    '🔴 неверная клавиша видна на месте курсора красным, верная её заменяет (отзыв a23ae078)',
    (tester) async {
      final voice = await boot(tester);
      await tester.tap(find.byKey(const Key('dict-start')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final phrase = voice.said.last;
      final first = phrase.split('').firstWhere((c) => !isPunct(c) && c != ' ');
      final wrong = first.toLowerCase() == 'ж' ? 'щ' : 'ж';
      await tester.enterText(find.byKey(const Key('dict-input')), '​$wrong');
      await tester.pump();
      Text shownAt0() => tester.widget<Text>(
        find.descendant(
          of: find.byKey(const Key('dict-char-0')),
          matching: find.byType(Text),
        ),
      );
      expect(shownAt0().data, wrong, reason: 'набранная неверная буква видна');
      expect(
        shownAt0().style?.color,
        const Color(0xFFF43F5E),
        reason: 'и она красная',
      );
      await tester.enterText(find.byKey(const Key('dict-input')), '');
      await tester.pump();
      expect(shownAt0().data, '·', reason: 'стёрта — снова точка');
      await tester.enterText(find.byKey(const Key('dict-input')), '​$first');
      await tester.pump();
      expect(
        shownAt0().data?.toLowerCase(),
        first.toLowerCase(),
        reason: 'верная — на месте',
      );
    },
  );
  testWidgets('pilot waits for a successful phrase and allows audio retry', (
    tester,
  ) async {
    final voice = await boot(tester);
    voice.canSpeak = false;
    await tester.tap(find.byKey(const Key('dict-start')));
    await tester.pump();
    for (var tick = 0; tick < 12; tick++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.byKey(const Key('listening-prompt-error')), findsOneWidget);
    expect(find.byKey(const Key('dict-input')), findsNothing);
    voice.canSpeak = true;
    await tester.tap(find.byKey(const Key('dict-replay')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dict-input')), findsOneWidget);
    expect(voice.said, hasLength(2));
    expect(voice.said.first, voice.said.last);
  }, skip: !languageLearningPilot);

  testWidgets('pilot dictation repeats shared words and records listening', (
    tester,
  ) async {
    GamePreset.set({'targetLang': 'es'});
    final profile = LearningStore(state, now: DateTime.now);
    await profile.setStart('es', 2);
    for (final id in [
      'v:water',
      'own:ru:1',
      'own:ru:2',
      'own:ru:3',
      'own:ru:4',
    ]) {
      expect(await profile.show((lang: 'es', id: id)), isTrue);
    }
    expect(profile.read('es').availableNew(DateTime.now()), 0);

    final voice = await boot(tester);
    await tester.tap(find.byKey(const Key('dict-start')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(voice.said, ['En el vaso hay agua fría.']);
    await type(tester, voice.said.single);
    await tester.pump(const Duration(milliseconds: 500));

    final learning = profile.read('es');
    expect(learning.startGroup, 2);
    expect(learning.words.length, 5);
    expect(learning.words['v:water']!.heard, isTrue);
    expect(learning.words['v:water']!.mastered, isFalse);
    expect(learning.words['v:water']!.recallDays, isEmpty);
  }, skip: !languageLearningPilot);

  testWidgets('pilot Japanese dictation accepts a committed IME phrase', (
    tester,
  ) async {
    GamePreset.set({'targetLang': 'ja'});
    final profile = LearningStore(state, now: DateTime.now);
    await profile.setStart('ja', 0);
    for (final id in [
      'v:week',
      'own:ru:1',
      'own:ru:2',
      'own:ru:3',
      'own:ru:4',
    ]) {
      expect(await profile.show((lang: 'ja', id: id)), isTrue);
    }
    final voice = await boot(tester);
    await tester.tap(find.byKey(const Key('dict-start')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(voice.said, ['月曜日から日曜日までの一週は七日間です。']);
    expect(voice.languages, ['ja-JP']);

    final input = find.byKey(const Key('dict-input'));
    await tester.showKeyboard(input);
    const composing = TextEditingValue(
      text: '​月曜日',
      selection: TextSelection.collapsed(offset: 4),
      composing: TextRange(start: 1, end: 4),
    );
    tester.testTextInput.updateEditingValue(composing);
    await tester.pump();
    Text letter(int index) => tester.widget<Text>(
      find.descendant(
        of: find.byKey(Key('dict-char-$index')),
        matching: find.byType(Text),
      ),
    );
    expect(letter(0).data, '·');
    tester.testTextInput.updateEditingValue(
      composing.copyWith(composing: TextRange.empty),
    );
    await tester.pump();
    expect(letter(0).data, '月');
    expect(letter(1).data, '曜');
    expect(letter(2).data, '日');
    await type(
      tester,
      voice.said.single.substring(3, voice.said.single.length - 1),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(profile.read('ja').words['v:week']!.heard, isTrue);
  }, skip: !languageLearningPilot);
}
