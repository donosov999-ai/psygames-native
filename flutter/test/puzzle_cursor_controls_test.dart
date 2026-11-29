import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/shell/aux_action.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 🔴 СТРЕЛКИ КУРСОРА И «ВЗЯТЬ» ДОХОДЯТ ДО ДВИЖКА — КАК В ВЕБЕ.
///
/// 📍 ЗАМЕР 01.10.2026: в `assets/puzzles/modes.json` признаки лежали (arrows — 16 режимов,
/// eightWays — «Инерция», pick — 12, pickSecond — 6), а нативный экран их не читал, и в
/// Dart не было привязки `psy_cursor`. Движок принимает и касания, и стрелки;
/// проба отдельно проверяет, что стрелки при включении доходят до движка.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final flutterDir = Directory.current.path;
  final libPath = '$flutterDir/build/tatham/${TathamEngine.libraryName}';

  setUpAll(() async {
    await L.load('ru');
    if (File(libPath).existsSync()) return;
    final res = Process.runSync('bash', ['tool/build_tatham.sh'], workingDirectory: flutterDir);
    if (!File(libPath).existsSync()) {
      fail('движок не собран: bash tool/build_tatham.sh\n${res.stdout}\n${res.stderr}');
    }
  });

  late SharedState state;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    state = await SharedState.open();
  });

  Future<void> boot(WidgetTester tester, String mode) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(
        // 🔴 ДОСКА — ПО ЗЕРНУ (21.10.2026). Без него экран берёт время, и раз из ~40 у «Инерции» все
        // диагонали со старта упираются в стену, а прямой ход ведёт на мину: партия кончена, панель
        // стрелок прячется (`won || lost`), и тычок в диагональ падает «0 widgets». Так 21.10 упал CI
        // PR #373 (правка не о «Инерции»). Скан 30 зёрен 20261001–20261030: диагональ ходит с первого
        // круга на всех. Зерно — то же, что у `puzzles_screen_test`.
        home: PuzzlesScreen(state: state, mode: mode, libraryPath: libPath, seed: 20261011),
      ));
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        if (find.byKey(const Key('board')).evaluate().isNotEmpty) break;
      }
    });
    await tester.pump();
  }

  String digest(WidgetTester tester) {
    final paint = tester.widget<CustomPaint>(
      find.descendant(of: find.byKey(const Key('board')), matching: find.byType(CustomPaint)).first,
    );
    return (paint.painter! as PuzzlePainter).frame.ops.map((o) => switch (o) {
          OpRect r => 'R${r.x},${r.y},${r.w},${r.h}:${r.colour}',
          OpCircle c => 'C${c.cx},${c.cy}:${c.fill}',
          OpPoly p => 'P${p.points.join(',')}:${p.fill}',
          OpText t when t.text.isNotEmpty => 'T${t.x},${t.y}:${t.text}',
          OpLine l => 'L${l.x1},${l.y1},${l.x2},${l.y2}:${l.colour}',
          _ => '',
        }).where((op) => op.isNotEmpty).join('|');
  }

  testWidgets('Twiddle: направления под доской и не в ряду служебных кнопок', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await boot(tester, 'Twiddle');
    final board = find.byKey(const Key('board'));
    final rotation = find.byKey(const Key('twiddle-rotation-choice'));
    expect(tester.getRect(rotation).top - tester.getRect(board).bottom, closeTo(6, .1));
    expect(find.byKey(const Key('puzzle-second-action')), findsNothing);
    expect(tester.widget<SegmentedButton<bool>>(rotation).selected, {false});
    await tester.tap(find.descendant(of: rotation, matching: find.byIcon(Icons.rotate_right)));
    await tester.pump();
    expect(tester.widget<SegmentedButton<bool>>(rotation).selected, {true});

    final before = digest(tester);
    final rect = tester.getRect(board);
    final paint = tester.widget<CustomPaint>(
      find.descendant(of: board, matching: find.byType(CustomPaint)).first,
    ).painter! as PuzzlePainter;
    final view = PuzzleViewport.fit(rect.size, paint.engineSize, paint.viewport);
    await tester.tapAt(rect.topLeft + view.origin +
        Offset(paint.engineSize.w * .375, paint.engineSize.h * .375) * view.scale);
    await tester.pump(const Duration(milliseconds: 250));
    expect(digest(tester), isNot(before), reason: 'ход дошёл до движка');
    expect(tester.takeException(), isNull);
  });

  Future<void> toggleCursor(WidgetTester tester, {required bool shown}) async {
    await tester.tap(find.byTooltip(L.t('teachPause')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pause-game-settings')));
    await tester.pumpAndSettle();
    final option = find.byKey(const Key('game-direction-controls'));
    expect(tester.widget<CheckboxListTile>(option).value, shown);
    await tester.ensureVisible(option);
    await tester.tap(option);
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(option).value, !shown);
    await tester.tap(find.byKey(const Key('pause-resume')));
    await tester.pumpAndSettle();
  }

  /// Нажимать стрелки по кругу, пока движок не запишет ХОД: у стены одна сторона может не сдвинуть.
  /// Ход — по позиции в истории движка, а не по кадру: кадр меняется и без ввода.
  Future<bool> anyArrowMoves(WidgetTester tester, List<String> keys) async {
    final e = PuzzlesScreen.debugEngine!;
    for (final k in keys) {
      final before = e.statePos;
      await tester.tap(find.byKey(Key(k)));
      await tester.pump();
      if (e.statePos > before) return true;
    }
    return false;
  }

  /// Диагональ «Инерции» на СЛУЧАЙНОМ поле: шар может стоять так, что все четыре диагонали
  /// упираются в стену, — тогда хода нет, хотя цифровой блок работает. 02.10.2026 так покраснела
  /// сборка TestFlight 2.56.5 на macOS (локально 5/5 зелёных). Проба про то, что диагональ доходит
  /// до движка, а не про то, какое поле выпало: сдвинуть шар прямым ходом и попробовать снова.
  Future<bool> anyDiagonalMoves(WidgetTester tester) async {
    const diagonals = ['cursor-up-left', 'cursor-up-right', 'cursor-down-left', 'cursor-down-right'];
    const straight = ['cursor-right', 'cursor-down', 'cursor-left', 'cursor-up'];
    for (var round = 0; round < 4; round++) {
      if (await anyArrowMoves(tester, diagonals)) return true;
      await anyArrowMoves(tester, [...straight.skip(round), ...straight.take(round)]);
    }
    return false;
  }

  testWidgets('«Куб»: скрытая по умолчанию крестовина включается и двигает куб', (tester) async {
    await boot(tester, 'Cube');
    expect(PuzzleModes.all['Cube']!.arrows, isTrue, reason: 'премиса: у «Куба» в вебе крестовина');
    expect(find.byKey(const Key('cursor-up')), findsNothing);
    final before = PuzzlesScreen.debugEngine!.statePos;
    await toggleCursor(tester, shown: false);
    expect(PuzzlesScreen.debugEngine!.statePos, before, reason: 'настройка не начинает новую партию');
    expect(find.byKey(const Key('cursor-up')), findsOneWidget);
    Offset center(String d) => tester.getCenter(find.byKey(Key('cursor-$d')));
    expect(center('up').dx, center('down').dx);
    expect(center('left').dy, center('right').dy);
    expect(center('down').dy, center('right').dy);
    expect(center('up').dy, lessThan(center('left').dy));
    expect(center('down').dy - center('up').dy, 46);
    expect(await anyArrowMoves(tester, ['cursor-right', 'cursor-down', 'cursor-left', 'cursor-up']), isTrue,
        reason: 'ни одна стрелка не сделала ход — psy_cursor до движка не доходит');
    final moved = PuzzlesScreen.debugEngine!.statePos;
    await toggleCursor(tester, shown: true);
    expect(find.byKey(const Key('cursor-up')), findsNothing);
    expect(PuzzlesScreen.debugEngine!.statePos, moved);
  });

  testWidgets('🔴 «Инерция»: восемь направлений, диагональ двигает шар', (tester) async {
    await boot(tester, 'Inertia');
    expect(find.byKey(const Key('cursor-up-left')), findsOneWidget, reason: 'у «Инерции» диагонали');
    Offset center(String d) => tester.getCenter(find.byKey(Key('cursor-$d')));
    expect(center('up-left').dy, center('up').dy);
    expect(center('down-left').dy, center('down').dy);
    expect(center('left').dy, center('down').dy);
    expect(center('down-left').dx, lessThan(center('left').dx));
    expect(center('down-right').dx, greaterThan(center('right').dx));
    expect(center('down').dy - center('up').dy, 46);
    expect(await anyDiagonalMoves(tester), isTrue,
        reason: 'ни одна диагональ не сделала ход — цифровой блок не доходит до движка');
  });

  testWidgets('🔴 «Сеть»: «Взять» под курсором поворачивает плитку — CURSOR_SELECT доходит', (tester) async {
    await state.set('psygames_direction_controls_puzzles_net', '1');
    await boot(tester, 'Net');
    expect(find.byKey(const Key('cursor-select')), findsOneWidget);
    // Курсор у автора появляется после первой стрелки; «Взять» крутит плитку под ним.
    await tester.tap(find.byKey(const Key('cursor-right')));
    await tester.pump();
    final before = digest(tester);
    await tester.tap(find.byKey(const Key('cursor-select')));
    await tester.pump();
    expect(digest(tester), isNot(before), reason: '«Взять» не изменило кадр — CURSOR_SELECT не дошёл');
  });

  testWidgets('«Раскраска карты»: есть и «Взять», и второй выбор с подписью режима', (tester) async {
    await state.set('psygames_direction_controls_puzzles_map', '1');
    await boot(tester, 'Map');
    expect(find.byKey(const Key('cursor-select')), findsOneWidget);
    expect(find.byKey(const Key('cursor-select-second')), findsOneWidget);
    expect(find.text(L.t(PuzzleModes.all['Map']!.secondKey!)), findsWidgets,
        reason: 'второй выбор подписан тем, что делает в этой игре (карандаш)');
  });

  testWidgets('«Прямоугольники»: стирание касанием работает с выключенной крестовиной', (tester) async {
    await boot(tester, 'Rectangles');
    expect(find.byKey(const Key('cursor-up')), findsNothing);
    final erase = find.byKey(const Key('puzzle-second-action'));
    expect(tester.widget<AuxAction>(erase).label, L.t('puzzleSecondErase'));
    final box = tester.getRect(find.byKey(const Key('board')));
    final e = PuzzlesScreen.debugEngine!;
    final start = e.statePos;
    final from = box.topLeft + Offset(box.width * .2, box.height * .2);
    final delta = Offset(box.width * .26, box.height * .26);
    final blank = digest(tester);
    await tester.dragFrom(from, delta);
    await tester.pump();
    final drawn = digest(tester);
    final afterMark = e.statePos;
    expect(afterMark, greaterThan(start));
    expect(drawn, isNot(blank));
    await tester.tap(erase);
    await tester.pump();
    expect(tester.widget<AuxAction>(erase).active, isTrue);
    // The engine erases edges inside the drag rectangle, not its perimeter.
    await tester.dragFrom(
      box.topLeft + Offset(box.width * .11, box.height * .11),
      Offset(box.width * .55, box.height * .55),
    );
    await tester.pump();
    expect(e.statePos, greaterThan(afterMark));
    expect(digest(tester), blank);
  });

  testWidgets('режим без стрелок и выбора — панели нет («Судоку» Solo)', (tester) async {
    await boot(tester, 'Solo');
    expect(find.byKey(const Key('cursor-up')), findsNothing);
    expect(find.byKey(const Key('cursor-select')), findsNothing);
  });
}
