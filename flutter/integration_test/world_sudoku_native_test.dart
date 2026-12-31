import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/world_loops/families.dart';
import 'package:psygames_flutter/games/world_loops/knot.dart';
import 'package:psygames_flutter/games/world_loops/knot_field.dart';
import 'package:psygames_flutter/games/world_loops/knot_rules.dart';
import 'package:psygames_flutter/games/world_loops/logic.dart';
import 'package:psygames_flutter/games/world_loops/mix.dart';
import 'package:psygames_flutter/games/world_loops/mode.dart';
import 'package:psygames_flutter/games/world_loops/screen.dart';
import 'package:psygames_flutter/games/world_loops/trails.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/aux_action.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/support/world_wrong.dart';

/// «Судоку и логика» и «Пространство» на настоящем устройстве: касание, отмена,
/// возврат к партии, ошибка, победа и экран итога у каждого режима.
///
/// `--dart-define=WORLD_LOOK=classic|aurora` — вид, `WORLD_SIZE=312x730` —
/// размер окна (по умолчанию весь экран), `WORLD_HUB=spatial|sudoku` — раздел.
const _look = String.fromEnvironment('WORLD_LOOK', defaultValue: 'aurora');
const _size = String.fromEnvironment('WORLD_SIZE');
const _hub = String.fromEnvironment('WORLD_HUB');

/// Кнопка служебного ряда: под «Авророй» вместо значка стоит картинка.
Finder _service(IconData icon) =>
    find.byWidgetPredicate((w) => w is AuxAction && w.icon == icon);

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  late SharedState state;

  Widget app(WorldMode mode) => MaterialApp(
    theme: appShellTheme(
      state,
      brightness: Brightness.light,
      templateOverride: parseUiTemplate('${_look}_v1'),
    ),
    home: AuroraGameScope(
      route: mode.route,
      child: HybridApp.native[mode.route]!(state),
    ),
  );

  Future<WorldLoopScreenState> open(
    WidgetTester t,
    WorldMode mode, {
    int level = 1,
  }) async {
    SharedPreferences.setMockInitialValues({
      if (level > 1) 'psygames_${mode.gameId}_level___shared__': '$level',
    });
    await L.load('ru');
    state = await SharedState.open();
    await t.pumpWidget(app(mode));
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

  for (final mode in <WorldMode>{
    if (_hub != 'spatial') ...{
      ...worldSudokuFamily,
      ...worldFieldFamily,
      ...worldShadeFamily,
      ...worldDigitFamily,
      ...worldRegionLogicFamily,
      ...worldLineLogicFamily,
      ...worldRectangleFamily,
    },
    if (_hub != 'sudoku') ...{
      ...worldLoopFamily,
      ...worldCutFamily,
      ...worldLineFamily,
      ...worldNumberFamily,
    },
  }) {
    testWidgets('${mode.ww} ${mode.slug}: ход, отмена, сохранение и победа', (
      t,
    ) async {
      if (_size.split('x') case [final wide, final tall]) {
        await binding.setSurfaceSize(
          Size(double.parse(wide), double.parse(tall)),
        );
        addTearDown(() => binding.setSurfaceSize(null));
      }
      var s = await open(t, mode);
      expect(
        Theme.of(t.element(find.byType(WorldLoopScreen)))
                .extension<UiTemplateTheme>()
                ?.template
                .id ??
            UiTemplate.classic.id,
        '${_look}_v1',
      );
      final field = t.getRect(find.byKey(const ValueKey('world-loop-touch')));
      expect(field.left, greaterThanOrEqualTo(0));
      final screen = t.getSize(find.byType(MaterialApp));
      if (_size.isNotEmpty) {
        expect('${screen.width.round()}x${screen.height.round()}', _size);
      }
      expect(field.right, lessThanOrEqualTo(screen.width));
      expect(field.bottom, lessThanOrEqualTo(screen.height));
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
      await t.pumpWidget(app(mode));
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
      // До ожидания: после победы игра сама уходит на следующий уровень.
      expect(s.won, isTrue);
      await t.pumpAndSettle();
      expect(unlocked(mode), '2');
      expect(t.takeException(), isNull);
      expect(
        find.textContaining('world'),
        findsNothing,
        reason: 'ключ вместо текста',
      );
    });
  }
}

int firstChangedCell(WorldState before, WorldState after) => List.generate(
  after.cells.length,
  (i) => i,
).firstWhere((i) => before.cells[i] != after.cells[i]);
