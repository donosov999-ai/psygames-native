import '../../shell/hub_family.dart';
import '../../shell/hub_screen.dart' show HubModeSection;
import '../sorting_pilot/boards.dart';
import '../sorting_workshop/registry.dart';

/// Карточки раздела: состав утвердил Денис 01.01.2027. Адреса, пройденное и тропа от него не
/// зависят. Новая игра раздела ставится сюда же, иначе `test/hub_families_test.dart` краснеет.
const sortingFamilies = <HubFamily>[
  HubFamily('sortingGroup', [
    HubModeSection('goodsSort', [
      '/games/goods-sort',
      '/games/goods-sort-daily',
      '/games/goods-sort-workshop',
    ]),
    HubModeSection('familyTubes', [
      '/games/water-sort',
      '/games/ball-sort',
      flipTubesRoute,
      twoEndsRoute,
      subsequenceRoute,
      '/games/nut-sort',
    ]),
    HubModeSection('workshopPlanning', [
      kitBuildRoute,
      parkingStacksRoute,
      weightBinsRoute,
      preferencesRoute,
      firstFitRoute,
      railTransferRoute,
      crewScheduleRoute,
      bouquetRoute,
      dispatchRoute,
      beforeQueueRoute,
      traitChainRoute,
      neighborSwapRoute,
      twoCriteriaRoute,
      intersectionsRoute,
      seatingRoute,
      coinCycleRoute,
      queueMergeRoute,
      dominoChainRoute,
      decisionSortRoute,
      runScoreRoute,
    ]),
    HubModeSection('familyFood', [
      '/games/cake-sort',
      '/games/pizza-sort',
      '/games/cake-place',
    ]),
  ], labels: {'/games/goods-sort': 'goodsSort'}),
  HubFamily('familyMerge', [
    HubModeSection('fallFamily', [
      '/games/falling-blocks',
      '/games/falling-blocks?mode=sand',
      '/games/falling-blocks?mode=fruit',
    ]),
    HubModeSection('numberChains', [
      '/games/number-chains?mode=easy',
      '/games/number-chains',
      '/games/number-chains?mode=hard',
    ]),
    HubModeSection('numberSlide', [
      '/games/number-slide?mode=easy',
      '/games/number-slide',
      '/games/number-slide?mode=hard',
    ]),
    HubModeSection('familyColours', [
      '/games/puzzles?mode=Flood',
      '/games/puzzles?mode=Same%20Game',
    ]),
  ], prefixes: {
    '/games/number-chains': 'numberChains',
    '/games/number-chains?mode=easy': 'numberChains',
    '/games/number-chains?mode=hard': 'numberChains',
    '/games/number-slide': 'numberSlide',
    '/games/number-slide?mode=easy': 'numberSlide',
    '/games/number-slide?mode=hard': 'numberSlide',
  }),
  HubFamily('familyBlocks', [
    HubModeSection('blockPuzzles', [
      '/games/block-puzzles',
      '/games/block-puzzles?mode=squares',
      '/games/block-puzzles?mode=challenge',
      '/games/block-puzzles?mode=daily',
      '/games/block-puzzles?mode=wide',
      '/games/block-puzzles?mode=rotate',
    ]),
    HubModeSection('pentomino', [
      '/games/pentomino',
      '/games/pentomino?mode=blokus',
      '/games/pentomino?mode=kissing-polyominoes',
      '/games/pentomino?mode=pentasight',
      '/games/pentomino?mode=tetrasight',
      '/games/pentomino?mode=shape-filler',
      '/games/pentomino?mode=pento-paint',
      '/games/pentomino?mode=choco-banana-neptune',
      '/games/pentomino?mode=pentominous-venus',
      '/games/pentomino?mode=pentasight-tetrasight',
      '/games/pentomino?mode=pentonuri-romanis',
      '/games/pentomino?mode=double-statue-park',
      '/games/pentomino?mode=quad-statue-park',
    ]),
  ]),
  HubFamily('solitaireFamily', [
    HubModeSection('solitaireFamily', [
      '/games/card-solitaire',
      '/games/card-solitaire?mode=freecell',
      '/games/card-layout',
    ]),
  ]),
  HubFamily('towersGroup', [
    HubModeSection('towersGroup', [
      '/games/hanoi',
      '/games/tower-london',
    ]),
  ]),
  HubFamily('familyKids', [
    HubModeSection('familyKids', [
      '/games/kids-sort',
      '/games/animal-queue',
    ]),
  ]),
];

/// Ключи стоят данными, а не вызовом `L.t`: этот список собирает их в словарь.
const sortingFamilyKeys = <String>[
  'sortingGroup',
  'goodsSort',
  'familyTubes',
  'familyFood',
  'familyMerge',
  'fallFamily',
  'numberChains',
  'numberSlide',
  'familyColours',
  'familyBlocks',
  'blockPuzzles',
  'pentomino',
  'solitaireFamily',
  'towersGroup',
  'familyKids',
];
