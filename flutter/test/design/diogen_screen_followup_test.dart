import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/authored_bank.dart';
import 'package:psygames_flutter/games/anagrams/letter_grids/model.dart';
import 'package:psygames_flutter/games/puzzles/mine_variants/hex_mine_loop.dart';
import 'package:psygames_flutter/games/word_connections/model.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/centered_game_field.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_map.dart';

import '../hex_mine_loop_test.dart' show contour;
import '../support/diogen_words_answers.dart' show solutions;
import '../support/spatial_frame_capture.dart';

const _out = String.fromEnvironment('DIOGEN_FOLLOWUP_FRAMES');

const _routes = {
  '028': '/games/word-connections',
  '043': '/games/math-slider?mode=paired-expressions',
  '052': '/games/anagrams?mode=links',
  '110': '/games/anagrams?mode=linked-grid',
  '122': '/games/puzzles?mode=Mines&variant=hex-mine-loop',
  '134': '/games/anagrams?mode=honeycomb',
};

void main() {
  testWidgets(
    'a solved legacy draft waits for Start and is invisible to the trail',
    (t) async {
      final shots = SpatialFrameCapture(t, _out);
      await shots.prepare();
      const route = '/games/word-connections';
      final board = (await loadWordConnections('ru')).first;
      final draft = 'psygames_word_connections_draft_nzt48_${board.id}';
      final saved = jsonEncode({
        for (final (i, symbol) in board.symbols.indexed) '${i + 1}': symbol,
      });
      final prefs = {
        'language': 'ru',
        'psygames_active_profile': 'nzt48',
        draft: saved,
      };
      const stars = 'psygames_word_connections_ru_stars___shared__';
      final guest = await shots.open(
        route,
        Brightness.light,
        initialPrefs: prefs,
        create: (s) {
          GamePreset.set({'ladderGame': 'words-trail', 'lvl': '1'});
          return HybridApp.native[route]!(s);
        },
      );
      final editable = Iterable<int>.generate(
        board.symbols.length,
        (i) => i + 1,
      ).firstWhere((i) => !board.clues.containsKey(i));
      final picker = find.byKey(ValueKey('connections-code-$editable'));
      expect(t.widget<Semantics>(picker).properties.label, '$editable · ?');
      expect(guest.get(stars), isNull);
      expect(guest.get(draft), saved);

      final personal = await shots.open(
        route,
        Brightness.light,
        initialPrefs: prefs,
        create: (s) {
          GamePreset.clear();
          return HybridApp.native[route]!(s);
        },
      );
      expect(personal.get(stars), isNull);
      await shots.tap('game-start');
      expect(personal.get(stars), contains('"1":3'));
      expect(personal.get(draft), '');
    },
  );
  for (final MapEntry(key: id, value: route) in _routes.entries) {
    testWidgets(
      '$id: phone layout uses the standard shell, no submission button',
      (t) async {
        final shots = SpatialFrameCapture(t, _out);
        await shots.prepare();
        await shots.open(
          route,
          Brightness.light,
          initialPrefs: const {'language': 'ru'},
        );
        expect(find.byKey(const Key('game-header-aurora')), findsOneWidget);
        expect(
          find.byKey(const Key('game-pause')).hitTestable(),
          findsOneWidget,
        );
        expect(find.text(L.t('check')), findsNothing);
        final field = find.byType(CenteredGameField);
        expect(field, findsOneWidget);
        final viewport = t
            .state<ScrollableState>(
              find
                  .descendant(of: field, matching: find.byType(Scrollable))
                  .first,
            )
            .position;
        if (viewport.maxScrollExtent == 0) {
          final content = t.widget<CenteredGameField>(field).child;
          expect(
            t.getCenter(find.byWidget(content)).dy,
            closeTo(t.getCenter(field).dy, 1),
          );
        }
        if (id == '134') {
          final cell = find
              .byWidgetPredicate(
                (w) =>
                    w is InkWell && w.key.toString().contains('letter-grid-'),
              )
              .first;
          expect(t.getSize(cell).width, greaterThanOrEqualTo(75));
        }
        if (_out.isNotEmpty) await shots.save('$id-play');
      },
    );
  }

  testWidgets(
    'connections setup has its own trail, then the last letter wins',
    (t) async {
      final shots = SpatialFrameCapture(t, _out);
      await shots.prepare();
      const route = '/games/word-connections';
      final state = await shots.open(
        route,
        Brightness.light,
        initialPrefs: const {'language': 'ru'},
        create: (s) {
          GamePreset.clear();
          return HybridApp.native[route]!(s);
        },
      );
      expect(find.byType(LevelSetupTrail), findsOneWidget);
      if (_out.isNotEmpty) await shots.save('028-setup');
      await shots.tap('game-start');
      expect(find.text(L.t('wordConnectionsRules')), findsNothing);
      final puzzle = (await loadWordConnections('ru')).first;
      final codes = [
        for (var i = 1; i <= puzzle.symbols.length; i++)
          if (!puzzle.clues.containsKey(i)) i,
      ];
      const key = 'psygames_word_connections_ru_stars___shared__';
      expect(codes.length, greaterThan(1));
      Future<void> pick(int code, int source) async {
        await shots.tap('connections-code-$code');
        await shots.tap('connections-letter-${puzzle.symbols[source - 1]}');
      }

      for (final (index, code) in codes.indexed) {
        // Exchange the last pair to construct a complete but incorrect mapping.
        final source = index == codes.length - 2
            ? codes.last
            : code == codes.last
            ? codes[codes.length - 2]
            : code;
        await pick(code, source);
      }
      expect(find.text(L.t('wordConnectionsRetry')), findsOneWidget);
      expect(state.get(key), isNull);
      if (_out.isNotEmpty) await shots.save('028-retry');
      for (final code in codes.skip(codes.length - 2)) {
        await pick(code, code);
      }
      expect(state.get(key), contains('"1":3'));
      if (_out.isNotEmpty) await shots.save('028-win');
    },
  );

  testWidgets('an incorrect word chain points at the broken link', (t) async {
    final shots = SpatialFrameCapture(t, _out);
    await shots.prepare();
    final state = await shots.open(
      _routes['052']!,
      Brightness.light,
      initialPrefs: const {'language': 'ru'},
    );
    final board = (await AuthoredAnagramBank.load('ru')).links.first;
    final rest = board.words.skip(board.clueCount).toList();
    const key = 'psygames_anagrams_links_ru_stars___shared__';
    expect(rest, hasLength(2));
    for (final word in rest.reversed) {
      await shots.tap('links-word-$word');
    }
    expect(find.byIcon(Icons.error_outline), findsWidgets);
    expect(state.get(key), isNull);
    if (_out.isNotEmpty) await shots.save('052-retry');
    for (var i = board.clueCount; i < board.words.length; i++) {
      await shots.tap('links-slot-$i');
    }
    for (final word in rest) {
      await shots.tap('links-word-$word');
    }
    expect(state.get(key), contains('"1":3'));
    if (_out.isNotEmpty) await shots.save('052-win');
  });

  for (final (id, mode, key) in [
    (
      '110',
      LetterGridMode.linked,
      'psygames_anagrams_linked_grid_ru_stars___shared__',
    ),
    (
      '134',
      LetterGridMode.honeycomb,
      'psygames_anagrams_honeycomb_ru_stars___shared__',
    ),
  ]) {
    testWidgets(
      '$id: a full wrong grid stays editable and the right last letter wins',
      (t) async {
        final shots = SpatialFrameCapture(t, _out);
        await shots.prepare();
        final state = await shots.open(
          _routes[id]!,
          Brightness.light,
          initialPrefs: const {'language': 'ru'},
        );
        final bank = await AuthoredAnagramBank.load('ru');
        final puzzle =
            (mode == LetterGridMode.linked ? bank.linked : bank.honeycomb)
                .first;
        final answer = solutions(
          puzzle,
          mode,
          0,
          puzzle.givens,
          puzzle.words,
        ).single;
        final moves = answer.entries
            .where((e) => !puzzle.givens.containsKey(e.key))
            .toList();
        Future<void> fill(GridCell cell, String value) async {
          await shots.tap('letter-grid-${cell.x}-${cell.y}');
          final tile = find.widgetWithText(ActionChip, value);
          await t.ensureVisible(tile);
          await t.tap(tile);
          await t.pumpAndSettle();
        }

        for (final e in moves.take(moves.length - 1)) {
          await fill(e.key, e.value);
        }
        final last = moves.last;
        final other = puzzle.words
            .expand(puzzle.tilesFor)
            .firstWhere((letter) => letter != last.value);
        await fill(last.key, other);
        final retry = mode == LetterGridMode.linked
            ? 'letterGridRetry'
            : 'incorrect';
        expect(find.text(L.t(retry)), findsOneWidget);
        expect(state.get(key), isNull);
        if (_out.isNotEmpty) await shots.save('$id-retry');
        await fill(last.key, last.value);
        expect(state.get(key), contains('"1":3'));
        if (_out.isNotEmpty) await shots.save('$id-win');
      },
    );
  }

  testWidgets(
    'mine loop stays neutral while open, then credits the closing edge',
    (t) async {
      final shots = SpatialFrameCapture(t, _out);
      await shots.prepare();
      final state = await shots.open(_routes['122']!, Brightness.light);
      const key = 'psygames_hex_mine_loop_stars___shared__';
      await shots.tap('hex-mines-cell--1-1');
      await shots.tap('hex-mines-cell-0-0');
      await shots.tap('hex-mines-edge-mode');
      final edges = contour({(0, 0), (1, 0)}).toList();
      Future<void> edge(HexEdge e) => shots.tap(
        'hex-mines-edge-${e.$1.$1},${e.$1.$2}:${e.$2.$1},${e.$2.$2}',
      );
      for (final e in edges.take(edges.length - 1)) {
        await edge(e);
      }
      expect(find.byKey(const ValueKey('hex-mines-improve')), findsNothing);
      expect(state.get(key), isNull);
      if (_out.isNotEmpty) await shots.save('122-open');
      await edge(edges.last);
      expect(find.byKey(const ValueKey('hex-mines-solved')), findsOneWidget);
      expect(state.get(key), contains('"1":3'));
      if (_out.isNotEmpty) await shots.save('122-win');
    },
  );

  testWidgets('the last symbol wins, a partial expression is not an error', (
    t,
  ) async {
    final shots = SpatialFrameCapture(t, _out);
    await shots.prepare();
    final state = await shots.open(_routes['043']!, Brightness.light);
    const key = 'psygames_paired_expressions_stars___shared__';
    final tokens = '?-??+?*?'.split('');
    Future<void> token(String s) =>
        shots.tap(s == '?' ? 'paired-next-digit' : 'paired-symbol-$s');
    for (final s in tokens.take(tokens.length - 1)) {
      await token(s);
    }
    expect(state.get(key), isNull);
    expect(find.byKey(const ValueKey('paired-invalid')), findsNothing);
    if (_out.isNotEmpty) await shots.save('043-in-progress');
    await token(tokens.last);
    expect(find.byKey(const ValueKey('paired-solved')), findsOneWidget);
    expect(state.get(key), contains('"1":3'));
    if (_out.isNotEmpty) await shots.save('043-win');
  });
}
