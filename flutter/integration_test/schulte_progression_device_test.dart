import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/schulte/progression_widgets.dart';
import 'package:psygames_flutter/games/schulte/screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const locale = String.fromEnvironment(
    'SCHULTE_TEST_LOCALE',
    defaultValue: 'ru',
  );
  const fontPercent = int.fromEnvironment(
    'SCHULTE_FONT_PERCENT',
    defaultValue: 100,
  );
  const dark = bool.fromEnvironment('SCHULTE_TEST_DARK');
  setUpAll(() async => L.load(locale));

  testWidgets('device: complete a Schulte level', (tester) async {
    const level = int.fromEnvironment('SCHULTE_TEST_LEVEL', defaultValue: 52);
    debugPrint('Schulte device scenario: $level');
    SharedPreferences.setMockInitialValues({
      'psygames_schulte_table_progression_level_nzt48': '$level',
      'psygames_schulte_table_progression_best_nzt48': '$level',
      'psygames_language': locale,
    });
    final state = await SharedState.open();
    LevelLadder.newScreen();
    await tester.pumpWidget(
      MaterialApp(
        theme: dark ? ThemeData.dark() : ThemeData.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(fontPercent / 100)),
          child: Directionality(
            textDirection: locale == 'ar'
                ? TextDirection.rtl
                : TextDirection.ltr,
            child: child!,
          ),
        ),
        home: SchulteScreen(state: state),
      ),
    );
    await tester.pump();
    for (
      var attempt = 0;
      attempt < 50 && find.byKey(const Key('game-start')).evaluate().isEmpty;
      attempt++
    ) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    if (find.byKey(const Key('game-start')).evaluate().isEmpty) {
      debugPrint('setup exception for $level: ${tester.takeException()}');
      debugPrint(
        'setup screen count for $level: ${find.byType(SchulteScreen).evaluate().length}',
      );
    }
    expect(
      find.byKey(const Key('game-start')),
      findsOneWidget,
      reason: 'setup level $level',
    );
    if (level == 53 && locale == 'hi') {
      expect(find.text('चाबी → च'), findsOneWidget);
    }
    const captureSetup = bool.fromEnvironment('SCHULTE_CAPTURE_SETUP');
    const captureSeconds = int.fromEnvironment('SCHULTE_CAPTURE_SECONDS');
    if (captureSetup && captureSeconds > 0) {
      debugPrint('SCHULTE_CAPTURE_READY');
      await tester.pump(Duration(seconds: captureSeconds));
    }
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pump();
    var tiles = tester
        .widgetList<SequenceTile>(find.byType(SequenceTile))
        .toList();
    final board = tiles.first.board;
    final total = board.level.side * board.level.side;
    expect(board.cells.length, total);
    final original = List.of(board.cells);
    final target = board.target;
    var wrong = tiles.indexWhere((tile) => tile.cell.row != board.active);
    if (wrong < 0) {
      wrong = tiles.indexWhere((tile) => tile.cell.face != target);
    }
    await tester.tap(find.byKey(Key('клетка$wrong')));
    await tester.pump();
    expect(board.active, 0);
    expect(board.target, target);
    expect(board.cells, original);
    for (var turn = 0; turn < total; turn++) {
      tiles = tester
          .widgetList<SequenceTile>(find.byType(SequenceTile))
          .toList();
      final next = tiles.indexWhere(
        (tile) =>
            tile.cell.row == board.active &&
            tile.cell.face == board.target &&
            !board.found(tile.cell),
      );
      expect(next, greaterThanOrEqualTo(0), reason: 'level $level turn $turn');
      await tester.tap(find.byKey(Key('клетка$next')));
      await tester.pump();
      if (!captureSetup && turn == 1 && captureSeconds > 0) {
        debugPrint('SCHULTE_CAPTURE_READY');
        await tester.pump(Duration(seconds: captureSeconds));
      }
    }
    await tester.pump();
    expect(board.done, isTrue);
    debugPrint('Schulte level $level: $total hits completed');
    if (level < 58) {
      expect(
        state.get('psygames_schulte_table_progression_level_nzt48'),
        '${level + 1}',
      );
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.pump(const Duration(seconds: 3));
  });
}
