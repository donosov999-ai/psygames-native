import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../shell/board_tile_style.dart';
import '../../shell/setup_scroll.dart';
import 'board_surface.dart';
import 'frame.dart';
import 'setup_examples.dart';
import 'sprite_atlas.dart';

/// Displays the current step using the game's own painter and bundled data;
/// it does not instantiate the game, its engine or its progress controller.
class PuzzleSetupPreview extends StatefulWidget {
  const PuzzleSetupPreview({
    super.key,
    required this.mode,
    required this.engineName,
    required this.params,
    required this.art,
    required this.fallback,
  });

  final String mode, engineName, params;
  final String? art;
  final Widget fallback;

  @override
  State<PuzzleSetupPreview> createState() => _PuzzleSetupPreviewState();
}

class _PuzzleSetupPreviewState extends State<PuzzleSetupPreview> {
  late final _examples = PuzzleSetupExamples.load(widget.mode, rootBundle);
  Map<PuzzlePiece, ui.Image> _sprites = const {};

  @override
  void initState() {
    super.initState();
    unawaited(_loadSprites());
  }

  Future<void> _loadSprites() async {
    final sprites = await loadPuzzleSprites(widget.engineName);
    if (!mounted) {
      for (final image in sprites.values) {
        image.dispose();
      }
    } else if (sprites.isNotEmpty) {
      setState(() => _sprites = sprites);
    }
  }

  @override
  void dispose() {
    for (final image in _sprites.values) {
      image.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<PuzzleSetupExamples>(
    future: _examples,
    builder: (context, snapshot) {
      final examples = snapshot.data;
      final board = examples?.forParams(widget.params);
      final numbers = puzzleNumberedTiles(widget.engineName);
      return GameSetupPreview(
        key: const Key('hub-mode-home-preview'),
        art: board == null ? widget.art : null,
        fallback: board == null
            ? widget.fallback
            : IgnorePointer(
                child: CustomPaint(
                  key: const Key('puzzle-setup-board'),
                  size: Size.infinite,
                  painter: PuzzlePainter(
                    frame: board.frame,
                    palette: examples!.palette,
                    engineSize: board.size,
                    background: Theme.of(context).colorScheme.surface,
                    surfaceColours: puzzleSurfaceColours(
                      context,
                      widget.engineName,
                    ),
                    fontFamily: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.fontFamily,
                    numberedTileMode: numbers,
                    numberedTiles: numbers == null
                        ? null
                        : BoardTileStyle.of(context),
                    sprites: _sprites,
                    spriteStamps: puzzleSpriteStamps(
                      board.frame,
                      widget.engineName,
                    ),
                  ),
                ),
              ),
      );
    },
  );
}
