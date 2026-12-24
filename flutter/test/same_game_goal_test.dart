import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/games/puzzles/same_game_goal.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// «СНОС ГРУПП» ПРОХОДИТСЯ ПО ЦЕЛИ «ОСТАЛОСЬ НЕ БОЛЬШЕ N» (24.12.2026, решение Дениса).
/// Играет настоящий движок на настоящем экране: касания, итог, звёзды, уровень.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final lib = '${Directory.current.path}/build/tatham/${TathamEngine.libraryName}';

  setUpAll(() async {
    await L.load('ru');
    await PuzzleModes.load();
    if (!File(lib).existsSync()) Process.runSync('bash', ['tool/build_tatham.sh']);
  });

  test('30 ступеней: у каждой своя цель, поле не шире телефона', () {
    final steps = PuzzleModes.all['Same Game']!.steps;
    expect(steps, hasLength(30));
    expect([for (final s in steps.take(5)) s.params],
        ['5x5c3s2', '5x10c3s2', '10x15c3s2', '10x15c4s2', '15x20c4s2'],
        reason: 'поля первых пяти уровней прежние: номер у игроков сохраняется');
    expect({for (final s in steps) '${s.params}/${s.goal}'}, hasLength(30));
    final last = <String, int>{};
    for (final s in steps) {
      final size = s.params.split('c').first.split('x').map(int.parse).toList();
      expect(size[0], lessThanOrEqualTo(16));
      expect(s.goal, inInclusiveRange(1, size[0] * size[1] ~/ 4), reason: s.params);
      expect(s.goal, lessThan(last[s.params] ?? 999), reason: 'то же поле возвращается только с целью строже');
      last[s.params] = s.goal!;
    }
  });

  test('звёзды: меньше остаток — больше звёзд', () {
    expect([for (final left in [0, 5, 6, 10, 11, 15]) sameGameStars(left, 15)], [3, 3, 2, 2, 1, 1]);
    expect(sameGameStars(0, 1), 3);
  });

  late SharedState state;
  late List<Map<String, dynamic>> reports;

  Future<void> boot(WidgetTester t, int level, int seed) async {
    reports = [];
    SessionReport.sink = (body) async => reports.add(jsonDecode(body) as Map<String, dynamic>);
    addTearDown(() => SessionReport.sink = null);
    SharedPreferences.setMockInitialValues({'psygames_puzzles_same_game_level___shared__': '$level'});
    state = await SharedState.open();
    await t.runAsync(() async {
      await t.pumpWidget(MaterialApp(
          home: PuzzlesScreen(state: state, mode: 'Same Game', libraryPath: lib, seed: seed)));
      for (var i = 0; i < 60 && find.byKey(const Key('board')).evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 50));
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await t.pump();
  }

  /// Снимать первую группу снизу (плитки лежат там), пока есть ходы. Возвращает остаток.
  Future<int> playOut(WidgetTester t, int w, int h) async {
    final engine = PuzzlesScreen.debugEngine!;
    var moved = true;
    // После конца партии касаться нельзя: на месте поля уже кнопка «Дальше».
    while (moved && engine.status == 0 && !engine.statusText.contains('Cannot move!')) {
      moved = false;
      for (var cell = w * h - 1; cell >= 0 && !moved; cell--) {
        final box = t.getRect(find.byKey(const Key('board')));
        final at = Offset(box.left + (cell % w + .5) * box.width / w, box.top + (cell ~/ w + .5) * box.height / h);
        final before = engine.statePos;
        await t.tapAt(at);
        await t.pump();
        if (RegExp(r'Selected').hasMatch(engine.statusText)) {
          await t.tapAt(at);
          await t.pump();
        }
        moved = engine.statePos > before;
      }
    }
    return sameGameLeft(engine.saveGame())!;
  }

  testWidgets('🔴 цель взята, поле не пустое — уровень пройден', (t) async {
    await boot(t, 1, 1);
    expect(find.textContaining(L.f('puzzleSameGameLeft', {'left': '25', 'goal': '6'})), findsOneWidget);
    final left = await playOut(t, 5, 5);
    expect(PuzzlesScreen.debugEngine!.status, 0, reason: 'движок сам победы не объявил: поле не пустое');
    expect(left, inInclusiveRange(1, 6));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('puzzle-loss')), findsNothing);
    expect(state.get('psygames_puzzles_same_game_level___shared__'), '2');
    expect(reports, hasLength(1));
    final stars = jsonDecode(state.get('psygames_puzzles_same_game_stars___shared__')!) as Map;
    expect(stars['1'], sameGameStars(left, 6));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('🔴 осталось больше цели — не пройдено, и сказано, сколько не хватило', (t) async {
    await boot(t, 30, 3);
    final left = await playOut(t, 15, 20);
    expect(left, greaterThan(15));
    await t.pumpAndSettle();
    expect(find.text(L.f('puzzleSameGameStuck', {'left': '$left', 'goal': '15'})), findsOneWidget);
    expect(state.get('psygames_puzzles_same_game_level___shared__'), '30');
    // Отмена возвращает к игре и счёт плиток.
    PuzzlesScreen.debugEngine!.undo();
    expect(sameGameLeft(PuzzlesScreen.debugEngine!.saveGame()), greaterThan(left));
    await t.pumpWidget(const SizedBox());
  });
}
