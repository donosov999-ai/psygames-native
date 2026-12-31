import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/world_loops/boards.dart';
import 'package:psygames_flutter/games/world_loops/catalogue.dart';
import 'package:psygames_flutter/games/world_loops/cells.dart';
import 'package:psygames_flutter/games/world_loops/knot.dart';
import 'package:psygames_flutter/games/world_loops/knot_field.dart';
import 'package:psygames_flutter/games/world_loops/knot_rules.dart';
import 'package:psygames_flutter/games/world_loops/logic.dart';
import 'package:psygames_flutter/games/world_loops/mix.dart';
import 'package:psygames_flutter/games/world_loops/mode.dart';
import 'package:psygames_flutter/games/world_loops/paths.dart';
import 'package:psygames_flutter/games/world_loops/regions.dart';
import 'package:psygames_flutter/games/world_loops/rules.dart';
import 'package:psygames_flutter/games/world_loops/screen.dart';
import 'package:psygames_flutter/games/world_loops/sign_order.dart';
import 'package:psygames_flutter/games/world_loops/sudoku_rules.dart';
import 'package:psygames_flutter/games/world_loops/trails.dart';
import 'package:psygames_flutter/shell/centered_game_field.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/aux_action.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/world_wrong.dart';

/// Чемпионатные режимы на настоящем экране: вход, жест, ошибка, победа.
/// Кнопка служебного ряда: под «Авророй» вместо значка стоит картинка.
Finder _service(IconData icon) =>
    find.byWidgetPredicate((w) => w is AuxAction && w.icon == icon);

