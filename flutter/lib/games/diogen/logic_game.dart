import '../arithmetic_square/deals.dart';
import '../kakurasu/deals.dart';
import '../kakuro/deals.dart';
import '../largest_number/deals.dart';
import '../products/deals.dart';
import '../darts/deals.dart';
import '../dice_poker/deals.dart';
import '../summon/deals.dart';
import '../tomtom/deals.dart';
import '../numeric_pyramid/deals.dart';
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
    'WW-011' => kakurasuCourse.length,
    'WW-041' => arithmeticSquareCourse.length,
    'WW-046' => balancedParityCourse.length,
    'WW-221' => numericPyramidCourse.length,
    'WW-074' => dartsCourse.length,
    'WW-076' => dicePokerCourse.length,
    'WW-220' => productsCourse.length,
    'WW-152' => kakuroCourse.length,
    'WW-166' => largestNumberCourse.length,
    'WW-267' => summonCourse.length,
    'WW-278' => tomTomCourse.length,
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
            'WW-011' => kakurasuCourse[level - 1],
            'WW-041' => arithmeticSquareCourse[level - 1],
            'WW-046' => balancedParityCourse[level - 1],
            'WW-221' => numericPyramidCourse[level - 1],
            'WW-074' => dartsCourse[level - 1],
            'WW-076' => dicePokerCourse[level - 1],
            'WW-220' => productsCourse[level - 1],
            'WW-152' => kakuroCourse[level - 1],
            'WW-166' => largestNumberCourse[level - 1],
            'WW-267' => summonCourse[level - 1],
            'WW-278' => tomTomCourse[level - 1],
            '124' => MagicPiecesPuzzle(level: level),
            _ => numberedLogicAt(id, level),
          },
        );

  LogicPuzzle get puzzle => switch (id) {
    'WW-011' => kakurasuCourse.first,
    'WW-041' => arithmeticSquareCourse.first,
    'WW-046' => balancedParityCourse.first,
    'WW-221' => numericPyramidCourse.first,
    'WW-074' => dartsCourse.first,
    'WW-076' => dicePokerCourse.first,
    'WW-220' => productsCourse.first,
    'WW-152' => kakuroCourse.first,
    'WW-166' => largestNumberCourse.first,
    'WW-267' => summonCourse.first,
    'WW-278' => tomTomCourse.first,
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

const kakurasuGame = DiogenLogicGame(
  'WW-011',
  'kakurasu',
  'worldKakurasu',
  'grid',
  '/games/counter',
);

const arithmeticSquareGame = DiogenLogicGame(
  'WW-041',
  'arithmetic-square',
  'worldArithmeticSquare',
  'calculator',
  '/games/math-slider',
);

const dartsGame = DiogenLogicGame(
  'WW-074',
  'darts',
  'worldDarts',
  'radio',
  '/games/counter',
);

const dicePokerGame = DiogenLogicGame(
  'WW-076',
  'dice-poker',
  'worldDicePoker',
  'grid',
  '/games/math-slider',
);

const productsGame = DiogenLogicGame(
  'WW-220',
  'products',
  'worldProducts',
  'calculator',
  '/games/counter',
);

const kakuroGame = DiogenLogicGame(
  'WW-152',
  'kakuro',
  'worldKakuro',
  'grid',
  '/games/counter',
);

const largestNumberGame = DiogenLogicGame(
  'WW-166',
  'largest-number',
  'worldLargestNumber',
  'grid',
  '/games/counter',
);

const summonGame = DiogenLogicGame(
  'WW-267',
  'summon',
  'worldSummon',
  'calculator',
  '/games/counter',
);

const tomTomGame = DiogenLogicGame(
  'WW-278',
  'tomtom',
  'worldTomTom',
  'calculator',
  '/games/math-slider',
);

const balancedParityGame = DiogenLogicGame(
  'WW-046',
  'balanced-parity',
  'worldBalancedParity',
  'grid',
  '/games/math-slider',
);

const numericPyramidGame = DiogenLogicGame(
  'WW-221',
  'number-pyramid',
  'worldNumberPyramid',
  'grid',
  '/games/math-slider',
);
