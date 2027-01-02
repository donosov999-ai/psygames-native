import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/faces_names/model.dart';
import 'package:psygames_flutter/games/faces_names/screen.dart';
import 'package:psygames_flutter/games/memory_palace/model.dart';
import 'package:psygames_flutter/games/memory_palace/screen.dart';
import 'package:psygames_flutter/games/word_pairs/model.dart';
import 'package:psygames_flutter/games/word_pairs/screen.dart';
import 'package:psygames_flutter/shell/level_result.dart';

import '../support/spatial_frame_capture.dart';

const _out = String.fromEnvironment('MNEMONICS_CAPTURE_DIR');

void main() {
  for (final size in [const Size(402, 874), const Size(312, 680)]) {
    for (final brightness in Brightness.values) {
      final viewport =
          '${size.width.toInt()}x${size.height.toInt()}-${brightness.name}';
      for (final (id, route, play) in [
        ('events', '/games/word-pairs', _events),
        ('household', '/games/memory-palace', _household),
        ('written', '/games/faces-names', _written),
      ]) {
        testWidgets('$id $viewport: stock and authored practice', (
          tester,
        ) async {
          final shots = SpatialFrameCapture(tester, _out);
          await shots.prepare();
          tester.view.physicalSize = size;
          for (final practice in [false, true]) {
            final variant = practice ? 'practice' : 'stock';
            await shots.open(
              route,
              brightness,
              autoStart: false,
              create: switch (id) {
                'household' => (state) => MemoryPalaceScreen(
                  state: state,
                  content: MemoryPalaceContent.fromJsonString(
                    File('assets/memory-palace.json').readAsStringSync(),
                  ),
                ),
                'written' => (state) => FacesNamesScreen(
                  state: state,
                  library: FacesNamesLibrary.fromJsonString(
                    File('assets/faces-names.json').readAsStringSync(),
                  ),
                ),
                _ => null,
              },
            );
            await play(shots, '$id-$viewport-$variant', practice);
          }
        }, skip: _out.isEmpty);
      }
    }
  }
}

Finder _key(String id) => find.byKey(ValueKey(id));

Future<void> _tap(WidgetTester tester, Finder target) async {
  expect(target, findsOneWidget);
  await tester.ensureVisible(target);
  expect(target.hitTestable(), findsOneWidget);
  await tester.tap(target);
  await tester.pump();
}

Future<void> _chooseEntry(SpatialFrameCapture shots, String id) async => _tap(
  shots.tester,
  find.descendant(of: _key(id), matching: find.byType(OutlinedButton)),
);

(Rect, Rect) _layout(WidgetTester tester) =>
    (tester.getRect(_key('game-field')), tester.getRect(_key('game-pause')));

void _stable(WidgetTester tester, (Rect, Rect) before) {
  final after = _layout(tester);
  expect(after.$2, before.$2, reason: 'The pause target stays in the footer.');
  expect(
    after.$1.bottom,
    closeTo(before.$1.bottom, .01),
    reason: 'The input slot stays reserved during active phases.',
  );
}

Future<void> _events(
  SpatialFrameCapture shots,
  String label,
  bool practice,
) async {
  final t = shots.tester;
  if (practice) {
    await _chooseEntry(shots, 'wp-events-practice');
  } else {
    await shots.tap('wp-start');
  }
  final state = t.state(find.byType(WordPairsScreen)) as dynamic;
  final round = state.session as WordPairsSession;
  await shots.save('$label-1-study');
  final layout = _layout(t);
  await shots.tap('wp-check');
  if (practice) _stable(t, layout);
  await shots.tap('wp-left-${round.pairs.first.id}');
  await shots.save('$label-2-recall');
  await _tap(t, _key('wp-right-${round.pairs[1].right}'));
  expect(round.errors, 1);
  await shots.save('$label-3-error', settleArt: false);
  if (!practice) return;

  await t.pump(const Duration(milliseconds: 650));
  for (final pair in round.pairs) {
    await shots.tap('wp-left-${pair.id}');
    await shots.tap('wp-right-${pair.right}');
    await t.pump(const Duration(milliseconds: 650));
  }
  expect(find.byType(LevelResult), findsOneWidget);
  await shots.save('$label-4-result');
}

