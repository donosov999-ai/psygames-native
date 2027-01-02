library;

import '../games/sudoku/modes.dart' show isVariantMode, sideModeFrom;
import '../games/sudoku/reject_why.dart' show variantRuleKey;
import 'package:flutter/material.dart';

import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../games/diogen/modal_catalog.dart';
import 'l10n.dart';

/// СПРАВКА ПО ПРАВИЛУ — ОДНА НА ВСЕ ИГРЫ.
///
/// 🔴 ПОВОД, 24.09.2026. Нативный экран головоломок не показывал правил ВООБЩЕ:
/// доска и всё. У сорока двух игр коллекции правила разные, и половина из них с
/// доски не угадывается. Отчёт тестировщика по «Рельсам»: человек полтора часа
/// искал, «как повернуть кусок», — а поворота в этой игре нет вовсе, форму задаёт
/// путь протяжки. Текст правила при этом в словаре ЛЕЖАЛ, показать его было нечем.
///
/// ⚠️ Показываем ровно текст из словаря и ничего не дописываем от себя: правило
/// пишет владелец игры, выверяя его на людях, а справка — только окно.
///
/// [intro] — первое знакомство: только суть ([GameRules.introOf]), без таблицы уровней и науки.
Future<void> showGameRules(
  BuildContext context, {
  required String title,
  String? ruleKey,
  String? ruleText,
  bool intro = false,
}) {
  assert(ruleKey != null || ruleText != null);
  final text = ruleText ?? L.t(ruleKey!);
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      key: const Key('game-rules'),
      title: Text(title),
      content: SingleChildScrollView(
        child: Text(
          intro ? GameRules.introOf(text) : text,
          key: const Key('game-rules-text'),
          style: const TextStyle(fontSize: 16, height: 1.35),
        ),
      ),
      actions: [
        FilledButton(
          key: const Key('game-rules-close'),
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(L.t('btn_got_it')),
        ),
      ],
    ),
  );
}

/// For rules whose wording depends on the actual level data.
class GameRuleText extends InheritedWidget {
  const GameRuleText({super.key, required this.text, required super.child});

  /// `null` — правило игры по её адресу.
  final String? text;

  static String? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GameRuleText>()?.text;

  @override
  bool updateShouldNotify(GameRuleText oldWidget) => oldWidget.text != text;
}

/// 🔴 ПРАВИЛО ДЛЯ ЛЮБОЙ ИГРЫ ПО ЕЁ АДРЕСУ — ОДИН РАЗ НА ВСЕ ЭКРАНЫ.
///
/// Заводить кнопку справки в каждый из полусотни перенесённых экранов значило бы
/// полсотни мест её забыть — так уже вышло с выходом из игры (`onBack` передавал
/// ОДИН экран из тридцати восьми). Поэтому каркас спрашивает правило сам, по
/// адресу открытой игры, а экран об этом ничего не знает.
///
/// Полная справка экспортируется из веб-реестра HELP_MAP. Короткое описание
/// карточки остаётся запасным вариантом для адресов без полной справки.
class GameRules {
  GameRules._();

  static Map<String, String> _byRoute = const {};
  static Map<String, String> _fullByRoute = const {};

  /// Адрес игры, открытой поверх страницы; ставит оболочка. Пусто — игра открыта
  /// не через перехват (настольная проба), и правило искать не по чему.
  static String? currentRoute;

  /// Адреса развилок: «правило» у них — описание раздела, а не игры.
  static Set<String> _hubs = const {};

  /// Режимы, которых нет в веб-реестре справки (нативные) или у которых там только подпись карточки.
  /// 25.12.2026: «Угадай слово» показывало правила другой игры, «Судоку для малышей» — «Звери вместо цифр».
  /// Режимы-варианты «Судоку» говорят правилом своего варианта.
  static String? _sudokuVariantRule(String route) {
    final uri = Uri.tryParse(route);
    if (uri?.path != '/games/sudoku') return null;
    final mode = sideModeFrom(uri!.queryParameters['mode']);
    return isVariantMode(mode) ? variantRuleKey(mode!.name) : null;
  }

