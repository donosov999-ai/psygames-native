import 'logic_model.dart';
import 'logic_numbers.dart';
import 'logic_pieces.dart';
import 'logic_shapes.dart';

part 'logic_catalog.dart';

class DiogenLogicGame {
  const DiogenLogicGame(
    this.id,
    this.slug,
    this.nameKey,
    this.icon,
    this.parent,
  );

  final String id, slug, nameKey, icon;
  final String? parent;

  String get route => '/games/$slug';
  String get ruleKey => '${nameKey}Rule';
  String get gameId => slug.replaceAll('-', '_');

  int get levelCount => switch (id) {
    '012' => 20,
    '027' || '083' || '060' || '093' || '096' || '105' || '124' => 5,
    _ => 10,
  };

  LogicPuzzle puzzleAt(int level) => level == 1
      ? puzzle
      : _course.putIfAbsent(
          (id, level),
          () => switch (id) {
            '016' || '081' || '096' || '105' => shapedLogicAt(id, level),
            '124' => MagicPiecesPuzzle(level: level),
            _ => numberedLogicAt(id, level),
          },
        );

  LogicPuzzle get puzzle => switch (id) {
    '001' => honeycomb,
    '003' => productSearch,
    '004' => abcSecond,
    '012' => crossSums,
    '015' => numberLocation,
    '016' => nurikabe,
    '027' => abcDiagonal,
    '029' => magicSums,
    '046' => squareDifferences,
    '050' => exactDifferences,
    '058' => figureDifferences,
    '060' => jigsawLatin,
    '081' => streetMap,
    '083' => abcHexagon,
    '093' => letterSums,
    '096' => ribbonPuzzle,
    '105' => cloudPuzzle,
    '113' => easySums,
    '124' => magicPieces,
    '135' => hexKakuro,
    _ => throw StateError('No Diogen board for $id'),
  };
}

final _course = <(String, int), LogicPuzzle>{};
