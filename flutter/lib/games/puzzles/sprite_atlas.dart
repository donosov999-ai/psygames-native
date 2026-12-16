import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/services.dart';

enum PuzzlePiece { tree, tent, ghost, vampire, zombie, slideWood, sokobanStone }

PuzzlePiece? undeadPiece(int monster) => switch (monster) {
  1 => PuzzlePiece.ghost,
  2 => PuzzlePiece.vampire,
  4 => PuzzlePiece.zombie,
  _ => null,
};

Future<Map<PuzzlePiece, ui.Image>> loadPuzzleSprites(String mode) async {
  final pieces = switch (mode) {
    'Slide' => [PuzzlePiece.slideWood],
    'Sokoban' => [PuzzlePiece.sokobanStone],
    'Tents' => [PuzzlePiece.tree, PuzzlePiece.tent],
    'Undead' => [PuzzlePiece.ghost, PuzzlePiece.vampire, PuzzlePiece.zombie],
    _ => const <PuzzlePiece>[],
  };
  final images = <PuzzlePiece, ui.Image>{};
  for (final piece in pieces) {
    try {
      final data = await rootBundle.load(
        'assets/puzzle_pieces/${piece.name}.png',
      );
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      try {
        images[piece] = (await codec.getNextFrame()).image;
      } finally {
        codec.dispose();
      }
    } on FlutterError {
      // A missing bundle asset has the same fallback as a decode failure.
    } on Exception {
      // The original game symbols remain available if an image fails to load.
    }
  }
  return images;
}

void paintPuzzlePiece(ui.Canvas canvas, ui.Image image, ui.Rect box) {
  canvas.drawImageRect(
    image,
    ui.Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
    box,
    ui.Paint()..filterQuality = ui.FilterQuality.medium,
  );
}
