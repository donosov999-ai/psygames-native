import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/languages/fresh_pool.dart';
import 'package:psygames_flutter/games/reading_span/model.dart';
import 'package:psygames_flutter/games/reading_span/screen.dart';
import 'package:psygames_flutter/shell/demo_lesson.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_rules.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/lesson.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/settings_fit.dart';

import 'support/real_fonts.dart';

/// 🔴 «ОБЪЁМ ПРИ ЧТЕНИИ» ИГРАЕТСЯ ЧТЕНИЕМ, НАЖАТИЯМИ И НАБОРОМ.
///
/// Предложение и его последнее слово проба читает С ЭКРАНА; смысл предложения она «знает»,
/// как знает язык человек, — по тексту предложения из словаря игры, а не из модели партии.
/// Последние слова набираются в поле ввода. Отчёт партии перехватывается: метки, details и
/// длительность в секундах.
void main() {
  late SharedState state;
  final sent = <Map<String, dynamic>>[];
  final sentences = [
    for (final e in jsonDecode(File('assets/reading_span/sentences.json').readAsStringSync()) as List)
      RspanSentence.fromJson((e as Map).cast<String, Object?>()),
  ];
  // Смысл предложения по его тексту на любом языке корпуса — «знание языка» пробы.
  final senseOf = {
    for (final s in sentences) ...{s.ru: s.ok, s.en: s.ok, for (final t in s.tr.values) t[0]: s.ok},
  };

  setUpAll(() async {
    await L.load('ru');
    await LevelRules.load();
    await GameRules.load();
  });

  Future<void> boot(WidgetTester tester, {int level = 1, bool rulesSeen = true, Map<String, String>? preset}) async {
    gameWallMs = () => tester.binding.clock.now().millisecondsSinceEpoch;
    SharedPreferences.setMockInitialValues({
      'psygames_reading_span_level_nzt48': '$level',
      if (rulesSeen) LevelRules.seenKey('reading_span', 'load'): '1',
    });
    state = await SharedState.open();
    sent.clear();
    SessionReport.sink = (json) async => sent.add(jsonDecode(json) as Map<String, dynamic>);
    if (preset != null) GamePreset.set(preset);
    // Поток на ЦЕЛОМ состоянии: на дроби он сходится к ≈0,22 и выдаёт почти одно и то же (01.10.2026).
    var st = 4242;
    double rng() {
      st = (st * 9301 + 49297) % 233280;
      return st / 233280;
    }
    await tester.pumpWidget(MaterialApp(
      home: ReadingSpanScreen(key: UniqueKey(), state: state, sentences: sentences, rng: rng),
    ));
    for (var i = 0; i < 5; i++) {
      await tester.pump();
    }
  }

  tearDown(() {
    gameWallMs = () => DateTime.now().millisecondsSinceEpoch;
    GamePreset.clear();
    SessionReport.sink = null;
  });

  bool hud(WidgetTester tester, String label, String value) => find
      .byWidgetPredicate((w) => w is Semantics && w.properties.label == '$label: $value')
      .evaluate()
      .isNotEmpty;

  String sentenceOnScreen(WidgetTester tester) => tester.widget<Text>(find.byKey(const Key('rspan-sentence'))).data!;

  /// Последнее слово — из подсказки «Запомните: слово» на карточке.
  String lastWordOnScreen(WidgetTester tester) {
    final rich = tester.widget<Text>(find.byKey(const Key('rspan-last-word'))).textSpan! as TextSpan;
    return (rich.children!.last as TextSpan).text!;
  }

  /// Читает набор: на каждом предложении — суждение (верное или нарочно неверное на
  /// [wrongAt]) и запоминание последнего слова. Возвращает запомненные слова по порядку.
  Future<List<String>> readSet(WidgetTester tester, {Set<int> wrongAt = const {}}) async {
    final words = <String>[];
    for (var i = 0; i < 100 && find.byKey(const Key('rspan-sentence')).evaluate().isNotEmpty; i++) {
      final text = sentenceOnScreen(tester);
      words.add(lastWordOnScreen(tester));
      final ok = senseOf[text]!;
      final says = wrongAt.contains(i) ? !ok : ok;
      await tester.pump(const Duration(seconds: 2));   // человек читает
      await tester.tap(find.byKey(Key(says ? 'rspan-sense' : 'rspan-nonsense')));
      await tester.pump();
    }
    return words;
  }

  Future<void> answer(WidgetTester tester, String typed) async {
    await tester.enterText(find.byKey(const Key('rspan-input')), typed);
    await tester.pump();
    await tester.tap(find.byKey(const Key('rspan-check')));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('🔴 приёмка §4б: ввод слов на 360×640 при открытой клавиатуре — поле и «Проверить» видны над ней',
      (tester) async {
    // Слова вспоминаются СВОБОДНО, на 12 письменностях: своя клавиатура под полем — 33 буквы на
    // алфавит, а китайскому, японскому и хинди нужен системный ввод. Орган — клавиатура ОС, и
    // приёмка меряет, что она не закрывает ни поле, ни кнопку ответа.
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await boot(tester, level: 1);
    await tester.tap(find.byKey(const Key('rspan-start')));
    await tester.pump();
    final words = await readSet(tester);
    const keyboard = 300.0;   // клавиатура телефона на экране высотой 640 — с запасом
    tester.view.viewInsets = const FakeViewPadding(bottom: keyboard);
    await tester.pump();
    const visible = Rect.fromLTRB(0, 0, 360, 640 - keyboard);
    final field = tester.getRect(find.byKey(const Key('rspan-input')));
    final check = tester.getRect(find.byKey(const Key('rspan-check')));
    expect(visible.contains(field.topLeft) && field.bottom <= visible.bottom, isTrue, reason: 'поле $field, видно $visible');
    expect(check.top >= field.bottom && check.bottom <= visible.bottom, isTrue,
        reason: '«Проверить» под полем и над клавиатурой: $check, поле $field');
    expect(check.height >= 48 && check.width >= 48, isTrue, reason: 'площадь нажатия $check');
    await answer(tester, words.join(', '));
    expect(find.byKey(const Key('rspan-passed')), findsOneWidget, reason: 'ответ засчитан при открытой клавиатуре');
  });

  testWidgets('🔴 партия: прочитал, оценил, набрал слова по порядку — уровень взят, отчёт как у веба', (tester) async {
    await boot(tester, level: 1);
    await tester.tap(find.byKey(const Key('rspan-start')));
    await tester.pump();
    final words = await readSet(tester);
    expect(words.length, 3, reason: 'на первом уровне набор из трёх предложений');
    expect(find.byKey(const Key('rspan-input')), findsOneWidget, reason: 'после набора — ввод слов');
    await answer(tester, words.join(', '));

    expect(find.byKey(const Key('rspan-passed')), findsOneWidget);
    expect(hud(tester, L.t('level'), '2'), isTrue, reason: 'все слова на местах — уровень растёт');
    final s = sent.single;
    expect(s['game_type'], 'reading_span');
    expect('${s['difficulty']} / ${s['mode']}', 'easy / 3-set', reason: 'метки — как пишет веб-экран');
    expect(s['details'], {'level': 1, 'judgments': 3, 'recalled': 3, 'expected': words.map((w) => w.toLowerCase()).join(' ')});
    expect(s['time_seconds'] as int, inInclusiveRange(5, 60), reason: 'секунды партии, а не отметка времени');
  });

  testWidgets('🔴 слова не в том порядке — ошибки; уровень не взят; неверное суждение не засчитано', (tester) async {
    await boot(tester, level: 1);
    await tester.tap(find.byKey(const Key('rspan-start')));
    await tester.pump();
    final words = await readSet(tester, wrongAt: {1});
    await answer(tester, words.reversed.join(' '));
    expect(find.byKey(const Key('rspan-failed')), findsOneWidget);
    expect(sent.single['errors'], 2, reason: 'крайние слова переставлены, среднее на месте');
    expect((sent.single['details'] as Map)['judgments'], 2, reason: 'одно суждение нарочно неверное');
    expect(hud(tester, L.t('level'), '1'), isTrue);
  });

  testWidgets('🔴 кнопки суждения читаются: контраст подписи и фона не ниже 4,5 : 1 (WCAG AA)', (tester) async {
    double contrast(Color a, Color b) {
      final la = a.computeLuminance(), lb = b.computeLuminance();
      return (max(la, lb) + 0.05) / (min(la, lb) + 0.05);
    }

    await boot(tester, level: 1);
    await tester.tap(find.byKey(const Key('rspan-start')));
    await tester.pump();
    final ratios = <String>[];
    for (final key in ['rspan-sense', 'rspan-nonsense']) {
      final label = tester.widget<RichText>(find.descendant(of: find.byKey(Key(key)), matching: find.byType(RichText)).last);
      final fill = tester
          .widget<Material>(find.descendant(of: find.byKey(Key(key)), matching: find.byType(Material)).first)
          .color!;
      final r = contrast(label.text.style!.color!, fill);
      if (r < 4.5) ratios.add('$key ${r.toStringAsFixed(2)}');
    }
    expect(ratios, isEmpty, reason: 'белый на зелёном #22C55E был ≈2,3 : 1');
  });

  testWidgets('🔴 «Заново» снимает отметку разбора — следующий круг снова зачётный', (tester) async {
    await boot(tester, level: 1);
    LessonUsed.mark();
    await tester.tap(find.byTooltip(L.t('restart')).first);
    await tester.pump();
    expect(LessonUsed.inRound, isFalse);
  });

  testWidgets('🔴 предложения разбора помечены виденными — в партию они не придут с готовым ответом', (tester) async {
    await boot(tester, level: 1);
    await tester.tap(find.byKey(const Key('game-lesson')));
    await tester.pumpAndSettle();
    final seen = readSeen(state, 'reading_span').toSet();
    final shown = readingSpanLessonSentences(sentences).map((s) => s.en).toSet();
    expect(shown.difference(seen), isEmpty, reason: 'показанное в разборе — в запасе виденного');
    await tester.tap(find.byKey(const Key('lesson-close')));
    await tester.pumpAndSettle();
  });

  testWidgets('🔴 третий провал подряд опускает уровень — итог говорит «уровень ниже», а не «тот же уровень»',
      (tester) async {
    await boot(tester, level: 2);
    final notes = <String>[];
    for (var round = 0; round < 3; round++) {
      if (round > 0) {
        // «Ещё раз» общего итога (e90a53d5) сразу начинает круг — без «Начать», если не ждёт карточка правила.
        await tester.tap(find.byKey(const Key('level-result-next')));
        await tester.pump();
      } else {
        await tester.tap(find.byKey(const Key('rspan-start')));
        await tester.pump();
      }
      await readSet(tester);
      await answer(tester, 'мимо');
      notes.add(tester.widget<Text>(find.byKey(const Key('rspan-retry-note'))).data!);
    }
    expect(notes, [L.t('sameLevelRetry'), L.t('sameLevelRetry'), L.t('levelDownRetry').replaceAll('{n}', '1')]);
  });

  testWidgets('🔴 интерфейс на английском — предложения и слова английские', (tester) async {
    await L.load('en');
    addTearDown(() => L.load('ru'));
    await boot(tester, level: 1);
    await tester.tap(find.byKey(const Key('rspan-start')));
    await tester.pump();
    final first = sentenceOnScreen(tester);
    expect(sentences.any((s) => s.en == first), isTrue, reason: 'предложение английское: «$first»');
    final words = await readSet(tester);
    await answer(tester, words.join(' '));
    expect(find.byKey(const Key('rspan-passed')), findsOneWidget);
    final english = {for (final s in sentences) s.lastEn.toLowerCase()};
    expect(((sent.single['details'] as Map)['expected'] as String).split(' ').every(english.contains), isTrue);
  });

  // Корпус на десяти языках (задача 03a1440e): до 21.10.2026 es…hi играли английскими предложениями —
  // кадр 2.56.15 на испанском: «Tea is brewed in the refrigerator quickly.». Игра меряет память при
  // ПОНИМАНИИ текста, на чужом языке она меряла знание английского.
  for (final lang in ['es', 'de', 'fr', 'it', 'pt', 'ja', 'ko', 'zh', 'ar', 'hi']) {
    testWidgets('🔴 интерфейс $lang — предложения и слова на $lang, партия берётся словами своего языка', (tester) async {
      await L.load(lang);
      addTearDown(() => L.load('ru'));
      await boot(tester, level: 1);
      await tester.tap(find.byKey(const Key('rspan-start')));
      await tester.pump();
      final first = sentenceOnScreen(tester);
      final mine = {for (final s in sentences) s.tr[lang]![0]: s.tr[lang]![1]};
      expect(mine.containsKey(first), isTrue, reason: 'предложение на $lang: «$first»');
      expect(lastWordOnScreen(tester), mine[first], reason: 'слово «Запомните» — того же языка');
      final words = await readSet(tester);
      await answer(tester, words.join(' '));
      expect(find.byKey(const Key('rspan-passed')), findsOneWidget, reason: 'набранные слова $words засчитаны');
      final expected = ((sent.single['details'] as Map)['expected'] as String).split(' ');
      expect(expected, [for (final w in words) w.toLowerCase()]);
    });
  }

  // Подпись игры `readingSpanDesc` — карточка развилки и экран старта. Замер 01.10.2026: она теряла
  // оба действия — en «Judge sense, recall last words» без «каждого предложения», ru «Оцените смысл
  // и запомните слова» без «последнее» (задача cf5ff1ca). Справка из партии с 2.56.12 — полный текст
  // правил из общего реестра (`GameRules.fullKeyFor`, у этой игры `readingSpanIntroDesc`).
  final cyrillic = RegExp('[А-Яа-яЁё]');
  for (final lang in ['ru', 'en']) {
    testWidgets('🔴 подпись и справка ($lang): смысл КАЖДОГО предложения и его ПОСЛЕДНЕЕ слово; закрыл — круг там же',
        (tester) async {
      await L.load(lang);
      GameRules.currentRoute = '/games/reading-span';
      addTearDown(() async {
        GameRules.currentRoute = null;
        await L.load('ru');
      });
      await boot(tester, level: 1);
      final desc = L.t('readingSpanDesc');
      expect(find.text(desc), findsOneWidget, reason: 'подпись игры на экране старта');
      if (lang == 'ru') {
        expect(desc, allOf(contains('каждого предложения'), contains('последнее слово')));
      } else {
        expect(desc, allOf(contains('each sentence'), contains('last word')));
        expect(cyrillic.hasMatch(desc), isFalse, reason: 'в английской подписи нет кириллицы: «$desc»');
      }

      await tester.tap(find.byKey(const Key('rspan-start')));
      await tester.pump();
      final first = lastWordOnScreen(tester);
      await tester.tap(find.byKey(Key(senseOf[sentenceOnScreen(tester)]! ? 'rspan-sense' : 'rspan-nonsense')));
      await tester.pump();
      final before = sentenceOnScreen(tester);

      await tester.tap(find.byIcon(Icons.help_outline));
      await tester.pump(const Duration(milliseconds: 400));
      final help = tester.widget<Text>(find.byKey(const Key('game-rules-text'))).data!;
      expect(help, L.t(GameRules.fullKeyFor('/games/reading-span')!));
      if (lang == 'ru') {
        expect(help, allOf(contains('смысл'), contains('последнее слово')));
      } else {
        expect(help, allOf(contains('makes sense'), contains('last word')));
        expect(cyrillic.hasMatch(help), isFalse, reason: 'в английской справке нет кириллицы: «$help»');
      }
      await tester.tap(find.byKey(const Key('game-rules-close')));
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.byKey(const Key('game-rules')), findsNothing);
      expect(sentenceOnScreen(tester), before, reason: 'закрыл справку — то же предложение, круг не начат заново');
      final rest = await readSet(tester);
      await answer(tester, [first, ...rest].join(' '));
      expect(find.byKey(const Key('rspan-passed')), findsOneWidget, reason: 'круг после справки доигран и засчитан');
    });
  }

  testWidgets('🔴 удержание (ось 3): за ёмкостью словаря ввод открывается не сразу', (tester) async {
    final top = sentences.length - 1;   // первый уровень, где набор упёрся в словарь и пошла задержка
    final p = RspanLevelParams.of(top, sentences.length);
    expect(p.holdMs, greaterThan(0));
    await boot(tester, level: top);
    await tester.tap(find.byKey(const Key('rspan-start')));
    await tester.pump();
    final words = await readSet(tester);
    expect(words.length, p.setSize);
    expect(find.byKey(const Key('rspan-hold')), findsOneWidget, reason: 'набор кончился, ввод ещё закрыт');
    expect(find.byKey(const Key('rspan-input')), findsNothing);
    await tester.pump(Duration(milliseconds: p.holdMs));
    await tester.pump();
    expect(find.byKey(const Key('rspan-input')), findsOneWidget, reason: 'после удержания ввод открылся');
  });

  /// Шаг зарядки: слова собираются касанием плиток, клавиатуры нет (отчёт 42240f97).
  Future<void> tapAnswer(WidgetTester tester, List<String> words) async {
    for (final w in words) {
      await tester.tap(find.widgetWithText(OutlinedButton, w.toLowerCase()));
      await tester.pump();
    }
    await tester.tap(find.byKey(const Key('rspan-check')));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('🔴 шаг зарядки: стартует сам, набор из шага под потолком уровня, уровень не двигается', (tester) async {
    await boot(tester, level: 1, preset: {'wu': '1', 'setSize': '6'});
    expect(find.byKey(const Key('rspan-start')), findsNothing, reason: 'шаг стартует сам');
    final words = await readSet(tester);
    expect(words.length, 4, reason: 'шаг просит 6, освоено 3 — больше освоенного + 1 не даём');
    await tapAnswer(tester, words);
    expect('${sent.single['difficulty']} / ${sent.single['mode']}', 'medium / 4-set');
    expect(hud(tester, L.t('level'), '1'), isTrue, reason: 'шаг зарядки личный уровень не двигает');
  });

  testWidgets('🔴 шаг зарядки вспоминается касанием: клавиатуры нет, плитки — слова набора и столько же чужих (42240f97)',
      (tester) async {
    await boot(tester, level: 3, preset: {'wu': '1', 'setSize': '4'});
    final words = await readSet(tester);
    expect(find.byKey(const Key('rspan-input')), findsNothing, reason: 'в шаге зарядки поля ввода нет');
    expect(find.byType(EditableText), findsNothing, reason: 'клавиатура не вызывается ничем');
    expect(find.text(L.t('rspanTapHint')), findsOneWidget, reason: 'подсказка про касание, не про набор');
    final tiles = [
      for (var i = 0; find.byKey(Key('rspan-word-$i')).evaluate().isNotEmpty; i++)
        ((tester.widget<OutlinedButton>(find.byKey(Key('rspan-word-$i'))).child! as Text).data!),
    ];
    final want = {for (final w in words) w.toLowerCase()};
    expect(tiles.toSet().containsAll(want), isTrue, reason: 'все слова набора есть среди плиток: $tiles против $want');
    expect(tiles.length, want.length * 2, reason: 'чужих слов столько же, сколько своих: $tiles');
    expect(tiles.toSet().length, tiles.length, reason: 'плитки не повторяются');
  });

  testWidgets('🔴 шаг зарядки: не тот порядок — ошибка; «Стереть» снимает последнее слово', (tester) async {
    await boot(tester, level: 3, preset: {'wu': '1', 'setSize': '4'});
    final words = await readSet(tester);
    final answerText = find.byKey(const Key('rspan-answer'));
    await tester.tap(find.widgetWithText(OutlinedButton, words[1].toLowerCase()));
    await tester.pump();
    expect(tester.widget<Text>(answerText).data, words[1].toLowerCase());
    await tester.tap(find.byKey(const Key('rspan-erase')));
    await tester.pump();
    expect(tester.widget<Text>(answerText).data, L.t('recallPlaceholder'), reason: 'стёрто — ответ пуст');
    await tapAnswer(tester, [...words.reversed]);
    expect(find.byKey(const Key('rspan-failed')), findsOneWidget, reason: 'обратный порядок не засчитан');
  });

  testWidgets('🔴 шаг зарядки на 360×640: плитки, «Стереть» и «Проверить» на экране, не меньше 48×48', (tester) async {
    await expectPlayFit(tester, () async {
      await boot(tester, level: 9, preset: {'wu': '1', 'setSize': '9'});
      await readSet(tester);
    }, where: 'reading-span, шаг зарядки, вспоминание касанием');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('🔴 «Показать решение»: весь набор с пометкой смысла и словами по порядку; партия не засчитана', (tester) async {
    await boot(tester, level: 3);
    await tester.tap(find.byKey(const Key('rspan-start')));
    await tester.pump();
    final first = sentenceOnScreen(tester);
    await tester.tap(find.byTooltip(L.t('puzzleShowSolution')));
    await tester.pump();
    final solution = tester.widget<RspanSolution>(find.byType(RspanSolution));
    expect(solution.seq.length, RspanLevelParams.of(3, sentences.length).setSize, reason: 'раскрыт весь набор');
    expect(solution.seq.first.ru, first, reason: 'тот же набор, что шёл в партии');
    for (var i = 0; i < solution.seq.length; i++) {
      final ok = solution.seq[i].ok;
      expect(find.byKey(Key('rspan-sol-$i-${ok ? 'sense' : 'nonsense'}')), findsOneWidget,
          reason: 'пометка смысла — по флагу предложения, как засчитывает игра');
    }
    // Скринридер читает строку словами, а не отладочный id (сверка веб → натив 02.10.2026).
    final spoken = find
        .byWidgetPredicate((w) => w is Semantics && (w.properties.label ?? '').startsWith('1. '))
        .evaluate()
        .map((e) => (e.widget as Semantics).properties.label!)
        .single;
    expect(spoken, '1. ${solution.seq.first.ru} — ${solution.seq.first.ok ? L.t('makesSense') : L.t('nonsense')}');
    expect(solution.answer, [for (final s in solution.seq) s.lastRu.toLowerCase()]);
    expect(sent, isEmpty, reason: 'показанное решение в статистику и лестницу не идёт');
    expect(hud(tester, L.t('level'), '3'), isTrue);
  });

  testWidgets('🔴 разбор открывается ДО партии; ответы примеров — по правилу самой игры', (tester) async {
    await boot(tester, level: 1);
    await tester.tap(find.byKey(const Key('game-lesson')));
    await tester.pumpAndSettle();
    expect(find.byType(DemoCard), findsOneWidget);
    expect(find.byType(RspanSentenceCard), findsOneWidget, reason: 'в разборе карточка предложения самой игры');
    final trials = readingSpanLessonTrials(sentences, 'ru');
    final cards = [for (final t in trials.take(2)) t.art! as RspanSentenceCard];
    expect([for (final c in cards) c.sentence.ok], [true, false], reason: 'пример смысла и пример бессмыслицы');
    for (var i = 0; i < 2; i++) {
      expect(trials[i].answer, L.t(cards[i].sentence.ok ? 'makesSense' : 'nonsense'), reason: 'ответ — подпись кнопки');
    }
    final recall = trials[2].art! as RspanSolution;
    expect(trials[2].text, recall.answer.join(' '), reason: 'слова примера — те, что засчитала бы проверка игры');
    await tester.tap(find.byKey(const Key('lesson-close')));
    await tester.pumpAndSettle();
  });

  testWidgets('🔴 на 5-м уровне ДО партии — карточка правила «нагрузка»', (tester) async {
    await boot(tester, level: 5, rulesSeen: false);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(AlertDialog), findsOneWidget, reason: 'правило уровня объявлено в спокойный момент');
    expect(find.text(L.t('lr_reading_span_load_title')), findsWidgets);
    await tester.tap(find.text(L.t('btn_got_it')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('rspan-start')), findsOneWidget, reason: 'после «Понятно» — экран старта');
  });

  // Кадр 07.10.2026, 2.56.15 на 360 пт: «Бессмыслица» рвалась посреди слова — «Бессмыслиц|а».
  // Шрифт проб (знак = кегль) такого не показывает, поэтому мера — живым Roboto ([loadRoboto]).
  testWidgets('🔴 кнопки суждения на 360×640 живым шрифтом: подпись не рвётся посреди слова (en ru de es fr it pt)',
      (tester) async {
    await loadRoboto();
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(() => L.load('ru'));
    final broken = <String>[];
    for (final lang in robotoLanguages) {
      L.useForTest(lang, (jsonDecode(File('assets/l10n/$lang.json').readAsStringSync()) as Map).cast<String, String>());
      await tester.pumpWidget(const SizedBox());
      await boot(tester, level: 1);
      await tester.tap(find.byKey(const Key('rspan-start')));
      await tester.pump();
      for (final (key, button) in [('makesSense', 'rspan-sense'), ('nonsense', 'rspan-nonsense')]) {
        final label = L.t(key);
        final text = find.descendant(
          of: find.byKey(Key(button)),
          matching: find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText() == label),
        );
        expect(text, findsOneWidget, reason: '$lang: подпись «$label» на кнопке');
        for (final w in wordsSplitAcrossLines(tester.renderObject<RenderParagraph>(text), label)) {
          broken.add('$lang «$w»');
        }
      }
    }
    expect(broken, isEmpty, reason: 'слово подписи разорвано переносом');
  });

  testWidgets('🔴 настройка влезает в 360×640 по-английски и по-русски: «Начать» видна, ничего за краем (ae1d918b)',
      (tester) async {
    await expectSettingsFit(tester, () => boot(tester, level: 5), where: 'reading-span L5 (нагрузка)');
  });

  testWidgets('🔴 партия на 360×640: органы ответа целиком на экране (или в прокрутке поля), не меньше 48×48 (приёмка 6596a00d)',
      (tester) async {
    await expectPlayFit(tester, () async {
      await boot(tester, level: 5);
      await tester.tap(find.byKey(const Key('rspan-start')));
      await tester.pump();
    }, where: 'reading-span L5, суждение');
    await tester.pumpWidget(const SizedBox());
  });
}
