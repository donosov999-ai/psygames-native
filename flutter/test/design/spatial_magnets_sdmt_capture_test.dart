import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/diogen/game.dart';
import 'package:psygames_flutter/games/puzzles/board_surface.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/puzzles/frame.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/games/sdmt/model.dart';
import 'package:psygames_flutter/games/sdmt/screen.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/game_colors.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';

import '../support/spatial_frame_capture.dart';

const _output = String.fromEnvironment('SPATIAL_MAGNETS_SDMT_CAPTURE_DIR');
const _ordinary = '/games/puzzles?mode=Magnets';

void main() {
  final library = File(
    '${Directory.current.path}/build/tatham/${TathamEngine.libraryName}',
  );

  setUp(() {
    final effects = LevelResult.effects;
    LevelResult.effects = false;
    addTearDown(() => LevelResult.effects = effects);
    LevelLadder.newScreen();
  });

  test('magnet symbols contrast; only conflict strokes get separate ink', () {
    const glyph = OpRect(9, 13, 7, 3, 4);
    const clue = OpText(3, 3, 8, 3, 4, '2');
    const fill = OpRect(2, 3, 13, 17, 9);
    final frame = styleMagnetFrame(const PuzzleFrame([glyph, clue, fill], []));
    final glyphRole = (frame.ops.first as OpRect).colour;
    expect(glyphRole, isNot(4));
    expect(frame.ops.skip(1), [clue, fill]);
    double contrast(Color a, Color b) {
      final l = a.computeLuminance(), r = b.computeLuminance();
      return (math.max(l, r) + .05) / (math.min(l, r) + .05);
    }

    for (final brightness in Brightness.values) {
      final colors = puzzleBoardSurface('Magnets', Colors.white, brightness);
      expect(colors[8], MagnetPolePalette.negative);
      expect(colors[9], MagnetPolePalette.positive);
      for (final fill in [7, 8, 9]) {
        expect(contrast(colors[0]!, colors[fill]!), greaterThanOrEqualTo(4.5));
        expect(
          contrast(colors[glyphRole]!, colors[fill]!),
          greaterThanOrEqualTo(4.5),
        );
      }
    }
  });

  for (final (brightness, suffix) in [
    (Brightness.light, 'light'),
    (Brightness.dark, 'dark-312'),
  ]) {
    Future<SpatialFrameCapture> ready(WidgetTester t) async {
      final shots = SpatialFrameCapture(t, _output);
      await shots.prepare();
      if (brightness == Brightness.dark) {
        t.view.physicalSize = const Size(312, 690);
      }
      return shots;
    }

    testWidgets('strip magnets can pair and place either pole · $suffix', (
      t,
    ) async {
      final shots = await ready(t);
      final state = await shots.open('/games/strip-magnets', brightness);
      final key = DiogenGame.stripMagnets.gameId;
      final store = SharedLevelStore(state);
      Future<void> cell(int n) => shots.tap('diogen-cell-$n');
      await cell(2);
      await cell(3);
      await cell(0);
      await cell(1);
      await shots.tap('diogen-mark-2');
      await cell(2);
      await shots.tap('diogen-mark-1');
      await cell(3);
      await shots.tap('diogen-mark-0');
      await cell(0);
      await cell(1);
      expect(await store.readStars(key), isEmpty);
      expect(find.byKey(const Key('diogen-check')), findsNothing);
      for (final (cell, icon, color) in [
        (2, Icons.remove_rounded, MagnetPolePalette.negative),
        (3, Icons.add_rounded, MagnetPolePalette.positive),
      ]) {
        final sign = find.byKey(ValueKey('strip-magnet-sign-$cell'));
        expect(
          find.descendant(of: sign, matching: find.byIcon(icon)),
          findsOneWidget,
        );
        final materials = find.ancestor(
          of: sign,
          matching: find.byType(Material),
        );
        expect(
          t.widgetList<Material>(materials).any((w) => w.color == color),
          isTrue,
        );
      }
      if (_output.isNotEmpty) await shots.save('strip-magnets-$suffix');
    });

    testWidgets('ordinary magnets: real engine builds a split bar · $suffix', (
      t,
    ) async {
      expect(
        library.existsSync(),
        isTrue,
        reason: 'Build host Tatham before taking evidence.',
      );
      final shots = await ready(t);
      await shots.open(
        _ordinary,
        brightness,
        create: (state) => PuzzlesScreen(
          state: state,
          mode: 'Magnets',
          libraryPath: library.path,
          seed: 20261011,
        ),
      );
      final board = find.byKey(const Key('board'));
      final found = find.descendant(
        of: board,
        matching: find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is PuzzlePainter,
        ),
      );
      final painter = t.widget<CustomPaint>(found).painter! as PuzzlePainter;
      final rect = t.getRect(board);
      final view = PuzzleViewport.fit(
        rect.size,
        painter.engineSize,
        painter.viewport,
      );
      final engine = PuzzlesScreen.debugEngine!;
      final tile = painter.frame.ops.whereType<OpRect>().firstWhere(
        (r) => r.colour == 2 && r.w >= 24 && r.h >= 24,
      );
      final at = Offset(tile.x + 12, tile.y + 12);
      final before = engine.statePos;
      await t.tapAt(rect.topLeft + view.origin + at * view.scale);
      await t.pumpAndSettle();
      expect(engine.statePos, greaterThan(before));
      final art = t.widget<CustomPaint>(found).painter! as PuzzlePainter;
      final fills = art.frame.ops
          .whereType<OpRect>()
          .map((r) => r.colour)
          .toSet();
      expect(fills, containsAll([8, 9]));
      expect(art.surfaceColours[8], MagnetPolePalette.negative);
      expect(art.surfaceColours[9], MagnetPolePalette.positive);
      expect(engine.status, 0);
      if (_output.isNotEmpty) await shots.save('ordinary-magnets-$suffix');
    }, skip: _output.isEmpty && !library.existsSync());

    testWidgets(
      'SDMT legend and digits stay distinct from calculator · $suffix',
      (t) async {
        final shots = await ready(t);
        final state = await shots.open(
          '/games/sdmt',
          brightness,
          create: (s) => SdmtScreen(
            state: s,
            rnd: createRng('sdmt-reference'),
            seconds: 8,
          ),
          initialPrefs: {'psygames_sdmt_level_nzt48': '13'},
        );
        final release = holdGame();
        try {
          final pad = find.byKey(const Key('пад'));
          final legend = find.byKey(const Key('легенда'));
          final stim = find.byKey(const Key('стимул'));
          expect(legend.hitTestable(), findsOneWidget);
          expect(t.getRect(legend).bottom, lessThan(t.getRect(stim).top));
          expect(t.getRect(stim).bottom, lessThan(t.getRect(pad).top));
          expect(find.byKey(const Key('легенда8')), findsOneWidget);
          expect(find.byKey(const Key('цифра9')).hitTestable(), findsOneWidget);
          expect(find.byKey(const Key('диоген-check')), findsNothing);
          expect(await SharedLevelStore(state).readStars('sdmt'), isEmpty);
          if (_output.isNotEmpty) await shots.save('sdmt-reference-$suffix');
        } finally {
          release();
          await t.pumpWidget(const SizedBox.shrink());
        }
      },
    );
  }
}
