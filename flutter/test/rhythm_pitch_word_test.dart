import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/languages/learning_profile.dart';
import 'package:psygames_flutter/games/rhythm_pitch/word_rhythm.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/voice.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Voice implements VoiceBackend {
  final words = <String>[];
  bool ok = false;

  @override
  Future<bool> hasSystemVoice(String bcp47) async => bcp47 == 'es-ES';

  @override
  Future<bool> playUrl(String url, double rate) async => false;

  @override
  Future<void> cancel() async {}

  @override
  Future<bool> speakSystem(String text, String bcp47, double rate) async {
    expect(bcp47, 'es-ES');
    words.add(text);
    return ok;
  }
}

void main() {
  testWidgets(
    'scoring needs three audible words and preserves the word queue',
    (tester) async {
      SharedPreferences.setMockInitialValues({'language': 'ru'});
      await L.load('ru');
      final state = await SharedState.open();
      final store = LearningStore(state, now: DateTime.now);
      await store.setStart('es', 1);
      final backend = _Voice();
      final voice = VoiceLayer(backend: backend, soundOn: () => true);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return TextButton(
                  onPressed: () => showWordRhythm(
                    context,
                    state,
                    voice: voice,
                    random: Random(7),
                  ),
                  child: const Text('Open'),
                );
              },
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButton<String>));
      await tester.pumpAndSettle();
      final spanish = find.text('Español');
      await tester.ensureVisible(spanish);
      await tester.tap(spanish);
      await tester.pumpAndSettle();
      await tester.tap(find.text(L.t('start')));
      await tester.pumpAndSettle();

      final listen = find.text('Послушать');
      final first = find.widgetWithText(OutlinedButton, 'После первого слова');
      final second = find.widgetWithText(OutlinedButton, 'После второго слова');
      bool ready() => tester.widget<OutlinedButton>(first).onPressed != null;
      await tester.tap(listen);
      await tester.pumpAndSettle();
      expect(ready(), isFalse);
      expect(find.textContaining('Не удалось озвучить'), findsOneWidget);
      final rng = Random(7);
      backend.ok = true;

      for (var i = 0; i < 5; i++) {
        final gap = rng.nextInt(2);
        backend.words.clear();
        await tester.tap(listen);
        await tester.pump();
        expect(ready(), isFalse);
        expect(backend.words, hasLength(1));
        await tester.pump(gap == 0 ? wordRhythmLongGap : wordRhythmShortGap);
        expect(ready(), isFalse);
        expect(backend.words, hasLength(2));
        await tester.pump(gap == 0 ? wordRhythmShortGap : wordRhythmLongGap);
        expect(ready(), isTrue);
        expect(backend.words.toSet(), hasLength(3));
        await tester.tap(gap == 0 ? first : second);
        await tester.pumpAndSettle();
      }
      expect(find.text('Точно: 5 из 5'), findsOneWidget);
      expect(store.read('es').startGroup, 1);
      expect(store.read('es').words, isEmpty);
    },
  );
}
