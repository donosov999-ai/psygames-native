import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/authored_trails/registry.dart';
import 'package:psygames_flutter/games/chess_trail/puzzles.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/shell/authored_hub_trail.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'design/tatham_independent_win_audit_test.dart' show chessPuzzleControls;
import 'support/game_clock_fake.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final lib = File('build/tatham/${TathamEngine.libraryName}').absolute.path;
  const hub = HubTrailKind.chess;
  const profile = 'nzt48';
  setUpAll(() async {
    if (!File(lib).existsSync()) {
      final result = Process.runSync('bash', ['tool/build_tatham.sh']);
      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    }
    await L.load('ru');
  });
  setUp(() {
    GamePreset.clear();
    TathamEngine.debugLibraryPath = lib;
  });
  tearDown(() {
    GamePreset.clear();
    TathamEngine.debugLibraryPath = null;
  });

  test(
    'chess hub keeps the old 161 IDs and opens all 18 new native boards',
    () async {
      final map = jsonDecode(
        File('lib/games/chess_trail/chess-trail.candidate.json')
            .readAsStringSync(),
      ) as Map;
      final ids = (map['steps'] as List).map((entry) => entry['taskId']);
      final fresh = await hub.load();
      expect(fresh.take(161).map((entry) => entry.id), ids);
      final cases = readChessPuzzleTrail(
        File(chessPuzzleTrailAsset).readAsStringSync(),
      );
      expect(cases, hasLength(18));
      expect(
        fresh.skip(161).map((entry) => entry.id),
        cases.map((entry) => entry.id),
      );
      final oracle = TathamEngine.open(lib);
      for (final task in cases) {
        expect(
          oracle.start(oracle.indexOf(task.mode), task.params, task.seed),
          isTrue,
          reason: task.id,
        );
        expect(oracle.status, 0);
      }
    },
  );

  for (final mode in ['Signpost', 'Pegs', 'Inertia']) {
    testWidgets('Chess trail restores and wins native $mode', (t) async {
      useFakeGameClock(t);
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.reset);
      final task = chessPuzzleSources[chessPuzzleRoute(mode)]!.first;
      final oracle = TathamEngine.open(lib);
      expect(
        oracle.start(oracle.indexOf(mode), task.params, task.seed),
        isTrue,
      );
      final actions = chessPuzzleControls(mode, oracle);
      final published = await hub.load();
      final key = SharedState.levelKey(
        'puzzles_${mode.toLowerCase()}',
        profile,
      );
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': profile,
        'psygames_sound_enabled': 'false',
        key: '2',
        AuthoredTrailProgress.key(profile, hub.host): jsonEncode({
          for (final entry in published.takeWhile(
            (entry) => entry.id != task.id,
          ))
            entry.id: 3,
        }),
      });
      final state = await SharedState.open();
      final nav = GlobalKey<NavigatorState>();
      await t.pumpWidget(
        MaterialApp(navigatorKey: nav, home: hub.screen(state)),
      );
      Finder by(String key) => find.byKey(ValueKey(key));
      Future<void> ready(Finder f) async {
        await t.runAsync(() async {
          for (var i = 0; i < 100 && f.evaluate().isEmpty; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
            await t.pump(const Duration(milliseconds: 50));
          }
        });
        expect(f, findsOneWidget);
      }

      final board = by('board');
      Future<void> begin() async {
        await ready(by('hub-trail-preview-task-${task.id}'));
        await t.pumpAndSettle();
        await t.tap(by('authored-trail-start'));
        await t.pump();
        await ready(board);
        await t.pump(const Duration(milliseconds: 360));
        expect(GamePreset.str('trailTask'), task.id);
      }

      Future<void> drag(Offset start, Offset end) async {
        final paint = t
            .widgetList<CustomPaint>(
              find.descendant(of: board, matching: find.byType(CustomPaint)),
            )
            .map((widget) => widget.painter)
            .whereType<PuzzlePainter>()
            .single;
        final bounds = t.getRect(board);
        final viewport = PuzzleViewport.fit(
          bounds.size,
          paint.engineSize,
          paint.viewport,
        );
        Offset point(Offset p) =>
            bounds.topLeft + viewport.origin + p * viewport.scale;
        await t.dragFrom(point(start), point(end) - point(start));
        await t.pump();
      }

      await begin();
      final count = actions.directions.length + actions.drags.length;
      expect(count, greaterThan(1));
      for (var i = 0; i < count; i++) {
        if (PuzzlesScreen.debugEngine!.status == 1) break;
        if (mode == 'Inertia') {
          await t.tap(by('cursor-${actions.directions[i]}').hitTestable());
          await t.pump();
        } else {
          final move = actions.drags[i];
          await drag(move.at, move.to);
        }
        if (i == 0) {
          final position = PuzzlesScreen.debugEngine!.statePos;
          expect(position, greaterThan(1));
          nav.currentState!.pop();
          await t.pumpAndSettle();
          await begin();
          expect(PuzzlesScreen.debugEngine!.statePos, position);
        }
      }
      expect(PuzzlesScreen.debugEngine!.status, 1);
      int? stars() =>
          AuthoredTrailProgress.read(state, profile, hub.host)[task.id];
      for (var i = 0; i < 65 && stars() == null; i++) {
        await t.pump(const Duration(milliseconds: 120));
      }
      expect(stars(), 3);
      expect(state.get(key), '2');
    });
  }
}
