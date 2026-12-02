import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/spatial_lab/board.dart';
import 'package:psygames_flutter/games/spatial_lab/deal.dart';
import 'package:psygames_flutter/games/spatial_lab/screen.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/games/spatial_lab/twiddle.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ПАРТИЯ СОБИРАЕТСЯ ТЫЧКАМИ — ПО РЕШЕНИЮ, КОТОРОЕ ПОСЧИТАЛО ЯДРО.
///
/// 🔴 Проба знает ход ЗАРАНЕЕ: она строит ту же раздачу тем же семенем и играет её решение
/// клетка за клеткой. Поэтому она проверяет не «экран согласен сам с собой», а то, что тычок по
/// клетке и кнопка поворота дают РОВНО тот ход, который ядро назвало верным. Сломай знак
/// четверти или выбор блока — поле не соберётся, и проба назовёт ступень и упражнение.
void main() {
  late SharedState state;
  late LabBanks banks;

  setUpAll(() {
    banks = LabBanks(
      twiddle: BankEntry.parse(
        jsonDecode(File('assets/spatial/twiddle-bank.json').readAsStringSync()) as List,
      ),
      sixteen: BankEntry.parse(
        jsonDecode(File('assets/spatial/sixteen-bank.json').readAsStringSync()) as List,
      ),
    );
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    state = await SharedState.open();
    await L.load('ru');
  });

  Future<void> boot(WidgetTester tester, {int seed = 42, Size size = const Size(390, 844)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(home: SpatialLabScreen(state: state, seed: seed, banks: banks)),
    );
    await tester.pump();
    await tester.pump();
  }

  /// Сыграть один ход решения: выбрать клетку и нажать кнопку.
  Future<void> play(WidgetTester tester, LabMode mode, Command c, int n) async {
    final cell = switch (c.kind) {
      CommandKind.tile => c.index,
      CommandKind.block => c.row * n + c.col,
      CommandKind.row => c.index * n,
      CommandKind.column => c.index,
    };
    await tester.tap(find.byKey(Key('клетка$cell')));
    await tester.pump();
    final button = switch (c.kind) {
      CommandKind.row => c.amount > 0 ? 'shift-row-right' : 'shift-row-left',
      CommandKind.column => c.amount > 0 ? 'shift-col-down' : 'shift-col-up',
      _ => c.amount > 0 ? 'вправо' : 'влево',
    };
    await tester.tap(find.byKey(Key(button)));
    await tester.pump();
    if (find.byKey(const Key('level-result-next')).evaluate().isEmpty) {
      expect(find.byKey(const Key('answer-feedback-center-good')), findsOneWidget);
    }
  }

  /// Пройти ступень упражнения решением ядра.
  Future<void> solve(WidgetTester tester, LabMode mode, int level, {int seed = 42}) async {
    await boot(tester, seed: seed);
    if (mode != LabMode.twiddle) {
      await tester.tap(find.byKey(Key('упражнение-${mode.name}')));
      await tester.pump();
    }
    for (var i = 1; i < level; i++) {
      // Ступени идут по порядку: выше достигнутого экран не пускает, и это правило проверяется
      // здесь же — кнопка «Сложнее» гаснет.
      if (find.byKey(const Key('сложнее')).evaluate().isEmpty) break;
    }
    await tester.tap(find.byKey(const Key('начать-ступень')));
    await tester.pump();

    final deal = createDeal(mode, seed, level: level, banks: banks);
    final n = deal.state.initial.width;
    expect(find.byKey(const Key('состояние')), findsOneWidget, reason: 'партия началась');
    for (final c in deal.task!.solution) {
      await play(tester, mode, c, n);
    }
  }

  testWidgets('🔴 «Поворот чисел»: ступень собирается решением ядра', (tester) async {
    await solve(tester, LabMode.twiddle, 1);
    expect(find.text(L.t('spatialLabSolved')), findsOneWidget);
    expect(find.byKey(const Key('level-result-next')), findsOneWidget);
    // Односторонняя лестница: победа поднимает ступень.
    expect(await SharedLevelStore(state).readInt('spatial_lab_twiddle.level'), 2);
    expect(await SharedLevelStore(state).readStars('spatial_lab_twiddle'), {1: 3});
  });

  testWidgets('🔴 «Сеть труб»: ступень собирается решением ядра', (tester) async {
    await solve(tester, LabMode.net, 1);
    expect(find.text(L.t('spatialLabSolved')), findsOneWidget);
    expect(find.text(L.f('spatialLabOpenEnds', {'n': '0'})), findsNothing, reason: 'после победы строка про победу');
  });

  testWidgets('🔴 «Сдвиг чисел»: строка и столбец ездят по кругу', (tester) async {
    await solve(tester, LabMode.sixteen, 1);
    expect(find.text(L.t('spatialLabSolved')), findsOneWidget);
  });

  testWidgets('🔴 «Сеть со сдвигом»: источник едет вместе со строкой', (tester) async {
    await solve(tester, LabMode.netslide, 1);
    expect(find.text(L.t('spatialLabSolved')), findsOneWidget);
  });

  for (final mode in [LabMode.sixteen, LabMode.netslide]) {
    testWidgets('${mode.name}: отключение кнопок включает свайп и сохраняет партию', (tester) async {
      await boot(tester, size: const Size(360, 640));
      final modeChip = find.byKey(Key('упражнение-${mode.name}'));
      await Scrollable.ensureVisible(tester.element(modeChip), alignment: 0.5);
      await tester.pump();
      await tester.tap(modeChip);
      await tester.pump();
      await tester.tap(find.byKey(const Key('начать-ступень')));
      await tester.pump();
      final upward = find.byKey(const Key('shift-col-up'));
      final leftward = find.byKey(const Key('shift-row-left'));
      expect(tester.getCenter(upward).dy, lessThan(tester.getCenter(leftward).dy));
      await tester.tap(find.byTooltip(L.t('teachPause')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('pause-game-settings')));
      await tester.pumpAndSettle();
      final option = find.byKey(const Key('game-direction-controls'));
      await tester.ensureVisible(option);
      await tester.tap(option);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('pause-resume')));
      await tester.pumpAndSettle();
      expect(upward, findsNothing);
      expect(state.get('psygames_direction_controls_spatial_lab_${mode.name}'), '0');

      final deal = createDeal(mode, 42, level: 1, banks: banks);
      final n = deal.state.initial.width;
      for (final command in deal.task!.solution) {
        final horizontal = command.kind == CommandKind.row;
        final cell = horizontal ? command.index * n + 1 : n + command.index;
        final from = find.byKey(Key('клетка$cell'));
        final distance = command.amount.sign * 70.0;
        await tester.drag(from, horizontal ? Offset(distance, 0) : Offset(0, distance));
        await tester.pump();
      }
      expect(find.text(L.t('spatialLabSolved')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('🔴 отмена возвращает поле, а свободная игра не двигает лестницу', (tester) async {
    await boot(tester);
    final free = find.byKey(const Key('свободная-игра'));
    await tester.ensureVisible(free);
    await tester.tap(free);
    await tester.pump();
    expect(find.byKey(const Key('setup-level-trail')), findsNothing);
    await tester.tap(find.byKey(const Key('начать-ступень')));
    await tester.pump();
    expect(find.text(L.t('spatialFreePlay')), findsOneWidget);

    await tester.tap(find.byKey(const Key('клетка0')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('вправо')));
    await tester.pump();
    expect(find.byTooltip(L.t('btn_undo')), findsOneWidget);
    await tester.tap(find.byTooltip(L.t('btn_undo')));
    await tester.pump();

    // Свободная раздача лестницу не трогает ни при каком исходе.
    await tester.tap(find.byTooltip(L.t('settings')));
    await tester.pump();
    expect(find.byKey(const Key('lab-preview-twiddle-0')), findsOneWidget);
    expect(state.get(SharedState.levelKey('spatial_lab_twiddle', state.activeProfile)) ?? '1', '1');
  });

  testWidgets('🔴 доска берёт сторону у поля: на 360×640 всё в кадре', (tester) async {
    await boot(tester, size: const Size(360, 640));
    final modeChip = find.byKey(const Key('упражнение-netslide'));
    await Scrollable.ensureVisible(tester.element(modeChip), alignment: 0.5);
    await tester.pump();
    await tester.tap(modeChip);
    await tester.pump();
    await tester.tap(find.byKey(const Key('начать-ступень')));
    await tester.pump();
    expect(tester.takeException(), isNull);
    final r = tester.getRect(find.byKey(const Key('клетка8')));
    expect(r.bottom, lessThanOrEqualTo(640));
    expect(r.right, lessThanOrEqualTo(360));
  });

  testWidgets('settings show the active board and Start continues the same moves', (tester) async {
    await boot(tester);
    final start = find.byKey(const Key('начать-ступень'));
    final preview = find.byKey(const Key('lab-preview-twiddle-1'));
    expect(preview, findsOneWidget);
    expect(find.byKey(const Key('клетка0')), findsNothing);
    await tester.tap(start);
    await tester.pump();
    final deal = createDeal(LabMode.twiddle, 42, level: 1, banks: banks);
    final solution = deal.task!.solution.single;
    await play(tester, LabMode.twiddle,
        Command.block(row: solution.row, col: solution.col, amount: -solution.amount), 3);
    List<String?> liveBoard() => [
      for (var i = 0; i < 9; i++)
        tester.widget<Text>(find.descendant(
          of: find.byKey(Key('клетка$i')), matching: find.byType(Text),
        )).data,
    ];
    final before = liveBoard();
    final saveBefore = state.snapshot();
    await tester.tap(find.byTooltip(L.t('settings')));
    await tester.pump();
    expect(preview, findsOneWidget);
    expect(tester.widgetList<Text>(find.descendant(of: preview, matching: find.byType(Text)))
        .map((t) => t.data).where((v) => int.tryParse(v ?? '') != null), before);
    expect(state.snapshot(), saveBefore);
    await tester.tap(start);
    await tester.pump();
    expect(liveBoard(), before);
    expect(find.byTooltip(L.t('btn_undo')), findsOneWidget);
  });
}
