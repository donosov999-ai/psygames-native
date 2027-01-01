import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/arrow_clearance/board.dart';
import 'package:psygames_flutter/games/arrow_clearance/levels.dart';
import 'package:psygames_flutter/games/arrow_clearance/screen.dart';
import 'package:psygames_flutter/games/spatial_hub/screen.dart';
import 'package:psygames_flutter/shell/app_haptics.dart';
import 'package:psygames_flutter/shell/catalog.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/sudoku_hub.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('100 distinct boards solve in any order of currently open arrows', () {
    expect(clearanceLevels, hasLength(100));
    final signatures = <String>{};
    for (final (i, board) in clearanceLevels.indexed) {
      final occupied = board.occupiedBy(board.all);
      expect(
        occupied.length,
        board.ribbons.fold(0, (n, cells) => n + cells.length),
      );
      for (final (id, path) in board.ribbons.indexed) {
        expect(path.length, greaterThanOrEqualTo(2));
        expect(
          path.every((c) => c >= 0 && c < board.width * board.height),
          isTrue,
        );
        for (var j = 1; j < path.length; j++) {
          final (a, b) = board.position(path[j - 1]);
          final (x, y) = board.position(path[j]);
          expect((a - x).abs() + (b - y).abs(), 1);
        }
        expect(board.exitRay(id).any(path.contains), isFalse);
      }
      expect(
        signatures.add(_canonical(board)),
        isTrue,
        reason: 'duplicate at ${i + 1}',
      );
      for (final reverse in [false, true]) {
        final active = board.all;
        final order = <int>[];
        while (active.isNotEmpty) {
          final cells = board.occupiedBy(active);
          final legal = active.where((id) => board.blocker(id, cells) == null);
          expect(legal, isNotEmpty, reason: 'deadlock on ${i + 1}');
          final next = reverse ? legal.last : legal.first;
          active.remove(next);
          order.add(next);
        }
        expect(board.validHistory(order), isTrue);
      }
    }
    expect(clearanceLevels.first.ribbons.length, 3);
    expect(clearanceLevels.last.ribbons.length, greaterThanOrEqualTo(40));
    expect(clearanceLevels.last.width, 12);
  });

  test('a tail blocks a ray, and invalid save sequences do not restore', () {
    const board = ClearanceBoard(4, 3, [
      [5, 4],
      [11, 10, 6],
      [0, 1],
    ]);
    final occupied = board.occupiedBy(board.all);
    expect(board.blocker(0, occupied), 1);
    expect(board.blocker(1, occupied), isNull);
    expect(board.validHistory([0]), isFalse);
    expect(board.validHistory([1, 0, 2]), isTrue);
    expect(board.validHistory([1, 1]), isFalse);
    expect(board.validHistory([3]), isFalse);
  });

  test('catalogue and native entry both contain the new game', () async {
    L.useForTest('en', _strings);
    final catalog = await Catalog.load();
    expect(
      catalog.find('Arrow clearance', null).map((e) => e.route),
      contains(arrowClearanceRoute),
    );
    expect(HybridApp.native[arrowClearanceRoute], isNotNull);
  });

  testWidgets('the spatial hub card launches the actual native game', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'nzt48',
    });
    final state = await SharedState.open();
    await L.load('en');
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: nav,
        home: SpatialHubScreen(
          state: state,
          onOpen: (route) => nav.currentState!.push(
            MaterialPageRoute<void>(
              builder: (_) => HybridApp.native[route]!(state),
            ),
          ),
        ),
      ),
    );
    final card = hubCard(arrowClearanceRoute);
    for (var i = 0; i < 40 && card.evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 80));
    }
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    await tester.tap(card);
    await tester.pumpAndSettle();
    await showHubMode(tester, arrowClearanceRoute);
    final gear = find.byKey(
      const Key('hub-mode-settings-$arrowClearanceRoute'),
    );
    await tester.ensureVisible(gear);
    await tester.pumpAndSettle();
    await tester.tap(gear);
    await tester.pumpAndSettle();
    expect(find.byType(ArrowClearanceScreen), findsOneWidget);
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('arrow-clearance-board')), findsOneWidget);
  });

  testWidgets('blocked tap, undo, reopen and victory at 312 px', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    final resume = ResumeStore(state, arrowClearanceKey, 1);
    final effects = LevelResult.effects;
    LevelResult.effects = false;
    addTearDown(() => LevelResult.effects = effects);
    tester.view.physicalSize = const Size(312, 690);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    L.useForTest('en', _strings);

    Future<void> open() async {
      await tester.pumpWidget(
        MaterialApp(home: HybridApp.native[arrowClearanceRoute]!(state)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pumpAndSettle();
    }

    await open();
    final board = clearanceLevels.first;
    final blocked = board.all.firstWhere(
      (id) => board.blocker(id, board.occupiedBy(board.all)) != null,
    );
    await _tapRibbon(tester, board, blocked);
    expect(resume.peek()?['moves'], isEmpty);
    expect(resume.peek()?['errors'], 1);

    final next = board.all.firstWhere(
      (id) => board.blocker(id, board.occupiedBy(board.all)) == null,
    );
    await _tapRibbon(tester, board, next);
    expect(resume.peek()?['moves'], [next]);
    final undo = find.byIcon(Icons.undo).hitTestable();
    await tester.tap(undo);
    await tester.pumpAndSettle();
    expect(resume.peek()?['moves'], isEmpty);
    await _tapRibbon(tester, board, next);

    await tester.pumpWidget(const SizedBox.shrink());
    await open();
    expect(_hudValue(tester, 'Left'), '2');
    final remaining = board.all..remove(next);
    while (remaining.isNotEmpty) {
      final id = remaining.firstWhere(
        (i) => board.blocker(i, board.occupiedBy(remaining)) == null,
      );
      await _tapRibbon(tester, board, id);
      remaining.remove(id);
    }
    expect(await SharedLevelStore(state).readStars(arrowClearanceKey), {1: 2});
    expect(tester.takeException(), isNull);
  });

  testWidgets('a saved level 50 opens the new level 51 after a win', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    final store = SharedLevelStore(state);
    final resume = ResumeStore(state, arrowClearanceKey, 1);
    await store.writeInt('$arrowClearanceKey.level', 50);
    await store.writeStars(arrowClearanceKey, {1: 3, 49: 2});
    final board = clearanceLevels[49];
    final remaining = board.all;
    final history = <int>[];
    while (remaining.length > 1) {
      final occupants = board.occupiedBy(remaining);
      final next = remaining.firstWhere(
        (id) => board.blocker(id, occupants) == null,
      );
      history.add(next);
      remaining.remove(next);
    }
    await resume.save({
      'level': 50,
      'moves': history,
      'errors': 1,
      'hint': false,
    });
    final effects = LevelResult.effects;
    LevelResult.effects = false;
    addTearDown(() => LevelResult.effects = effects);
    tester.view.physicalSize = const Size(312, 690);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    L.useForTest('en', _strings);
    await tester.pumpWidget(
      MaterialApp(home: ArrowClearanceScreen(state: state)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('game-start')));
    await tester.pumpAndSettle();
    expect(find.textContaining('50/100'), findsOneWidget);
    expect(_hudValue(tester, 'Left'), '1');
    await _tapRibbon(tester, board, remaining.single);
    expect(await store.readStars(arrowClearanceKey), {1: 3, 49: 2, 50: 2});
    final next = find.byKey(const Key('level-result-next')).hitTestable();
    if (next.evaluate().isNotEmpty) {
      await tester.tap(next);
      await tester.pumpAndSettle();
    }
    expect(find.textContaining('51/100'), findsOneWidget);
    expect(resume.peek()?['level'], 51);
    expect(resume.peek()?['moves'], isEmpty);
  });

  testWidgets(
    'blocked move, exit and win respect the shared vibration switch',
    (tester) async {
      final calls = <String>[];
      final platform = tester.binding.defaultBinaryMessenger;
      platform.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          calls.add('${call.arguments}');
        }
        return null;
      });
      addTearDown(
        () => platform.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      GamePreset.set({'auto': '1'});
      addTearDown(GamePreset.clear);
      final effects = LevelResult.effects;
      LevelResult.effects = false;
      addTearDown(() => LevelResult.effects = effects);
      L.useForTest('en', _strings);
      final board = clearanceLevels.first;

      for (final on in [true, false]) {
        SharedPreferences.setMockInitialValues({hapticKey: '$on'});
        final state = await SharedState.open();
        await tester.pumpWidget(
          MaterialApp(home: ArrowClearanceScreen(state: state)),
        );
        await tester.pumpAndSettle();
        calls.clear();
        final remaining = board.all;
        final occupants = board.occupiedBy(remaining);
        final blocked = remaining.firstWhere(
          (id) => board.blocker(id, occupants) != null,
        );
        await _tapRibbon(tester, board, blocked);
        expect(_hudValue(tester, 'Left'), '${remaining.length}');
        expect(calls, on ? ['HapticFeedbackType.heavyImpact'] : isEmpty);

        while (remaining.isNotEmpty) {
          final occupied = board.occupiedBy(remaining);
          final id = remaining.firstWhere(
            (id) => board.blocker(id, occupied) == null,
          );
          await _tapRibbon(tester, board, id);
          remaining.remove(id);
        }
        expect(await SharedLevelStore(state).readStars(arrowClearanceKey), {
          1: 2,
        });
        expect(
          calls,
          on
              ? [
                  'HapticFeedbackType.heavyImpact',
                  for (final _ in board.all)
                    'HapticFeedbackType.selectionClick',
                  'HapticFeedbackType.mediumImpact',
                ]
              : isEmpty,
        );
        await tester.pumpWidget(const SizedBox.shrink());
      }
    },
  );

  testWidgets(
    'art defaults to arrows and can change without changing the round',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(312, 690);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      L.useForTest('en', _strings);
      var state = await SharedState.open();
      final arrows = find.byKey(const Key('arrow-clearance-look-arrows'));
      final snakes = find.byKey(const Key('arrow-clearance-look-snakes'));
      final field = find.byKey(const Key('arrow-clearance-board'));
      Iterable<String> labels(RegExp pattern) => tester.semantics
          .simulatedAccessibilityTraversal()
          .map((node) => node.label)
          .where(pattern.hasMatch);
      Future<void> open() async {
        await tester.pumpWidget(
          MaterialApp(home: ArrowClearanceScreen(state: state)),
        );
        await tester.pumpAndSettle();
      }

      await open();
      expect(tester.widget<ChoiceChip>(arrows).selected, isTrue);
      expect(field, findsNothing);
      expect(state.get(arrowClearanceLookKey), isNull);
      await tester.ensureVisible(snakes);
      await tester.pumpAndSettle();
      await tester.tap(snakes.hitTestable());
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(snakes).selected, isTrue);
      expect(state.get(arrowClearanceLookKey), 'snakes');
      expect(field, findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      state = await SharedState.open();
      await open();
      expect(tester.widget<ChoiceChip>(snakes).selected, isTrue);

      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pumpAndSettle();
      final board = clearanceLevels.first;
      expect(labels(RegExp(r'^Snake \d')), hasLength(3));
      final id = board.all.firstWhere(
        (id) => board.blocker(id, board.occupiedBy(board.all)) == null,
      );
      await _tapRibbon(tester, board, id);
      final saved = {...state.snapshot()}..remove(arrowClearanceLookKey);
      final pause = find.byIcon(Icons.pause);
      await tester.tap(pause.hitTestable());
      await tester.pumpAndSettle();
      final settings = find.byKey(const Key('pause-game-settings'));
      await tester.ensureVisible(settings);
      await tester.pumpAndSettle();
      await tester.tap(settings.hitTestable());
      await tester.pumpAndSettle();
      await tester.ensureVisible(arrows);
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(snakes).selected, isTrue);
      await tester.tap(arrows.hitTestable());
      await tester.pumpAndSettle();
      expect(tester.widget<ChoiceChip>(arrows).selected, isTrue);
      expect(state.get(arrowClearanceLookKey), 'arrows');
      Navigator.of(tester.element(settings)).pop();
      await tester.pumpAndSettle();
      expect(labels(RegExp(r'^Arrow \d')), hasLength(2));
      expect({...state.snapshot()}..remove(arrowClearanceLookKey), saved);
      expect(_hudValue(tester, 'Left'), '2');

      await tester.pumpWidget(const SizedBox.shrink());
      state = await SharedState.open();
      await open();
      expect(state.get(arrowClearanceLookKey), 'arrows');
      expect(tester.widget<ChoiceChip>(arrows).selected, isTrue);
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pumpAndSettle();
      expect(_hudValue(tester, 'Left'), '2');
      expect(labels(RegExp(r'^Arrow \d')), hasLength(2));
    },
  );

  testWidgets('dense final board fits in dark theme at 312 px', (tester) async {
    SharedPreferences.setMockInitialValues({});
    GamePreset.set({'ladderGame': 'spatial_trail', 'lvl': '100'});
    addTearDown(GamePreset.clear);
    tester.view.physicalSize = const Size(312, 650);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    L.useForTest('en', _strings);
    final state = await SharedState.open();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: ArrowClearanceScreen(state: state),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('100/100'), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const Key('arrow-clearance-board'))).width,
      greaterThan(288),
    );
    final board = clearanceLevels.last;
    final open = board.all.firstWhere(
      (id) => board.blocker(id, board.occupiedBy(board.all)) == null,
    );
    await _tapRibbon(tester, board, open);
    expect(_hudValue(tester, 'Left'), '${board.ribbons.length - 1}');
    expect(tester.takeException(), isNull);
  });
}

