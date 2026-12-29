import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/flip/switch_panel.dart';
import 'package:psygames_flutter/shell/app_haptics.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final reduced in [false, true]) {
    testWidgets('lamp fades only when motion is enabled ($reduced)', (t) async {
      final state = ValueNotifier<int>(0);
      addTearDown(state.dispose);
      await t.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduced),
            child: Scaffold(
              body: Center(
                child: ValueListenableBuilder<int>(
                  valueListenable: state,
                  builder: (_, bits, _) =>
                      SwitchPanelField(size: 3, bits: bits, side: 246),
                ),
              ),
            ),
          ),
        ),
      );
      double glow(int cell) => t
          .widget<Opacity>(find.byKey(ValueKey('switch-panel-glow-$cell')))
          .opacity;
      expect(glow(0), 0);
      state.value = 1;
      await t.pump();
      await t.pump(const Duration(milliseconds: 60));
      expect(glow(0), reduced ? 1 : inExclusiveRange(0, 1));
      expect(glow(1), 0);
      await t.pumpAndSettle();
      expect(glow(0), 1);
      state.value = 0;
      await t.pumpAndSettle();
      expect(glow(0), 0);
    });
  }

  for (final enabled in [true, false]) {
    testWidgets('panel uses shared move and victory haptics ($enabled)', (
      t,
    ) async {
      final haptics = <String>[];
      final messenger = t.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add('${call.arguments}');
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      SharedPreferences.setMockInitialValues({hapticKey: '$enabled'});
      L.useForTest('en', {});
      final state = await SharedState.open();
      await t.pumpWidget(MaterialApp(home: SwitchPanelScreen(state: state)));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('game-start')));
      await t.pumpAndSettle();
      haptics.clear();
      await t.tap(find.byKey(const ValueKey('switch-panel-1')));
      await t.pumpAndSettle();
      expect(haptics, isEmpty, reason: 'one selected end is not a move');
      await t.tap(find.byKey(const ValueKey('switch-panel-7')));
      await t.pumpAndSettle();
      expect(
        haptics,
        enabled
            ? [
                'HapticFeedbackType.selectionClick',
                'HapticFeedbackType.mediumImpact',
              ]
            : isEmpty,
      );
      expect(state.get('psygames_flip_switch_panel_level___shared__'), '2');
    });
  }

  test(
    '035 flips exactly three neighbors along rows, columns and both diagonals',
    () {
      expect(switchPanelMove(5, 0, 2), 0x7);
      expect(switchPanelMove(5, 0, 10), 0x421);
      expect(switchPanelMove(5, 0, 12), 0x1041);
      expect(switchPanelMove(5, 2, 10), 0x444);
      expect(switchPanelMove(5, 12, 0), 0x1041);
      for (final to in [0, 1, 5, 7, 3, 4, -1, 25]) {
        expect(switchPanelMove(5, 0, to), 0);
      }
    },
  );

  test('035 ratings distinguish optimal and legal slower solves on old and new panels', () {
    for (final level in [switchPanelLevels.first, switchPanelLevels.last]) {
      final size = level.size;
      expect(switchPanelMove(size, 0, size + 2), 0);
      expect(switchPanelMove(size, 0, 2 * size + 2), isNonZero);
      expect(switchPanelStars(level, level.minimum), 3);
      expect(switchPanelStars(level, level.minimum + 2), 2);
      expect(switchPanelStars(level, level.minimum + 4), 1);
    }
  });

  test('all 24 panels are distinct and have the published minimum', () {
    expect(switchPanelLevels, hasLength(24));
    expect(switchPanelLevels.toSet(), hasLength(24));
    for (final size in [3, 4, 5]) {
      final count = size * size;
      final goal = (1 << count) - 1;
      final moves = {
        for (var from = 0; from < count; from++)
          for (var to = from + 1; to < count; to++)
            switchPanelMove(size, from, to),
      }..remove(0);
      final levels = switchPanelLevels.where((level) => level.size == size);
      // The moves are XOR masks, so the same distance table works on both
      // ends of each search. Four moves on each side cover minima up to eight.
      final layers = <Set<int>>[
        {0},
      ];
      final distances = <int, int>{0: 0};
      for (var depth = 1; depth <= 4; depth++) {
        final next = <int>{};
        for (final mask in layers.last) {
          for (final move in moves) {
            final candidate = mask ^ move;
            if (distances.containsKey(candidate)) continue;
            distances[candidate] = depth;
            next.add(candidate);
          }
        }
        layers.add(next);
      }
      for (final level in levels) {
        final difference = goal ^ level.start;
        var shortest = 9;
        for (
          var depth = 0;
          depth < layers.length && depth < shortest;
          depth++
        ) {
          for (final mask in layers[depth]) {
            final tail = distances[difference ^ mask];
            if (tail != null && depth + tail < shortest) {
              shortest = depth + tail;
            }
          }
        }
        expect(shortest, level.minimum, reason: level.toString());
      }
    }
  });

  const entries = [
    (level: 1, taps: [1, 7]),
    (level: 9, taps: [0, 2, 1, 13, 3, 13, 7, 9, 12, 22]),
    (
      level: 24,
      taps: [0, 2, 0, 10, 4, 14, 5, 17, 7, 15, 11, 13, 12, 20, 21, 23],
    ),
  ];
  for (final entry in entries) {
    testWidgets('native panel finishes level ${entry.level} at 312 px', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(312, 680);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({
        'psygames_puzzles_flip_level___shared__': '3',
        'psygames_flip_switch_panel_level___shared__': '${entry.level}',
      });
      L.useForTest('en', {
        'flipSwitchPanel': 'Switch panel',
        'nextLabel': 'Next level',
        'retry': 'Try again',
        'flipSwitchPanelRules': 'Choose the ends of a straight line of three to flip them. Light every switch.',
        'flipSwitchPanelHint': 'Tap the two ends of a straight line of three.',
      });
      final state = await SharedState.open();
      final build = HybridApp.native[switchPanelRoute];
      expect(build, isNotNull);
      await tester.pumpWidget(MaterialApp(home: build!(state)));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('game-start')));
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('switch-panel-field'));
      final hint = find.byKey(const ValueKey('switch-panel-inline-rule'));
      expect(tester.getCenter(field).dx, closeTo(156, 1));
      expect(
        tester.getRect(hint).top,
        greaterThanOrEqualTo(tester.getRect(field).bottom),
      );
      final shell = find.byType(GameShell);
      expect(
        tester.widget<GameShell>(shell).hud.first.value,
        '${entry.level}/24',
      );
      expect(find.text(L.t('flipSwitchPanelRules')), findsNothing);
      for (final cell in entry.taps) {
        await tester.tap(find.byKey(ValueKey('switch-panel-$cell')));
        await tester.pumpAndSettle();
      }
      final last = switchPanelLevels.length;
      final next = entry.level == last ? last : entry.level + 1;
      expect(state.get('psygames_flip_switch_panel_level___shared__'), '$next');
      await tester.tap(find.byKey(const Key('level-result-next')));
      await tester.pumpAndSettle();
      expect(tester.widget<GameShell>(shell).hud.first.value, '$next/24');
      expect(state.get('psygames_puzzles_flip_level___shared__'), '3');
    });
  }
}
