import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/chess_diogen/screen.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final dir = Directory.current.path;
  final library = '$dir/build/tatham/${TathamEngine.libraryName}';

  setUpAll(() async {
    await L.load('ru');
    if (File(library).existsSync()) return;
    final result = Process.runSync(
      'bash',
      ['tool/build_tatham.sh'],
      workingDirectory: dir,
    );
    expect(
      File(library).existsSync(),
      isTrue,
      reason: '${result.stdout}\n${result.stderr}',
    );
  });

  // This scenario opens two engines/screens on one navigator. Keep it in its
  // own test isolate so the puzzle playback suite starts from a clean state.
  testWidgets('111 opens from the pause menu of Signpost', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    GamePreset.set({'auto': '1', 'hubLevelSetup': '1'});
    addTearDown(GamePreset.clear);
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          home: PuzzlesScreen(
            state: state,
            mode: 'Signpost',
            libraryPath: library,
            seed: 20261011,
          ),
        ),
      );
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        if (find.byKey(const Key('board')).evaluate().isNotEmpty) break;
      }
    });
    await tester.pump();
    expect(find.byKey(const Key('board')), findsOneWidget);
    await tester.tap(find.byTooltip(L.t('teachPause')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Числа со стрелками'));
    await tester.pumpAndSettle();
    expect(find.byType(ChessDiogenScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