String _hudValue(WidgetTester tester, String label) => tester
    .widget<GameShell>(find.byType(GameShell))
    .hud
    .singleWhere((item) => item.label == label)
    .value;

const _strings = {
  'arrowClearanceTitle': 'Arrow clearance',
  'arrowClearanceRules': 'Clear every arrow',
  'arrowClearanceLook': 'Piece appearance',
  'suiteArrows': 'Arrows',
  'arrowClearanceLookSnakes': 'Snakes',
  'arrowClearanceRibbon': 'Arrow {n}',
  'arrowClearanceSnake': 'Snake {n}',
  'hcLeft': 'Left',
  'arrowClearanceBlocked': 'Exit blocked',
  'level': 'Level',
  'btn_undo': 'Undo',
};

Future<void> _tapRibbon(
  WidgetTester tester,
  ClearanceBoard board,
  int id,
) async {
  final rect = tester.getRect(find.byKey(const Key('arrow-clearance-board')));
  final (x, y) = board.position(board.ribbons[id].first);
  await tester.tapAt(
    rect.topLeft +
        Offset(
          (x + .5) * rect.width / board.width,
          (y + .5) * rect.height / board.height,
        ),
  );
  await tester.pumpAndSettle();
}

String _canonical(ClearanceBoard board) {
  final variants = <String>[];
  for (final swap in [false, true]) {
    final w = swap ? board.height : board.width;
    final h = swap ? board.width : board.height;
    for (final fx in [false, true]) {
      for (final fy in [false, true]) {
        final paths = [
          for (final path in board.ribbons)
            path
                .map((c) {
                  final (a, b) = board.position(c);
                  final x = swap ? b : a;
                  final y = swap ? a : b;
                  return (fy ? h - y - 1 : y) * w + (fx ? w - x - 1 : x);
                })
                .join(','),
        ]..sort();
        variants.add(
          '${math.min(w, h)}×${math.max(w, h)}:$w:${paths.join(';')}',
        );
      }
    }
  }
  variants.sort();
  return variants.first;
}
