import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/logical_fleet/model.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';

import 'support/spatial_frame_capture.dart';

const _inventory = String.fromEnvironment('DIOGEN_QUEUE_INVENTORY');
const _output = String.fromEnvironment('DIOGEN_QUEUE_FRAMES');
const _selected = String.fromEnvironment('DIOGEN_QUEUE_NUMBERS');
const _narrow = bool.fromEnvironment('DIOGEN_QUEUE_NARROW');
const _prefs = {
  'language': 'ru',
  'psygames_first_run_done': '1',
  'psygames_active_profile': 'nzt48',
  'psygames_sound_enabled': 'false',
};

void main() {
  if (_inventory.isEmpty || _output.isEmpty || _selected.isEmpty) {
    for (final (mode, solution, id) in [
      ('approximate-pi', '(0+5)/(482-369)*71', 'approximate_pi'),
      ('arithmetic-target', '-1997+1999+2003', 'arithmetic_target'),
    ]) {
      testWidgets('$mode credits a complete expression on the last key', (
        tester,
      ) async {
        final capture = SpatialFrameCapture(tester, '');
        await capture.prepare();
        final state = await capture.open(
          '/games/math-slider?mode=$mode',
          Brightness.light,
          initialPrefs: _prefs,
        );
        expect(find.text('Проверить'), findsNothing);
        await _enterSolution(tester, solution);
        expect((await SharedLevelStore(state).readStars(id))[1], 3);
      });
    }
    return;
  }
  TathamEngine.debugLibraryPath =
      '${Directory.current.path}/build/tatham/libtatham.dylib';
  final inventory = jsonDecode(File(_inventory).readAsStringSync()) as Map;
  final items = (inventory['reviewQueue'] as List)
      .cast<Map<String, dynamic>>()
      .toList();
  final selected = _selected.split(',').toSet();
  final captured = items.where((item) => selected.contains(item['reviewNo']));
  if (captured.length != selected.length) {
    throw StateError('An unknown or duplicate review number was requested');
  }

  for (final item in captured) {
    final id = item['reviewNo'] as String;
    final route = item['route'] as String;
    testWidgets('$id ${item['title']}', (tester) async {
      final capture = SpatialFrameCapture(tester, _output);
      await capture.prepare();
      if (_narrow) {
        tester.view.physicalSize = const Size(312, 680);
      }
      final uri = Uri.parse(route);
      final create = HybridApp.native[route] ?? HybridApp.native[uri.path];
      expect(create, isNotNull);
      await capture.open(
        route,
        Brightness.light,
        initialPrefs: _prefs,
        create: (state) {
          GamePreset.set({'auto': '1', ...uri.queryParameters});
          return create!(state);
        },
      );
      if (uri.path == '/games/logical-fleet' && uri.hasQuery) {
        final picker = find.byWidgetPredicate(
          (w) => w is DropdownButton<FleetMode>,
        );
        await tester.tap(picker.hitTestable());
        await tester.pumpAndSettle();
        final row = find.byKey(ValueKey('puzzle-cover-$id')).hitTestable();
        expect(row, findsWidgets);
        await tester.tap(row.last);
        await tester.pumpAndSettle();
      }
      for (final key in ['game-rules-close', 'level-rule-ok']) {
        final close = find.byKey(ValueKey(key)).hitTestable();
        if (close.evaluate().length == 1) {
          await tester.tap(close);
          await tester.pump(const Duration(milliseconds: 400));
        }
      }
      expect(find.byType(GameShell), findsWidgets);
      expect(tester.takeException(), isNull);
      if (id == '079' || id == '139') {
        expect(find.text('Проверить'), findsNothing);
        expect(
          find.byKey(const ValueKey('challenge-token-0')).hitTestable(),
          findsOneWidget,
        );
      }
      await capture.save('$id-play');
      if (id == '066') {
        final zero = find.byKey(const ValueKey('number-neighbors-digit-0'));
        final erase = find.byKey(const ValueKey('number-neighbors-erase'));
        final five = find.byKey(const ValueKey('number-neighbors-digit-5'));
        expect(zero.hitTestable(), findsOneWidget);
        expect(erase.hitTestable(), findsOneWidget);
        expect(tester.getCenter(zero).dy, tester.getCenter(erase).dy);
        expect(
          tester.getCenter(zero).dy,
          greaterThan(tester.getCenter(five).dy),
        );
        await capture.tap('number_neighbors-cell-0');
        expect(find.text('1/14'), findsOneWidget);
        await capture.tap('number-neighbors-erase');
        await capture.tap('number_neighbors-cell-0');
        expect(find.text('0/14'), findsOneWidget);
        const solution = [-1, 4, 5, 3, 4, 7, 8, 5, 5, 8, 7, 4, 3, 5, 4, -1];
        for (final (i, value) in solution.indexed) {
          if (value < 0) continue;
          await capture.tap('number-neighbors-digit-$value');
          await capture.tap('number_neighbors-cell-$i');
        }
        expect(
          find.byKey(const ValueKey('number-neighbors-erase')),
          findsNothing,
        );
        await capture.save('$id-won');
      }
      if (id == '069') {
        await capture.tap('domino-balance-cell-12');
        expect(
          find.byKey(const ValueKey('domino-balance-rotate')).hitTestable(),
          findsOneWidget,
        );
        await capture.tap('domino-balance-rotate');
        await capture.tap('domino-balance-flip');
        await capture.save('$id-active');
        await capture.tap('domino-balance-rotate');
        await capture.tap('domino-balance-cell-2');
        expect(find.text('Все суммы равны'), findsOneWidget);
        await capture.save('$id-won');
      }
      if (id == '077') {
        expect(
          find.byKey(const ValueKey('digit1')).hitTestable(),
          findsOneWidget,
        );
        await capture.tap('digit1');
        final cell = find.byKey(const Key('cell_0_0'));
        expect(
          find.descendant(of: cell, matching: find.text('1')),
          findsOneWidget,
        );
        await capture.tap('erase');
        expect(
          find.descendant(of: cell, matching: find.text('1')),
          findsNothing,
        );
        final notes = find.text('Пометки').hitTestable();
        expect(notes, findsOneWidget);
        await tester.tap(notes);
        await tester.pumpAndSettle();
        await capture.tap('digit1');
        expect(find.byKey(const Key('marks_0_0')), findsOneWidget);
        await capture.save('$id-active');
      }
      if (id == '078') {
        for (final key in [
          'observer-length-3',
          'observer-heading-right',
          'observer-heading-down',
        ]) {
          expect(find.byKey(ValueKey(key)).hitTestable(), findsOneWidget);
        }
        await capture.tap('observer-length-3');
        await capture.tap('observer-heading-down');
        await capture.tap('observer-point-0-1');
        await capture.tap('observer-point-0-4');
        await capture.save('$id-active');
      }
      if (id == '079' || id == '139') {
        final answer = id == '079' ? '(0+5)/(482-369)*71' : '-1997+1999+2003';
        await _enterSolution(tester, answer);
        await capture.save('$id-won');
      }
      if (id == '038') {
        await capture.tap('lamps-switch-0');
        await capture.tap('lamps-wait');
        await capture.tap('lamps-wait');
        await capture.tap('lamps-switch-0');
        await capture.tap('lamps-switch-2');
        await capture.tap('lamps-inspect');
        expect(find.byKey(const ValueKey('lamps-lit-halo')), findsOneWidget);
        await capture.save('$id-lit');
      }
    }, timeout: const Timeout(Duration(seconds: 30)));
  }
}

Future<void> _enterSolution(WidgetTester tester, String answer) async {
  final solved = find.byKey(const ValueKey('challenge-solved'));
  for (final token in answer.split('')) {
    expect(solved, findsNothing);
    final key = find.byKey(ValueKey('challenge-token-$token'));
    await tester.ensureVisible(key);
    await tester.tap(key);
    await tester.pump();
  }
  await tester.pumpAndSettle();
  expect(solved, findsOneWidget);
}