  static const _modeRuleKeys = <String, String>{
    '/games/work-queues': 'workshopDispatchRule',
    '/games/conflict-number-size': 'conflictRuleValue',
    '/games/conflict-nested-shapes': 'conflictRuleOuter',
    '/games/conflict-opposite': 'conflictRuleReverse',
    '/games/conflict-odd-digit': 'conflictRuleUnique',
    '/games/stroop-extended': 'lr_stroop_switch_rule',
    '/games/flanker-extended': 'hint_center_arrow',
    '/games/simon-extended': 'simonIntroDesc',
    '/games/switching-extended': 'switchingTaskIntroDesc',
    '/games/language-rule': 'pgChampRuleDesc',
    '/games/meaning-sets': 'pgChampMeaningDesc',
    '/games/listen-scene': 'pgChampSceneDesc',
    '/games/word-search?mode=find-and-read': 'wordChampionship_findAndRead_rule',
    '/games/letter-walk?mode=theme-paths': 'wordChampionship_themePaths_rule',
    '/games/word-crossword?mode=loop': 'wordChampionship_crosswordLoop_rule',
    '/games/word-crossword?mode=clue-build': 'wordChampionship_crosswordClues_rule',
    '/games/word-crossword?mode=letter-pairs': 'wordChampionship_crosswordRebus_rule',
    '/games/letter-walk?mode=nested-paths': 'wordChampionship_nestedPaths_rule',
    '/games/word-labyrinth?mode=directed-pairs': 'wordChampionship_directedPairs_rule',
    '/games/letter-walk?mode=knight-paths': 'wordChampionship_knightPaths_rule',
    '/games/anagrams?mode=shared-rack': 'wordChampionship_sharedRack_rule',
    '/games/anagrams?mode=twin-guess': 'wordChampionship_twinGuess_rule',
    '/games/anagrams?mode=clue-bank': 'wordChampionship_classicBank_rule',
    '/games/anagrams?mode=link-bank': 'wordChampionship_linksBank_rule',
    '/games/anagrams?mode=spare-tile': 'wordChampionship_spareTile_rule',
    '/games/anagrams?mode=repeat-edit': 'wordChampionship_repeatedEdit_rule',
    '/games/semantic-sort?mode=category-overlap': 'wordChampionship_categoryOverlap_rule',
    '/games/word-connections?mode=overlap': 'wordChampionship_overlapWords_rule',
    '/games/cloze?mode=trim-phrase': 'wordChampionship_trimPhrase_rule',
    '/games/anagrams?mode=guess': 'anagramGuessIntroDesc',
    '/games/anagrams?mode=links': 'anagramLinksRules',
    '/games/anagrams?mode=linked-grid': 'linkedWordGridRules',
    '/games/anagrams?mode=honeycomb': 'honeycombWordRules',
    '/games/anagrams?mode=hexa': 'hexaWordsRules',
    '/games/semantic-sort?mode=odd-word': 'oddWordRules',
    '/games/word-connections': 'wordConnectionsRules',
    '/games/common-letters': 'commonLettersRules',
    '/games/letter-weights': 'letterWeightsRules',
    '/games/alphabet-link': 'alphabetLinkRules',
    '/games/word-crossword?mode=diagramless': 'diagramlessCrosswordRules',
    '/games/word-crossword?mode=scrabble': 'scrabbleCrosswordRules',
    '/games/word-crossword?mode=kropki': 'kropkiCrosswordRules',
    '/games/word-crossword?mode=x': 'xCrosswordRules',
    '/games/word-crossword?mode=jumping': 'jumpingCrosswordRules',
    '/games/word-crossword?mode=double': 'doubleCrosswordRules',
    '/games/word-labyrinth': 'wordLabyrinthRules',
    '/games/vowel-letter-pairs': 'vowelPairsRules',
    '/games/kropki-loop-crossword': 'kropkiPairRules',
    '/games/word-crossword?mode=snakes': 'scrabbleSnakesRules',
    '/games/word-crossword?mode=fragments': 'fragmentCrosswordRules',
    '/games/letter-walk?mode=boggle': 'letterWalkRules',
    '/games/letter-walk?mode=cocktail': 'letterWalkRules',
    '/games/letter-walk?mode=tangled': 'tangledWordsRules',
    '/games/word-search?mode=skip': 'skipWordSearchRules',
    '/games/word-search?mode=restore': 'restoreWordSearchRules',
    '/games/sudoku?mode=killer': 'sudokuKillerRule',
    '/games/sudoku?mode=towers': 'sudokuRuleTowers',
    '/games/sudoku?mode=unequal': 'sudokuRuleUnequal',
    '/games/sudoku?mode=junior': 'sudokuAnimalsRule',
    '/games/sudoku?mode=free': 'sudokuDesc',
    '/games/spatial-slide-pipe': 'spatialSlidePipeRules',
    '/games/spatial-hex-arrows': 'spatialHexArrowsRules',
    '/games/spatial-keypad-swap': 'spatialKeypadSwapRules',
    '/games/flip-switch-panel': 'flipSwitchPanelRules',
    '/games/cube-marked-route': 'cubeMarkedRouteRules',
    '/games/cube-face-route': 'cubeFaceRouteRules',
    '/games/navigator-stone-route': 'navigatorStoneRouteRules',
    '/games/navigator-column-maze': 'navigatorColumnMazeRules',
    '/games/navigator-left-turns': 'navigationLeftRules',
    '/games/navigator-safe-tunnels': 'navigationSafeRules',
    '/games/navigator-arrow-boards': 'programBoardArrowsRules',
    '/games/navigator-shared-program': 'programSharedRules',
    '/games/navigator-timed-gates': 'programGatesRules',
    '/games/navigator-switching-forks': 'programForksRules',
    '/games/navigator-rail-flow': 'networkRailFlowRules',
    '/games/navigator-region-borders': 'networkRegionBordersRules',
    '/games/navigator-layer-crossing': 'networkLayerCrossingRules',
    '/games/navigator-one-way-back': 'networkBurningBridgesRules',
    '/games/navigator-pipe-budget': 'networkPipeBudgetRules',
    '/games/navigator-reverse-route': 'networkReverseRules',
    '/games/navigator-checkpoint-banks': 'networkCheckpointRules',
    '/games/navigator-numbered-drawings': 'networkDrawingsRules',
    '/games/navigator-complement-links': 'networkComplementRules',
    '/games/spatial-beacons': 'workshopBeaconsRules',
    '/games/spatial-shape-masks': 'workshopMasksRules',
    '/games/spatial-turning-floor': 'workshopGravityRules',
    '/games/spatial-rollers': 'workshopRollersRules',
    '/games/spatial-overpaint': 'workshopPaintRules',
    '/games/spatial-moving-target': 'workshopSeekerRules',
    '/games/spatial-shape-pairs': 'workshopPairsRules',
    '/games/spatial-stroke-arrangement': 'workshopStrokesRules',
    '/games/spatial-picture-assembly': 'workshopAssemblyRules',
    '/games/spatial-square-counts': 'workshopCountsRules',
    '/games/spatial-pixel-stages': 'workshopPixelsRules',
    '/games/spatial-tree-growth': 'archiveTreeRules',
    '/games/spatial-crossing-traces': 'archiveTracesRules',
    '/games/spatial-route-reading': 'archiveRouteReadRules',
    '/games/spatial-part-transform': 'archivePartsRules',
    '/games/spatial-pyramid-paths': 'archivePyramidRules',
    '/games/spatial-key-paths': 'archiveKeysRules',
    '/games/spatial-flower-copy': 'archiveFlowersRules',
    '/games/spatial-building-order': 'archiveBuildingRules',
    '/games/spatial-separating-line': 'archiveSeparatorRules',
    '/games/spatial-token-transitions': 'archiveTokensRules',
    '/games/spatial-logic-lamps': 'archiveLampsRules',
    '/games/spatial-ring-supplies': 'archiveSuppliesRules',
    '/games/spatial-zone-search': 'archiveZonesRules',
    '/games/spatial-brick-transfer': 'archiveBricksRules',
    '/games/spatial-balloon-frame': 'archiveBalloonsRules',
    '/games/spatial-tile-language': 'archiveTileLanguageRules',
    '/games/navigator-dice-route': 'navigatorDiceRouteRules',
    '/games/navigator-hex-cycle': 'navigatorHexCycleRules',
    '/games/navigator-hex-rally': 'navigatorHexRallyRules',
    '/games/navigator-jump-sums': 'navigatorJumpSumsRules',
    '/games/spatial-triangle-cuts': 'spatialArithmeticCutsRules',
    '/games/spatial-digit-reassembly': 'spatialDigitReassemblyRules',
    '/games/spatial-hex-reassembly': 'spatialHexReassemblyRules',
    '/games/spatial-similar-cuts': 'spatialSimilarCutsRules',
    '/games/spatial-fewest-cuts': 'spatialFewestCutsRules',
    '/games/spatial-ten-pieces': 'spatialTenCutsRules',
    '/games/spatial-polygon-corners': 'spatialCornerCutsRules',
    '/games/spatial-symmetric-line': 'spatialSymmetricRules',
    '/games/spatial-section-snake': 'spatialSectionSnakeRules',
    '/games/spatial-cube-number-loop': 'spatialCubeNumberLoopRules',
    '/games/spatial-robot-loop': 'spatialRobotLoopRules',
    '/games/spatial-city-wall': 'spatialCityWallRules',
    '/games/world-castle-wall': 'worldLoopCastleWallRules',
    '/games/world-yajilin': 'worldLoopYajilinRules',
    '/games/world-regional-yajilin': 'worldLoopRegionalYajilinRules',
    '/games/world-invisible-yajilin': 'worldLoopInvisibleYajilinRules',
    '/games/world-balance-loop': 'worldLoopBalanceLoopRules',
    '/games/world-country-road': 'worldLoopCountryRoadRules',
    '/games/world-crossing-masyu': 'worldLoopCrossingMasyuRules',
    '/games/world-full-loops': 'worldLoopFullLoopsRules',
    '/games/world-gemini-loop': 'worldLoopGeminiLoopRules',
    '/games/world-kropki-loop': 'worldLoopKropkiLoopRules',
    '/games/world-maxi-loop': 'worldLoopMaxiLoopRules',
    '/games/world-maxi-masyu': 'worldLoopMaxiMasyuRules',
    '/games/world-mid-loop': 'worldLoopMidLoopRules',
    '/games/world-rail-pool': 'worldLoopRailPoolRules',
    '/games/world-simple-loop': 'worldLoopSimpleLoopRules',
    '/games/world-sutuna-loop': 'worldLoopSutunaLoopRules',
    '/games/world-symmetry-loop': 'worldLoopSymmetryLoopRules',
    '/games/world-equal-segments': 'worldLoopEqualSegmentsRules',
    '/games/world-geradeweg': 'worldLoopGeradewegRules',
    '/games/world-transporter': 'worldLoopTransporterRules',
    '/games/world-traitor-loops': 'worldLoopTraitorLoopsRules',
    '/games/world-adjacent-walk': 'worldLoopAdjacentWalkRules',
    '/games/world-energy-walk': 'worldLoopEnergyWalkRules',
    '/games/world-fire-walk': 'worldLoopFireWalkRules',
    '/games/world-ice-walk': 'worldLoopIceWalkRules',
    '/games/world-matrix-walk': 'worldLoopMatrixWalkRules',
    '/games/world-miasma-walk': 'worldLoopMiasmaWalkRules',
    '/games/world-morning-walk': 'worldLoopMorningWalkRules',
    '/games/world-robotic-walk': 'worldLoopRoboticWalkRules',
    '/games/world-water-walk': 'worldLoopWaterWalkRules',
    '/games/world-myopia': 'worldLoopMyopiaRules',
    '/games/world-loop-mashup': 'worldLoopLoopMashupRules',
    '/games/world-invisible-slitherlink': 'worldLoopInvisibleSlitherRules',
    '/games/world-singular-slitherlink': 'worldLoopSingularSlitherRules',
    '/games/world-turning-slitherlink': 'worldLoopTurningSlitherRules',
    '/games/world-line-of-sight': 'worldLoopLineOfSightRules',
    '/games/world-polygraph': 'worldLoopPolygraphRules',
    '/games/world-sheep-and-wolf': 'worldLoopSheepWolfRules',
    '/games/world-mintonette': 'worldPathMintonetteRules',
    '/games/world-hungarian-numberlink': 'worldPathHungarianLinkRules',
    '/games/world-urumi-spirals': 'worldPathUrumiSpiralsRules',
    '/games/world-curve-data': 'worldPathCurveDataRules',
    '/games/world-snake-pit': 'worldPathSnakePitRules',
    '/games/world-ringring': 'worldPathRingringRules',
    '/games/world-persistence': 'worldPathPersistenceRules',
    '/games/world-golem-grad': 'worldPathGolemGradRules',
    '/games/world-double-country-road': 'worldPathDoubleCountryRules',
    '/games/world-permaculture': 'worldPathPermacultureRules',
    '/games/world-double-choco': 'worldRegionDoubleChocoRules',
    '/games/world-compass': 'worldRegionCompassRules',
    '/games/world-singular-compass': 'worldRegionSingularCompassRules',
    '/games/world-sashigane': 'worldRegionSashiganeRules',
    '/games/world-gemini-regions': 'worldRegionGeminiRegionsRules',
    '/games/world-deshon': 'worldRegionDeshonRules',
    '/games/world-sashigane-deshon': 'worldRegionSashiganeDeshonRules',
    '/games/world-double-choco-deshon': 'worldRegionDoubleChocoDeshonRules',
    '/games/world-pentominous-deshon': 'worldRegionPentominousDeshonRules',
    '/games/world-recto': 'worldRegionRectoRules',
    '/games/world-araf': 'worldRegionArafRules',
    '/games/world-hidato': 'worldCellHidatoRules',
    '/games/world-knight-hidato': 'worldCellKnightHidatoRules',
    '/games/world-math-path': 'worldCellMathPathRules',
    '/games/world-meandering-numbers': 'worldCellMeanderingRules',
    '/games/world-juosan': 'worldCellJuosanRules',
    '/games/world-slash-pack': 'worldCellSlashPackRules',
    '/games/world-pentopia': 'worldCellPentopiaRules',
    '/games/world-quad-pentopia': 'worldCellQuadPentopiaRules',
    '/games/world-sashikabe': 'worldCellSashikabeRules',
    '/games/world-hexa-path': 'worldTrailHexPathRules',
    '/games/world-triangle-maze': 'worldTrailTriangleMazeRules',
    '/games/world-nagastra': 'worldTrailNagastraRules',
    '/games/world-yin-yang': 'worldLogicYinYangRules',
    '/games/world-tapa': 'worldLogicTapaRules',
    '/games/world-heyawake': 'worldLogicHeyawakeRules',
    '/games/world-kurotto': 'worldLogicKurottoRules',
    '/games/world-physarum': 'worldLogicPhysarumRules',
    '/games/world-cave': 'worldLogicCaveRules',
    '/games/world-coral': 'worldLogicCoralRules',
    '/games/world-island-nations': 'worldLogicIslandNationsRules',
    '/games/world-islands': 'worldLogicIslandsRules',
    '/games/world-lits-size': 'worldLogicLitsSizeRules',
    '/games/world-creek': 'worldLogicCreekRules',
    '/games/world-cross-the-streams': 'worldLogicStreamsRules',
    '/games/world-lakes': 'worldLogicLakesRules',
    '/games/world-oasis': 'worldLogicOasisRules',
    '/games/world-futari': 'worldLogicFutariRules',
    '/games/world-no-four': 'worldLogicNoFourRules',
    '/games/world-two-stars': 'worldLogicStarsRules',
    '/games/world-ripple-effect': 'worldLogicRippleRules',
    '/games/world-suguru': 'worldLogicSuguruRules',
    '/games/world-different-neighbours': 'worldLogicNeighboursRules',
    '/games/world-sukoro': 'worldLogicSukoroRules',
    '/games/world-doppelblock': 'worldLogicDoppelblockRules',
    '/games/world-nemo': 'worldLogicNemoRules',
    '/games/world-aqre': 'worldLogicAqreRules',
    '/games/world-lits': 'worldLogicLitsRules',
    '/games/world-singular-cave': 'worldLogicSingularCaveRules',
    '/games/world-mochikoro': 'worldLogicMochikoroRules',
    '/games/world-square-chain': 'worldLogicSquareChainRules',
    '/games/world-crazy-pavement': 'worldLogicPavementRules',
    '/games/world-maximal-archipelago': 'worldLogicArchipelagoRules',
    '/games/world-quiet-hitori': 'worldLogicQuietHitoriRules',
    '/games/world-tapa-off-by-one': 'worldLogicKnappRules',
    '/games/world-tapa-one-extra': 'worldLogicEliminationRules',
    '/games/world-tapa-no-squares': 'worldLogicNoSquaresRules',
    '/games/world-pata': 'worldLogicPataRules',
    '/games/world-tapa-white-fives': 'worldLogicWhitePentoRules',
    '/games/world-tapa-islands': 'worldLogicTapaIslandsRules',
    '/games/world-tapa-possible': 'worldLogicTapaPossibleRules',
    '/games/world-tapa-all-false': 'worldLogicFalseTapaRules',
    '/games/world-tapa-arrows': 'worldLogicArrowsTapaRules',
    '/games/world-total-akari': 'worldLogicTotalAkariRules',
    '/games/world-singular-akari': 'worldLogicSingularAkariRules',
    '/games/world-lighthouses': 'worldLogicLighthousesRules',
    '/games/world-dosun-fuwari': 'worldLogicDosunRules',
    '/games/world-go-stones': 'worldLogicGoRules',
    '/games/world-x-sandwich': 'worldLogicXSandwichRules',
    '/games/world-singular-skyscrapers': 'worldLogicSingularTowersRules',
    '/games/world-point-to-numbers': 'worldLogicPointNumbersRules',
    '/games/world-sudoku-entropic': 'worldSudokuEntropicRules',
    '/games/world-sudoku-missing-arrow': 'worldSudokuMissingArrowRules',
    '/games/world-sudoku-missing-thermo': 'worldSudokuMissingThermoRules',
    '/games/world-sudoku-no-three': 'worldSudokuNoThreeRules',
    '/games/world-sudoku-apart-line': 'worldSudokuApartLineRules',
    '/games/world-sudoku-tunnel': 'worldSudokuTunnelRules',
    '/games/world-sudoku-slot': 'worldSudokuSlotRules',
    '/games/world-sudoku-trishula': 'worldSudokuTrishulaRules',
    '/games/world-sudoku-consecutive': 'worldSudokuConsecutiveRules',
    '/games/world-sudoku-transparent': 'worldSudokuTransparentRules',
    '/games/world-sudoku-termination': 'worldSudokuTerminationRules',
    '/games/world-sudoku-squares': 'worldSudokuSquaresRules',
    '/games/world-sudoku-enemies': 'worldSudokuEnemiesRules',
    '/games/world-sudoku-friends': 'worldSudokuFriendsRules',
    '/games/world-sudoku-same-neighbours': 'worldSudokuSameNeighboursRules',
    '/games/world-sudoku-mirror': 'worldSudokuMirrorRules',
    '/games/world-sudoku-escape': 'worldSudokuEscapeRules',
    '/games/world-sudoku-diagonal-apart': 'worldSudokuDiagonalApartRules',
    '/games/world-sudoku-search-6': 'worldSudokuSearch6Rules',
    '/games/world-sudoku-weighted': 'worldSudokuWeightedRules',
    '/games/world-sudoku-even-sandwich': 'worldSudokuSandwichRules',
    '/games/world-sudoku-outside': 'worldSudokuOutsideRules',
    '/games/world-sudoku-outside-234': 'worldSudokuOutside234Rules',
    '/games/world-sudoku-anti-outside': 'worldSudokuAntiOutsideRules',
    '/games/world-sudoku-first-parity': 'worldSudokuFirstParityRules',
    '/games/world-sudoku-before-nine': 'worldSudokuBeforeNineRules',
    '/games/world-sudoku-maximin': 'worldSudokuMaximinRules',
    '/games/world-sudoku-minimax': 'worldSudokuMinimaxRules',
    '/games/world-sudoku-next-to-nine': 'worldSudokuNextNineRules',
    '/games/world-sudoku-next-to-x': 'worldSudokuNextXRules',
    '/games/world-sudoku-distances': 'worldSudokuDistancesRules',
    '/games/world-sudoku-unordered-distances': 'worldSudokuUnorderedRules',
    '/games/world-sudoku-prime-run': 'worldSudokuPrimeRunRules',
    '/games/world-sudoku-index-to-one': 'worldSudokuIndexOneRules',
    '/games/world-sudoku-magic-sword': 'worldSudokuMagicSwordRules',
    '/games/world-sudoku-rossini': 'worldSudokuRossiniRules',
    '/games/world-sudoku-pole-position': 'worldSudokuPoleRules',
    '/games/world-sudoku-anti-diagonal': 'worldSudokuAntiDiagonalRules',
    '/games/world-sudoku-multi-diagonal': 'worldSudokuMultiDiagonalRules',
    '/games/world-sudoku-queen': 'worldSudokuQueenRules',
    '/games/world-sudoku-disguised-queen': 'worldSudokuDisguisedQueenRules',
    '/games/world-sudoku-anti-windoku': 'worldSudokuAntiWindokuRules',
    '/games/world-sudoku-odd-labyrinth': 'worldSudokuLabyrinthRules',
    '/games/world-sudoku-tic-tac-toe': 'worldSudokuTicTacToeRules',
    '/games/world-sudoku-fractal': 'worldSudokuFractalRules',
    '/games/world-sudoku-touchy': 'worldSudokuTouchyRules',
    '/games/world-sudoku-top-bottom': 'worldSudokuTopBottomRules',
    '/games/world-sudoku-parity-domino': 'worldSudokuParityDominoRules',
    '/games/world-sudoku-inequality': 'worldSudokuInequalityRules',
    '/games/world-sudoku-relation-parity': 'worldSudokuRelationRules',
    '/games/world-sudoku-repeated-neighbours': 'worldSudokuRepeatedRules',
    '/games/world-sudoku-battenburg': 'worldSudokuBattenburgRules',
    '/games/world-sudoku-differences': 'worldSudokuDifferencesRules',
    '/games/world-sudoku-exclusion': 'worldSudokuExclusionRules',
    '/games/world-sudoku-equal-sums': 'worldSudokuEqualSumsRules',
    '/games/world-sudoku-plus-minus': 'worldSudokuPlusMinusRules',
    '/games/world-sudoku-dot-sum': 'worldSudokuDotSumRules',
    '/games/world-sudoku-multiplication': 'worldSudokuProductsRules',
    '/games/world-sudoku-divisor-pairs': 'worldSudokuDivisorRules',
    '/games/world-sudoku-diagonal-consecutive': 'worldSudokuDiagonalBarsRules',
    '/games/world-sudoku-same-parity': 'worldSudokuSameParityRules',
    '/games/world-sudoku-anti-xv': 'worldSudokuAntiXvRules',
    '/games/world-sudoku-fortress': 'worldSudokuFortressRules',
    '/games/world-sudoku-same-product': 'worldSudokuSameProductRules',
    '/games/world-sudoku-same-sum': 'worldSudokuSameSumRules',
    '/games/world-sudoku-sequences': 'worldSudokuSequencesRules',
    '/games/world-sudoku-upper-right': 'worldSudokuUpperRightRules',
    '/games/world-sudoku-self-joint': 'worldSudokuSelfJointRules',
    '/games/world-sudoku-number-five': 'worldSudokuAliveRules',
    '/games/world-sudoku-disparity': 'worldSudokuDisparityRules',
    '/games/world-sudoku-attack-leader': 'worldSudokuLeaderRules',
    '/games/world-sudoku-inside-skyscraper': 'worldSudokuInsideTowersRules',
    '/games/world-sudoku-pointing-digits': 'worldSudokuPointingRules',
    '/games/world-sudoku-point-to-next': 'worldSudokuPointNextRules',
    '/games/world-sudoku-sum-detector': 'worldSudokuSumDetectorRules',
    '/games/world-sudoku-hundred': 'worldSudokuHundredRules',
    '/games/world-sudoku-hundred-disjoint': 'worldSudokuHundredDisjointRules',
    '/games/world-sudoku-hundred-edge': 'worldSudokuHundredEdgeRules',
    '/games/world-sudoku-hundred-anti-diagonal': 'worldSudokuHundredDiagonalRules',
    '/games/world-sudoku-hundred-outside': 'worldSudokuHundredOutsideRules',
    '/games/world-sudoku-hundred-inequality': 'worldSudokuHundredInequalityRules',
    '/games/world-sudoku-hundred-sequence': 'worldSudokuHundredSequenceRules',
    '/games/world-sudoku-hundred-skyscraper': 'worldSudokuHundredTowersRules',
    '/games/world-sudoku-coded': 'worldSudokuCodedRules',
    '/games/world-sudoku-parity-lines': 'worldSudokuParityLinesRules',
    '/games/world-sudoku-index-258': 'worldSudokuIndex258Rules',
    '/games/world-sudoku-letter-spots': 'worldSudokuLetterSpotsRules',
    '/games/world-sudoku-extra-zone': 'worldSudokuExtraZoneRules',
    '/games/world-sudoku-search-9': 'worldSudokuSearchNineRules',
    '/games/world-sudoku-three-up': 'worldSudokuThreeUpRules',
    '/games/world-sudoku-pointing-evens': 'worldSudokuPointingEvensRules',
    '/games/world-sudoku-pyramids': 'worldSudokuPyramidsRules',
    '/games/world-sudoku-clocks': 'worldSudokuClocksRules',
    '/games/world-sudoku-fractions': 'worldSudokuFractionsRules',
    '/games/world-sudoku-names': 'worldSudokuNamesRules',
    '/games/world-sudoku-zero-dots': 'worldSudokuZeroDotsRules',
    '/games/world-sudoku-zero-arrow': 'worldSudokuZeroArrowRules',
    '/games/world-sudoku-shapes': 'worldSudokuShapesRules',
    '/games/world-sudoku-toroidal': 'worldSudokuToroidalRules',
    '/games/world-sudoku-shifted-boxes': 'worldSudokuShiftedRules',
    '/games/world-sudoku-surplus': 'worldSudokuSurplusRules',
    '/games/world-sudoku-deficit': 'worldSudokuDeficitRules',
    '/games/world-sudoku-wide-tiles': 'worldSudokuWideTilesRules',
    '/games/world-sudoku-expanded': 'worldSudokuExpandedRules',
    '/games/world-sudoku-ten-boxes': 'worldSudokuTenBoxesRules',
    '/games/world-sudoku-grey-sums': 'worldSudokuGreySumsRules',
    '/games/world-sudoku-eight-of-nine': 'worldSudokuEightRules',
    '/games/world-sudoku-eight-squares': 'worldSudokuEightSquaresRules',
    '/games/world-sudoku-eight-results': 'worldSudokuEightResultsRules',
    '/games/world-sudoku-eight-quotients': 'worldSudokuEightQuotientsRules',
    '/games/world-sudoku-eight-products': 'worldSudokuEightProductsRules',
    '/games/world-sudoku-eight-cages': 'worldSudokuEightCagesRules',
    '/games/world-sudoku-pips': 'worldSudokuPipsRules',
    '/games/world-sudoku-half-cells': 'worldSudokuHalfCellsRules',
    '/games/world-sudoku-half-outside': 'worldSudokuHalfOutsideRules',
    '/games/world-sudoku-half-thermo': 'worldSudokuHalfThermoRules',
    '/games/world-sudoku-half-cages': 'worldSudokuHalfCagesRules',
    '/games/world-sudoku-flower': 'worldSudokuFlowerRules',
    '/games/world-sudoku-mastermind': 'worldSudokuMastermindRules',
    '/games/world-sudoku-dice-link': 'worldSudokuDiceLinkRules',
    '/games/world-sudoku-spot-one': 'worldSudokuSpotOneRules',
    '/games/world-sudoku-layers': 'worldSudokuLayersRules',
    '/games/world-sudoku-overlaid': 'worldSudokuOverlaidRules',
    '/games/world-sudoku-samurai-mix': 'worldSudokuSamuraiMixRules',
    '/games/world-sudoku-disjoint': 'worldSudokuDisjointRules',
    '/games/world-sudoku-chain': 'worldSudokuChainRules',
    '/games/world-sudoku-turning-ring': 'worldSudokuRingRules',
    '/games/world-sudoku-patchwork': 'worldSudokuPatchworkRules',
    '/games/world-sudoku-donor': 'worldSudokuDonorRules',
    '/games/world-sudoku-piece-dots': 'worldSudokuPieceDotsRules',
    '/games/world-sudoku-piece-next': 'worldSudokuPieceNextRules',
    '/games/world-sudoku-piece-squares': 'worldSudokuPieceSquaresRules',
    '/games/world-sudoku-piece-cages': 'worldSudokuPieceCagesRules',
    '/games/world-sudoku-piece-results': 'worldSudokuPieceResultsRules',
    '/games/world-sudoku-piece-less': 'worldSudokuPieceLessRules',
    '/games/world-windows': 'worldMixWindowsRules',
    '/games/world-dotted-windows': 'worldMixDottedWindowsRules',
    '/games/world-dotted-tapa': 'worldMixDottedTapaRules',
    '/games/world-dotted-chained-block': 'worldMixDottedChainRules',
    '/games/world-dotted-dominion': 'worldMixDottedDominionRules',
    '/games/world-dotted-wall': 'worldMixDottedWallRules',
    '/games/world-invisible-tapa': 'worldMixHiddenTapaRules',
    '/games/world-black-hole-tapa': 'worldMixBlackHolesRules',
    '/games/world-tapa-chess': 'worldMixTapaChessRules',
    '/games/world-tapa-guard': 'worldMixTapaGuardRules',
    '/games/world-tapa-mastermind': 'worldMixTapaPairRules',
    '/games/world-aqre-stars': 'worldMixAqreStarsRules',
    '/games/world-lits-stars': 'worldMixLitsStarsRules',
    '/games/world-lits-guard': 'worldMixLitsGuardRules',
    '/games/world-clone-wars': 'worldMixCloneWarsRules',
    '/games/world-double-yin-yang': 'worldMixDoubleYinRules',
    '/games/world-three-rules': 'worldMixThreeRulesRules',
    '/games/world-skyscrapers-hitori': 'worldMixSkyHitoriRules',
    '/games/world-invisible-hitori': 'worldMixHiddenHitoriRules',
    '/games/world-khanda-thrust': 'worldMixSwordsRules',
    '/games/world-tawamurenga': 'worldMixTawamurengaRules',
    '/games/world-hexa-hungary': 'worldMixHexaHungaryRules',
    '/games/world-hexa-islands': 'worldMixHexaIslandsRules',
    '/games/world-binary-stars': 'worldMixBinaryStarsRules',
    '/games/world-quad-tents': 'worldMixQuadTentsRules',
    '/games/world-invisible-magnets': 'worldMixHiddenMagnetsRules',
    '/games/world-one-wall': 'worldMixOneWallRules',
    '/games/world-walls': 'worldMixBarsRules',
    '/games/world-cloned-canal-view': 'worldMixClonedCanalRules',
    '/games/world-coded-puzzles': 'worldMixCodedPairRules',
    '/games/world-nurikabe-snakes': 'worldMixSnakesLandRules',
    '/games/world-traitor-shading': 'worldMixTraitorShadeRules',
    '/games/world-traitor-ships': 'worldMixTraitorFleetRules',
    '/games/world-easy-123': 'worldMixEasy123Rules',
    '/games/world-easy-abc-stars': 'worldMixEasyStarsRules',
    '/games/world-easy-clue-pool': 'worldMixEasyPoolRules',
    '/games/world-quad-easy-abc': 'worldMixQuadAbcRules',
    '/games/world-quad-skyscrapers': 'worldMixQuadTowersRules',
    '/games/world-invisible-skyscrapers': 'worldMixHiddenTowersRules',
    '/games/world-invisible-kropki': 'worldMixHiddenKropkiRules',
    '/games/world-multi-sum-skyscrapers': 'worldMixSumTowersRules',
    '/games/world-niagara-falls': 'worldMixNiagaraRules',
    '/games/world-kropki-ring': 'worldMixRingKropkiRules',
    '/games/world-kropki-hexagon': 'worldMixHexKropkiRules',
    '/games/world-doppelblock-figures': 'worldMixFiguresRules',
    '/games/world-double-ripple': 'worldMixDoubleRippleRules',
    '/games/world-ripple-suguru': 'worldMixRippleSuguruRules',
    '/games/world-kakuro-stars': 'worldMixKakuroStarsRules',
    '/games/world-orbits': 'worldMixOrbitsRules',
    '/games/world-from-1-to-20': 'worldMixPairsInRowRules',
    '/games/world-candy-crush': 'worldMixCandyRules',
    '/games/world-traitor-numbers': 'worldMixTraitorNumbersRules',
    '/games/world-magic-snail': 'worldMixSnailRules',
    '/games/world-star-sudoku': 'worldMixStarSudokuRules',
    '/games/world-criss-cross': 'worldMixCrissCrossRules',
    '/games/world-double-cross': 'worldMixDoubleCrossRules',
    '/games/world-chronological-order': 'worldMixStoryRules',
    '/games/world-square-jam': 'worldKnotSquareJamRules',
    '/games/world-quad-square-jam': 'worldKnotQuadJamRules',
    '/games/world-five-cells': 'worldKnotFiveCellsRules',
    '/games/world-five-cells-deshon': 'worldKnotFiveDeshonRules',
    '/games/world-heavy-dots': 'worldKnotHeavyDotsRules',
    '/games/world-box-and-blob': 'worldKnotBoxBlobRules',
    '/games/world-fillomino-ring': 'worldKnotRingFillRules',
    '/games/world-double-fillomino': 'worldKnotTwoFillRules',
    '/games/world-double-galaxies': 'worldKnotTwoGalaxiesRules',
    '/games/world-shikaku-flip': 'worldKnotFlipShikakuRules',
    '/games/world-pentominous-stars': 'worldKnotPentaStarsRules',
    '/games/world-star-builder': 'worldKnotStarBuilderRules',
    '/games/world-its-yours': 'worldKnotItsYoursRules',
    '/games/world-sign-of-four': 'worldKnotSignFourRules',
    '/games/world-fillomino-hitori': 'worldKnotFillHitoriRules',
    '/games/world-doors': 'worldKnotDoorsRules',
    '/games/world-kurarin': 'worldKnotKurarinRules',
    '/games/world-kurarin-kurotto': 'worldKnotKurottoRules',
    '/games/world-bhai-bahan': 'worldKnotBhaiBahanRules',
    '/games/world-land-and-sea': 'worldKnotLandSeaRules',
    '/games/world-mukonn-enn': 'worldKnotMukonnRules',
    '/games/world-quad-tapa-loop': 'worldKnotQuadLoopRules',
    '/games/world-quadruple-happiness': 'worldKnotHappinessRules',
    '/games/world-retsurin-coded': 'worldKnotRetsurinRules',
    '/games/world-sentinels-coded': 'worldKnotSentinelsRules',
    '/games/world-singular-bosnian-road': 'worldKnotBosnianRules',
    '/games/world-yajilin-stars': 'worldKnotYajilinStarsRules',
    '/games/world-masyu-stars': 'worldKnotMasyuStarsRules',
    '/games/world-achtelwenden': 'worldKnotAchtelRules',
    '/games/world-four-winds': 'worldKnotFourWindsRules',
    '/games/world-four-winds-ring': 'worldKnotRingWindsRules',
    '/games/world-four-winds-stars': 'worldKnotStarWindsRules',
    '/games/world-double-rassi-silai': 'worldKnotTwoRassiRules',
    '/games/world-yin-yang-link': 'worldKnotYinLinkRules',
    '/games/world-anglers': 'worldKnotAnglersRules',
    '/games/world-overlapping-squares': 'worldKnotSquaresRules',
    '/games/world-overlapping-rectangles': 'worldKnotBoxesRules',
    '/games/spatial-marked-hex-loop': 'spatialMarkedHexLoopRules',
    '/games/spatial-honeycomb-loops': 'spatialHoneycombLoopsRules',
    '/games/spatial-arrow-loop': 'spatialArrowLoopRules',
    '/games/spatial-cuboid-snakes': 'spatialCuboidSnakesRules',
    '/games/spatial-prime-snakes': 'spatialPrimeSnakesRules',
    '/games/spatial-hidden-snake': 'spatialHiddenSnakeRules',
    '/games/spatial-striped-snake': 'spatialStripedSnakeRules',
    '/games/spatial-counted-loop': 'spatialCountedLoopRules',
    '/games/spatial-unique-route': 'spatialUniqueRules',
    '/games/spatial-polyhedron-fly': 'spatialPolyhedronFlyRules',
    '/games/spatial-pyramid': 'spatialPyramidRules',
    '/games/spatial-weather-vanes': 'spatialWeatherVanesRules',
    '/games/spatial-pinball': 'spatialPinballRules',
    '/games/spatial-five-rings': 'spatialFiveRingsRules',
    '/games/spatial-clock-sectors': 'spatialClockSectorsRules',
    '/games/spatial-four-winds': 'spatialFourWindsRules',
    '/games/spatial-distances': 'spatialPointDistancesRules',
    '/games/spatial-triangle-labels': 'spatialPointTrianglesRules',
    '/games/spatial-four-lamps': 'spatialFourLampsRules',
  };

