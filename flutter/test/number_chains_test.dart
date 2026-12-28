import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/number_chains/model.dart';
import 'package:psygames_flutter/games/number_chains/screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder key(String name) => find.byKey(ValueKey(name));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => L.load('ru'));
  const mode = ChainDifficulty.medium;

  test('starts on an equal pair, allows diagonal doubling, rejects skips and repeats', () {
    final sample = numberChainsSample(mode);
    expect(sample.canAppend([1], 7), isFalse);
    expect(sample.canAppend([0, 1], 7), isTrue);
    expect(sample.play([0, 1, 7])!.score, 16);
    expect(sample.play([0, 1, 0]), isNull);
    expect(sample.play([0, 7]), isNull);
    final tiles = sample.tiles.toList()..[7] = 16;
    expect(ChainBoard(mode, tiles, 42).play([0, 1, 7]), isNull);
    tiles[7] = 2;
    expect(ChainBoard(mode, tiles, 42).play([0, 1, 7]), isNull);
  });

  test(
    'three 128s make 512, refill is deterministic, columns retain order',
    () {
      final tiles = List.filled(mode.size, 2)
        ..[0] = 16
        ..[6] = 128
        ..[7] = 128
        ..[12] = 128;
      final board = ChainBoard(mode, tiles, 42);
      final next = board.play([6, 7, 12])!;
      expect(next.score, 512);
      expect(next.tiles[12], 512);
      expect(next.tiles[6], 2);
      expect(next.tiles.every((tile) => tile >= 2), isTrue);
      expect(board.tiles[6], 128);
      final restored = ChainBoard.restore(mode, board.toJson())!;
      expect(restored.play([6, 7, 12])!.tiles, next.tiles);
      expect(ChainBoard.restore(ChainDifficulty.easy, board.toJson()), isNull);
    },
  );

  test('a full field with no equal neighbors is over; the goal ends play', () {
    final tiles = List.generate(
      mode.size,
      (i) => 2 << (((i ~/ mode.columns) % 2) * 2 + (i % mode.columns) % 2),
    );
    expect(ChainBoard(mode, tiles, 1).hasMoves, isFalse);
    tiles[0] = ChainBoard.goal ~/ 2;
    tiles[1] = ChainBoard.goal ~/ 2;
    final won = ChainBoard(mode, tiles, 1).play([0, 1])!;
    expect(won.won, isTrue);
    expect(won.play([0, 1]), isNull);
  });

  testWidgets('diagonal drag previews and commits; undo survives reopen', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 720);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    final store = ResumeStore(state, mode.gameId, 1);
    final initial = numberChainsSample(mode);
    await SharedLevelStore(state).writeInt('${mode.gameId}.level', 3);
    await store.save({'board': initial.toJson(), 'level': 3});
    Future<void> launch(String id) async {
      await t.pumpWidget(
        MaterialApp(
          key: ValueKey(id),
          home: HybridApp.native[mode.route]!(state),
        ),
      );
      await t.pumpAndSettle();
    }

    for (final difficulty in ChainDifficulty.values) {
      expect(HybridApp.routeOf(difficulty.route), difficulty.route);
    }
    await launch('first');
    final drag = await t.startGesture(t.getCenter(key('chains-tile-0')));
    await drag.moveTo(t.getCenter(key('chains-tile-1')));
    await t.pump();
    await drag.moveTo(t.getCenter(key('chains-tile-7')));
    await t.pumpAndSettle();
    expect(find.text('→ 16'), findsOneWidget);
    await drag.up();
    await t.pumpAndSettle();
    expect(ChainBoard.restore(mode, store.peek()?['board'])!.score, 16);
    expect(ResumeStore(state, ChainDifficulty.easy.gameId, 1).peek(), isNull);
    await launch('second');
    await t.tap(key('chains-undo'));
    await t.pumpAndSettle();
    final recovered = ChainBoard.restore(mode, store.peek()?['board'])!;
    expect(recovered.tiles, initial.tiles);
    expect(recovered.seed, initial.seed);
    expect(recovered.score, 0);
    expect(store.peek()?['undo'], isNull);
    expect(t.takeException(), isNull);
  });
}
