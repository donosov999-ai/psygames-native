import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/board.dart';
import 'package:psygames_flutter/games/anagrams/course/draft_store.dart';
import 'package:psygames_flutter/games/anagrams/course/model.dart';
import 'package:psygames_flutter/games/anagrams/course/screen.dart';
import 'package:psygames_flutter/games/anagrams/hub_group.dart';
import 'package:psygames_flutter/games/anagrams/screen.dart';
import 'package:psygames_flutter/games/anagrams/word_lang.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedState state;
  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    state = await SharedState.open();
    await L.load('ru');
  });

  test('both course entries are explicit in the existing anagrams section', () {
    final group = anagramHubGroup('nzt48');
    final routes = group.extras.map((card) => card.route).toSet();
    expect(
      routes,
      containsAll([
        '/games/anagrams?course=native',
        '/games/anagrams?course=foreign',
      ]),
    );
    expect(
      group.extras.where((card) => card.route == '/games/anagrams').length,
      0,
    );
  });

  test('course routes resolve without taking over legacy routes', () {
    for (final kind in AnagramCourseKind.values) {
      final route = '/games/anagrams?course=${kind.name}';
      final resolved = HybridApp.routeOf(route);
      expect(resolved, route);
      final screen = HybridApp.native[resolved]!(state);
      expect(screen, isA<AnagramCourseScreen>());
      expect((screen as AnagramCourseScreen).kind, kind);
    }
    expect(HybridApp.routeOf('/games/anagrams'), '/games/anagrams');
    expect(
      HybridApp.routeOf('/games/anagrams?mode=all'),
      '/games/anagrams?mode=all',
    );
  });

  test(
    'drafts restore only in their own configuration and preserve legacy save',
    () async {
      const native = AnagramCourseConfig(
        kind: AnagramCourseKind.native,
        baseLanguage: 'ru',
        targetLanguage: 'ru',
      );
      const foreign = AnagramCourseConfig(
        kind: AnagramCourseKind.foreign,
        baseLanguage: 'ru',
        targetLanguage: 'en',
      );
      final store = CourseDraftStore(state);
      await state.set(SharedState.levelKey('anagrams', 'nzt48'), '4');
      const draft = CourseDraft(
        picked: [0, 2],
        found: ['word'],
        opened: {'word': 1},
        solved: {'top'},
      );
      await store.save(native, AnagramMode.classic, 1, draft);
      final restored = await store.load(native, AnagramMode.classic, 1);
      expect(restored?.picked, [0, 2]);
      expect(restored?.found, ['word']);
      expect(restored?.opened, {'word': 1});
      expect(restored?.solved, {'top'});
      expect(await store.load(foreign, AnagramMode.classic, 1), isNull);
      expect(await store.load(native, AnagramMode.all, 1), isNull);
      expect(state.get(SharedState.levelKey('anagrams', 'nzt48')), '4');
      await state.set(store.keyFor(native, AnagramMode.classic, 1), '{broken');
      expect(await store.load(native, AnagramMode.classic, 1), isNull);
      await store.clear(native, AnagramMode.classic, 1);
      expect(state.get(store.keyFor(native, AnagramMode.classic, 1)), isNull);
    },
  );

  testWidgets('native and foreign course homes use the shared level setup', (
    tester,
  ) async {
    for (final kind in AnagramCourseKind.values) {
      await tester.pumpWidget(
        MaterialApp(
          home: AnagramCourseScreen(state: state, kind: kind),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(GameShell), findsOneWidget);
      expect(find.byType(LevelSetupTrail), findsOneWidget);
      expect(find.byKey(const Key('game-start')), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('native course keeps language choice and launches RU/EN tasks', (
    tester,
  ) async {
    for (final language in ['ru', 'en']) {
      await state.set('language', language);
      await L.load(language);
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey('native-course-$language'),
          home: AnagramCourseScreen(
            state: state,
            kind: AnagramCourseKind.native,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('anagram-course-target')),
        findsOneWidget,
        reason: language,
      );
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.runAsync(() async {
        for (
          var i = 0;
          i < 100 && find.byType(AnagramsScreen).evaluate().isEmpty;
          i++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          await tester.pump(const Duration(milliseconds: 20));
        }
      });
      await tester.pumpAndSettle();
      final game = tester.widget<AnagramsScreen>(find.byType(AnagramsScreen));
      expect(game.courseConfig?.baseLanguage, language);
      expect(game.courseConfig?.targetLanguage, language);
      expect(game.courseConfig?.secondLanguage, isNull);
      final board = tester.widget<AnagramBoard>(find.byType(AnagramBoard));
      expect(board.target, isNotEmpty);
    }
  });

  testWidgets('course home keeps an unlocked replay level selected', (
    tester,
  ) async {
    const config = AnagramCourseConfig(
      kind: AnagramCourseKind.native,
      baseLanguage: 'ru',
      targetLanguage: 'ru',
    );
    final levels = SharedLevelStore(state);
    await levels.writeInt('${config.progressId}.level', 3);
    await levels.writeInt('${config.progressId}.best', 3);
    await tester.pumpWidget(
      MaterialApp(
        home: AnagramCourseScreen(state: state, kind: AnagramCourseKind.native),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('level-node-2')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<LevelSetupTrail>(find.byType(LevelSetupTrail)).current,
      2,
    );
  });
}