  /// Прочитать реестр один раз на запуск.
  static Future<void> load() async {
    if (_byRoute.isNotEmpty) return;
    try {
      // ⚠️ БАЙТАМИ, А НЕ `loadString`: у него порог 50 КБ (asset_bundle.dart), выше —
      // разбор уходит в compute, и его кэш вешает вторую пробу файла (урок 30.09). Файл
      // стоит у самого порога: 51 095 байт при 51 200 (замер 01.10.2026) и только растёт.
      final b = await rootBundle.load('assets/hubs.json');
      final j = jsonDecode(utf8.decode(b.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes)))
          as Map<String, dynamic>;
      final out = <String, String>{};
      for (final list in (j['hubs'] as Map<String, dynamic>).values) {
        for (final c in list as List) {
          final m = c as Map<String, dynamic>;
          final route = m['route'] as String?;
          final key = m['descKey'] as String?;
          if (route != null && key != null && key.isNotEmpty) out[route] = key;
        }
      }
      for (final c in (j['extra'] as Map<String, dynamic>? ?? {}).values) {
        final m = c as Map<String, dynamic>;
        final route = m['route'] as String?;
        final key = m['descKey'] as String?;
        if (route != null && key != null && key.isNotEmpty) out[route] = key;
      }
      _byRoute = out;
      _hubs = (j['hubs'] as Map<String, dynamic>).keys.toSet();
      final helpBytes = await rootBundle.load('assets/game_help_routes.json');
      final help = jsonDecode(utf8.decode(helpBytes.buffer.asUint8List(
          helpBytes.offsetInBytes, helpBytes.lengthInBytes))) as Map<String, dynamic>;
      _fullByRoute = help.map((route, entry) =>
          MapEntry(route, (entry as Map<String, dynamic>)['introKey'] as String));
    } catch (_) {
      // Реестр не прочитался — справки не будет, но игра откроется.
    }
  }

  /// Ключ правила для адреса; null — правила нет, и кнопку рисовать не надо.
  ///
  /// ⚠️ Сперва ищем адрес ЦЕЛИКОМ, с хвостом: за `/games/puzzles?mode=Bridges`
  /// стоит своя игра со своим правилом, и общее правило головоломок тут соврало бы.
  /// Full help for overlays; keep short catalog rules separate.
  static String? fullKeyFor(String? route) {
    if (route == null) return null;
    final uri = Uri.tryParse(route);
    final mode = uri?.queryParameters['mode'];
    final normalized = uri == null ? route :
        '${uri.path}${mode == null ? '' : '?mode=$mode'}';
    final full = _modeRuleKeys[normalized] ?? _sudokuVariantRule(normalized) ?? _fullByRoute[normalized];
    if (full != null && L.has(full)) return full;
    return keyFor(route);
  }

  /// Адрес игры без параметров запуска — по нему помнится «правило уже показано».
  /// `null` — это развилка или меню тропы: у них своих правил игры нет.
  static String? gameIdOf(String? route) {
    if (diogenModeByRoute.containsKey(route)) return route;
    final uri = route == null ? null : Uri.tryParse(route);
    if (uri == null || !uri.path.startsWith('/games/')) return null;
    if (_hubs.contains(uri.path) || uri.path.endsWith('-hub') || isTrailMenu(uri.path)) return null;
    final mode = uri.queryParameters['mode'];
    return mode == null ? uri.path : '${uri.path}?mode=$mode';
  }

  /// 🔴 ПРАВИЛО ДЛЯ ПЕРВОГО ШАГА УРОКА (отзыв efaf5286 по «Морскому бою», 24.12.2026: «there's no
  /// instructions»). Урок учил тактике, а что нажимать, не говорил.
  ///
  /// Берётся начало полной справки: дальше в ней уровни, режимы и наука — на первом шаге они лишние.
  /// Короткое вступление («классический тренажёр…») правилом не считается — к нему идёт следующий абзац.
  static String? introFor(String? route) {
    if (gameIdOf(route) == null) return null;
    final key = fullKeyFor(route);
    if (key == null || !L.has(key)) return null;
    return introOf(L.t(key));
  }

  static String introOf(String full) {
    final parts = full.split(RegExp(r'\n\s*\n')).map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return full.trim();
    // Иероглиф несёт больше буквы: 80 знаков по-китайски — уже два абзаца.
    final short = RegExp(r'[\u3040-\u30ff\u4e00-\u9fff\uac00-\ud7a3]').hasMatch(parts.first) ? 25 : 80;
    final intro = parts.first.length < short && parts.length > 1 ? '${parts.first}\n\n${parts[1]}' : parts.first;
    // «5 модификаций под уровень нагрузки:» — подводка к списку, который сюда не попал.
    final lead = RegExp(r'^([\s\S]*[.!?。！？।])[^.!?。！？।]*[:：]$').firstMatch(intro);
    return lead?[1] ?? intro;
  }

  /// Голый адрес открывает режим по умолчанию (`puzzle_routes.g.dart`: `/games/puzzles` — «Чёт-нечет»).
  /// С 07.10.2026 карточка этого режима стоит в «Судоку» явным `?mode=Unruly` (роспуск «Головоломок»,
  /// ca6f3e00) — голому адресу правило берём у неё. Только адрес БЕЗ параметров: у `?mode=<другой>`
  /// своя карточка, и подменять его правило умолчанием было бы враньём.
  static const _defaultModeRoute = {'/games/puzzles': '/games/puzzles?mode=Unruly'};
  static const _nativeTrailRuleKeys = <String>['trailJourneyRules', 'trailPracticeRules'];
  static const _nativeTrailRoutes = {
    '/games/attention-trail', '/games/span-trail', '/games/spatial-trail',
    '/games/counting-trail', '/games/search-trail', '/games/chess-trail',
    '/games/sorting-trail', '/games/mnemonics-trail', '/games/hearing-trail',
    '/games/languages-trail', '/games/words-trail', '/games/unified-trail',
    '/games/puzzle-trail',
  };
  static bool isTrailMenu(String route) =>
      _nativeTrailRoutes.contains(route) || route == '/games/relaxation-trail';

  static String? keyFor(String? route) {
    if (route == null) return null;
    final path = route.split('?').first;
    if (_nativeTrailRoutes.contains(path)) return _nativeTrailRuleKeys[0];
    if (path == '/games/relaxation-trail') return _nativeTrailRuleKeys[1];
    if (path == '/games/sudoku-classic') return 'sudokuDesc';
    final mode = Uri.tryParse(route)?.queryParameters['mode'];
    final nativeKey = mode == null
        ? _modeRuleKeys[path]
        : _modeRuleKeys['$path?mode=$mode'] ?? _sudokuVariantRule('$path?mode=$mode');
    if (nativeKey != null && L.has(nativeKey)) return nativeKey;
    final alias = route.contains('?') ? null : _defaultModeRoute[route];
    final direct = _byRoute[route] ?? _byRoute[route.split('?').first] ?? (alias == null ? null : _byRoute[alias]);
    if (direct != null) return direct;
    /*
     * ⚠️ ИГРА МОЖЕТ НЕ ЛЕЖАТЬ КАРТОЧКОЙ НИ В ОДНОЙ РАЗВИЛКЕ, а правило у неё
     * есть. Замер 24.09.2026: таких двенадцать (варианты лаборатории, «Саймон»,
     * ANT, IGT, BART и другие), и у десяти правило в словаре БЫЛО — просто
     * спросить его было не по чему. Выводим ключ по имени адреса:
     * `/games/go-no-go` → `goNoGoDesc`. Тем же правилом их собирает и словарь.
     */
    final name = route.split('?').first.split('/').last;
    final parts = name.split('-');
    final camel = parts.first +
        parts.skip(1).map((p) => p.isEmpty ? p : p[0].toUpperCase() + p.substring(1)).join();
    final byName = '${camel}Desc';
    return L.has(byName) ? byName : null;
  }
}
