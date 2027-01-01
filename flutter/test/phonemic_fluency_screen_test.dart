import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/phonemic_fluency/screen.dart';
import 'package:psygames_flutter/games/languages/learning_profile.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_rules.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/setup_scroll.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ПОДХОД «БЕГЛОСТИ РЕЧИ» НАБОРОМ. Буква задания берётся из данных (первая буква
/// пула при случайности 0), верность слов — по правилам веба.
///
/// ⚠️ Экран поднимается БЕЗ `runAsync`: минута подхода должна идти `pump`-ом.
void main() {
  late SharedState state;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'language': 'ru', 'psygames_active_profile': 'nzt48'});
    state = await SharedState.open();
    await L.load('ru');
  });
  tearDown(() {
    GamePreset.clear();
    SessionReport.sink = null;
  });

  Future<void> boot(WidgetTester tester, int Function() clock) async {
    await tester.pumpWidget(MaterialApp(home: PhonemicFluencyScreen(state: state, clock: clock, random: () => 0.0)));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> say(WidgetTester tester, String word) async {
    await tester.enterText(find.byKey(const Key('pf-input')), word);
    await tester.tap(find.byKey(const Key('pf-add')));
    await tester.pump();
  }

  testWidgets('🔴 подход целиком: повтор и чужая буква не засчитаны, отчёт один', (tester) async {
    final sent = <Map<String, dynamic>>[];
    SessionReport.sink = (j) async => sent.add(jsonDecode(j) as Map<String, dynamic>);
    var now = 1000;
    if (languageLearningPilot) GamePreset.set({'pfMode': 'letter'});
    await boot(tester, () => now);
    expect(find.byType(GameSetupPreview), findsOneWidget);
    expect(find.byType(LevelSetupTrail), findsNothing, reason: 'a run counter is not a difficulty ladder');
    await tester.tap(find.byKey(const Key('pf-start')));
    await tester.pump();
    final letter = tester.widget<Text>(find.byKey(const Key('pf-letter'))).data!;
    expect(letter, 'К', reason: 'русский интерфейс → кириллический пул, первая буква');
    now += 2000;
    await say(tester, 'Кот');
    await say(tester, 'кот');
    await say(tester, 'лампа');
    now += 40000;
    await say(tester, 'кит');
    expect(find.text('кот ↻'), findsOneWidget, reason: 'повтор помечен');
    expect(find.text('лампа ✗'), findsOneWidget, reason: 'чужая буква помечена');
    now += 20000;
    await tester.pump(const Duration(seconds: 60));
    expect(find.byKey(const Key('level-result')), findsOneWidget, reason: 'итог — общий каркаса');
    expect(find.text(L.t('done')), findsOneWidget);
    expect(find.text(L.f('levelDone', {'n': '1'})), findsNothing);
    expect(sent, hasLength(1));
    final s = sent.single;
    expect(s['game_type'], 'phonemic_fluency');
    expect(s['score'], 20);
    expect(s['errors'], 2);
    expect(s['mode'], '60s');
    expect(s['difficulty'], 'letter-К');
    final d = s['details'] as Map;
    expect(d['words_list'], ['кот', 'кит']);
    expect(d['first_half_count'], 1);
    expect(d['second_half_count'], 1);
    expect(state.get(SharedState.levelKey('phonemic_fluency', 'nzt48')), '2', reason: 'подход засчитан завершением');
  });

  testWidgets('🔴 выбор языка слов ложится в тот же ключ, что у веба, и меняет букву', (tester) async {
    if (languageLearningPilot) GamePreset.set({'pfMode': 'letter'});
    await boot(tester, () => 1000);
    // Язык выбирается выпадающей строкой (общий LangDropdown): открыть, выбрать пункт.
    final language = find.byKey(const Key('pf-lang'));
    await tester.ensureVisible(language);
    await tester.pumpAndSettle();
    expect(language.hitTestable(), findsOneWidget);
    await tester.tap(language);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final option = find.byKey(const Key('pf-lang-en')).last;
    await tester.ensureVisible(option);
    await tester.pump();
    final row = find.ancestor(of: option, matching: find.byType(InkWell)).first;
    expect(row.hitTestable(), findsOneWidget);
    await tester.tap(row);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(state.get(SharedState.gamePreferenceKey('phonemic_fluency_wordlang')), isNull);
    await tester.tap(find.byKey(const Key('pf-start')));
    await tester.pump();
    expect(tester.widget<Text>(find.byKey(const Key('pf-letter'))).data, 'F');
    expect(state.get(SharedState.gamePreferenceKey('phonemic_fluency_wordlang')), 'en');
  });

  testWidgets('шаг зарядки: сам стартует, язык и длительность из адреса', (tester) async {
    GamePreset.set({'wu': '1', 'targetLang': 'en', 'duration': '90', 'pfMode': 'letter'});
    await boot(tester, () => 1000);
    expect(find.byKey(const Key('pf-start')), findsNothing);
    expect(tester.widget<Text>(find.byKey(const Key('pf-letter'))).data, 'F');
    expect(find.text('90${L.t('secShort')}'), findsOneWidget);
  });

  testWidgets('разбор до партии — буква задания', (tester) async {
    if (languageLearningPilot) GamePreset.set({'pfMode': 'letter'});
    await boot(tester, () => 1000);
    await tester.tap(find.byKey(const Key('game-lesson')));
    await tester.pumpAndSettle();
    expect(find.text('К'), findsWidgets);
  });
  testWidgets('pilot topic fluency recalls a Japanese review and reports separately', (
    tester,
  ) async {
    final sent = <Map<String, dynamic>>[];
    SessionReport.sink = (value) async => sent.add(jsonDecode(value) as Map<String, dynamic>);
    var now = DateTime(2026, 11, 28, 12).millisecondsSinceEpoch;
    final profile = LearningStore(
      state,
      now: () => DateTime.fromMillisecondsSinceEpoch(now),
    );
    await profile.setStart('ja', 0);
    for (final id in ['v:printer', 'own:1', 'own:2', 'own:3', 'own:4']) {
      expect(await profile.show((lang: 'ja', id: id)), isTrue);
    }
    GamePreset.set({'targetLang': 'ja', 'auto': '1'});
    await boot(tester, () => now);
    expect(tester.widget<Text>(find.byKey(const Key('pf-topic'))).data, 'Технологии');
    await say(tester, 'プリンタ');
    await say(tester, 'プリンタ');
    await say(tester, 'キーボード');
    await say(tester, '学校');
    now += 61000;
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    final words = profile.read('ja').words;
    expect(words, hasLength(5));
    expect(words['v:printer']!.formRecognized, isTrue);
    expect(words['v:printer']!.recognized, isFalse);
    expect(words['v:printer']!.reviews, 0);
    expect(sent.single['mode'], 'vocabulary-60s');
    expect(sent.single['score'], 20);
    expect(sent.single['errors'], 2);
    expect(state.get(SharedState.levelKey('phonemic_fluency_vocabulary', 'nzt48')), '2');
    expect(state.get(SharedState.levelKey('phonemic_fluency', 'nzt48')), isNull);
  }, skip: !languageLearningPilot);

  // Решение Дениса 01.01.2027: выбрано «По теме», а экран говорил «Слова на букву».
  testWidgets('по теме экран и правило говорят про тему, а не про букву', (tester) async {
    await boot(tester, () => 1000);
    final letter = find.textContaining('на букву');
    expect(find.text('Слова на тему: ${L.t('catVocab_animals')}'), findsOneWidget);
    expect(letter, findsNothing);
    final rule = GameRuleText.of(tester.element(find.byType(GameSetupPreview)));
    expect(rule, isNot(contains('на букву')));
    await tester.tap(find.byKey(const Key('pf-start')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Слова на тему: '), findsOneWidget);
    expect(letter, findsNothing);
  }, skip: !languageLearningPilot);

  testWidgets('pilot keeps the original letter exercise available', (
    tester,
  ) async {
    await boot(tester, () => 1000);
    final letterMode = find.byKey(const Key('pf-letter-mode'));
    await tester.ensureVisible(letterMode);
    await tester.pumpAndSettle();
    expect(letterMode.hitTestable(), findsOneWidget);
    await tester.tap(letterMode);
    await tester.pumpAndSettle();
    final start = find.byKey(const Key('pf-start'));
    await tester.ensureVisible(start);
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const Key('pf-letter'))).data, 'К');
    expect(find.byKey(const Key('pf-topic')), findsNothing);
  }, skip: !languageLearningPilot);

}
