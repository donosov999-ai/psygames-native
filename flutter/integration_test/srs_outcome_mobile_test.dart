import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/languages/learning_course.dart';
import 'package:psygames_flutter/games/languages/learning_profile.dart';
import 'package:psygames_flutter/games/vocab_srs/model.dart';
import 'package:psygames_flutter/games/vocab_srs/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder _key(String key) => find.byKey(ValueKey(key));

Future<void> _until(WidgetTester t, bool Function() ready, String why) async {
  final watch = Stopwatch()..start();
  while (!ready() && watch.elapsed < const Duration(seconds: 15)) {
    await t.pump(const Duration(milliseconds: 45));
  }
  expect(ready(), isTrue, reason: why);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('phone: bilingual SRS distinguishes study, review and workout', (
    t,
  ) async {
    expect(languageLearningPilot, isTrue, reason: 'run with approved-ui.json');
    final oldSink = SessionReport.sink;
    final oldAuto = LevelResult.autoAdvance;
    final reports = <Map<String, dynamic>>[];
    SharedPreferences.setMockInitialValues({
      'language': 'ru',
      'psygames_active_profile': 'nzt48',
    });
    final state = await SharedState.open();
    addTearDown(() {
      state.dispose();
      GamePreset.clear();
      LevelResult.autoAdvance = oldAuto;
      SessionReport.sink = oldSink;
    });
    SessionReport.sink = (body) async =>
        reports.add(jsonDecode(body) as Map<String, dynamic>);
    LevelResult.autoAdvance = false;
    await L.load('ru');
    var ms = DateTime(2026, 12, 3, 10).millisecondsSinceEpoch;
    final study = LearningStore(
      state,
      now: () => DateTime.fromMillisecondsSinceEpoch(ms),
    );
    await study.setStart('en', 0);
    await study.setStart('es', 0);

    // Use real offline words, but a small deck so a later visit has only
    // reviews due, not another batch of unseen words.
    final bundled = await loadLearningVocabulary();
    final words = <VocabEntry>[];
    for (final w in bundled) {
      if (['en', 'es', 'ru'].any((code) => w[code]?.isNotEmpty != true) ||
          w['en'] == w['ru'] ||
          w['es'] == w['ru'] ||
          words.any((row) => row['en'] == w['en'] || row['ru'] == w['ru'])) {
        continue;
      }
      words.add(w);
      if (words.length == 4) break;
    }
    expect(words, hasLength(4));

    Future<void> play({bool workout = false}) async {
      await t.pumpWidget(const SizedBox());
      await t.pump();
      GamePreset.set({
        'targetLang': 'en',
        'lang2': 'es',
        'bilingual': '1',
        if (workout) 'wu': '1',
      });
      LevelLadder.newScreen();
      await t.pumpWidget(
        MaterialApp(
          theme: appShellTheme(state, templateOverride: UiTemplate.aurora),
          home: AuroraGameScope(
            route: '/games/vocab-srs',
            child: VocabSrsScreen(
              state: state,
              clock: () => ms,
              vocabOverride: words,
            ),
          ),
        ),
      );
      if (!workout) {
        final start = _key('vocab-start').hitTestable();
        await _until(t, () => start.evaluate().isNotEmpty, 'settings loaded');
        expect(_key('vocab-word'), findsNothing, reason: 'not playing yet');
        final preview = _key('vocab-setup-word');
        await _until(t, () => preview.evaluate().isNotEmpty, 'native preview');
        final previewed = t.widget<Text>(preview).data;
        expect(_key('vocab-setup-word-second'), findsOneWidget);
        expect(_key('setup-level-trail'), findsOneWidget);
        expect(_key('srs-choice-grid'), findsNothing);
        await t.tap(start);
        final live = _key('vocab-word');
        await _until(t, () => live.evaluate().isNotEmpty, 'SRS starts on tap');
        expect(t.widget<Text>(live).data, previewed);
      }
      final before = reports.length;
      final first = _key('vocab-word');
      final second = _key('vocab-word-second');
      final result = find.byType(LevelResult);
      String shown(Finder finder) => t.widget<Text>(finder).data!;
      for (var i = 0; i < words.length; i++) {
        await _until(t, () => first.evaluate().isNotEmpty, 'card ${i + 1}');
        expect(second, findsOneWidget);
        final en = shown(first), es = shown(second);
        final row = words.singleWhere((w) => w['en'] == en && w['es'] == es);
        final option = _key("vocab-option-${row['ru']}").hitTestable();
        expect(
          find.descendant(
            of: _key('srs-choice-grid'),
            matching: find.byType(FilledButton),
          ),
          findsNWidgets(4),
        );
        ms += 1100;
        await t.tap(option);
        await _until(
          t,
          () =>
              result.evaluate().isNotEmpty ||
              (first.evaluate().isNotEmpty && shown(first) != en),
          'the answer advances one card or finishes the session',
        );
        if (result.evaluate().isNotEmpty) break;
      }
      expect(result, findsOneWidget);
      expect(reports, hasLength(before + 1));
      expect(reports.last['details']['target_lang'], 'en+es');
      expect(reports.last['score'], greaterThan(0));
    }

    const levelKey = 'psygames_vocab_srs_level_nzt48';
    await play();
    expect(state.get(levelKey), '2');
    final earned = levelStarsOf(state, 'vocab_srs');
    expect(earned[1], 3);
    expect(reports.last['details']['new_learned'], greaterThan(0));

    // The pilot reserves different daily slots for the two languages. Give
    // this same profile earlier study history for any slots it did not use
    // during the tested first visit; don't touch the real win or its stars.
    ms += const Duration(days: 1).inMilliseconds;
    for (final lang in ['en', 'es']) {
      final engine = VocabSrs(
        vocab: words,
        baseLang: 'ru',
        targetLang: lang,
        nowMs: () => ms,
        store: study.decks,
      );
      for (final row in words) {
        final id = "v:${row['en']}";
        final word = (lang: lang, id: studyCardId('ru', id));
        if (study.read(lang).words.containsKey(word.id)) continue;
        expect(await study.show(word), isTrue);
        await engine.gradeCard(id, Grade.easy);
        await study.answer(word, WordEvidence.recognition, true);
      }
    }

    ms += const Duration(days: 7).inMilliseconds;
    await play();
    expect(reports.last['details']['new_learned'], 0);
    expect(reports.last['details']['reviews_done'], greaterThan(0));
    expect(t.widget<LevelResult>(find.byType(LevelResult)).report, isNotNull);
    expect(_key('level-victory-overlay'), findsNothing);
    expect(state.get(levelKey), '2');
    expect(levelStarsOf(state, 'vocab_srs'), earned);

    ms += const Duration(days: 30).inMilliseconds;
    await play(workout: true);
    expect(t.widget<LevelResult>(find.byType(LevelResult)).report, isNotNull);
    expect(_key('level-result-next'), findsNothing);
    expect(state.get(levelKey), '2');
    expect(levelStarsOf(state, 'vocab_srs'), earned);
    debugPrint(
      'MOBILE_SRS: study + review + workout; one report each, stored $earned',
    );
  });
}
