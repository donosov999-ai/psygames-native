import 'logic_model.dart';
import 'logic_numbers.dart';
import 'logic_pieces.dart';
import 'logic_shapes.dart';

part 'logic_catalog.dart';

class DiogenLogicGame {
  const DiogenLogicGame(this.id, this.slug, this.nameKey, this.icon, this.parent);

  final String id, slug, nameKey, icon;
  final String? parent;

  String get route => '/games/$slug';
  String get ruleKey => '${nameKey}Rule';
  String get gameId => slug.replaceAll('-', '_');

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
