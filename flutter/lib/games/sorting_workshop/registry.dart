import 'model.dart';

const goodsRoute = '/games/goods-sort';
const animalsRoute = '/games/animal-queue';
const kidsRoute = '/games/kids-sort';
const ballsRoute = '/games/ball-sort';

const neighborSwapRoute = '$animalsRoute?mode=neighbor-swap';
const twoEndsRoute = '$ballsRoute?mode=two-ends';
const twoCriteriaRoute = '$kidsRoute?mode=two-criteria';
const intersectionsRoute = '$kidsRoute?mode=intersections';
const seatingRoute = '$animalsRoute?mode=seating';
const kitBuildRoute = '$goodsRoute?mode=kits';
const parkingStacksRoute = '$goodsRoute?mode=parking-stacks';
const weightBinsRoute = '$goodsRoute?mode=weight-bins';
const preferencesRoute = '$goodsRoute?mode=preferences';
const firstFitRoute = '$goodsRoute?mode=first-fit';
const dispatchRoute = '/games/work-queues';
const coinCycleRoute = '$animalsRoute?mode=coin-cycle';
const queueMergeRoute = '$animalsRoute?mode=merge-queues';
const runScoreRoute = '$kidsRoute?mode=card-runs';
const railTransferRoute = '$goodsRoute?mode=rail-transfer';
const dominoChainRoute = '$kidsRoute?mode=domino-chain';
const crewScheduleRoute = '$goodsRoute?mode=crew-schedule';
const decisionSortRoute = '$kidsRoute?mode=decision-sort';
const bouquetRoute = '$goodsRoute?mode=bouquet';
const subsequenceRoute = '$ballsRoute?mode=bead-sequence';

enum WorkshopMode {
  neighbors(
    animalsRoute,
    neighborSwapRoute,
    'animal_queue_neighbor_swap',
    'workshopNeighborTitle',
    'workshopNeighborRule',
    neighborBoards,
  ),
  twoEnds(
    ballsRoute,
    twoEndsRoute,
    'ball_sort_two_ends',
    'workshopEndsTitle',
    'workshopEndsRule',
    twoEndsBoards,
  ),
  criteria(
    kidsRoute,
    twoCriteriaRoute,
    'kids_sort_two_criteria',
    'workshopCriteriaTitle',
    'workshopCriteriaRule',
    criteriaBoards,
  ),
  intersections(
    kidsRoute,
    intersectionsRoute,
    'kids_sort_intersections',
    'workshopIntersectionsTitle',
    'workshopIntersectionsRule',
    [...intersectionBoards, ...evidenceBoards],
  ),
  seating(
    animalsRoute,
    seatingRoute,
    'animal_queue_seating',
    'workshopSeatingTitle',
    'workshopSeatingRule',
    seatingBoards,
  ),
  kits(
    goodsRoute,
    kitBuildRoute,
    'goods_sort_kits',
    'workshopKitsTitle',
    'workshopKitsRule',
    kitBoards,
  ),
  parking(
    goodsRoute,
    parkingStacksRoute,
    'goods_sort_parking_stacks',
    'workshopStacksTitle',
    'workshopStacksRule',
    parkingBoards,
  ),
  weights(
    goodsRoute,
    weightBinsRoute,
    'goods_sort_weight_bins',
    'workshopWeightTitle',
    'workshopWeightRule',
    weightBoards,
  ),
  preferences(
    goodsRoute,
    preferencesRoute,
    'goods_sort_preferences',
    'workshopPreferencesTitle',
    'workshopPreferencesRule',
    preferenceBoards,
  ),
  firstFit(
    goodsRoute,
    firstFitRoute,
    'goods_sort_first_fit',
    'workshopFirstFitTitle',
    'workshopFirstFitRule',
    firstFitBoards,
  ),
  coinCycle(
    animalsRoute,
    coinCycleRoute,
    'animal_queue_coin_cycle',
    'workshopCoinsTitle',
    'workshopCoinsRule',
    coinBoards,
  ),
  queueMerge(
    animalsRoute,
    queueMergeRoute,
    'animal_queue_merge_queues',
    'workshopMergeTitle',
    'workshopMergeRule',
    queueMergeBoards,
  ),
  runScore(
    kidsRoute,
    runScoreRoute,
    'kids_sort_card_runs',
    'workshopRunsTitle',
    'workshopRunsRule',
    runScoreBoards,
  ),
  railTransfer(
    goodsRoute,
    railTransferRoute,
    'goods_sort_rail_transfer',
    'workshopRailTitle',
    'workshopRailRule',
    railBoards,
  ),
  dominoChain(
    kidsRoute,
    dominoChainRoute,
    'kids_sort_domino_chain',
    'workshopDominoTitle',
    'workshopDominoRule',
    dominoChainBoards,
  ),
  crewSchedule(
    goodsRoute,
    crewScheduleRoute,
    'goods_sort_crew_schedule',
    'workshopScheduleTitle',
    'workshopScheduleRule',
    [...scheduleBoards, ...intervalBoards],
  ),
  decisionSort(
    kidsRoute,
    decisionSortRoute,
    'kids_sort_decision_tree',
    'workshopTreeTitle',
    'workshopTreeRule',
    decisionBoards,
  ),
  bouquet(
    goodsRoute,
    bouquetRoute,
    'goods_sort_bouquet',
    'workshopBouquetTitle',
    'workshopBouquetRule',
    bouquetBoards,
  ),
  subsequence(
    ballsRoute,
    subsequenceRoute,
    'ball_sort_bead_sequence',
    'workshopSubsequenceTitle',
    'workshopSubsequenceRule',
    subsequenceBoards,
  ),
  dispatch(
    goodsRoute,
    dispatchRoute,
    'work_queues',
    'workshopDispatchTitle',
    'workshopDispatchRule',
    dispatchBoards,
  );

  const WorkshopMode(
    this.parent,
    this.route,
    this.id,
    this.titleKey,
    this.ruleKey,
    this.levels,
  );

  final String parent, route, id, titleKey, ruleKey;
  final List<WorkshopBoard> levels;
}

final workshopByRoute = {
  for (final mode in WorkshopMode.values) mode.route: mode,
};

const workshopModeKeys = <String>[
  'workshopNeighborTitle',
  'workshopNeighborRule',
  'workshopEndsTitle',
  'workshopEndsRule',
  'workshopCriteriaTitle',
  'workshopCriteriaRule',
  'workshopIntersectionsTitle',
  'workshopIntersectionsRule',
  'workshopSeatingTitle',
  'workshopSeatingRule',
  'workshopKitsTitle',
  'workshopKitsRule',
  'workshopStacksTitle',
  'workshopStacksRule',
  'workshopWeightTitle',
  'workshopWeightRule',
  'workshopPreferencesTitle',
  'workshopPreferencesRule',
  'workshopFirstFitTitle',
  'workshopFirstFitRule',
  'workshopDispatchTitle',
  'workshopDispatchRule',
  'workshopPlanning',
  'workshopCoinsTitle',
  'workshopCoinsRule',
  'workshopMergeTitle',
  'workshopMergeRule',
  'workshopRunsTitle',
  'workshopRunsRule',
  'workshopRailTitle',
  'workshopRailRule',
  'workshopDominoTitle',
  'workshopDominoRule',
  'workshopScheduleTitle',
  'workshopScheduleRule',
  'workshopTreeTitle',
  'workshopTreeRule',
  'workshopBouquetTitle',
  'workshopBouquetRule',
  'workshopSubsequenceTitle',
  'workshopSubsequenceRule',
];
