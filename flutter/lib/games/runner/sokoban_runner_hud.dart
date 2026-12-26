import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../shell/l10n.dart';
import '../puzzles/frame.dart';
import '../puzzles/sprite_atlas.dart';
import 'sokoban_runner.dart';

class SokobanRunnerHud extends StatefulWidget {
  const SokobanRunnerHud({
    super.key,
    required this.run,
    required this.ink,
    required this.onUndo,
  });

  final SokobanRunner run;
  final Color ink;
  final VoidCallback onUndo;

  @override
  State<SokobanRunnerHud> createState() => _SokobanRunnerHudState();
}

class _SokobanRunnerHudState extends State<SokobanRunnerHud> {
  Map<PuzzlePiece, ui.Image> _sprites = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final sprites = await loadPuzzleSprites('Sokoban');
    if (!mounted) {
      for (final image in sprites.values) {
        image.dispose();
      }
      return;
    }
    setState(() => _sprites = sprites);
  }

  @override
  void dispose() {
    for (final image in _sprites.values) {
      image.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final run = widget.run;
    final view = run.art?.viewport;
    final ratio = view == null
        ? run.boardSize.w / run.boardSize.h
        : view.width / view.height;
    final size = MediaQuery.sizeOf(context);
    final width = math.min(
      size.width - 40,
      math.min(size.height * .27 * ratio, 290.0),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: width,
          height: width / ratio,
          child: CustomPaint(
            key: const Key('runner-sokoban-board'),
            painter: PuzzlePainter(
              frame: run.frame,
              palette: run.colours,
              engineSize: run.boardSize,
              background: const Color(0xffc3ad9f),
              viewport: view,
              sokobanArt: run.art,
              sprites: _sprites,
            ),
          ),
        ),
        if (run.inTutorial)
          Text(
            L.t('runnerSokobanTry'),
            key: const Key('runner-sokoban-intro'),
            style: TextStyle(color: widget.ink),
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${L.t('runnerSokobanMoves')}: ${run.moves}',
              key: const Key('runner-sokoban-moves'),
              style: TextStyle(color: widget.ink),
            ),
            IconButton(
              key: const Key('runner-sokoban-undo'),
              tooltip: L.t('btn_undo'),
              color: widget.ink,
              onPressed: run.canUndo ? widget.onUndo : null,
              icon: const Icon(Icons.undo),
            ),
          ],
        ),
      ],
    );
  }
}