void main() {
  late SharedState state;

  Future<WorldLoopScreenState> open(
    WidgetTester t,
    WorldMode mode, {
    Size size = const Size(312, 730),
    int level = 1,
  }) async {
    t.view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({
      if (level > 1) 'psygames_${mode.gameId}_level___shared__': '$level',
    });
    await L.load('ru');
    state = await SharedState.open();
    await t.pumpWidget(MaterialApp(home: HybridApp.native[mode.route]!(state)));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('game-start')));
    await t.pumpAndSettle();
    return t.state<WorldLoopScreenState>(find.byType(WorldLoopScreen));
  }

  Offset centre(WidgetTester t, WorldLoopScreenState s, int cell) {
    final box = t.getRect(find.byKey(const ValueKey('world-loop-touch')));
    final g = s.board.grid;
    if (s.widget.rule case final TrailRule trail) {
      final (x, y) = trail.centre(g, cell);
      final unit = box.width / trail.extent(g).$1;
      return box.topLeft + Offset(x * unit, y * unit);
    }
    if (s.widget.rule case final MixRule mix) {
      final (x, y) = mixCentre(mix, g, cell);
      final unit = box.width / mixExtent(mix, g).$1;
      return box.topLeft + Offset(x * unit, y * unit);
    }
    if (s.widget.rule case final KnotRule knot) {
      final (x, y) = knotCentre(knot, g, cell);
      final unit = box.width / knotExtent(knot, g).$1;
      return box.topLeft + Offset(x * unit, y * unit);
    }
    return box.topLeft +
        Offset(
          (cell % g.w + .5) * box.width / g.w,
          (cell ~/ g.w + .5) * box.height / g.h,
        );
  }

  Future<void> drag(
    WidgetTester t,
    WorldLoopScreenState s,
    List<int> cells,
  ) async {
    final touch = await t.startGesture(centre(t, s, cells.first));
    for (final cell in cells.skip(1)) {
      final from = centre(t, s, cells[cells.indexOf(cell) - 1]);
      final to = centre(t, s, cell);
      for (var k = 1; k <= 4; k++) {
        await touch.moveTo(Offset.lerp(from, to, k / 4)!);
        // Живой палец двигается дольше кадра: без него проба не видела, что
        // «Отменить» остаётся неактивной после рисования.
        await t.pump(const Duration(milliseconds: 16));
      }
    }
    await touch.up();
    await t.pumpAndSettle();
  }

  String? unlocked(WorldMode mode) =>
      state.get('psygames_${mode.gameId}_level___shared__');

  Future<int> firstMove(
    WidgetTester t,
    WorldMode mode,
    WorldLoopScreenState s,
  ) async {
    final board = s.board;
    var wanted = mode.steps(board).first(mode.start(board));
    var changes = 1;
    switch (mode.ink) {
      case WorldInk.line || WorldInk.regions:
        final edge = wanted.edges.bitLength - 1;
        final (a, b) = board.grid.ends(edge);
        wanted = WorldState(edges: 1 << edge);
        await drag(t, s, [a, b]);
      case WorldInk.knot:
        final knot = mode as KnotRule, at = firstChangedCell(s.play, wanted);
        if (wanted.cells[at] & 16 != 0) {
          await t.tapAt(centre(t, s, at));
          await t.pumpAndSettle();
          break;
        }
        final way = [
          0,
          1,
          4,
          5,
        ].firstWhere((w) => knotLinked(knot, board.grid, wanted.cells, at, w));
        final to = knotStep(knot, board.grid, at, way);
        wanted = mode.drag(board, mode.start(board), at, to, null)!.$1;
        await drag(t, s, [at, to]);
      case WorldInk.trail:
        await t.tapAt(centre(t, s, wanted.cells.last));
        await t.pumpAndSettle();
      case WorldInk.numbers when mode is LogicRule && !mode.typed:
        // Цифру области меняют нажатиями, клавиатуры нет.
        final at = firstChangedCell(s.play, wanted);
        changes = wanted.cells[at];
        for (var i = 0; i < changes; i++) {
          await t.tapAt(centre(t, s, at));
          await t.pumpAndSettle();
        }
      case WorldInk.numbers:
        final at = firstChangedCell(s.play, wanted);
        await t.tapAt(centre(t, s, at));
        await t.pumpAndSettle();
        if (mode is MixRule && wanted.cells[at] == mode.special(board, at)) {
          // Звезду и чёрную клетку ставит второе нажатие.
          await t.pump(const Duration(milliseconds: 400));
          await t.tapAt(centre(t, s, at));
          await t.pumpAndSettle();
          break;
        }
        for (final d in '${wanted.cells[at]}'.split('')) {
          await t.tap(find.byKey(ValueKey('world-digit-${d == '0' ? 10 : d}')));
          await t.pumpAndSettle();
        }
      case WorldInk.shade ||
          WorldInk.stones ||
          WorldInk.dashes ||
          WorldInk.slashes:
        final at = firstChangedCell(s.play, wanted);
        changes = wanted.cells[at];
        for (var i = 0; i < changes; i++) {
          await t.tapAt(centre(t, s, at));
          await t.pumpAndSettle();
        }
    }
    expect(
      s.play.same(wanted),
      isTrue,
      reason: 'первый ход через поле или клавиши',
    );
    return changes;
  }

  testWidgets('петля: жест рисует, повтор стирает, победа одна', (t) async {
    const mode = LoopRule.balanceLoop;
    final s = await open(t, mode);
    final b = s.board;
    final edges = [
      for (final bit in mode.drawing(b)) b.grid.ends(bit.bitLength - 1),
    ];
    final (a, z) = edges.first;
    await drag(t, s, [a, z]);
    expect(s.play.edges, mode.drawing(b).first);
    await drag(t, s, [a, z]);
    expect(s.play.edges, 0, reason: 'повторный проход стирает');

    // Чужая петля — квадрат в углу — замечена, но не засчитана.
    final g = b.grid;
    final free = [
      for (var c = 0; c < g.size; c++)
        if (c % g.w + 1 < g.w &&
            c ~/ g.w + 1 < g.h &&
            [
              c,
              c + 1,
              c + g.w,
              c + g.w + 1,
            ].every((x) => !b.blocked.contains(x)))
          c,
    ];
    expect(free, isNotEmpty);
    {
      final c = free.first;
      await drag(t, s, [c, c + 1, c + g.w + 1, c + g.w]);
      await drag(t, s, [c + g.w, c]);
      expect(s.won, isFalse);
      expect(find.text(L.t('spatialCutCheckFailed')), findsOneWidget);
      expect(unlocked(mode), isNull);
      for (var i = 0; i < 2; i++) {
        await t.tap(_service(Icons.undo));
        await t.pumpAndSettle();
      }
      expect(s.play.edges, 0);
      expect(find.text(L.t('spatialCutCheckFailed')), findsNothing);
    }
    for (final (from, to) in edges) {
      await drag(t, s, [from, to]);
    }
    expect(s.won, isTrue);
    expect(unlocked(mode), '2');
    await t.pumpAndSettle();
    expect(unlocked(mode), '2');
    expect(t.takeException(), isNull);
  });

  testWidgets('области: палец присоединяет клетки, нажатие отделяет', (
    t,
  ) async {
    const mode = RegionRule.sashigane;
    final s = await open(t, mode);
    final g = s.board.grid;
    final regions = regionList(g, s.board.solution);
    await drag(t, s, [0, 1]);
    expect(s.play.edges, isNot(0));
    await t.tapAt(centre(t, s, 1));
    await t.pumpAndSettle();
    expect(s.play.edges, 0);
    for (final r in regions) {
      final done = {cornerOf(g, r)!};
      while (done.length < r.length) {
        final next = r.firstWhere(
          (c) => !done.contains(c) && g.neighbours(c).any(done.contains),
        );
        await drag(t, s, [g.neighbours(next).firstWhere(done.contains), next]);
        done.add(next);
      }
    }
    expect(s.won, isTrue);
    expect(unlocked(mode), '2');
  });

  testWidgets('числа: общие клавиши, двузначные по цифрам, ошибка сразу', (
    t,
  ) async {
    const mode = CellRule.hidato;
    final s = await open(t, mode);
    final want = mode.answer(s.board).cells;
    Future<void> type(int cell, int n) async {
      await t.tapAt(centre(t, s, cell));
      await t.pumpAndSettle();
      for (final d in '$n'.split('')) {
        await t.tap(find.byKey(ValueKey('world-digit-${d == '0' ? 10 : d}')));
        await t.pumpAndSettle();
      }
    }

    final open_ = [
      for (var c = 0; c < want.length; c++)
        if (!mode.fixed(s.board, c)) c,
    ];
    // Повтор уже стоящего числа краснеет сразу и снимается стиранием.
    final repeat = mode.given(s.board).values.reduce((a, z) => a > z ? a : z);
    await type(open_.first, repeat);
    expect(find.text(L.t('spatialCutCheckFailed')), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('world-erase')));
    await t.pumpAndSettle();
    expect(find.text(L.t('spatialCutCheckFailed')), findsNothing);
    for (final c in open_) {
      expect(s.won, isFalse);
      await type(c, want[c]);
      expect(s.play.cells[c], want[c]);
    }
    expect(s.won, isTrue);
    expect(unlocked(mode), '2');
  });

  testWidgets('ряд знаков: рамка идёт за линией, расхождение видно', (t) async {
    const mode = LoopRule.sutunaLoop;
    final s = await open(t, mode);
    final order = mode.traces(s.board, mode.answer(s.board).edges).first.order;
    final sign = {
      for (final c in s.board.clues)
        if (c.kind == 'chr') c.at: c.text,
    };
    SignProgress now() => t.widget<SignOrder>(find.byType(SignOrder)).progress;
    expect(now().done, isEmpty);
    var met = 0;
    for (var i = 0; i + 1 < order.length; i++) {
      await drag(t, s, [order[i], order[i + 1]]);
      met = order.take(i + 2).where(sign.containsKey).length;
      expect(now().done, hasLength(met));
      expect(now().wrong, isNull);
    }
    expect(met, sign.length);
    await t.tap(_service(Icons.undo));
    await t.pumpAndSettle();
    expect(
      now().done,
      hasLength(order.take(order.length - 1).where(sign.containsKey).length),
    );

    // Два знака, которые в ряду не соседи, — ошибка видна в самом ряду.
    final row = s.board.words.join();
    final pairs = {
      for (var i = 0; i < row.length; i++) ...[
        row[i] + row[(i + 1) % row.length],
        row[(i + 1) % row.length] + row[i],
      ],
    };
    final g = s.board.grid;
    final bad = [
      for (final a in sign.keys)
        for (final z in g.neighbours(a))
          if (sign[z] != null && !pairs.contains(sign[a]! + sign[z]!))
            1 << g.between(a, z),
    ];
    for (final edges in bad) {
      expect(signProgress(s.board, edges, null).wrong, isNotNull);
    }
  });

  testWidgets('WW-268: начало в середине и обход в обратную сторону', (
    t,
  ) async {
    const mode = LoopRule.sutunaLoop;
    final s = await open(t, mode);
    final cells = mode.traces(s.board, mode.answer(s.board).edges).first.order;
    final signs = {
      for (final c in s.board.clues)
        if (c.kind == 'chr') c.at: c.text,
    };
    final middle = cells.length ~/ 2;
    final walk = [
      ...cells.take(middle + 1).toList().reversed,
      ...cells.skip(middle + 1).toList().reversed,
    ];
    final row = s.board.words.join();
    String? latest;
    for (var i = 0; i + 1 < walk.length; i++) {
      await drag(t, s, [walk[i], walk[i + 1]]);
      latest ??= signs[walk.first];
      latest = signs[walk[i + 1]] ?? latest;
      final progress = t.widget<SignOrder>(find.byType(SignOrder)).progress;
      expect(progress.wrong, isNull);
      if (latest == null) {
        expect(progress.tip, isNull);
      } else {
        expect(progress.tip, isNotNull);
        expect(row[progress.tip!], latest);
      }
    }
  });

  for (final mode in <WorldMode>[LoopRule.sutunaLoop, TrailRule.hexPath]) {
    for (final size in const [Size(312, 730), Size(402, 874)]) {
      testWidgets('${mode.ww} $size: образец не мельче 32, поле по центру', (
        t,
      ) async {
        for (var level = 1; level <= worldLevels(mode); level++) {
          await t.pumpWidget(const SizedBox.shrink());
          final s = await open(t, mode, size: size, level: level);
          final n = mode is TrailRule
              ? cycleSigns.length
              : s.board.words.join().length;
          Rect? before;
          for (var i = 0; i < n; i++) {
            final tile = find.byKey(ValueKey('world-sign-$i'));
            final icon = t.getRect(
              find.descendant(of: tile, matching: find.byType(Icon)),
            );
            expect(icon.shortestSide, greaterThan(31.99));
            expect(t.getRect(tile).width, greaterThan(31.99));
            if (before != null) expect(before.overlaps(icon), isFalse);
            before = icon;
          }
          final field = t.getRect(
            find.byKey(const ValueKey('world-loop-touch')),
          );
          final place = t.getRect(find.byType(CenteredGameField));
          expect(
            (field.center.dy - place.center.dy).abs(),
            lessThanOrEqualTo(40),
          );
          expect(
            place.bottom,
            greaterThanOrEqualTo(t.getRect(find.byType(SignOrder)).bottom),
          );
        }
      });
    }
  }

  for (final mode in const [KnotRule.ringFillomino, KnotRule.ringWinds]) {
    testWidgets('${mode.ww}: палец переходит склеенный край в обе стороны', (
      t,
    ) async {
      final s = await open(t, mode);
      final g = s.board.grid;
      final row =
          [
            for (var y = 0; y < g.h; y++)
              if (!s.board.clues.any((c) => c.at ~/ g.w == y)) y,
          ].firstOrNull ??
          0;
      final first = row * g.w, last = first + g.w - 1;
      final box = t.getRect(find.byKey(const ValueKey('world-loop-touch')));
      Future<void> out(int cell, double x) async {
        final touch = await t.startGesture(centre(t, s, cell));
        final to = Offset(x, centre(t, s, cell).dy);
        for (var k = 1; k <= 6; k++) {
          await touch.moveTo(Offset.lerp(centre(t, s, cell), to, k / 6)!);
          await t.pump(const Duration(milliseconds: 16));
        }
        await touch.up();
        await t.pumpAndSettle();
      }

      bool joined() => knotLinked(mode, g, s.play.cells, last, 0);
      expect(joined(), isFalse);
      await out(last, box.right - 3);
      expect(joined(), isTrue, reason: 'вправо за край');
      await t.tap(_service(Icons.undo));
      await t.pumpAndSettle();
      expect(joined(), isFalse, reason: 'отмена перехода');
      await out(first, box.left + 3);
      expect(joined(), isTrue, reason: 'влево за край');
    });
  }

  testWidgets('начатая партия ждёт возвращения', (t) async {
    const mode = LoopRule.simpleLoop;
    final s = await open(t, mode);
    final (a, z) = s.board.grid.ends(mode.drawing(s.board).first.bitLength - 1);
    await drag(t, s, [a, z]);
    final kept = s.play.edges;
    await t.pumpWidget(const SizedBox.shrink());
    await t.pumpWidget(MaterialApp(home: HybridApp.native[mode.route]!(state)));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('game-start')));
    await t.pumpAndSettle();
    expect(
      t.state<WorldLoopScreenState>(find.byType(WorldLoopScreen)).play.edges,
      kept,
    );
  });

  testWidgets('после возврата неверная доска сразу говорит, что не так', (
    t,
  ) async {
    for (final mode in <WorldMode>[LogicRule.tapa, SudokuRule.values.first]) {
      await t.pumpWidget(const SizedBox.shrink());
      final s = await open(t, mode);
      final wrong = worldWrong(mode, s.board)!;
      unawaited(s.place(wrong)); // Ответ ждёт кадров, а кадры — пробу.
      await t.pumpAndSettle();
      expect(find.text(L.t('spatialCutCheckFailed')), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpWidget(
        MaterialApp(home: HybridApp.native[mode.route]!(state)),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('game-start')));
      await t.pumpAndSettle();
      expect(
        find.text(L.t('spatialCutCheckFailed')),
        findsOneWidget,
        reason: mode.ww,
      );
    }
  });

  testWidgets('закраска: палец красит и стирает тем же движением', (t) async {
    const mode = CellRule.sashikabe;
    final s = await open(t, mode);
    final v = mode.answer(s.board).cells;
    for (var c = 0; c < v.length; c++) {
      if (v[c] == 0) continue;
      await t.tapAt(centre(t, s, c));
      await t.pumpAndSettle();
    }
    expect(s.won, isTrue);
    expect(unlocked(mode), '2');
  });

  // Каждый ответ набирается пальцем: нажатием, протяжкой или клавишами.
  for (final mode in LogicRule.values) {
    testWidgets('${mode.ww} ${mode.slug}: ответ ставится пальцем', (t) async {
      final s = await open(t, mode);
      final b = s.board, want = mode.answer(b).cells;
      final typed = mode.typed;
      for (var c = 0; c < want.length; c++) {
        if (mode.fixed(b, c) || want[c] == 0 || s.play.cells[c] == want[c]) {
          continue;
        }
        if (typed) {
          await t.tapAt(centre(t, s, c));
          await t.pump(const Duration(milliseconds: 400));
          if (want[c] == mode.black(b)) {
            await t.tapAt(centre(t, s, c));
          } else {
            await t.tap(find.byKey(ValueKey('world-digit-${want[c]}')));
          }
          await t.pump(const Duration(milliseconds: 400));
        } else {
          for (var k = 0; k < want[c]; k++) {
            await t.tapAt(centre(t, s, c));
            await t.pump(const Duration(milliseconds: 400));
          }
        }
        expect(s.play.cells[c], want[c], reason: '$c из $want');
      }
      await t.pumpAndSettle();
      expect(s.won, isTrue);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('судоку: карандаш, цифра, отмена и повтор сразу красный', (
    t,
  ) async {
    const mode = SudokuRule.entropic;
    final s = await open(t, mode);
    final b = s.board, n = b.grid.size, want = mode.answer(b).cells;
    final empty = [
      for (final c in mode.judge(b).inner)
        if (!mode.fixed(b, c)) c,
    ];
    final cell = empty.first;
    Future<void> key(int d) async {
      await t.tap(find.byKey(ValueKey('world-digit-$d')));
      await t.pumpAndSettle();
    }

    await t.tapAt(centre(t, s, cell));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('world-pencil')));
    await t.pumpAndSettle();
    await key(2);
    await key(7);
    expect(s.play.cells[cell], 0);
    expect(s.play.cells[n + cell], 1 << 2 | 1 << 7);
    await t.tap(find.byKey(const Key('world-pencil')));
    await t.pumpAndSettle();
    // Цифра, уже стоящая в той же строке, столбце или блоке.
    final taken = mode
        .judge(b)
        .peers[cell]
        .map((c) => s.play.cells[c])
        .firstWhere((v) => v != 0);
    await key(taken);
    expect(find.text(L.t('spatialCutCheckFailed')), findsOneWidget);
    await t.tap(_service(Icons.undo));
    await t.pumpAndSettle();
    expect(s.play.cells[cell], 0);
    expect(
      s.play.cells[n + cell],
      1 << 2 | 1 << 7,
      reason: 'пометки вернулись',
    );
    for (final c in empty) {
      await t.tapAt(centre(t, s, c));
      await t.pump(const Duration(milliseconds: 400));
      await key(want[c]);
    }
    expect(s.won, isTrue);
  });

  for (final mode in worldModes) {
    testWidgets('${mode.ww} ${mode.slug}: ход, отмена, сохранение и победа', (
      t,
    ) async {
      var s = await open(t, mode);
      final field = t.getRect(find.byKey(const ValueKey('world-loop-touch')));
      expect(field.left, greaterThanOrEqualTo(0));
      expect(field.right, lessThanOrEqualTo(312));
      // Клетка по стороне: у треугольников столбцов вдвое больше, чем сторон.
      expect(
        field.width / worldExtent(mode, s.board).$1,
        greaterThanOrEqualTo(28),
      );
      final initial = s.play;
      final changes = await firstMove(t, mode, s);
      for (var i = 0; i < changes; i++) {
        await t.tap(_service(Icons.undo));
        await t.pumpAndSettle();
      }
      expect(s.play.same(initial), isTrue, reason: 'отмена первого хода');
      await firstMove(t, mode, s);
      final saved = s.play;
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpWidget(
        MaterialApp(home: HybridApp.native[mode.route]!(state)),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('game-start')));
      await t.pumpAndSettle();
      s = t.state<WorldLoopScreenState>(find.byType(WorldLoopScreen));
      expect(s.play.same(saved), isTrue, reason: 'возврат к начатой партии');
      final wrong = worldWrong(mode, s.board);
      if (wrong != null) {
        unawaited(s.place(wrong)); // Ответ ждёт кадров, а кадры — пробу.
        await t.pumpAndSettle();
        expect(s.won, isFalse);
        expect(unlocked(mode), isNull);
        expect(find.text(L.t('spatialCutCheckFailed')), findsOneWidget);
      }
      for (var i = 0; !s.won && i < 80; i++) {
        await t.tap(_service(Icons.lightbulb_outline));
        await t.pump(const Duration(milliseconds: 20));
      }
      await t.pumpAndSettle();
      expect(s.won, isTrue);
      expect(unlocked(mode), '2');
      expect(t.takeException(), isNull);
      expect(
        find.textContaining('world'),
        findsNothing,
        reason: 'ключ вместо текста',
      );
    });
  }

  test('у дорожек и петель нет общего адреса', () {
    expect(
      PathRule.values.map((m) => m.route).toSet().length,
      PathRule.values.length,
    );
  });
}

int firstChangedCell(WorldState before, WorldState after) => List.generate(
  after.cells.length,
  (i) => i,
).firstWhere((i) => before.cells[i] != after.cells[i]);
