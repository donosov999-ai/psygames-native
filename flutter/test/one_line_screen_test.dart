import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:psygames_flutter/games/one_line/board.dart';
import 'package:psygames_flutter/games/one_line/model.dart';
import 'package:psygames_flutter/games/one_line/screen.dart';

/// Пробы второго экрана пилота.
///
/// Первая — та же, что у «Соедини точки»: экран обязан дойти до доски, а не
/// вечно крутить загрузку (ассет объявлен, данные читаются, разбор не падает).
///
/// Вторая — уровень действительно проходится ПАЛЬЦЕМ по доске, а не только по
/// правилам. Правила сверены отдельно (`one_line_test.dart`), но зелёные правила
/// при неработающей доске уже давали «правила ок, продукт не работает».
Future<void> _boot(WidgetTester tester, SharedState state) async {
  await tester.runAsync(() async {
    await tester.pumpWidget(MaterialApp(home: OneLineScreen(state: state)));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      if (find.byType(OneLineBoard).evaluate().isNotEmpty) break;
    }
  });
  await tester.pump();
}

void main() {
  late SharedState state;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    state = await SharedState.open();
    await L.load('ru');
  });

  testWidgets('экран доходит до доски, а не висит на загрузке', (tester) async {
    await _boot(tester, state);
    expect(find.byKey(const Key('one-line-preview-1')), findsOneWidget);
    expect(find.byKey(const Key('setup-level-trail')), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(OneLineBoard), findsOneWidget);
    expect(find.text(L.t('oneLine')), findsOneWidget);
    expect(L.t('oneLine'), 'Одна линия', reason: 'название из словаря, а не голый ключ');
  });

  testWidgets('иллюстрированные фигуры с кривыми проходятся одним жестом', (tester) async {
    late OneLineLevelSet set;
    await tester.runAsync(() async {
      final raw = await rootBundle.loadString('assets/levels/one_line.json');
      set = OneLineLevelSet.fromJsonString(raw);
    });
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(312, 640);
    addTearDown(tester.view.reset);

    for (final number in [1, 2, 5, for (var i = 31; i <= 130; i++) i]) {
      final level = set.byLevel(number);
      final game = OneLineGame(level);
      const fieldHeight = 320.0;
      await tester.pumpWidget(MaterialApp(
        home: Center(
          child: OneLineBoard(
            key: ValueKey(number),
            level: level,
            game: game,
            fieldHeight: fieldHeight,
            onChanged: () {},
          ),
        ),
      ));
      final rect = tester.getRect(find.byType(OneLineBoard));
      final area = OneLineBoard.playArea(rect.size).shift(rect.topLeft);
      expect(area.height, greaterThan(area.width));
      final width = area.width, height = area.height;
      final origin = area.topLeft;
      Offset position(double x, double y) => origin + Offset(x * width, y * height);
      final points = level.solutionVertexIds.map((id) {
        final vertex = level.vertexById(id);
        return position(vertex.x, vertex.y);
      }).toList();
      final finger = await tester.startGesture(points.first);
      for (var i = 1; i < points.length; i++) {
        final control = level.edgeById(level.solutionEdgeIds[i - 1]).control;
        for (var step = 1; step <= 24; step++) {
          final t = step / 24;
          final start = points[i - 1];
          final end = points[i];
          final Offset point;
          if (control == null) {
            point = Offset.lerp(start, end, t)!;
          } else {
            final bend = position(control.x, control.y);
            point = Offset.lerp(
              Offset.lerp(start, bend, t),
              Offset.lerp(bend, end, t),
              t,
            )!;
          }
          await finger.moveTo(point);
          await tester.pump();
        }
      }
      await finger.up();
      expect(game.isWon, isTrue, reason: 'уровень $number, маршрут ${game.trail}');
    }
  });

  testWidgets('unfinished strokes survive reopening under a different profile', (tester) async {
    GamePreset.clear();
    addTearDown(GamePreset.clear);
    await _boot(tester, state);
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pump();
    final board = find.byType(OneLineBoard);
    final level = tester.widget<OneLineBoard>(board).level;
    final rect = tester.getRect(board);
    final area = OneLineBoard.playArea(rect.size).shift(rect.topLeft);
    for (final id in level.solutionVertexIds.take(2)) {
      final vertex = level.vertexById(id);
      await tester.tapAt(area.topLeft + Offset(vertex.x * area.width, vertex.y * area.height));
      await tester.pumpAndSettle();
    }
    expect(find.text('1/${level.totalPasses}'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await state.set('psygames_active_profile', 'kids');
    await _boot(tester, state);
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pumpAndSettle();
    expect(find.text('1/${level.totalPasses}'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.undo));
    await tester.pump();
    expect(find.text('0/${level.totalPasses}'), findsOneWidget);
  });

  testWidgets('первый уровень проходится пальцем по доске', (tester) async {
    late OneLineLevel level;
    await tester.runAsync(() async {
      final raw = await rootBundle.loadString('assets/levels/one_line.json');
      level = OneLineLevelSet.fromJsonString(raw).byLevel(1);
    });
    await _boot(tester, state);
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pump();

    // Coordinates in the data are relative to the centered portrait stencil.
    final rect = tester.getRect(find.byType(OneLineBoard));
    final area = OneLineBoard.playArea(rect.size).shift(rect.topLeft);
    final width = area.width, height = area.height;
    final origin = area.topLeft;
    Offset at(String id) {
      final v = level.vertexById(id);
      return origin + Offset(v.x * width, v.y * height);
    }

    expect(level.solutionVertexIds, isNotEmpty);
    for (final id in level.solutionVertexIds.take(2)) {
      await tester.tapAt(at(id));
      await tester.pump();
    }
    expect(find.text('1/${level.totalPasses}'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.undo));
    await tester.pump();
    expect(find.text('0/${level.totalPasses}'), findsOneWidget);

    for (final id in level.solutionVertexIds) {
      await tester.tapAt(at(id));
      await tester.pump();
    }

    expect(find.textContaining(L.t('nextLabel')), findsOneWidget,
        reason: 'маршрут пройден по доске — экран обязан предложить следующий уровень');
    expect(find.text('${level.totalPasses}/${level.totalPasses}'), findsOneWidget);
    expect(state.get('psygames_one_line_level___shared__'), '2');
    expect(state.get('psygames_one_line_stars___shared__'), '{"1":3}');
  });
}
