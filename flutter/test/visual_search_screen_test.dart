import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/visual_search/model.dart';
import 'package:psygames_flutter/games/visual_search/screen.dart';
import 'package:psygames_flutter/shell/aux_action.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/boss_probe.dart';

/// ПАРТИЯ ИГРАЕТСЯ НАЖАТИЯМИ, И ПРОБА ВИДИТ РОВНО ТО, ЧТО ВИДИТ ИГРОК: форму,
/// цвет и точку приманки — подписи предметов. Кто цель, проба не спрашивает:
/// она ищет совпадение с образцом сама, как человек.
void main() {
  late SharedState state;
  var opens = 0;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await L.load('ru');
  });

  Future<void> open(WidgetTester tester,
      {int level = 1, int trials = 8, Size? screen, String seed = 'проба',
       Brightness brightness = Brightness.light}) async {
    if (screen != null) {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = screen;
      addTearDown(tester.view.reset);
    }
    SharedPreferences.setMockInitialValues({
      if (level != 1) '${SharedState.prefix}visual_search_level___shared__': '$level',
      // Карточки правил уровня (с 02.10.2026 экран их объявляет) — уже прочитаны: иначе окно
      // ляжет поверх доски и заберёт нажатия пробы. Сами карточки сторожит перепись правил.
      for (final k in ['multi', 'conj', 'closer']) LevelRules.seenKey('visual_search', k): '1',
    });
    state = await SharedState.open();
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(brightness: brightness),
      home: VisualSearchScreen(
        key: ValueKey('open${opens += 1}'),
        state: state,
        rnd: createRng(seed),
        trials: trials,
      ),
    ));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('поле и образец инвертируются только в светлой теме', (tester) async {
    for (final brightness in Brightness.values) {
      await open(tester, brightness: brightness);
      await tester.pump(const Duration(milliseconds: 250)); // Theme transition
      final box = tester.widget<Container>(find.byKey(const Key('board')));
      final paper = (box.decoration! as BoxDecoration).color!;
      final sample = find.descendant(of: find.byKey(const Key('sample')), matching: find.byType(ColoredBox)).first;
      final ink = tester.widget<ColoredBox>(sample).color;
      if (brightness == Brightness.light) {
        expect(paper.computeLuminance(), greaterThan(.7));
        expect(ink.computeLuminance(), lessThan(.25));
      } else {
        expect(paper.computeLuminance(), lessThan(.2));
        expect(ink.computeLuminance(), greaterThan(.7));
      }
    }
  });

  /// Что нарисовано на предмете — читается подписью, как экранным диктором.
  List<String> marksOf(WidgetTester tester, int i) {
    final node = tester.getSemantics(find.byKey(Key('item$i')));
    return node.label.split(' ');
  }

  int itemCount(WidgetTester tester) {
    var n = 0;
    while (find.byKey(Key('item$n')).evaluate().isNotEmpty) {
      n += 1;
    }
    return n;
  }

  /// Номера предметов, которые ВЫГЛЯДЯТ как цель и не помечены точкой.
  List<int> looksLikeTarget(WidgetTester tester, List<String> sample) {
    final out = <int>[];
    for (var i = 0; i < itemCount(tester); i += 1) {
      final m = marksOf(tester, i);
      if (m.contains('dot') || m.contains('found')) continue;
      if (m[0] == sample[0] && m[1] == sample[1]) out.add(i);
    }
    return out;
  }

  /// Образец читается из подписей: целей столько, сколько обещает уровень, и
  /// все они одной формы и цвета — это и есть образец глазами игрока.
  List<String> guessSample(WidgetTester tester, int targetCount) {
    final counts = <String, int>{};
    for (var i = 0; i < itemCount(tester); i += 1) {
      final m = marksOf(tester, i);
      final key = '${m[0]} ${m[1]}';
      counts[key] = (counts[key] ?? 0) + 1;
    }
    // Самое редкое сочетание «форма+цвет» и есть цель: приманок меньше целей
    // не бывает только на высоких уровнях, поэтому сверяем с числом целей.
    final rarest = counts.entries.reduce((a, b) => a.value <= b.value ? a : b);
    return rarest.key.split(' ');
  }

  int hudValue(WidgetTester tester, IconData icon) {
    final row = find.ancestor(of: find.byIcon(icon), matching: find.byType(Row)).first;
    final text = tester.widget<Text>(find.descendant(of: row, matching: find.byType(Text))).data!;
    return int.parse(text.split('/').first);
  }

  testWidgets('🔴 раунд закрывается, только когда найдены ВСЕ цели', (tester) async {
    // 🔴 ЗАМЕР СТОИТ ТАМ, ГДЕ ПРАВИЛО РАБОТАЕТ. В первом раунде цель ВСЕГДА одна
    // (targetCount = 1 + (раунд−1)/2), и проба на нём слепа: мутация «закрывать
    // раунд по первой цели» её не красит. Двух целей ждём до третьего раунда.
    await open(tester, level: 5, trials: 8);
    var round = 1;
    while (vsLevelParams(5, round).targetCount < 2) {
      final cfg = vsLevelParams(5, round);
      final sample = guessSample(tester, cfg.targetCount);
      for (final t in looksLikeTarget(tester, sample)) {
        await tester.tap(find.byKey(Key('item$t')));
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      round += 1;
    }
    final cfg = vsLevelParams(5, round);
    expect(cfg.targetCount, greaterThanOrEqualTo(2), reason: 'проба не дошла до раунда с двумя целями');
    expect(find.text('$round/8'), findsOneWidget);
    expect(itemCount(tester), cfg.count);

    final sample = guessSample(tester, cfg.targetCount);
    final targets = looksLikeTarget(tester, sample);
    expect(targets.length, cfg.targetCount, reason: 'целей на поле не столько, сколько обещает уровень');

    // Первая цель: подсвечена, но раунд НЕ закрыт.
    await tester.tap(find.byKey(Key('item${targets.first}')));
    await tester.pump();
    expect(marksOf(tester, targets.first), contains('found'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    expect(find.text('$round/8'), findsOneWidget, reason: 'раунд закрылся по первой цели из ${targets.length}');

    // Остальные цели: после последней раунд закрывается.
    for (final t in targets.skip(1)) {
      await tester.tap(find.byKey(Key('item$t')));
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.text('${round + 1}/8'), findsOneWidget, reason: 'раунд не сменился после всех целей');
  });

  testWidgets('🔴 одну цель нельзя засчитать дважды', (tester) async {
    // Без этого правила раунд с двумя целями закрывался бы ДВУМЯ нажатиями по
    // одной и той же — то есть поиска не было бы вовсе.
    await open(tester, level: 5, trials: 8, seed: 'дважды');
    var round = 1;
    while (vsLevelParams(5, round).targetCount < 2) {
      final c = vsLevelParams(5, round);
      for (final t in looksLikeTarget(tester, guessSample(tester, c.targetCount))) {
        await tester.tap(find.byKey(Key('item$t')));
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      round += 1;
    }
    final cfg = vsLevelParams(5, round);
    final targets = looksLikeTarget(tester, guessSample(tester, cfg.targetCount));
    expect(targets.length, greaterThanOrEqualTo(2));
    await tester.tap(find.byKey(Key('item${targets.first}')));
    await tester.pump();
    await tester.tap(find.byKey(Key('item${targets.first}')));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    expect(find.text('$round/8'), findsOneWidget,
        reason: 'повторное нажатие по найденной цели закрыло раунд');
    expect(hudValue(tester, Icons.error_outline), 0, reason: 'повтор по цели засчитан ошибкой');
  });

  testWidgets('🔴 приманка выглядит как цель, но нажатие по ней — ОШИБКА', (tester) async {
    await open(tester, level: 25, seed: 'приманка');   // L25: приманок четыре
    final cfg = vsLevelParams(25, 1);
    expect(cfg.decoys, greaterThan(0));
    final decoys = <int>[];
    for (var i = 0; i < itemCount(tester); i += 1) {
      if (marksOf(tester, i).contains('dot')) decoys.add(i);
    }
    expect(decoys.length, cfg.decoys, reason: 'приманок на поле не столько, сколько обещает уровень');
    final sample = guessSample(tester, cfg.targetCount);
    // Приманка неотличима от цели всем, кроме точки.
    expect(marksOf(tester, decoys.first).take(2).toList(), sample,
        reason: 'приманка отличается от цели не только точкой — ось подавления не работает');
    expect(hudValue(tester, Icons.error_outline), 0);
    await tester.tap(find.byKey(Key('item${decoys.first}')));
    await tester.pump();
    expect(hudValue(tester, Icons.error_outline), 1, reason: 'нажатие по приманке не засчитано ошибкой');
    expect(marksOf(tester, decoys.first), isNot(contains('found')));
  });

  testWidgets('🔴 промах — ошибка, и на время красного отклика поле закрыто', (tester) async {
    // ⚠️ Мерить это находкой цели нельзя: в первом раунде цель ОДНА, нажатие по
    // ней закрывает раунд и раздаёт новое поле — проба смотрела бы на другую
    // доску и оставалась зелёной даже со снятыми заслонами (замер 23.09.2026).
    // Поэтому мерим счётчиком ошибок: второй промах внутри окна не должен пройти.
    await open(tester, seed: 'промах');
    final cfg = vsLevelParams(1, 1);
    final sample = guessSample(tester, cfg.targetCount);
    final wrong = List.generate(itemCount(tester), (i) => i)
        .where((i) => marksOf(tester, i)[0] != sample[0])
        .toList();
    expect(wrong.length, greaterThanOrEqualTo(2));

    await tester.tap(find.byKey(Key('item${wrong[0]}')));
    await tester.pump();
    expect(hudValue(tester, Icons.error_outline), 1, reason: 'промах не засчитан ошибкой');

    await tester.tap(find.byKey(Key('item${wrong[1]}')));
    await tester.pump();
    expect(hudValue(tester, Icons.error_outline), 1,
        reason: 'нажатие прошло сквозь окно красного отклика');

    await tester.pump(const Duration(milliseconds: 450));
    await tester.tap(find.byKey(Key('item${wrong[1]}')));
    await tester.pump();
    expect(hudValue(tester, Icons.error_outline), 2, reason: 'после отклика поле не ожило');
  });

  testWidgets('🔴 уровень берётся при одной ошибке и не берётся при двух', (tester) async {
    Future<bool> play(int mistakes) async {
      await open(tester, level: 2, trials: 3, seed: 'итог$mistakes');
      var left = mistakes;
      for (var r = 1; r <= 3; r += 1) {
        final cfg = vsLevelParams(2, r);
        final sample = guessSample(tester, cfg.targetCount);
        if (left > 0) {
          final wrong = List.generate(itemCount(tester), (i) => i)
              .firstWhere((i) => marksOf(tester, i)[0] != sample[0]);
          await tester.tap(find.byKey(Key('item$wrong')));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 450));
          left -= 1;
        }
        for (final t in looksLikeTarget(tester, sample)) {
          await tester.tap(find.byKey(Key('item$t')));
          await tester.pump();
        }
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump();
      }
      expect(find.byKey(const Key('level-result')), findsOneWidget, reason: 'партия не закончилась');
      return find.textContaining('Следующий').evaluate().isNotEmpty;
    }

    expect(await play(1), isTrue, reason: 'одна ошибка — ровно порог, уровень берётся');
    expect(await play(2), isFalse, reason: 'две ошибки — уровень не берётся');
  });

  testWidgets('экран открывается на ТОМ уровне, что записан в лестнице', (tester) async {
    await open(tester, level: 12);
    expect(itemCount(tester), vsLevelParams(12, 1).count);
    expect(find.text('12'), findsWidgets);
  });

  testWidgets('🔴 поле квадратное, целиком в поле каркаса, предметы внутри доски', (tester) async {
    for (final screen in [const Size(360, 640), const Size(390, 844)]) {
      for (final level in [1, 12, 25]) {
        await open(tester, level: level, screen: screen);
        final aux = tester.getRect(find.byType(AuxBar));
        final board = tester.getRect(find.byKey(const Key('board')));
        expect(board.width, closeTo(board.height, 0.01), reason: 'доска не квадратная, $screen L$level');
        expect(board.bottom, lessThanOrEqualTo(aux.top + 0.01),
            reason: 'доска вылезла из поля на ${board.bottom - aux.top}, $screen L$level');
        expect(board.width, lessThanOrEqualTo(screen.width + 0.01), reason: 'доска шире экрана, $screen L$level');
        final n = itemCount(tester);
        expect(n, vsLevelParams(level, 1).count);
        // Доска — квадрат: её ширина и высота равны, и она целиком над рядом значков.
        final first = tester.getRect(find.byKey(const Key('item0')));
        expect(first.width, vsItemSize);
        for (var i = 0; i < n; i += 1) {
          final r = tester.getRect(find.byKey(Key('item$i')));
          expect(r.left, greaterThanOrEqualTo(-0.01), reason: 'предмет $i левее доски, $screen L$level');
          expect(r.right, lessThanOrEqualTo(screen.width + 0.01), reason: 'предмет $i правее экрана, $screen L$level');
          expect(r.bottom, lessThanOrEqualTo(aux.top + 0.01),
              reason: 'предмет $i вылез из поля на ${r.bottom - aux.top}, $screen L$level');
          expect(r.width, greaterThanOrEqualTo(vsItemSize - 0.01),
              reason: 'предмет $i мельче порога нажатия, $screen L$level');
        }
      }
    }
  });

  testWidgets('🔴 веха: победа на 3-м уровне открывает бой «сложи подсвеченные», на 2-м — нет', (tester) async {
    // В вебе этот экран зовёт BossRound каждые три уровня; при переносе бой пропал молча.
    await expectBossAfterWin(tester, won: find.textContaining('Следующий'), hudKey: 'bossHudCounting', play: (level) async {
      await open(tester, level: level, trials: 3, seed: 'босс$level');
      for (var r = 1; r <= 3; r += 1) {
        final sample = guessSample(tester, vsLevelParams(level, r).targetCount);
        for (final t in looksLikeTarget(tester, sample)) {
          await tester.tap(find.byKey(Key('item$t')));
          await tester.pump();
        }
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump();
      }
    });
  });

  testWidgets('🔴 ПОТОЛКА НЕТ: доска 40-го раскрашена сошедшейся палитрой 40-го уровня', (tester) async {
    // Правило Дениса 06.09.2026: с 32-го цвета палитры сходятся. Экран обязан раздавать доску
    // палитрой своего уровня — и цель, и отвлекающих. Читаем цвета с нарисованных фигур.
    await open(tester, level: 40, seed: 'палитра');
    await tester.pump();
    final shown = tester.widgetList<VsGlyph>(find.byType(VsGlyph)).map((g) => g.color).toSet();
    expect(shown, isNotEmpty, reason: 'доска нарисована');
    expect(shown.difference(vsPaletteFor(40).toSet()), isEmpty,
        reason: 'на доске только цвета палитры 40-го, а не прежние: $shown');
  });

  testWidgets('🔴 ПОТОЛКА НЕТ: с 32-го в партии лишние раунды — ошибок можно столько же', (tester) async {
    // На 47-м среднее лишних раундов ровно 2 (по одному каждые 8 уровней) — партия из 10, а не 8.
    await open(tester, level: 31, seed: 'раунды');
    expect(find.text('1/8'), findsOneWidget, reason: 'до 32-го партия прежняя — 8 раундов');
    await open(tester, level: 47, seed: 'раунды');
    expect(find.text('1/10'), findsOneWidget, reason: 'на 47-м — 10 раундов');
    expect(find.text('0/$vsErrorsAllowed'), findsWidgets, reason: 'допуск ошибок прежний — в полосе «ошибки 0/1»');
    // Шаг зарядки — прежняя длина: пресет лестницу не двигает, а бюджет шага рассчитан на 8.
    GamePreset.set({'wu': '1'});
    addTearDown(GamePreset.clear);
    await open(tester, level: 47, seed: 'раунды');
    expect(find.text('1/8'), findsOneWidget, reason: 'в шаге зарядки лишних раундов нет');
  });

  testWidgets('🔴 лишние раунды ИГРАЮТСЯ: на 47-м партия кончается после 10-го раунда, а не 8-го', (tester) async {
    // Цель читается с образца, как её видит игрок: та же форма и тот же цвет, без точки приманки.
    List<String> sampleMarks() {
      final g = tester.widget<VsGlyph>(find.byKey(const Key('sample')));
      final shape = switch (g.shape) { VsShape.t => 'T', VsShape.l => 'L', VsShape.i => 'I', VsShape.plus => 'plus' };
      return [shape, g.color];
    }

    Future<void> clearRound() async {
      for (final t in looksLikeTarget(tester, sampleMarks())) {
        await tester.tap(find.byKey(Key('item$t')));
        await tester.pump();
      }
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
    }

    await open(tester, level: 47, seed: 'раунды-игра');
    for (var r = 1; r <= 9; r += 1) {
      expect(find.text('$r/10'), findsOneWidget, reason: 'идёт раунд $r из 10');
      await clearRound();
    }
    expect(find.byKey(const Key('level-result')), findsNothing, reason: 'после 9-го партия не кончилась — раундов 10');
    expect(find.text('10/10'), findsOneWidget);
    await clearRound();
    await tester.pump();
    expect(find.byKey(const Key('level-result')), findsOneWidget, reason: 'после 10-го — итог');
    expect(state.get('${SharedState.prefix}visual_search_level___shared__'), '48', reason: 'все 10 без ошибок — уровень взят');
  });
}
