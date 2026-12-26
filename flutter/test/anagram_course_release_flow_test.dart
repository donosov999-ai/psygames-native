import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/board.dart';
import 'package:psygames_flutter/games/anagrams/course/model.dart';
import 'package:psygames_flutter/games/anagrams/course/runtime.dart';
import 'package:psygames_flutter/games/anagrams/course/screen.dart';
import 'package:psygames_flutter/games/anagrams/screen.dart';
import 'package:psygames_flutter/shell/arcade_announcer.dart';
import 'package:psygames_flutter/shell/coach_voice.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Voice implements ArcadeVoicePlayer {
  final calls = <(VoiceClip, double)>[];
  @override
  Future<void> play(
    VoiceClip cue,
    double volume,
    bool Function() current,
  ) async {
    if (current()) calls.add((cue, volume));
  }

  @override
  Future<void> stop() async {}
  @override
  Future<void> dispose() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final (kind, language, reported) in [
    (AnagramCourseKind.native, 'ru', 'ЧТО'),
    (AnagramCourseKind.foreign, 'en', 'AND'),
  ]) {
    testWidgets(
      'release: ${kind.name} previews and automatically accepts $reported',
      (t) async {
        t.view.physicalSize = const Size(312, 640);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        SharedPreferences.setMockInitialValues({
          'psygames_voice_style': 'arcade',
          'language': 'ru',
          'psygames_volume': '80',
        });
        final state = await SharedState.open();
        await L.load('ru');
        final voice = _Voice();
        await t.pumpWidget(
          ArcadeAnnouncerHost(
            state: state,
            player: voice,
            child: MaterialApp(
              home: AnagramCourseScreen(state: state, kind: kind),
            ),
          ),
        );
        final preview = find.descendant(
          of: find.byKey(const ValueKey('anagram-course-preview')),
          matching: find.byType(AnagramBoard),
        );
        await _find(t, preview);
        expect(t.widget<AnagramBoard>(preview).target, reported);
        expect(voice.calls, isEmpty);
        expect(find.text(L.t('skip')), findsOneWidget);

        await t.tap(find.byKey(const Key('game-start')));
        final game = find.byType(AnagramsScreen);
        final actual = find.descendant(
          of: game,
          matching: find.byType(AnagramBoard),
        );
        await _find(t, actual);
        expect(find.byKey(const Key('game-start')), findsNothing);
        final board = t.widget<AnagramBoard>(actual);
        expect(board.target, reported);
        final used = <int>{};
        for (final letter in reported.characters) {
          final index = Iterable<int>.generate(board.letters.length).firstWhere(
            (index) => !used.contains(index) && board.letters[index] == letter,
          );
          used.add(index);
          await t.tap(
            find.descendant(
              of: game,
              matching: find.byKey(ValueKey('letter-$index')),
            ),
          );
          await t.pump();
        }
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        expect(find.text('2/3'), findsOneWidget);
        expect(t.widget<AnagramBoard>(actual).picked, isEmpty);
        expect(voice.calls, [(ArcadeCue.roundOne, .8 * voiceGain)]);
        expect(
          t.widget<AnagramsScreen>(game).courseConfig!.targetLanguage,
          language,
        );
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'setup skip persists another deal without credit or a voice cue',
    (t) async {
      const config = AnagramCourseConfig(
        kind: AnagramCourseKind.native,
        baseLanguage: 'ru',
        targetLanguage: 'ru',
      );
      SharedPreferences.setMockInitialValues({'psygames_voice_style': 'arcade', 'language': 'ru'});
      final state = await SharedState.open();
      await L.load('ru');
      final voice = _Voice();
      await t.pumpWidget(
        ArcadeAnnouncerHost(
          state: state,
          player: voice,
          child: MaterialApp(
            home: AnagramCourseScreen(state: state, kind: config.kind),
          ),
        ),
      );
      final preview = find.byKey(const ValueKey('anagram-course-preview'));
      await _find(t, preview);
      final content = await AnagramCourseContent.load(config);
      final previous = (await content.deal(1))!.id;
      await t.tap(find.text(L.t('skip')));
      await t.runAsync(() async {
        for (
          var i = 0;
          i < 80 && (await content.deal(1))?.id == previous;
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
          await t.pump();
        }
      });
      await t.pumpAndSettle();
      expect(
        await const CourseHistoryStore(config).assignedDealId(1),
        isNot(previous),
      );
      final ladder = LevelLadder(
        gameId: config.progressId,
        store: SharedLevelStore(state),
      );
      await ladder.load();
      expect(ladder.level, 1);
      expect(voice.calls, isEmpty);
      expect(find.byType(AnagramsScreen), findsNothing);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
}

Future<void> _find(WidgetTester tester, Finder finder) async {
  await tester.runAsync(() async {
    for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await tester.pump(const Duration(milliseconds: 20));
    }
  });
  await tester.pumpAndSettle();
  expect(finder, findsOneWidget);
}
