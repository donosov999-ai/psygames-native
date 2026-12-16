import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/fractal/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail_checkpoint.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ПАРТИЯ ВО ФРАКТАЛ ИГРАЕТСЯ НАЖАТИЯМИ.
///
/// Правила сверены отдельно лентой живого TS (`fractal_rules_test.dart`). Здесь —
/// ПРОДУКТ: карта с корнем и девятью плитками, вход в дочернюю, ПОДЪЁМ ОБРАТНО
/// (отзыв af047c78), кормление корня снизу и возврат на карту в момент открытия.
void main() {
  // Пробы ищут русские подписи — словарь грузится явно (без него L.t вернёт ключ).
  setUpAll(() async => L.load('ru'));
  late SharedState state;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      // Шестая ступень — первая с порталом.
      'psygames_sudoku_fractal_level_nzt48': '6',
    });
    state = await SharedState.open();
  });

  Future<void> boot(WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(home: FractalScreen(state: state)));
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        await Future<void>.delayed(const Duration(milliseconds: 50));
        if (find.byKey(const Key('tile0')).evaluate().isNotEmpty ||
            find.byKey(const Key('cell_0_0')).evaluate().isNotEmpty) {
          break;
        }
      }
    });
    await tester.pump();
  }

  int digitAt(WidgetTester tester, String prefix, int r, int c) {
    final cell = find.byKey(Key('$prefix${r}_$c'));
    if (cell.evaluate().isEmpty) return -1;
    final text = find.descendant(of: cell, matching: find.byType(Text));
    if (text.evaluate().isEmpty) return 0;
    final s = tester.widget<Text>(text.first).data ?? '';
    return s.isEmpty ? 0 : int.parse(s);
  }

  Future<void> tap(WidgetTester tester, Finder f) async {
    await tester.tap(f, warnIfMissed: false);
    await tester.pump();
  }

  testWidgets('🔴 карта: корень крупно и девять плиток дочерних', (tester) async {
    await boot(tester);
    expect(find.text(L.t('fractalTitle')), findsOneWidget);
    expect(find.byKey(const Key('root_0_0')), findsOneWidget);
    expect(find.byKey(const Key('root_8_8')), findsOneWidget);
    for (var i = 0; i < 9; i++) {
      expect(find.byKey(Key('tile$i')), findsOneWidget, reason: 'tile $i');
    }
    expect(find.text('0/9'), findsOneWidget, reason: 'открытых сеток на старте нет');
  });

  testWidgets('Fractal trail restores the open child and both kinds of Undo', (tester) async {
    const task = '["/games/sudoku-fractal","regular",6]';
    const other = 'psygames_resume_sudoku_fractal_nzt48';
    await state.set(other, '{"kept":"personal"}');
    GamePreset.set({'ladderGame': 'sudoku', 'ladderRun': 'fractal', 'lvl': '6', 'trailTask': task});
    addTearDown(GamePreset.clear);
    await boot(tester);
    await tap(tester, find.byKey(const Key('tile0')));
    final blanks = [
      for (var r = 0; r < 9; r++)
        for (var c = 0; c < 9; c++)
          if (digitAt(tester, 'cell_', r, c) == 0) (r, c),
    ];
    final (r, c) = blanks.first;
    final (nr, nc) = blanks[1];
    await tap(tester, find.byKey(Key('cell_${r}_$c')));
    await tap(tester, find.byKey(const Key('digit5')));
    expect(digitAt(tester, 'cell_', r, c), 5);
    await tap(tester, find.byKey(Key('cell_${nr}_$nc')));
    await tap(tester, find.byKey(const Key('pencil')));
    await tap(tester, find.byKey(const Key('digit7')));
    final trail = TrailCheckpoint.current(state, host: 'sudoku')!;
    final timeline = trail.read()!['timeline'] as List;
    expect(timeline.first, 'digit');
    expect((timeline.last as List).first, 'mark');
    await tester.pumpWidget(const SizedBox.shrink());
    await boot(tester);
    expect(digitAt(tester, 'cell_', r, c), 5);
    await tap(tester, find.byTooltip('Отменить'));
    expect(trail.read()!['timeline'], ['digit']);
    expect(digitAt(tester, 'cell_', r, c), 5);
    await tap(tester, find.byTooltip('Отменить'));
    expect(digitAt(tester, 'cell_', r, c), 0);
    expect(state.get(other), '{"kept":"personal"}');
  });

  /// 🔴 ОТЗЫВ af047c78 «Как выйти на уровень обратно»: дверь наверх объявлена явно и
  /// стоит ТОЛЬКО там, где подниматься есть куда.
  testWidgets('🔴 подъём на карту: внутри сетки есть, на карте нет', (tester) async {
    await boot(tester);
    expect(find.byTooltip('На карту'), findsNothing, reason: 'на карте подниматься некуда');

    await tap(tester, find.byKey(const Key('tile2')));
    expect(find.byKey(const Key('cell_0_0')), findsOneWidget, reason: 'открылась дочерняя');
    expect(find.byKey(const Key('root_0_0')), findsNothing, reason: 'root_ уступил место');
    expect(find.byTooltip('На карту'), findsOneWidget, reason: 'дверь наверх на виду');

    await tap(tester, find.byTooltip('На карту'));
    expect(find.byKey(const Key('root_0_0')), findsOneWidget, reason: 'вернулись на карту');
    expect(find.byTooltip('На карту'), findsNothing);
  });

  testWidgets('🔴 цифра встаёт в дочернюю, отмена её снимает', (tester) async {
    await boot(tester);
    await tap(tester, find.byKey(const Key('tile0')));

    // Первая пустая клетка дочерней.
    late int er, ec;
    outer:
    for (var r = 0; r < 9; r++) {
      for (var c = 0; c < 9; c++) {
        if (digitAt(tester, 'cell_', r, c) == 0) { er = r; ec = c; break outer; }
      }
    }
    await tap(tester, find.byKey(Key('cell_${er}_$ec')));
    await tap(tester, find.byKey(const Key('digit5')));
    expect(digitAt(tester, 'cell_', er, ec), 5);

    await tap(tester, find.byTooltip('Отменить'));
    expect(digitAt(tester, 'cell_', er, ec), 0, reason: 'отмена вернула клетку');
  });

  /// 🔴 ГЛАВНОЕ ПРАВИЛО ИГРЫ ЖИВЬЁМ: дочерняя, добранная до порога, открывается,
  /// отдаёт цифру наверх и САМА возвращает на карту.
  testWidgets('🔴 порог взят: цифра уходит в корень, экран возвращается на карту', (tester) async {
    await boot(tester);

    // Клетка корня, которую кормит дочерняя 0, — середина её блока: (1,1).
    expect(digitAt(tester, 'root_', 1, 1), 0, reason: 'кормящая клетка пуста на старте');
    // Руками её не заполнить: тычок ведёт В ЕЁ СЕТКУ (вход, как у веба), цифра в корень не встаёт.
    await tap(tester, find.byKey(const Key('root_1_1')));
    await tap(tester, find.byKey(const Key('digit7')));
    expect(find.byKey(const Key('root_0_0')), findsNothing, reason: 'тычок по кормящей клетке открыл сетку');
    await tap(tester, find.byTooltip('На карту'));
    expect(digitAt(tester, 'root_', 1, 1), 0, reason: 'кормящую клетку руками не заполняют');

    // Играем дочернюю 0 по решению, пока экран сам не вернётся на карту.
    await tap(tester, find.byKey(const Key('tile0')));
    var guard = 0;
    while (find.byKey(const Key('cell_0_0')).evaluate().isNotEmpty && guard++ < 90) {
      // Нужна цифра из решения: берём её из подписи плитки — нет, из состояния нельзя.
      // Поэтому идём иначе: перебираем цифры 1..9 в первой пустой клетке и оставляем ту,
      // после которой счётчик прогресса вырос. Это то же, что делает человек.
      late int r, c;
      var found = false;
      for (var rr = 0; rr < 9 && !found; rr++) {
        for (var cc = 0; cc < 9 && !found; cc++) {
          if (digitAt(tester, 'cell_', rr, cc) == 0) { r = rr; c = cc; found = true; }
        }
      }
      if (!found) break;
      await tap(tester, find.byKey(Key('cell_${r}_$c')));
      final before = _progress(tester);
      for (var v = 1; v <= 9; v++) {
        await tap(tester, find.byKey(Key('digit$v')));
        if (find.byKey(const Key('cell_0_0')).evaluate().isEmpty) break;   // вернулись на карту
        if (_progress(tester) > before) break;                              // цифра верная
      }
    }

    expect(find.byKey(const Key('root_0_0')), findsOneWidget, reason: 'экран сам вернулся на карту');
    expect(digitAt(tester, 'root_', 1, 1), greaterThan(0),
        reason: 'digit пришла снизу в кормящую клетку');
    expect(find.text('1/9'), findsOneWidget, reason: 'одна сетка открыта');
  });

  testWidgets('🔴 тесный экран: карта помещается без прокрутки', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await boot(tester);
    // Переполнение каркаса Flutter отдаёт исключением — его ловит сам прогон.
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('tile8')), findsOneWidget, reason: 'плитки на месте');
    final rect = tester.getRect(find.byKey(const Key('tile8')));
    expect(rect.bottom, lessThanOrEqualTo(640.0), reason: 'плитки не уехали за низ: $rect');
  });
}

/// Прогресс открытой сетки — число из крышки показателей, вида «12/23».
int _progress(WidgetTester tester) {
  final texts = tester.widgetList<Text>(find.byType(Text));
  for (final t in texts) {
    final s = t.data ?? '';
    final m = RegExp(r'^(\d+)/(\d+)$').firstMatch(s);
    if (m != null && int.parse(m.group(2)!) > 9) return int.parse(m.group(1)!);
  }
  return -1;
}
