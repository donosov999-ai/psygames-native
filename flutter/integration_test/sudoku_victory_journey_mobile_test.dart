import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/sudoku/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart' show LevelAwardStars;
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _saveFrames = bool.fromEnvironment('PSYGAMES_SAVE_MOBILE_EVIDENCE');
const _levelKey = 'psygames_sudoku_level_nzt48';
const _starsKey = 'psygames_sudoku_stars_nzt48';
const _resumeKey = 'psygames_resume_sudoku_nzt48';
const _capture = ValueKey('sudoku-victory-mobile-capture');

Finder _key(String name) => find.byKey(ValueKey(name));

Map<String, dynamic> _savedBoard(SharedState state) =>
    (jsonDecode(state.get(_resumeKey)!) as Map<String, dynamic>)['state']
        as Map<String, dynamic>;

Future<void> _until(WidgetTester t, bool Function() ready, String label) async {
  final clock = Stopwatch()..start();
  while (!ready() && clock.elapsed < const Duration(seconds: 15)) {
    await t.pump(const Duration(milliseconds: 45));
  }
  expect(ready(), isTrue, reason: label);
}

Future<void> _frame(WidgetTester t, String label) async {
  if (!_saveFrames) return;
  final boundary = t.renderObject<RenderRepaintBoundary>(find.byKey(_capture));
  final img = await boundary.toImage(pixelRatio: t.view.devicePixelRatio);
  try {
    final png = (await img.toByteData(format: ui.ImageByteFormat.png))!;
    final path = '${Directory.systemTemp.path}/sudoku-85-$label.png';
    await File(path).writeAsBytes(png.buffer.asUint8List());
    debugPrint('MOBILE_SUDOKU_FRAME: $path');
  } finally {
    img.dispose();
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await L.load('ru');
    await LevelRules.load();
  });

  for (final (theme, reduce) in [
    (Brightness.light, false),
    (Brightness.dark, true),
  ]) {
    testWidgets('phone: Sudoku 85→86 (${theme.name}, reduced motion: $reduce)', (
      t,
    ) async {
      LevelLadder.newScreen();
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
        'psygames_sound_enabled': 'false',
        'language': 'ru',
        _levelKey: '85',
        'psygames_sudoku_best_nzt48': '85',
        _starsKey: '{"84":2}',
      });
      final reports = <Map<String, dynamic>>[];
      SessionReport.sink = (body) async =>
          reports.add(jsonDecode(body) as Map<String, dynamic>);
      addTearDown(() => SessionReport.sink = null);
      final state = await SharedState.open();
      await t.pumpWidget(
        MaterialApp(
          theme: appShellTheme(
            state,
            templateOverride: UiTemplate.aurora,
            brightness: theme,
          ),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(disableAnimations: reduce, accessibleNavigation: false),
            child: RepaintBoundary(key: _capture, child: child),
          ),
          home: SudokuScreen(state: state),
        ),
      );

      final firstCell = _key('cell_0_0');
      await _until(
        t,
        () => firstCell.evaluate().isNotEmpty && state.get(_resumeKey) != null,
        'the actual level 85 opens',
      );
      final gotIt = find.text(L.t('ctaGotIt')).hitTestable();
      if (gotIt.evaluate().isNotEmpty) {
        await t.tap(gotIt);
        await t.pumpAndSettle();
      }
      final board = _savedBoard(state);
      expect(board['level'], 85);
      expect(board['variant'], 'sandparity');
      final puzzle = board['puzzle'] as List;
      final solution = board['solution'] as List;
      final open = [
        for (var r = 0; r < 9; r++)
          for (var c = 0; c < 9; c++)
            if ((puzzle[r] as List)[c] == 0) (r, c, (solution[r] as List)[c]),
      ];
      expect(
        open.length,
        greaterThan(40),
        reason: 'complete a fresh board, not a seeded win',
      );
      for (final (r, c, v) in open) {
        final cell = _key('cell_${r}_$c').hitTestable();
        final key = _key('digit$v').hitTestable();
        expect(cell, findsOneWidget);
        expect(key, findsOneWidget);
        await t.tap(cell);
        await t.pump();
        await t.tap(key);
        await t.pump();
      }

      final overlay = _key('level-victory-overlay');
      final trail = _key('level-advance-trail');
      final synapse = _key('level-map-synapse');
      final win = Stopwatch()..start();
      await _until(
        t,
        () => overlay.evaluate().isNotEmpty,
        'the saved victory appears',
      );
      expect(_key('level-result-title'), findsOneWidget);
      expect(
        t.widget<Text>(_key('level-result-title')).data,
        L.f('levelDone', {'n': '85'}),
      );
      final award = _key('level-victory-earned-stars');
      expect(award, findsOneWidget);
      expect(t.widget<LevelAwardStars>(award).earned, 3);
      expect(
        _key('level-result-sparks'),
        reduce ? findsNothing : findsOneWidget,
      );
      expect(trail, findsNothing);
      final fromStore = await SharedState.open();
      expect(fromStore.get(_levelKey), '86');
      expect(jsonDecode(fromStore.get(_starsKey)!), {'84': 2, '85': 3});
      expect(reports, hasLength(1));
      expect(
        reports.single['details'],
        allOf(containsPair('level', 85), containsPair('errors', 0)),
      );
      await t.pump(const Duration(milliseconds: 380));
      expect(
        overlay,
        findsOneWidget,
        reason: 'victory does not flash for just a frame',
      );
      await _frame(t, '${theme.name}-win');

      await _until(
        t,
        () => trail.evaluate().isNotEmpty,
        'the shared map takes over',
      );
      final victoryMs = win.elapsedMilliseconds;
      expect(victoryMs, greaterThanOrEqualTo(1450));
      final journey = Stopwatch()..start();
      final node85 = _key('level-node-85');
      final node86 = _key('level-node-86');
      await _until(
        t,
        () => _key('level-map-synapse-frame-0').evaluate().isNotEmpty,
        'bundled Synapse sprite, not just its fallback',
      );
      expect(_key('level-stars-85'), findsOneWidget);
      expect(
        find.descendant(of: node86, matching: find.text('86')),
        findsOneWidget,
        reason: 'the saved destination cannot show a lock',
      );
      expect(
        _key('level-stars-86'),
        findsNothing,
        reason: 'unlocking 86 has not earned stars on it',
      );
      Offset relativeTo(Finder node) =>
          t.getCenter(synapse) - t.getCenter(node);
      final initial = relativeTo(reduce ? node86 : node85);
      expect(
        initial.dy.abs(),
        lessThan(18),
        reason: 'Synapse starts beside the relevant node',
      );
      if (reduce) {
        expect(
          _key('level-map-synapse-frame-1'),
          findsNothing,
          reason: 'no walk frames',
        );
        await t.pump(const Duration(milliseconds: 350));
        expect(
          relativeTo(node86),
          initial,
          reason: 'the accessible map stays still',
        );
        await _frame(t, 'dark-reduced-trail');
      } else {
        await _until(
          t,
          () => relativeTo(node85).dy < -32 && relativeTo(node86).dy > 16,
          'Synapse moves between nodes',
        );
        await _frame(t, 'light-walk');
        await _until(
          t,
          () => relativeTo(node86).dy.abs() < 12,
          'Synapse arrives at 86 before the map closes',
        );
        await t.pump(const Duration(milliseconds: 200));
        await _frame(t, 'light-arrival');
      }
      await _until(
        t,
        () =>
            trail.evaluate().isEmpty &&
            state.get(_resumeKey) != null &&
            _savedBoard(state)['level'] == 86 &&
            firstCell.evaluate().isNotEmpty,
        'the new playable board is actually dealt and saved',
      );
      final journeyMs = journey.elapsedMilliseconds;
      expect(journeyMs, greaterThanOrEqualTo(reduce ? 1150 : 2950));
      expect(overlay, findsNothing);
      expect(reports, hasLength(1), reason: 'one result, no double start');
      expect(jsonDecode(state.get(_starsKey)!), {'84': 2, '85': 3});
      debugPrint(
        'MOBILE_SUDOKU: ${theme.name} reduced=$reduce, ${open.length} inputs, 85→86, 3 saved stars, victory ${victoryMs}ms, trail ${journeyMs}ms',
      );
      await t.pumpWidget(const SizedBox());
    });
  }
}
