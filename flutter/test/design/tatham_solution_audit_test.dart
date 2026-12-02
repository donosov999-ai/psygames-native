// Opt-in: provide PSYGAMES_TATHAM_AUDIT_OUTPUT as an absolute JSON path.
// Each shipped mode runs a real board and exercises its visible solution action.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/ladder.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _output = String.fromEnvironment('PSYGAMES_TATHAM_AUDIT_OUTPUT');
// Observed with the real library. Mines advertises can_solve, but the
// unopened board doesn't have a full solution action.
const _noRevealAtStart = {'Pegs', 'Mines', 'Same Game', 'Sokoban', 'Cube'};

void main() {
  if (_output.isEmpty) {
    test('manual full Tatham solution audit', () {}, skip: true);
    return;
  }
  TestWidgetsFlutterBinding.ensureInitialized();
  final modeData = jsonDecode(
    File('assets/puzzles/modes.json').readAsStringSync(),
  ) as Map<String, dynamic>;
  final library = File('build/tatham/${TathamEngine.libraryName}').absolute;
  final rows = <Map<String, Object?>>[];

  setUpAll(() async {
    expect(
      library.existsSync(),
      isTrue,
      reason: 'Compile the host Tatham engine first.',
    );
    await L.load('ru');
    await PuzzleModes.load();
  });
  tearDown(() {
    SessionReport.sink = null;
    GamePreset.clear();
  });
  tearDownAll(() {
    File(_output)
        .writeAsStringSync(const JsonEncoder.withIndent('  ').convert(rows));
  });

  for (final mode in modeData.keys) {
    testWidgets('solution action and independent reset: $mode', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.reset);
      final config = PuzzleModes.all[mode]!;
      final levelKey = 'psygames_${config.levelKey}_level_nzt48';
      final starsKey = 'psygames_${config.levelKey}_stars_nzt48';
      const oldStars = '{"1":2}';
      final reports = <Map<String, dynamic>>[];
      SessionReport.sink = (body) async =>
          reports.add(jsonDecode(body) as Map<String, dynamic>);
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
        levelKey: '1',
        starsKey: oldStars,
      });
      LevelLadder.newScreen();
      final state = await SharedState.open();
      final board = find.byKey(const Key('board'));
      await t.runAsync(() async {
        await t.pumpWidget(
          MaterialApp(
            theme: appShellTheme(state, templateOverride: UiTemplate.aurora),
            home: PuzzlesScreen(
              state: state,
              mode: mode,
              libraryPath: library.path,
              seed: 20261011,
            ),
          ),
        );
        for (var i = 0; i < 50 && board.evaluate().isEmpty; i++) {
          await t.pump(const Duration(milliseconds: 60));
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
      });
      await t.pump();
      expect(board, findsOneWidget);
      final engine = PuzzlesScreen.debugEngine!;
      final supported = engine.canSolve(engine.indexOf(config.engineName));
      final before = engine.statePos;
      final action = find
          .byKey(const Key('puzzle-show-solution'))
          .hitTestable();
      final retry = find.byKey(const Key('puzzle-solution-retry'));
      final visible = action.evaluate().isNotEmpty;
      if (visible) {
        await t.tap(action);
        await t.pump();
      }
      final reviewed = retry.evaluate().isNotEmpty;
      final row = <String, Object?>{
        'mode': mode,
        'seed': 20261011,
        'supportsSolver': supported,
        'actionVisible': visible,
        'solutionPreview': reviewed,
        'engineMoved': engine.statePos != before,
        'independentRetry': false,
      };
      expect(visible, !_noRevealAtStart.contains(mode));
      expect(reviewed, visible);
      if (reviewed) {
        expect(engine.statePos, isNot(before));
        expect(find.byKey(const Key('level-victory-overlay')), findsNothing);
        expect(find.byKey(const Key('level-advance-trail')), findsNothing);
        expect(find.byKey(const Key('next')), findsNothing);
        expect(reports.single['details'], containsPair('solver_used', true));
        await t.tap(retry.hitTestable());
        await t.pump();
        await t.pump(const Duration(milliseconds: 300));
        expect(engine.status, 0);
        expect(retry, findsNothing);
        expect(reports, hasLength(1));
        row['independentRetry'] = true;
      } else {
        expect(engine.statePos, before);
        expect(reports, isEmpty);
      }
      expect(state.get(levelKey), '1');
      expect(state.get(starsKey), oldStars);
      await t.pumpWidget(const SizedBox());
      rows.add(row);
    });
  }
}
