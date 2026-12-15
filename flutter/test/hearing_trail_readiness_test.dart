import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/phoneme_pairs/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/voice.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TestVoice implements VoiceBackend {
  final said = <String>[];
  @override
  Future<bool> playUrl(String url, double rate) async => false;
  @override
  Future<bool> speakSystem(String text, String locale, double rate) async {
    said.add(text);
    return true;
  }

  @override
  Future<bool> hasSystemVoice(String locale) async => true;
  @override
  Future<void> cancel() async {}
}

void main() {
  testWidgets('the same hearing task must ignore fresh random state', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    final state = await SharedState.open();
    await L.load('ru');
    GamePreset.set({
      'auto': '1',
      'lvl': '1',
      'ladderGame': 'hearing_trail',
      'trailTask': 'phoneme-pairs/regular/l1',
      'targetLang': 'en',
    });
    addTearDown(GamePreset.clear);
    Future<(String, String, String)> open(double value) async {
      final voice = TestVoice();
      await tester.pumpWidget(
        MaterialApp(
          home: PhonemePairsScreen(
            state: state,
            random: () => value,
            voice: VoiceLayer(backend: voice, soundOn: () => true),
          ),
        ),
      );
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      String label(int i) => tester
          .widgetList<Text>(
            find.descendant(
              of: find.byKey(Key('ph-word-$i')),
              matching: find.byType(Text),
            ),
          )
          .first
          .data!;
      expect(voice.said, isNotEmpty, reason: 'a real prompt must start');
      return (label(0), label(1), voice.said.first);
    }

    final first = await open(0.0);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    final retry = await open(0.999);
    expect(retry, first, reason: 'taskId must reproduce stimuli and choices');
    await tester.tap(
      find.byKey(Key('ph-word-${retry.$1 == retry.$3 ? 0 : 1}')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('2/8'), findsWidgets);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await open(0.0);
    expect(find.textContaining('2/8'), findsWidgets);
    expect(state.get(SharedState.levelKey('phoneme_pairs', 'nzt48')), isNull);
  });
}
