import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/authored_trails/registry.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/games/search_trail/plan.dart' as search;
import 'package:psygames_flutter/games/search_trail/tatham_tasks.dart';
import 'package:psygames_flutter/shell/authored_hub_trail.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'design/tatham_independent_win_audit_test.dart'
    show searchPuzzlePointerMoves;
import 'support/game_clock_fake.dart';

const _host = HubTrailKind.search;
const _profile = 'nzt48';
const _library = String.fromEnvironment('PSYGAMES_TATHAM_TEST_LIB');
Finder _key(String key) => find.byKey(ValueKey(key));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final local = 'build/tatham/${TathamEngine.libraryName}';
  final path = _library.isEmpty ? File(local).absolute.path : _library;
  setUpAll(() async {
    if (_library.isEmpty && !File(local).existsSync()) {
      final result = Process.runSync('bash', ['tool/build_tatham.sh']);
      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    }
    await L.load('ru');
  });
  setUp(() {
    GamePreset.clear();
    TathamEngine.debugLibraryPath = path;
  });
  tearDown(() {
    GamePreset.clear();
    TathamEngine.debugLibraryPath = null;
  });

  test(
    'all prepared Search puzzle rows open and solve in the pinned engine',
    () {
      final rows = search.readTrail(File(search.trailAsset).readAsStringSync());
      final engine = TathamEngine.open(path);
      expect(searchTathamById, hasLength(20));
      for (final task in searchTathamById.values) {
        final row = rows.singleWhere((row) => row.taskId == task.id);
        expect(row.route, searchTathamRoute(task.mode));
        expect(row.rules, searchTathamRules(task));
        expect(
          engine.start(engine.indexOf(task.mode), task.params, task.seed),
          isTrue,
        );
        expect(engine.status, 0, reason: task.id);
        expect(engine.solve(), isTrue, reason: task.id);
        expect(engine.status, 1, reason: task.id);
      }
    },
  );

  for (final mode in ['Map', 'Dominosa']) {
    testWidgets(
      '$mode resumes a native move from Search and credits a real win',
      (t) async {
        useFakeGameClock(t);
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = const Size(390, 844);
        addTearDown(t.view.reset);
        final effects = LevelResult.effects;
        LevelResult.effects = false;
        addTearDown(() => LevelResult.effects = effects);
        final task =
            searchTathamByRoute[searchTathamRoute(mode)]![mode == 'Map'
                ? 2
                : 0];
        final oracle = TathamEngine.open(path);
        expect(
          oracle.start(oracle.indexOf(mode), task.params, task.seed),
          isTrue,
        );
        final initial = PuzzleFrame.parse(oracle.draw());
        expect(oracle.solve(), isTrue);
        final moves = searchPuzzlePointerMoves(
          mode,
          initial,
          PuzzleFrame.parse(oracle.draw()),
        );
        expect(moves.length, greaterThan(1));
        final declared = search.readTrail(
          File(search.trailAsset).readAsStringSync(),
        );
        final key = SharedState.levelKey(
          'puzzles_${mode.toLowerCase()}',
          _profile,
        );
        SharedPreferences.setMockInitialValues({
          'psygames_active_profile': _profile,
          key: '3',
          AuthoredTrailProgress.key(_profile, _host.host): jsonEncode({
            for (final row in declared.takeWhile(
              (row) => row.taskId != task.id,
            ))
              row.taskId: 3,
          }),
        });
        final state = await SharedState.open();
        final navigation = GlobalKey<NavigatorState>();
        await t.pumpWidget(
          MaterialApp(navigatorKey: navigation, home: _host.screen(state)),
        );
        final nav = navigation.currentState!;
        Future<void> ready(Finder target) async {
          await t.runAsync(() async {
            for (var i = 0; i < 90 && target.evaluate().isEmpty; i++) {
              await Future<void>.delayed(const Duration(milliseconds: 10));
              await t.pump(const Duration(milliseconds: 25));
            }
          });
          expect(target, findsOneWidget);
        }

        Future<void> start() async {
          await ready(_key('hub-trail-preview-task-${task.id}'));
          await t.pumpAndSettle();
          await t.tap(_key('authored-trail-start'));
          await t.pump();
          await ready(_key('board'));
          await t.pump(const Duration(milliseconds: 400));
          expect(GamePreset.str('trailTask'), task.id);
        }

        Future<void> play(({Offset at, Offset? to}) move) async {
          final board = _key('board');
          final paint = t
              .widgetList<CustomPaint>(
                find.descendant(of: board, matching: find.byType(CustomPaint)),
              )
              .map((p) => p.painter)
              .whereType<PuzzlePainter>()
              .single;
          final rect = t.getRect(board);
          final fit = PuzzleViewport.fit(
            rect.size,
            paint.engineSize,
            paint.viewport,
          );
          Offset point(Offset original) =>
              rect.topLeft + fit.origin + original * fit.scale;
          if (move.to case final end?) {
            await t.dragFrom(point(move.at), point(end) - point(move.at));
          } else {
            await t.tapAt(point(move.at));
          }
          await t.pump();
        }

        await start();
        await play(moves.first);
        final after = PuzzlesScreen.debugEngine!.statePos;
        expect(after, greaterThan(1));
        expect(PuzzlesScreen.debugEngine!.status, 0);
        nav.pop();
        await t.pumpAndSettle();
        await start();
        expect(PuzzlesScreen.debugEngine!.statePos, after);
        for (final move in moves.skip(1)) {
          if (PuzzlesScreen.debugEngine!.status == 1) break;
          await play(move);
        }
        expect(PuzzlesScreen.debugEngine!.status, 1);
        int? stars() =>
            AuthoredTrailProgress.read(state, _profile, _host.host)[task.id];
        for (var frame = 0; frame < 55 && stars() == null; frame++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        expect(stars(), 3);
        expect(state.get(key), '3');
      },
    );
  }
}