Future<void> _household(
  SpatialFrameCapture shots,
  String label,
  bool practice,
) async {
  final t = shots.tester;
  if (practice) {
    await _chooseEntry(shots, 'mp-household-practice');
  } else {
    await shots.tap('mp-start');
  }
  final state = t.state(find.byType(MemoryPalaceScreen)) as dynamic;
  final round = state.session as MemoryPalaceSession;
  await shots.tap('mp-to-place');
  final items = round.round.targetItems;
  for (final (index, item) in items.indexed) {
    await _tap(t, _key('item-${item.id}'));
    await shots.tap('locus-$index');
  }
  final layout = _layout(t);
  await shots.tap('mp-confirm');
  if (practice) {
    _stable(t, layout);
    expect(
      find.descendant(of: _key('game-bar-aurora'), matching: _key('mp-to-recall')),
      findsOneWidget,
    );
  }
  expect(
    _key('household-art-${items.first.id}'),
    practice ? findsWidgets : findsNothing,
  );
  await shots.save('$label-1-study');
  await shots.tap('mp-to-recall');
  if (practice) {
    _stable(t, layout);
    expect(round.round.recallCandidates, hasLength(7));
    for (final item in round.round.recallCandidates) {
      final tile = _key('candidate-${item.id}');
      expect(tile.hitTestable(), findsOneWidget, reason: item.id);
      expect(
        find.descendant(of: tile, matching: _key('household-art-${item.id}')),
        findsOneWidget,
      );
    }
  }
  await shots.save('$label-2-recall');
  await _tap(t, _key('candidate-${items[1].id}'));
  expect(round.forwardResponses.single, items[1].id);
  await shots.save('$label-3-error', settleArt: false);
  if (!practice) return;

  await t.pump(const Duration(milliseconds: 650));
  for (final item in [items.first, ...items.skip(2)]) {
    await shots.tap('candidate-${item.id}');
    await t.pump(const Duration(milliseconds: 650));
  }
  await shots.tap('mp-to-reverse');
  _stable(t, layout);
  for (final item in items.reversed) {
    await shots.tap('candidate-${item.id}');
    await t.pump(const Duration(milliseconds: 650));
  }
  expect(round.result?.forwardLocationAccuracy, .6);
  expect(round.result?.reverseLocationAccuracy, 1);
  expect(find.byType(LevelResult), findsOneWidget);
  await shots.save('$label-4-result');
}

Future<void> _written(
  SpatialFrameCapture shots,
  String label,
  bool practice,
) async {
  final t = shots.tester;
  if (practice) {
    await _chooseEntry(shots, 'fn-written-practice');
  } else {
    await shots.tap('fn-start');
  }
  final lib = FacesNamesLibrary.fromJsonString(
    File('assets/faces-names.json').readAsStringSync(),
  );
  final puzzle = generateFacesNamesPuzzle(
    lib,
    practice ? 'written-names-0' : 'faces-names-1',
    1,
  );
  await shots.save('$label-1-study');
  final layout = _layout(t);
  for (final _ in puzzle.studiedPersonIds) {
    await shots.tap('fn-next');
  }
  for (final prompt in puzzle.interferencePrompts) {
    await shots.tap('sum-${prompt.answer}');
    await t.pump(const Duration(milliseconds: 650));
  }
  final first = puzzle.trials.first;
  await shots.tap('face-${first.targetPersonId}');
  if (practice) _stable(t, layout);
  await shots.save('$label-2-recall');
  if (!practice) {
    final wrong = first.namePersonIds.firstWhere(
      (id) => id != first.targetPersonId,
    );
    await _tap(t, _key('name-$wrong'));
    await shots.save('$label-3-error', settleArt: false);
    return;
  }

  await t.enterText(_key('fn-written-name'), '??');
  await t.pump();
  await _tap(t, _key('fn-written-submit'));
  expect(_key('answer-feedback-center-bad'), findsOneWidget);
  await shots.save('$label-3-error', settleArt: false);
  await t.pump(const Duration(milliseconds: 650));
  for (final trial in puzzle.trials.skip(1)) {
    await shots.tap('face-${trial.targetPersonId}');
    final person = puzzle.person(trial.targetPersonId)!;
    await t.enterText(
      _key('fn-written-name'),
      person.script('ru') ?? person.name,
    );
    await t.pump();
    await shots.tap('fn-written-submit');
    await t.pump(const Duration(milliseconds: 650));
  }
  expect(find.byType(LevelResult), findsOneWidget);
  await shots.save('$label-4-result');
}
