import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/falling_blocks/model.dart';
import 'package:psygames_flutter/games/falling_blocks/screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => L.load('ru'));

  test('number cubes merge vertically and chain into a side neighbor', () {
    const mode = FallingMode.numbers;
    final empty = FallingBoard(mode, 50);
    final value = empty.piece.value;
    final bottom = (mode.height - 1) * mode.width;
    final cells = empty.cells.toList()
      ..[bottom + 1] = value
      ..[bottom + 2] = value * 2
      ..[bottom + 3] = 2;
    final board = FallingBoard(mode, empty.seed, cells: cells);
    final turn = board.drop(1)!;
    expect(turn.landing, mode.height - 2);
    expect(turn.bonus, value * 6);
    expect(turn.next.cells[bottom + 1], 0);
    expect(turn.next.cells[bottom + 2], value * 4);
    expect(turn.next.cells[bottom + 3], 2);
    expect(board.drop(0)!.bonus, value * 6);
    expect(board.drop(5)!.bonus, 0);
    expect(board.cells[bottom + 1], value);
  });

  test('sand falls, and clears only a same-color path between both walls', () {
    const mode = FallingMode.sand;
    final empty = FallingBoard(mode, 50);
    final bottom = (mode.height - 1) * mode.width;
    final value = empty.piece.value;

    FallingTurn dropAcross(int rightColor) {
      final cells = empty.cells.toList();
      for (var x = 0; x < mode.width; x++) {
        if (x < 9 || x >= 12) cells[bottom + x] = x < 9 ? value : rightColor;
      }
      return FallingBoard(mode, empty.seed, cells: cells).drop(3)!;
    }

    final match = dropAcross(value);
    expect(match.bonus, greaterThanOrEqualTo(mode.width * 3));
    expect(match.next.cells.sublist(bottom).contains(value), isFalse);
    expect(match.settling, isNotEmpty);
    final clear = match.sandClears.single;
    expect(clear.grains, containsAll([bottom, bottom + mode.width - 1]));
    for (final grain in clear.grains) {
      expect(match.settling[clear.frame - 1][grain], value);
      expect(match.settling[clear.frame][grain], 0);
    }
    final mismatch = dropAcross(value % 4 + 1);
    expect(mismatch.sandClears, isEmpty);
    expect(mismatch.bonus, 0);
    expect(
      mismatch.next.cells.where((cell) => cell != 0).length,
      mode.width - 3 + empty.piece.cells.length,
    );
  });

  test('full columns reject a drop without consuming the next cube', () {
    const mode = FallingMode.numbers;
    final cells = List.filled(mode.width * mode.height, 2);
    final board = FallingBoard(mode, 42, cells: cells);
    expect(board.over, isTrue);
    expect(board.drop(2), isNull);
    final restored = FallingBoard.restore(mode, board.toJson())!;
    expect(restored.piece.value, board.piece.value);
    expect(restored.upcoming.value, board.upcoming.value);
    expect(restored.seed, board.seed);
    expect(FallingBoard.restore(FallingMode.sand, board.toJson()), isNull);
  });

  testWidgets('both native routes play and resume separate drafts', (t) async {
    t.view.physicalSize = const Size(320, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();

    for (final mode in [FallingMode.numbers, FallingMode.sand]) {
      await SharedLevelStore(state).writeInt('${mode.id}.level', 3);
      expect(HybridApp.routeOf(mode.route), mode.route);
      await t.pumpWidget(
        MaterialApp(
          key: ValueKey(mode),
          home: HybridApp.native[mode.route]!(state),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('fall-lane-0')));
      await t.pump();
      await t.tap(find.byKey(const Key('fall-drop')));
      await t.pumpAndSettle();
      final draft = ResumeStore(state, mode.id, 1);
      expect(
        FallingBoard.restore(mode, draft.peek())!.cells.any((c) => c != 0),
        isTrue,
      );
      expect(t.takeException(), isNull);
    }
    for (final mode in [FallingMode.numbers, FallingMode.sand]) {
      final saved = FallingBoard.restore(
        mode,
        ResumeStore(state, mode.id, 1).peek(),
      )!;
      await t.pumpWidget(
        MaterialApp(
          key: ValueKey('restored-${mode.name}'),
          home: HybridApp.native[mode.route]!(state),
        ),
      );
      await t.pumpAndSettle();
      expect(
        t.widget<FallingField>(find.byType(FallingField)).board.cells,
        saved.cells,
      );
    }
  });
}
