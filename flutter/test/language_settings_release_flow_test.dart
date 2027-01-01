import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/languages/learning_course.dart';
import 'package:psygames_flutter/games/languages/learning_profile.dart';
import 'package:psygames_flutter/games/vocab_srs/model.dart' show deckKeyFor;
import 'package:psygames_flutter/games/vocab_srs/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hub_start.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final aurora in [false, true]) {
    testWidgets('shared settings inside both hub headers (aurora=$aurora)', (
      t,
    ) async {
      SharedPreferences.setMockInitialValues({'language': 'ru'});
      final state = await SharedState.open();
      await L.load('ru');
      t.view.physicalSize = const Size(360, 720);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final store = LearningStore(state, now: DateTime.now);
      await store.loadCourse();
      await store.setStart('en', 0);

      Future<void> open(String name) async {
        await t.pumpWidget(
          MaterialApp(
            key: ValueKey(name),
            theme: aurora
                ? applyUiTemplate(
                    classicShellTheme(Brightness.light),
                    UiTemplate.aurora,
                  )
                : classicShellTheme(Brightness.light),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.3)),
              child: child!,
            ),
            home: HybridApp.native['/games/$name-hub']!(state),
          ),
        );
        await t.pumpAndSettle();
        final button = find.descendant(
          of: find.byType(HubStart),
          matching: find.byKey(const Key('hub-language-settings')),
        );
        expect(button.hitTestable(), findsOneWidget);
        await t.tap(button);
        await t.pumpAndSettle();
        expect(
          find.byKey(const Key('hub-translation-language')),
          findsOneWidget,
        );
      }

      await open('words');
      final english = find.byKey(const Key('hub-study-language-en'));
      expect(
        find.descendant(
          of: english,
          matching: find.textContaining('Начальный'),
        ),
        findsOneWidget,
      );
      await t.tap(english);
      await t.pumpAndSettle();
      final basic = find.text('Базовый');
      await t.ensureVisible(basic);
      await t.tap(basic);
      await t.pumpAndSettle();
      expect(store.read('en').startGroup, 1);
      expect(store.read('en').words, isEmpty);

      await open('hearing');
      expect(
        find.descendant(of: english, matching: find.textContaining('Базовый')),
        findsOneWidget,
      );
      await t.tap(find.byKey(const Key('hub-study-open-vocabulary')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('learning-progress-en')), findsOneWidget);
      expect(find.textContaining('Базовый'), findsOneWidget);
      expect(t.takeException(), isNull);
    }, skip: !languageLearningPilot);
  }

  testWidgets('SRS recall crosses the English band and serves the next band', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({'language': 'ru'});
    final state = await SharedState.open();
    await L.load('ru');
    final now = DateTime(2026, 12, 21, 12);
    final since = now.subtract(const Duration(days: 3));
    final later = now.add(const Duration(days: 14)).millisecondsSinceEpoch;
    final store = LearningStore(state, now: () => now);
    await store.loadCourse();
    final groups = store.course.bands['en']!;
    const word = 'v:water';
    const input = Key('vocab-recall-input');
    final first = groups[0].where((id) => id != word).take(399);
    expect(groups[0], contains(word));
    final learning = LanguageLearning()
      ..startGroup = 0
      ..words.addAll({
        for (final id in first) id: WordLearning(mastered: true, dueAt: later),
        word: WordLearning(
          firstShownAt: since.millisecondsSinceEpoch,
          recallDays: {'2026-12-18'},
        ),
      });
    final key = '${SharedState.gamePreferenceKey('language_learning_v1')}_en';
    await state.set(key, jsonEncode(learning.toJson()));
    await store.decks.write(
      deckKeyFor('ru', 'en'),
      jsonEncode({
        // The last recall is the only due card. Other beginner cards remain
        // scheduled, so the first new card really exposes the band's boundary.
        'states': {
          for (final id in groups[0])
            id: {'reps': 1, 'dueAt': id == word ? 0 : later},
        },
      }),
    );
    expect(store.progress('en', store.read('en'))!.mastered, 399);
    expect(store.progress('en', store.read('en'))!.needed, 400);
    addTearDown(GamePreset.clear);

    Future<void> start() async {
      await t.pumpWidget(const SizedBox());
      GamePreset.set({'targetLang': 'en', 'auto': '1', 'direction': 'typing'});
      await t.pumpWidget(
        MaterialApp(
          home: VocabSrsScreen(
            state: state,
            clock: () => now.millisecondsSinceEpoch,
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byKey(input), findsOneWidget);
    }

    await start();
    expect(find.text('вода'), findsOneWidget);
    await t.enterText(find.byKey(input), 'water');
    await t.tap(find.text('Проверить'));
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    await t.pumpAndSettle();
    expect(store.read('en').words[word]!.mastered, isTrue);
    expect(store.progress('en', store.read('en'))!.group, 1);
    expect(
      store.read('en').startGroup,
      0,
      reason: 'Mastery advances independently of the placement setting',
    );

    final continueButton = find.byKey(const Key('level-result-next'));
    expect(continueButton, findsOneWidget);
    final beforeNext = store.read('en').words.keys.toSet();
    await t.tap(continueButton);
    await t.pumpAndSettle();
    expect(find.byKey(input), findsOneWidget);
    final prompt = t.widget<Text>(find.byKey(const Key('vocab-word'))).data;
    final admitted = store.read('en').words.keys.toSet().difference(beforeNext);
    expect(admitted, hasLength(1));
    expect(groups[1], contains(admitted.single));
    final offered = (await loadLearningVocabulary()).firstWhere(
      (row) => vocabularyId(row) == admitted.single,
    );
    expect(prompt, offered['ru']);
    expect(store.read('es').words, isEmpty);
    expect(t.takeException(), isNull);
  }, skip: !languageLearningPilot);
}
