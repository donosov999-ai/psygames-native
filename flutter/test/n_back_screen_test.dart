import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/n_back/model.dart';
import 'package:psygames_flutter/games/n_back/screen.dart';
import 'package:psygames_flutter/shell/demo_lesson.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/voice.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/settings_fit.dart';

import 'support/real_fonts.dart';

/// Голос для проб: считает, что сказано, и умеет «не иметь голоса».
class _FakeVoice implements VoiceBackend {
  _FakeVoice({required this.system});
  final bool system;
  final played = <String>[];
  final playRates = <double>[];
  final spoken = <String>[];

  @override
  Future<bool> playUrl(String url, double rate) async {
    played.add(url);
    playRates.add(rate);
    return true;
  }

  @override
  Future<bool> speakSystem(String text, String bcp47, double rate) async {
    spoken.add(text);
    return system;
  }

  @override
  Future<bool> hasSystemVoice(String bcp47) async => system;

  @override
  Future<void> cancel() async {}
}

/// 🔴 N-BACK ИГРАЕТСЯ НАЖАТИЯМИ, РЯД ЧИТАЕТСЯ С ЭКРАНА.
///
/// Какая клетка горит — считывается с сетки игры, как это видит человек; подсмотреть
/// ряд в модели значило бы пройти пробу и при сломанном показе. Отчёт партии
/// перехватывается: в нём проверяются длительность (039822b3) и метки шага «Оценки»
/// (177a13df) — ровно то, что раньше уходило неверным молча.
void main() {
  late SharedState state;
  late _FakeVoice fake;
  final sent = <Map<String, dynamic>>[];
  final strings = NbStrings.fromJson(
      jsonDecode(File('assets/l10n/n_back.json').readAsStringSync()) as Map<String, dynamic>, 'ru');

  // Словарь и таблица правил — до проб, как в приложении: догруженные посреди партии,
  // они перестраивают шапку каркаса в случайный момент поддельного времени.
  setUpAll(() async {
    await L.load('ru');
    await LevelRules.load();
  });

  Future<void> boot(WidgetTester tester,
      {int level = 2, bool voice = false, bool ruleSeen = true, Map<String, String>? preset, Map<String, String> extra = const {}}) async {
    // Часы партии идут с поддельным временем пробы, а не с настоящими часами машины.
    gameWallMs = () => tester.binding.clock.now().millisecondsSinceEpoch;
    SharedPreferences.setMockInitialValues({
      'psygames_n_back_level_nzt48': '$level',
      if (ruleSeen) LevelRules.seenKey('n_back', 'dual'): '1',
      if (ruleSeen) LevelRules.seenKey('n_back', 'switch'): '1',
      ...extra,
    });
    state = await SharedState.open();
    sent.clear();
    SessionReport.sink = (json) async => sent.add(jsonDecode(json) as Map<String, dynamic>);
    if (preset != null) GamePreset.set(preset);
    fake = _FakeVoice(system: voice);
    final layer = VoiceLayer(
      backend: fake,
      soundOn: () => true,
      letters: {for (final l in nbAudioLetters) l: '$l.opus'},
    );
    // Поток на ЦЕЛОМ состоянии: на дроби он сходится к ≈0,22 и выдаёт почти одно и то же (01.10.2026).
    var st = 4242;
    double rng() {
      st = (st * 9301 + 49297) % 233280;
      return st / 233280;
    }
    await tester.pumpWidget(MaterialApp(home: RepaintBoundary(key: const Key('nb-capture'), child: NBackScreen(state: state, voice: layer, strings: strings, rng: rng))));
    for (var i = 0; i < 5; i++) {
      await tester.pump();
    }
  }

  tearDown(() {
    gameWallMs = () => DateTime.now().millisecondsSinceEpoch;
    GamePreset.clear();
    SessionReport.sink = null;
  });

  int? litCell(WidgetTester tester) {
    final grids = find.byType(NbGrid).evaluate().toList();
    if (grids.isEmpty) return null;
    return (grids.first.widget as NbGrid).lit;
  }

  for (final width in [312, 390]) {
    for (final warmup in [false, true]) {
      testWidgets('maximum grid fits $width warmup=$warmup', (tester) async {
        await loadRoboto();
        tester.view.physicalSize = Size(width.toDouble(), 700);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await boot(tester, level: 40, preset: warmup ? {'wu': '1', 'progress': '1'} : null,
            extra: warmup ? {'psygames_n_back_warmup_level_nzt48': '3'} : {});
        if (!warmup) { await tester.tap(find.byKey(const Key('game-start'))); await tester.pump(); }
        await tester.pump(const Duration(milliseconds: 650));
        for (var tick = 0; tick < 2000; tick++) {
          final button = find.byKey(const Key('nb-match'));
          final grids = find.byType(NbGrid);
          if (button.evaluate().isNotEmpty && grids.evaluate().isNotEmpty &&
              tester.widget<FilledButton>(button).onPressed != null && tester.widget<NbGrid>(grids).lit != null) { break; }
          await tester.pump(const Duration(milliseconds: 50));
        }
        final grid = find.byType(NbGrid);
        expect(tester.widget<NbGrid>(grid).gridSize, 9);
        expect(find.byKey(const Key('nb-cell-80')), findsOneWidget);
        final bounds = tester.getRect(grid);
        for (var i = 0; i < 81; i++) {
          final cell = tester.getRect(find.byKey(Key('nb-cell-$i')));
          final rowStart = tester.getRect(find.byKey(Key('nb-cell-${i ~/ 9 * 9}')));
          expect(cell.top, closeTo(rowStart.top, 0.1), reason: 'cell $i must stay in row ${i ~/ 9}');
          expect(cell.right, lessThanOrEqualTo(bounds.right + 0.1));
          expect(cell.bottom, lessThanOrEqualTo(bounds.bottom + 0.1));
        }
        expect(tester.widget<NbGrid>(grid).lit, isNotNull);
        final badge = find.byKey(const Key('nb-depth-rule'));
        final button = find.byKey(const Key('nb-match'));
        expect(badge.hitTestable(), findsOneWidget);
        expect(button.hitTestable(), findsOneWidget);
        expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
        expect(tester.getRect(badge).bottom, lessThanOrEqualTo(tester.getRect(grid).top));
        expect(tester.takeException(), isNull);
        final dir = Platform.environment['NBACK_CAPTURE_DIR'];
        if (dir != null) {
          final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(const Key('nb-capture')));
          await tester.runAsync(() async {
            final image = await boundary.toImage(pixelRatio: 1);
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            File('$dir/${warmup ? 'warmup' : 'game'}-$width.png').writeAsBytesSync(data!.buffer.asUint8List());
            image.dispose();
          });
        }
        await tester.pumpWidget(const SizedBox());
      });
    }
  }

  testWidgets('seven by seven follows the level; fixed assessment stays three by three', (tester) async {
    await boot(tester, level: 34);
    expect(tester.widget<NbGrid>(find.byType(NbGrid)).gridSize, 7);
    expect(find.byKey(const Key('setup-nb-cell-48')), findsOneWidget);
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pump();
    expect(find.byKey(const Key('nb-cell-48')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await boot(tester, level: 40, preset: {'wu': '1', 'mode': '2-back'});
    expect(tester.widget<NbGrid>(find.byType(NbGrid)).gridSize, 3);
    expect(find.byKey(const Key('nb-cell-8')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('large grid is used in the lesson at narrow width', (tester) async {
    await loadRoboto();
    tester.view.physicalSize = const Size(312, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await boot(tester, level: 40);
    await tester.tap(find.byKey(const Key('game-lesson')));
    await tester.pumpAndSettle();
    final grids = find.byType(NbGrid);
    expect(grids.evaluate().where((e) => (e.widget as NbGrid).gridSize == 9), isNotEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings show the real grid and dual letter without starting voice or trials', (tester) async {
    await boot(tester, level: 9, voice: true);
    final preview = find.byKey(const Key('nb-setup-preview-9'));
    final grid = tester.widget<NbGrid>(preview);
    final letter = find.byKey(const Key('nb-setup-letter'));
    expect(grid.lit, inInclusiveRange(0, nbCells - 1));
    expect(tester.widget<Text>(letter).data, isIn(nbAudioLetters));
    await tester.pump(const Duration(seconds: 5));
    expect(tester.widget<NbGrid>(preview).lit, grid.lit);
    expect(fake.played, isEmpty);
    expect(fake.spoken, isEmpty);
    expect(sent, isEmpty);
    expect(find.byKey(const Key('nb-letter')), findsNothing);
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pump();
    expect(preview, findsNothing);
    expect(letter, findsNothing);
    await tester.pump(const Duration(milliseconds: 650));
    expect(find.byKey(const Key('nb-letter')), findsOneWidget);
  });

  /// Играет партию до конца: жмёт «совпадение», когда горящая клетка равна той, что
  /// горела n проб назад. [wrongEvery] — нарочно жать мимо на каждой такой пробе.
  Future<List<int>> play(WidgetTester tester, {required int n, Key button = const Key('nb-match')}) async {
    final seen = <int>[];
    var dark = true;
    for (var step = 0; step < 4000 && find.byType(NbGrid).evaluate().isNotEmpty; step++) {
      final lit = litCell(tester);
      if (lit == null) {
        dark = true;
      } else if (dark) {
        dark = false;
        seen.add(lit);
        final i = seen.length - 1;
        if (i >= n && seen[i] == seen[i - n]) {
          await tester.tap(find.byKey(button));
        }
      }
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(seconds: 1));
    return seen;
  }

  bool hud(WidgetTester tester, String label, String value) => find
      .byWidgetPredicate((w) => w is Semantics && w.properties.label == '$label: $value')
      .evaluate()
      .isNotEmpty;

  TextSpan depthCaption(WidgetTester tester) => tester
      .widget<Text>(find.byKey(const Key('nb-steps-back')))
      .textSpan! as TextSpan;

  /// Цвет фона кнопки ответа, каким его видит человек.
  Color? buttonFill(WidgetTester tester, Key key) => tester
      .widget<Material>(find.descendant(of: find.byKey(key), matching: find.byType(Material)).first)
      .color;

  testWidgets('🔴 нажатие видно: попадание красит кнопку зелёным, ложная тревога — красным', (tester) async {
    // Нажатие сразу запирает кнопку (одно нажатие на пробу), а цвет «верно / мимо» был задан
    // только для открытой кнопки — запертая брала серый цвет темы, и ответ на нажатие не был
    // виден никогда (сверка веб → натив 02.10.2026).
    await boot(tester, level: 2);
    await tester.tap(find.text(L.t('start')));
    await tester.pump();
    final seen = <int>[];
    final fills = <String, Color?>{};
    var dark = true;
    for (var step = 0; step < 4000 && fills.length < 2 && find.byType(NbGrid).evaluate().isNotEmpty; step++) {
      final lit = litCell(tester);
      if (lit == null) {
        dark = true;
      } else if (dark) {
        dark = false;
        seen.add(lit);
        final i = seen.length - 1;
        final kind = i < 2 ? null : (seen[i] == seen[i - 2] ? 'hit' : 'falseAlarm');
        if (kind != null && !fills.containsKey(kind)) {
          await tester.tap(find.byKey(const Key('nb-match')));
          await tester.pump();
          fills[kind] = buttonFill(tester, const Key('nb-match'));
        }
      }
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect('попадание ${fills['hit']} · мимо ${fills['falseAlarm']}',
        'попадание ${const Color(0xFF2E9E5B)} · мимо ${const Color(0xFFD9534F)}');
    await tester.tap(find.byTooltip(L.t('restart')));
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('🔴 рекорд серии: каждое попадание +1, рекорд пишется в ключ веба и стоит в шапке', (tester) async {
    // Веб: frontend/app/games/n-back.tsx (streakRef, bumpBestStreak) — серия попаданий подряд,
    // ложная тревога обнуляет; ключ psygames.bestStreak.n_back общий для обеих половин гибрида.
    await boot(tester, level: 2);
    expect(find.byWidgetPredicate((w) => w is Semantics && (w.properties.label ?? '').startsWith('${L.t('hud_best')}: ')),
        findsNothing, reason: 'рекорда ещё нет — плашки нет, как у веба');
    await tester.tap(find.text(L.t('start')));
    await tester.pump();
    final seen = await play(tester, n: 2);
    final matches = [for (var i = 2; i < seen.length; i++) if (seen[i] == seen[i - 2]) i].length;
    expect(matches, greaterThan(1), reason: 'в партии есть что брать');
    expect('ключ ${state.get(nbBestStreakKey)} · шапка ${hud(tester, L.t('hud_best'), '$matches')}', 'ключ $matches · шапка true',
        reason: 'все $matches совпадений взяты подряд, ложных тревог нет');
  });

  testWidgets('🔴 ложная тревога обнуляет серию: рекорд — лучший отрезок, а не сумма попаданий', (tester) async {
    await boot(tester, level: 2);
    await tester.tap(find.text(L.t('start')));
    await tester.pump();
    final seen = <int>[];
    var hits = 0;
    var falseAlarmDone = false;
    var after = 0;
    var dark = true;
    for (var step = 0; step < 4000 && find.byType(NbGrid).evaluate().isNotEmpty; step++) {
      final lit = litCell(tester);
      if (lit == null) {
        dark = true;
      } else if (dark) {
        dark = false;
        seen.add(lit);
        final i = seen.length - 1;
        final match = i >= 2 && seen[i] == seen[i - 2];
        if (match) {
          await tester.tap(find.byKey(const Key('nb-match')));
          if (falseAlarmDone) {
            after++;
          } else {
            hits++;
          }
        } else if (i >= 2 && hits >= 2 && !falseAlarmDone) {
          await tester.tap(find.byKey(const Key('nb-match')));   // нарочно мимо
          falseAlarmDone = true;
        }
      }
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(seconds: 1));
    expect(falseAlarmDone, isTrue, reason: 'ложная тревога случилась');
    final best = hits > after ? hits : after;
    expect('рекорд ${state.get(nbBestStreakKey)}', 'рекорд $best',
        reason: 'до тревоги $hits, после $after — рекорд лучший отрезок, не сумма ${hits + after}');
  });

  testWidgets('рекорд, записанный вебом, виден в нативной шапке до партии', (tester) async {
    await boot(tester, level: 2, extra: {nbBestStreakKey: '17'});
    expect(hud(tester, L.t('hud_best'), '17'), isTrue);
  });

  testWidgets('🔴 партия нажатиями: 2-back, все совпадения взяты — 100 %, уровень поднят', (tester) async {
    await boot(tester, level: 2);
    await tester.tap(find.text(L.t('start')));
    await tester.pump();
    final seen = await play(tester, n: 2);
    expect(seen.length, nbDefaultTrials, reason: 'показано столько проб, сколько в партии');
    expect(find.byKey(const Key('nb-accuracy')), findsOneWidget, reason: 'итог партии на экране');
    expect(tester.widget<Text>(find.byKey(const Key('nb-accuracy'))).data, '100%');
    expect(hud(tester, L.t('level'), '3'), isTrue, reason: '≥ 80 % — уровень растёт');

    final s = sent.single;
    expect(s['game_type'], 'n_back');
    expect('${s['difficulty']} / ${s['mode']}', '2-back / 20t-single', reason: 'метки вне шага — как в вебе');
    final details = s['details'] as Map;
    expect(details['n'], 2);
    expect(details['accuracy'], 100);
    expect(details['d_prime'], isA<num>());
  });

  testWidgets('🔴 время партии — секунды партии, а не отметка Unix (039822b3); вторая подряд не длиннее себя',
      (tester) async {
    await boot(tester, level: 1);
    await tester.tap(find.text(L.t('start')));
    await tester.pump();
    await play(tester, n: 1);
    final first = sent.single['time_seconds'] as int;
    expect(first, inInclusiveRange(20, 120), reason: '20 проб по ~1,8 с, а не 1 789 617 778');

    // A won level now starts the next round directly, without going via setup.
    await tester.tap(find.byKey(const Key('level-result-next')));
    await tester.pump();
    await play(tester, n: 2);
    final second = sent.last['time_seconds'] as int;
    expect(second, inInclusiveRange(20, 120), reason: 'вторая партия не тянет за собой время первой');
  });

  testWidgets('🔴 шаг «Оценки»: стартует сам, 2-back из режима шага, метки шага и d′ в отчёте (177a13df)',
      (tester) async {
    await boot(tester, level: 1, preset: {'wu': '1', 'diff': 'medium', 'mode': '2-back', 'trials': '15'});
    expect(find.text(L.t('start')), findsNothing, reason: 'шаг стартует сам');
    expect(depthCaption(tester).toPlainText(), 'Шагов назад: 2');
    final seen = await play(tester, n: 2);
    expect(seen.length, 15, reason: 'проб — из шага (trials=15)');
    final s = sent.single;
    // Правило опознания «Оценки» (sessionFitsStep): difficulty и mode шага дословно.
    expect('${s['difficulty']} / ${s['mode']}', 'medium / 2-back');
    expect((s['details'] as Map)['d_prime'], isA<num>(), reason: 'метрика домена «WM под нагрузкой»');
    expect(hud(tester, L.t('level'), '1'), isTrue, reason: 'шаг зарядки личный уровень не двигает');
  });

  testWidgets('зарядка показывает фактическую глубину даже на 312 px', (tester) async {
    await loadRoboto();
    tester.view.physicalSize = const Size(312, 650);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await boot(
      tester,
      level: 1,
      preset: {'wu': '1', 'progress': '1', 'mode': '1-back'},
      extra: {'psygames_n_back_warmup_level_nzt48': '3'},
    );
    final depth = find.byKey(const Key('nb-steps-back'));
    final grid = find.byType(NbGrid);
    expect(depthCaption(tester).toPlainText(), 'Шагов назад: 3');
    expect(depth.hitTestable(), findsOneWidget);
    final before = tester.getRect(depth);
    expect(before.bottom, lessThan(tester.getRect(grid).top));
    await tester.pump(const Duration(milliseconds: 650));
    expect(depthCaption(tester).toPlainText(), 'Шагов назад: 3');
    expect(tester.getRect(depth), before);
    expect(find.textContaining('N шагов назад'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('personal game and workout use the same framed large depth', (tester) async {
    final badge = find.byKey(const Key('nb-depth-rule'));
    BoxDecoration? previous;
    for (final warmup in [false, true]) {
      await boot(
        tester,
        level: 3,
        preset: warmup ? {'wu': '1', 'progress': '1'} : null,
      );
      if (!warmup) {
        await tester.tap(find.byKey(const Key('game-start')));
        await tester.pump();
      }
      final caption = depthCaption(tester);
      expect(caption.toPlainText(), 'Шагов назад: 3');
      final number = caption.children!.whereType<TextSpan>().singleWhere(
        (span) => span.text == '3',
      );
      expect(number.style!.fontSize, 32);
      final decoration = tester.widget<DecoratedBox>(badge).decoration as BoxDecoration;
      expect(decoration.border, isNotNull);
      expect(decoration.borderRadius, isNotNull);
      if (previous != null) expect(decoration, previous);
      previous = decoration;
      expect(tester.getRect(badge).bottom, lessThan(tester.getRect(find.byType(NbGrid)).top));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('🔴 на 9-м уровне ДО партии — карточка правила «Два потока», не поверх стимулов', (tester) async {
    await boot(tester, level: 9, voice: true, ruleSeen: false);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(AlertDialog), findsOneWidget, reason: 'правило уровня объявлено в спокойный момент');
    expect(find.text(L.t('lr_n_back_dual_title')), findsWidgets);
    await tester.tap(find.text(L.t('ctaGotIt')));
    await tester.pumpAndSettle();
    expect(find.text(L.t('start')), findsOneWidget, reason: 'после «Понятно» — экран старта, партия не шла');
  });

  testWidgets('🔴 на 27-м уровне ДО партии — карточка правила «Глубина меняется» (ось 9)', (tester) async {
    await boot(tester, level: 27, ruleSeen: false);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(L.t('lr_n_back_switch_title')), findsWidgets, reason: 'новая механика объявлена до партии');
    await tester.tap(find.text(L.t('ctaGotIt')));
    await tester.pumpAndSettle();
    expect(find.text(L.t('start')), findsOneWidget);
  });

  testWidgets('🔴 ось 9 в партии: на 11-й пробе N в шапке сменился 6 → 5 и объявлено «Теперь 5-back»', (tester) async {
    await boot(tester, level: 27);
    await tester.tap(find.text(L.t('start')));
    var sawSix = false;
    for (var i = 0; i < 400 && !hud(tester, 'N', '5'); i++) {
      if (hud(tester, 'N', '6')) sawSix = true;
      expect(find.byKey(const Key('nb-switch-note')), findsNothing, reason: 'до смены глубины объявления нет');
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(sawSix, isTrue, reason: 'первый отрезок — 6-back');
    expect(hud(tester, 'N', '5'), isTrue, reason: 'со смены отрезка — 5-back');
    expect(find.text(L.t('nBackSwitchNow').replaceAll('{n}', '5')), findsOneWidget, reason: 'смена объявлена на экране');
    expect(
      depthCaption(tester).toPlainText(),
      'Шагов назад: 5',
    );
    await tester.tap(find.byTooltip(L.t('restart')));
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('L43 updates depth badge and switch announcement every trial', (tester) async {
    await boot(tester, level: 43);
    await tester.tap(find.text(L.t('start')));
    await tester.pump(const Duration(milliseconds: 650));
    expect(depthCaption(tester).toPlainText(), 'Шагов назад: 6');
    for (var i = 0; i < 200 && !hud(tester, 'N', '5'); i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(hud(tester, 'N', '5'), isTrue);
    expect(depthCaption(tester).toPlainText(), 'Шагов назад: 5');
    expect(find.text(L.t('nBackSwitchNow').replaceAll('{n}', '5')), findsOneWidget);
    for (var i = 0; i < 200 && !hud(tester, 'N', '6'); i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(hud(tester, 'N', '6'), isTrue);
    expect(depthCaption(tester).toPlainText(), 'Шагов назад: 6');
    expect(find.text(L.t('nBackSwitchNow').replaceAll('{n}', '6')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('🔴 двойной поток с голосом: кнопки «Позиция» и «Звук» на языке интерфейса, буква и звучит, и видна',
      (tester) async {
    await boot(tester, level: 9, voice: true);
    await tester.tap(find.text(L.t('start')));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byKey(const Key('nb-position')), findsOneWidget);
    expect(find.byKey(const Key('nb-sound')), findsOneWidget);
    expect(find.byKey(const Key('nb-letter')), findsOneWidget, reason: 'букву видно и глазами');
    // Подписи кнопок появляются, когда уже можно отвечать (до того на них «Запоминаем…»).
    Finder label(String key, String text) => find.descendant(of: find.byKey(Key(key)), matching: find.text(text));
    for (var i = 0; i < 80 && label('nb-position', L.t('suiteModeSimon')).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect(label('nb-position', L.t('suiteModeSimon')), findsOneWidget, reason: 'кнопка позиции — на языке интерфейса');
    expect(label('nb-sound', L.t('label_sound')), findsOneWidget, reason: 'кнопка звука — на языке интерфейса');
    // В русском экране партии — ни одного латинского слова, кроме названия методики «N-back»
    // (приёмка 6596a00d: висели «Position», «Sound» и «Жми Position»).
    final latin = [
      for (final e in find.byType(Text).evaluate())
        for (final m in RegExp(r'[A-Za-z]{3,}').allMatches((e.widget as Text).data ?? ''))
          if (m.group(0) != 'back') m.group(0)!,
    ];
    expect('латинских слов: ${latin.join(', ')}', 'латинских слов: ');
    await tester.tap(find.byTooltip(L.t('restart')));
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('🔴 запись буквы звучит со скоростью 1, как в вебе (speakLetterName), а не 0,9 по умолчанию',
      (tester) async {
    // Записи букв подбирались по длительности под окно пробы при скорости 1 (n-back.tsx); на 0,9
    // имя буквы тянулось на десятую дольше веба (сверка веб → натив 02.10.2026).
    await boot(tester, level: 9, voice: true);
    await tester.tap(find.text(L.t('start')));
    for (var i = 0; i < 40 && fake.playRates.length < 3; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    expect('букв ${fake.playRates.length >= 3} · скорости ${fake.playRates.toSet()}', 'букв true · скорости {1.0}');
    await tester.tap(find.byTooltip(L.t('restart')));
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('🔴 голоса нет — двойной уровень играется одним потоком (немой поток валил бы уровень)', (tester) async {
    await boot(tester, level: 9, voice: false);
    await tester.tap(find.text(L.t('start')));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byKey(const Key('nb-sound')), findsNothing);
    expect(find.byKey(const Key('nb-match')), findsOneWidget);
    await tester.tap(find.byTooltip(L.t('restart')));
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('🔴 «Показать решение»: весь блок, совпадения — ровно те, что в ряду; партия не засчитана',
      (tester) async {
    await boot(tester, level: 2);
    await tester.tap(find.text(L.t('start')));
    await tester.pump(const Duration(seconds: 3));
    await tester.tap(find.byTooltip(L.t('puzzleShowSolution')));
    await tester.pump();
    expect(find.byType(NbSolution), findsOneWidget);
    final chips = find.byWidgetPredicate((w) => w is Semantics && (w.properties.label ?? '').startsWith('nb-sol-'));
    final labels = chips.evaluate().map((e) => (e.widget as Semantics).properties.label!).toList();
    expect(labels.length, nbDefaultTrials, reason: 'раскрыт весь блок');
    final solution = tester.widget<NbSolution>(find.byType(NbSolution));
    expect(labels.where((l) => l.endsWith('-match')).length, countMatches(solution.game.visual.items, 2),
        reason: 'отмечено столько совпадений, сколько в ряду партии');
    expect(sent, isEmpty, reason: 'показанное решение в статистику и лестницу не идёт');
  });

  testWidgets('🔴 разбор открывается ДО партии; ответы примеров — по правилу самой игры', (tester) async {
    await boot(tester, level: 2);
    await tester.tap(find.byKey(const Key('game-lesson')));
    await tester.pumpAndSettle();
    expect(find.byType(DemoCard), findsOneWidget);
    expect(find.byType(NbLessonArt), findsOneWidget, reason: 'в разборе сетка самой игры');

    final arts = nBackLessonTrials().map((t) => t.art! as NbLessonArt).toList();
    expect(arts.map((a) => a.isMatch).toList(), [true, true, false],
        reason: 'совпадение 1-back, совпадение 2-back, приманка');
    final lure = arts[2];
    expect(lure.cells.last, lure.cells[lure.cells.length - 2], reason: 'приманка — повтор на лаге n−1');
    for (final a in arts) {
      final g = a.cells;
      expect(countMatches(g, a.n) >= (a.isMatch ? 1 : 0), isTrue);
    }
    await tester.tap(find.byKey(const Key('lesson-close')));
    await tester.pumpAndSettle();
  });

  testWidgets('solution marks a 2N lure but gives a true N match priority', (tester) async {
    final game = NbackGame(
      n: 2,
      trials: 9,
      modality: NbModality.single,
      gridSize: 9,
      farLures: true,
    );
    game.visual.items.setAll(0, [31, 7, 8, 2, 31, 9, 31, 1, 31]);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: NbSolution(game: game, onAgain: () {})),
    ));
    final labels = tester.widgetList<Semantics>(find.byType(Semantics))
        .map((node) => node.properties.label)
        .toList();
    expect(labels, containsAll(['nb-sol-4-lure', 'nb-sol-8-match']));
    expect(labels, isNot(contains('nb-sol-8-lure')));
  });

  // Кадр 07.10.2026, 2.56.15 на 360 пт: подсказка двойного потока обрезана на en / ru / es —
  // «…You can tap bo…», «…повторяет 2 на…». Мера — живым Roboto ([loadRoboto]).
  testWidgets('🔴 подсказка двойного потока на 360×640 живым шрифтом — целиком (en ru de es fr it pt)',
      (tester) async {
    await loadRoboto();
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(() => L.load('ru'));
    final cut = <String>[];
    for (final lang in robotoLanguages) {
      L.useForTest(lang, (jsonDecode(File('assets/l10n/$lang.json').readAsStringSync()) as Map).cast<String, String>());
      await tester.pumpWidget(const SizedBox());
      // Двойной поток — с голосом, как у соседней пробы кнопок «Позиция» и «Звук».
      await boot(tester, level: 9, voice: true);
      await tester.tap(find.text(L.t('start')));
      await tester.pump();
      final hint = find.byWidgetPredicate(
          (w) => w is RichText && w.text.toPlainText().startsWith(L.t('nBackDualHint').split('{n}').first));
      expect(hint, findsOneWidget, reason: '$lang: подсказка двойного потока на экране партии');
      final p = tester.renderObject<RenderParagraph>(hint);
      if (p.didExceedMaxLines) cut.add('$lang: «${p.text.toPlainText()}»');
      await tester.pumpWidget(const SizedBox());
    }
    expect(cut, isEmpty, reason: 'подсказка обрезана');
  });

  testWidgets('🔴 настройка на 360×640 по-английски и по-русски: «Начать» на первом экране (ae1d918b)', (tester) async {
    await expectSettingsFit(tester, () => boot(tester, level: 9, voice: true), where: 'n-back L9 двойной поток');
  });

  testWidgets('🔴 партия на 360×640: органы ответа целиком на экране (или в прокрутке поля), не меньше 48×48 (приёмка 6596a00d)',
      (tester) async {
    bool answering() => ['nb-match', 'nb-position', 'nb-sound'].any((k) {
          final f = find.byKey(Key(k));
          return f.evaluate().isNotEmpty && (tester.widget(f) as ButtonStyleButton).onPressed != null;
        });
    await expectPlayFit(tester, () async {
      await boot(tester, level: 9, voice: true);
      await tester.tap(find.text(L.t('start')));
      for (var i = 0; i < 80 && !answering(); i++) {
        await tester.pump(const Duration(milliseconds: 250));
      }
      expect(answering(), isTrue, reason: 'кнопки ответа так и не открылись');
    }, where: 'n-back L9 двойной поток');
    await tester.pumpWidget(const SizedBox());
  });
}
