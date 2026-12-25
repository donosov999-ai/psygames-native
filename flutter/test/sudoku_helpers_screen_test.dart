import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/sudoku/helpers.dart';
import 'package:psygames_flutter/games/sudoku/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aux_action.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ПОМОЩНИКИ «СУДОКУ» НАЖАТИЯМИ НА НАСТОЯЩЕМ ЭКРАНЕ (решение Дениса 25.12.2026).
///
/// Снимки для глаза: `SUDOKU_SHOTS=<папка> flutter test test/sudoku_helpers_screen_test.dart`.
void main() {
  final shots = Platform.environment['SUDOKU_SHOTS'];
  const level = {'psygames_sudoku_level___shared__': '5'};
  final helpersKey = sudokuHelpersKey();
  late SharedState state;

  setUpAll(() async {
    await L.load('ru');
    if (shots == null) return;
    final root = Platform.environment['FLUTTER_ROOT']!;
    final fonts = '$root/bin/cache/artifacts/material_fonts';
    Future<ByteData> read(String p) async => ByteData.sublistView(await File(p).readAsBytes());
    for (final family in ['Roboto', '.AppleSystemUIFont', 'CupertinoSystemText']) {
      final f = FontLoader(family);
      for (final w in ['Regular', 'Medium', 'Bold', 'Black']) {
        f.addFont(read('$fonts/Roboto-$w.ttf'));
      }
      await f.load();
    }
    await (FontLoader('MaterialIcons')..addFont(read('$fonts/MaterialIcons-Regular.otf'))).load();
  });

  Finder key(String k) => find.byKey(Key(k));
  bool has(String k) => key(k).evaluate().isNotEmpty;

  Future<void> boot(WidgetTester t, Map<String, Object> saved, {Size size = const Size(390, 844), bool setup = false, Brightness look = Brightness.light}) async {
    t.view.physicalSize = size * 2;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues(saved);
    await t.runAsync(() async {
      state = await SharedState.open();
      await t.pumpWidget(RepaintBoundary(
        key: const Key('shot'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: applyUiTemplate(classicShellTheme(look), UiTemplate.aurora),
          home: SudokuScreen(state: state, showLevelSetup: setup),
        ),
      ));
      for (var i = 0; i < 80 && !has('cell_0_0') && !has('setup-sudoku-helpers'); i++) {
        await t.pump(const Duration(milliseconds: 50));
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await t.pump();
  }

  Future<void> tap(WidgetTester t, String k) async {
    await t.tap(key(k));
    await t.pump(const Duration(milliseconds: 700));
  }

  Future<void> shot(WidgetTester t, String name) async {
    if (shots == null) return;
    await t.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await t.pump(const Duration(milliseconds: 700));
    await t.runAsync(() async {
      final box = t.renderObject<RenderRepaintBoundary>(key('shot'));
      final png = await (await box.toImage(pixelRatio: 2)).toByteData(format: ui.ImageByteFormat.png);
      File('$shots/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  SudokuBoardView view(WidgetTester t) => t.widget<SudokuBoardView>(find.byType(SudokuBoardView));
  SudokuHelperBoard helper(WidgetTester t) {
    final v = view(t);
    return SudokuHelperBoard(grid: v.grid, solution: v.board.solution, br: v.board.br, bc: v.board.bc);
  }

  List<SudokuCellRef> empty(WidgetTester t) {
    final g = view(t).grid;
    return [
      for (var r = 0; r < g.length; r++)
        for (var c = 0; c < g.length; c++)
          if (g[r][c] == 0) (r: r, c: c),
    ];
  }

  String cell(SudokuCellRef p) => 'cell_${p.r}_${p.c}';
  bool marked(WidgetTester t, SudokuCellRef p, int d) => view(t).marks[p.r][p.c] & (1 << (d - 1)) != 0;

  /// Клетка, вокруг которой больше всего мест для её же цифры.
  (SudokuCellRef, int, List<SudokuCellRef>, List<SudokuCellRef>) busiest(WidgetTester t) {
    final b = helper(t);
    (SudokuCellRef, int, List<SudokuCellRef>, List<SudokuCellRef>)? best;
    for (final p in empty(t)) {
      final d = b.solution[p.r][p.c];
      final near = {for (final u in SudokuUnit.values) ...b.unit(u, p.r, p.c)}..remove(p);
      final open = [for (final q in empty(t)) if (q != p && b.blocker(q.r, q.c, d) == null) q];
      final gone = [for (final q in open) if (near.contains(q)) q];
      final stay = [for (final q in open) if (!near.contains(q)) q];
      if (stay.isNotEmpty && gone.length > (best?.$3.length ?? 0)) best = (p, d, gone, stay);
    }
    return best!;
  }

  testWidgets('🔴 верная цифра стирает лишние пометки, одна отмена возвращает всё', (t) async {
    await boot(t, {...level, helpersKey: '1'});
    final (p, d, gone, stay) = busiest(t);
    await tap(t, 'pencil');
    for (final q in [...gone, ...stay]) {
      await tap(t, cell(q));
      await tap(t, 'digit$d');
      expect(marked(t, q, d), isTrue);
    }
    await tap(t, 'pencil');
    await tap(t, cell(p));
    await shot(t, '2-erase-before');
    final before = helper(t).left(d);
    final still = t.getRect(key('cell_0_0'));
    await tap(t, 'digit$d');
    expect(t.getRect(key('cell_0_0')), still, reason: 'строка помощника не двигает доску');
    expect(helper(t).left(d), before - 1);
    for (final q in gone) {
      expect(marked(t, q, d), isFalse);
    }
    for (final q in stay) {
      expect(marked(t, q, d), isTrue, reason: 'чужая пометка цела');
    }
    expect(find.text('Убрано пометок: ${gone.length}'), findsOneWidget);
    await shot(t, '2-erase-after');
    await tap(t, cell(p));
    await shot(t, '1-counter');
    await t.tap(find.text('Отменить'));
    await t.pump();
    expect(view(t).grid[p.r][p.c], 0);
    for (final q in [...gone, ...stay]) {
      expect(marked(t, q, d), isTrue, reason: 'отмена вернула пометки вместе с цифрой');
    }
  });

  testWidgets('невозможная пометка не ставится, помеха красная', (t) async {
    await boot(t, {...level, helpersKey: '1'});
    final b = helper(t);
    final (p, d) = [
      for (final p in empty(t))
        for (var d = 1; d <= 9; d++)
          if (b.blocker(p.r, p.c, d) != null) (p, d),
    ].first;
    final at = b.blocker(p.r, p.c, d)!.at;
    await tap(t, 'pencil');
    await tap(t, cell(p));
    await tap(t, 'digit$d');
    expect(marked(t, p, d), isFalse);
    expect(has('help-conflict-${at.r}_${at.c}'), isTrue);
    expect(find.textContaining('$d уже есть в эт'), findsOneWidget);
    await shot(t, '3-impossible');
    await tap(t, cell(empty(t).last));
    expect(has('help-conflict-${at.r}_${at.c}'), isFalse, reason: 'следующее касание гасит помеху');
  });

  testWidgets('🔴 подсказка тратится за объяснение один раз; снова открыть и «Поставить» — бесплатно', (t) async {
    await boot(t, {...level, helpersKey: '1'});
    const slot = 'psygames_resume_sudoku___shared__';
    int used() => RegExp(r'"hintUses":(\d+)').firstMatch(state.get(slot) ?? '')?.group(1) == null
        ? 0
        : int.parse(RegExp(r'"hintUses":(\d+)').firstMatch(state.get(slot)!)!.group(1)!);
    Future<void> hint() async {
      await t.tap(find.text('Подсказка'));
      await t.pump(const Duration(milliseconds: 400));
    }

    final why = helper(t).hint()!;
    await hint();
    expect(has('sudoku-hint-panel'), isTrue);
    expect(view(t).grid[why.r][why.c], 0, reason: 'объяснение цифру не ставит');
    expect(used(), 1, reason: 'за объяснение подсказка уже потрачена');
    await shot(t, '4-hint');
    await tap(t, 'sudoku-hint-close');
    expect(has('sudoku-hint-panel'), isFalse);
    await hint();
    expect(has('sudoku-hint-panel'), isTrue);
    expect(used(), 1, reason: 'то же объяснение второй раз не продаётся');

    // Вышел и вернулся: оплаченное объяснение осталось оплаченным.
    final saved = {for (final k in [slot, ...level.keys, helpersKey]) if (state.get(k) != null) k: state.get(k)!};
    await t.pumpWidget(const SizedBox());
    await boot(t, saved);
    expect(view(t).grid[why.r][why.c], 0);
    await tap(t, cell((r: why.r, c: why.c)));
    await hint();
    expect(used(), 1, reason: 'после возврата платить снова не нужно');
    await tap(t, 'sudoku-hint-place');
    expect(view(t).grid[why.r][why.c], why.digit);
    expect(has('sudoku-hint-panel'), isFalse);
    expect(used(), 1);

    // Другая клетка — новая подсказка.
    await tap(t, cell(empty(t).first));
    await hint();
    expect(used(), 2);
  });

  testWidgets('🔴 подсказки кончились: оплаченное объяснение открывается, новое — нет', (t) async {
    await boot(t, {...level, helpersKey: '1'});
    AuxAction button() => t.widget<AuxAction>(find.byWidgetPredicate((w) => w is AuxAction && w.jewelAssetId == 'hint'));
    final cells = empty(t);
    var i = 0;
    while ((button().count ?? 0) > 0) {
      await tap(t, cell(cells[i++]));
      button().onPressed!();
      await t.pump(const Duration(milliseconds: 400));
      await tap(t, 'sudoku-hint-close');
    }
    expect(i, greaterThan(0));
    await tap(t, cell(cells[i]));
    button().onPressed!();
    await t.pump(const Duration(milliseconds: 400));
    expect(view(t).selected, isNot(cells[i]), reason: 'новую клетку даром не объясняют');
    expect(cells.take(i), contains(view(t).selected));
    for (final p in cells.take(i)) {
      await tap(t, cell(p));
      button().onPressed!();
      await t.pump(const Duration(milliseconds: 400));
      await tap(t, 'sudoku-hint-place');
    }
    expect(button().onPressed, isNull);
  });

  testWidgets('законченная цифра гасит клавишу', (t) async {
    await boot(t, {...level, helpersKey: '1'});
    final b = helper(t);
    final d = [for (var v = 1; v <= 9; v++) v].reduce((x, y) => b.left(x) <= b.left(y) ? x : y);
    for (final p in empty(t).where((p) => b.solution[p.r][p.c] == d)) {
      await tap(t, cell(p));
      await tap(t, 'digit$d');
    }
    expect(t.widget<FilledButton>(key('digit$d')).onPressed, isNull);
    expect(t.widget<FilledButton>(key('digit${d % 9 + 1}')).onPressed, isNotNull);
    await shot(t, '1-finished');
  });

  testWidgets('🔴 игравшему на «Обычной» всё как было; на «Пожёстче» нет никогда', (t) async {
    for (final saved in [
      level,
      {...level, 'psygames_sudoku_level___shared___hard': '5', 'psygames_sudoku_road___shared__': 'hard', helpersKey: '1'},
    ]) {
      await t.pumpWidget(const SizedBox());
      await boot(t, saved);
      expect(has('left1'), isFalse, reason: '$saved');
      final (p, d, gone, _) = busiest(t);
      await tap(t, 'pencil');
      await tap(t, cell(gone.first));
      await tap(t, 'digit$d');
      await tap(t, 'pencil');
      await tap(t, cell(p));
      await tap(t, 'digit$d');
      expect(marked(t, gone.first, d), isTrue, reason: 'пометка осталась');
      if (saved.length > 1) await shot(t, '5-hard');
    }
  });

  testWidgets('новичок: партия закрепляет помощников за ним', (t) async {
    await boot(t, {});
    if (has('setup-sudoku-helpers')) await t.tap(find.text(L.t('start')));
    await t.pump(const Duration(milliseconds: 400));
    expect(has('left1'), isTrue);
    final p = empty(t).first;
    await tap(t, cell(p));
    await tap(t, 'digit${helper(t).solution[p.r][p.c]}');
    expect(state.get(helpersKey), '1');
  });

  testWidgets('выключатель стоит у «Обычной» и нигде больше', (t) async {
    await boot(t, {...level, helpersKey: '1'}, setup: true);
    await t.ensureVisible(key('setup-sudoku-helpers'));
    await t.pump();
    await shot(t, '6-setting');
    await tap(t, 'setup-sudoku-helpers');
    expect(state.get(helpersKey), '0');
    for (final road in ['easy', 'hard']) {
      await t.ensureVisible(key('setup-road-$road'));
      await tap(t, 'setup-road-$road');
      expect(has('setup-sudoku-helpers'), isFalse, reason: road);
    }
  });

  testWidgets('маленький экран и длинные языки: ничего не вылезает', (t) async {
    addTearDown(() => L.load('ru'));
    for (final lang in ['de', 'fr', 'hi', 'ar', 'ja']) {
      await t.runAsync(() => L.load(lang));
      await t.pumpWidget(const SizedBox());
      await boot(t, {...level, 'language': lang, helpersKey: '1'}, size: const Size(320, 568), look: Brightness.dark);
      expect(t.takeException(), isNull, reason: '$lang: счётчик');
      await t.tap(find.text(L.t('btn_hint')));
      await t.pump(const Duration(milliseconds: 400));
      expect(has('sudoku-hint-place'), isTrue);
      expect(t.takeException(), isNull, reason: '$lang: объяснение');
      if (lang == 'de') await shot(t, '7-small-dark-de');
    }
  });

  testWidgets('«Полегче» — включены без настройки', (t) async {
    await boot(t, {...level, 'psygames_sudoku_road___shared__': 'easy', helpersKey: '0'});
    expect(has('left1'), isTrue);
  });
}
