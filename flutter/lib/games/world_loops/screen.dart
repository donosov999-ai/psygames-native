import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../shell/aux_action.dart';
import '../../shell/centered_game_field.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_rules.dart';
import '../../shell/game_shell.dart';
import '../../shell/l10n.dart';
import '../../shell/lesson.dart';
import '../../shell/level_ladder.dart';
import '../../shell/resume_store.dart';
import '../../shell/shared_level_store.dart';
import '../../shell/shared_state.dart';
import '../diogen/board_completion.dart';
import '../spatial_hub/course.dart';
import '../spatial_hub/native_lesson.dart';
import '../spatial_hub/spatial_hud.dart';
import '../sudoku/keypad.dart';
import 'boards.dart';
import 'field.dart';
import 'cells.dart';
import 'knot.dart';
import 'knot_field.dart';
import 'knot_rules.dart';
import 'logic.dart';
import 'mix.dart';
import 'mix_field.dart';
import 'mode.dart';
import 'model.dart';
import 'regions.dart';
import 'rules.dart';
import 'sign_order.dart';
import 'sudoku_rules.dart';
import 'trails.dart';

/// Имена и правила режимов берутся через переменную, поэтому сборщик словаря
/// находит их по этому списку.
const worldLoopKeys = <String>[
  'worldLoopCue',
  'worldLoopCapacity',
  'worldLoopLessonErase',
  'worldLoopLessonDone',
  'worldLoopTraitorAll',
  'worldLoopTraitorTurns',
  'worldLoopTraitorOrder',
  'worldLoopTraitorCount',
  'worldLoopCastleWall',
  'worldLoopCastleWallRules',
  'worldLoopYajilin',
  'worldLoopYajilinRules',
  'worldLoopRegionalYajilin',
  'worldLoopRegionalYajilinRules',
  'worldLoopInvisibleYajilin',
  'worldLoopInvisibleYajilinRules',
  'worldLoopBalanceLoop',
  'worldLoopBalanceLoopRules',
  'worldLoopCountryRoad',
  'worldLoopCountryRoadRules',
  'worldLoopCrossingMasyu',
  'worldLoopCrossingMasyuRules',
  'worldLoopFullLoops',
  'worldLoopFullLoopsRules',
  'worldLoopGeminiLoop',
  'worldLoopGeminiLoopRules',
  'worldLoopKropkiLoop',
  'worldLoopKropkiLoopRules',
  'worldLoopMaxiLoop',
  'worldLoopMaxiLoopRules',
  'worldLoopMaxiMasyu',
  'worldLoopMaxiMasyuRules',
  'worldLoopMidLoop',
  'worldLoopMidLoopRules',
  'worldLoopRailPool',
  'worldLoopRailPoolRules',
  'worldLoopSimpleLoop',
  'worldLoopSimpleLoopRules',
  'worldLoopSutunaLoop',
  'worldLoopSutunaLoopRules',
  'worldLoopSymmetryLoop',
  'worldLoopSymmetryLoopRules',
  'worldLoopGeradeweg',
  'worldLoopGeradewegRules',
  'worldLoopTransporter',
  'worldLoopTransporterRules',
  'worldLoopTraitorLoops',
  'worldLoopTraitorLoopsRules',
  'worldLoopAdjacentWalk',
  'worldLoopAdjacentWalkRules',
  'worldLoopEnergyWalk',
  'worldLoopEnergyWalkRules',
  'worldLoopFireWalk',
  'worldLoopFireWalkRules',
  'worldLoopIceWalk',
  'worldLoopIceWalkRules',
  'worldLoopMatrixWalk',
  'worldLoopMatrixWalkRules',
  'worldLoopMiasmaWalk',
  'worldLoopMiasmaWalkRules',
  'worldLoopMorningWalk',
  'worldLoopMorningWalkRules',
  'worldLoopRoboticWalk',
  'worldLoopRoboticWalkRules',
  'worldLoopWaterWalk',
  'worldLoopWaterWalkRules',
  'worldLoopMyopia',
  'worldLoopMyopiaRules',
  'worldLoopLoopMashup',
  'worldLoopLoopMashupRules',
  'worldLoopInvisibleSlither',
  'worldLoopInvisibleSlitherRules',
  'worldLoopSingularSlither',
  'worldLoopSingularSlitherRules',
  'worldLoopTurningSlither',
  'worldLoopTurningSlitherRules',
  'worldRegionCue',
  'worldRegionCount',
  'worldCellFigures',
  'worldCellCueDash',
  'worldCellCueSlash',
  'worldCellCueShade',
  'worldPathMintonette',
  'worldPathMintonetteRules',
  'worldPathHungarianLink',
  'worldPathHungarianLinkRules',
  'worldPathUrumiSpirals',
  'worldPathUrumiSpiralsRules',
  'worldPathCurveData',
  'worldPathCurveDataRules',
  'worldPathSnakePit',
  'worldPathSnakePitRules',
  'worldPathRingring',
  'worldPathRingringRules',
  'worldPathPersistence',
  'worldPathPersistenceRules',
  'worldPathGolemGrad',
  'worldPathGolemGradRules',
  'worldPathDoubleCountry',
  'worldPathDoubleCountryRules',
  'worldPathPermaculture',
  'worldPathPermacultureRules',
  'worldRegionDoubleChoco',
  'worldRegionDoubleChocoRules',
  'worldRegionCompass',
  'worldRegionCompassRules',
  'worldRegionSingularCompass',
  'worldRegionSingularCompassRules',
  'worldRegionSashigane',
  'worldRegionSashiganeRules',
  'worldRegionGeminiRegions',
  'worldRegionGeminiRegionsRules',
  'worldRegionDeshon',
  'worldRegionDeshonRules',
  'worldRegionSashiganeDeshon',
  'worldRegionSashiganeDeshonRules',
  'worldRegionDoubleChocoDeshon',
  'worldRegionDoubleChocoDeshonRules',
  'worldRegionPentominousDeshon',
  'worldRegionPentominousDeshonRules',
  'worldCellHidato',
  'worldCellHidatoRules',
  'worldCellKnightHidato',
  'worldCellKnightHidatoRules',
  'worldCellMathPath',
  'worldCellMathPathRules',
  'worldCellMeandering',
  'worldCellMeanderingRules',
  'worldCellJuosan',
  'worldCellJuosanRules',
  'worldCellSlashPack',
  'worldCellSlashPackRules',
  'worldCellPentopia',
  'worldCellPentopiaRules',
  'worldCellQuadPentopia',
  'worldCellQuadPentopiaRules',
  'worldCellSashikabe',
  'worldCellSashikabeRules',
  'worldTrailCue',
  'worldTrailHexPath',
  'worldTrailHexPathRules',
  'worldTrailTriangleMaze',
  'worldTrailTriangleMazeRules',
  'worldTrailNagastra',
  'worldTrailNagastraRules',
  'worldCellCueNumber',
  'worldLogicYinYang',
  'worldLogicYinYangRules',
  'worldLogicTapa',
  'worldLogicTapaRules',
  'worldLogicHeyawake',
  'worldLogicHeyawakeRules',
  'worldLogicKurotto',
  'worldLogicKurottoRules',
  'worldLogicPhysarum',
  'worldLogicPhysarumRules',
  'worldLogicCave',
  'worldLogicCaveRules',
  'worldLogicCoral',
  'worldLogicCoralRules',
  'worldLogicIslandNations',
  'worldLogicIslandNationsRules',
  'worldLogicIslands',
  'worldLogicIslandsRules',
  'worldLogicLitsSize',
  'worldLogicLitsSizeRules',
  'worldLogicCreek',
  'worldLogicCreekRules',
  'worldLogicStreams',
  'worldLogicStreamsRules',
  'worldLogicLakes',
  'worldLogicLakesRules',
  'worldLogicOasis',
  'worldLogicOasisRules',
  'worldLogicFutari',
  'worldLogicFutariRules',
  'worldLogicNoFour',
  'worldLogicNoFourRules',
  'worldLogicStars',
  'worldLogicStarsRules',
  'worldLogicRipple',
  'worldLogicRippleRules',
  'worldLogicSuguru',
  'worldLogicSuguruRules',
  'worldLogicNeighbours',
  'worldLogicNeighboursRules',
  'worldLogicSukoro',
  'worldLogicSukoroRules',
  'worldLogicDoppelblock',
  'worldLogicDoppelblockRules',
  'worldLogicNemo',
  'worldLogicNemoRules',
  'worldRegionRecto',
  'worldRegionRectoRules',
  'worldRegionAraf',
  'worldRegionArafRules',
  'worldLogicAqre',
  'worldLogicAqreRules',
  'worldLogicLits',
  'worldLogicLitsRules',
  'worldLogicSingularCave',
  'worldLogicSingularCaveRules',
  'worldLogicMochikoro',
  'worldLogicMochikoroRules',
  'worldLogicSquareChain',
  'worldLogicSquareChainRules',
  'worldLogicPavement',
  'worldLogicPavementRules',
  'worldLogicArchipelago',
  'worldLogicArchipelagoRules',
  'worldLogicQuietHitori',
  'worldLogicQuietHitoriRules',
  'worldLogicKnapp',
  'worldLogicKnappRules',
  'worldLogicElimination',
  'worldLogicEliminationRules',
  'worldLogicNoSquares',
  'worldLogicNoSquaresRules',
  'worldLogicPata',
  'worldLogicPataRules',
  'worldLogicWhitePento',
  'worldLogicWhitePentoRules',
  'worldLogicTapaIslands',
  'worldLogicTapaIslandsRules',
  'worldLogicTapaPossible',
  'worldLogicTapaPossibleRules',
  'worldLogicFalseTapa',
  'worldLogicFalseTapaRules',
  'worldLogicArrowsTapa',
  'worldLogicArrowsTapaRules',
  'worldLogicTotalAkari',
  'worldLogicTotalAkariRules',
  'worldLogicSingularAkari',
  'worldLogicSingularAkariRules',
  'worldLogicLighthouses',
  'worldLogicLighthousesRules',
  'worldLogicDosun',
  'worldLogicDosunRules',
  'worldLogicGo',
  'worldLogicGoRules',
  'worldLogicXSandwich',
  'worldLogicXSandwichRules',
  'worldLogicSingularTowers',
  'worldLogicSingularTowersRules',
  'worldLogicPointNumbers',
  'worldLogicPointNumbersRules',
  'worldLogicCueLamp',
  'worldLogicCueShip',
  'worldLogicCuePave',
  'worldLogicCueShade',
  'worldLogicCueStar',
  'worldLogicCueStone',
  'worldLogicCueArea',
  'worldLogicCueBlock',
  'worldLogicShadeFamily',
  'worldLogicDigitFamily',
  'worldSudokuEntropic',
  'worldSudokuEntropicRules',
  'worldSudokuMissingArrow',
  'worldSudokuMissingArrowRules',
  'worldSudokuMissingThermo',
  'worldSudokuMissingThermoRules',
  'worldSudokuNoThree',
  'worldSudokuNoThreeRules',
  'worldSudokuApartLine',
  'worldSudokuApartLineRules',
  'worldSudokuTunnel',
  'worldSudokuTunnelRules',
  'worldSudokuSlot',
  'worldSudokuSlotRules',
  'worldSudokuTrishula',
  'worldSudokuTrishulaRules',
  'worldSudokuConsecutive',
  'worldSudokuConsecutiveRules',
  'worldSudokuTransparent',
  'worldSudokuTransparentRules',
  'worldSudokuTermination',
  'worldSudokuTerminationRules',
  'worldSudokuSquares',
  'worldSudokuSquaresRules',
  'worldSudokuEnemies',
  'worldSudokuEnemiesRules',
  'worldSudokuFriends',
  'worldSudokuFriendsRules',
  'worldSudokuSameNeighbours',
  'worldSudokuSameNeighboursRules',
  'worldSudokuMirror',
  'worldSudokuMirrorRules',
  'worldSudokuEscape',
  'worldSudokuEscapeRules',
  'worldSudokuDiagonalApart',
  'worldSudokuDiagonalApartRules',
  'worldSudokuSearch6',
  'worldSudokuSearch6Rules',
  'worldSudokuWeighted',
  'worldSudokuWeightedRules',
  'worldSudokuSandwich',
  'worldSudokuSandwichRules',
  'worldSudokuOutside',
  'worldSudokuOutsideRules',
  'worldSudokuOutside234',
  'worldSudokuOutside234Rules',
  'worldSudokuAntiOutside',
  'worldSudokuAntiOutsideRules',
  'worldSudokuFirstParity',
  'worldSudokuFirstParityRules',
  'worldSudokuBeforeNine',
  'worldSudokuBeforeNineRules',
  'worldSudokuMaximin',
  'worldSudokuMaximinRules',
  'worldSudokuMinimax',
  'worldSudokuMinimaxRules',
  'worldSudokuNextNine',
  'worldSudokuNextNineRules',
  'worldSudokuNextX',
  'worldSudokuNextXRules',
  'worldSudokuDistances',
  'worldSudokuDistancesRules',
  'worldSudokuUnordered',
  'worldSudokuUnorderedRules',
  'worldSudokuPrimeRun',
  'worldSudokuPrimeRunRules',
  'worldSudokuIndexOne',
  'worldSudokuIndexOneRules',
  'worldSudokuMagicSword',
  'worldSudokuMagicSwordRules',
  'worldSudokuRossini',
  'worldSudokuRossiniRules',
  'worldSudokuPole',
  'worldSudokuPoleRules',
  'worldSudokuAntiDiagonal',
  'worldSudokuAntiDiagonalRules',
  'worldSudokuMultiDiagonal',
  'worldSudokuMultiDiagonalRules',
  'worldSudokuQueen',
  'worldSudokuQueenRules',
  'worldSudokuDisguisedQueen',
  'worldSudokuDisguisedQueenRules',
  'worldSudokuAntiWindoku',
  'worldSudokuAntiWindokuRules',
  'worldSudokuLabyrinth',
  'worldSudokuLabyrinthRules',
  'worldSudokuTicTacToe',
  'worldSudokuTicTacToeRules',
  'worldSudokuFractal',
  'worldSudokuFractalRules',
  'worldSudokuTouchy',
  'worldSudokuTouchyRules',
  'worldSudokuTopBottom',
  'worldSudokuTopBottomRules',
  'worldSudokuParityDomino',
  'worldSudokuParityDominoRules',
  'worldSudokuInequality',
  'worldSudokuInequalityRules',
  'worldSudokuRelation',
  'worldSudokuRelationRules',
  'worldSudokuRepeated',
  'worldSudokuRepeatedRules',
  'worldSudokuBattenburg',
  'worldSudokuBattenburgRules',
  'worldSudokuDifferences',
  'worldSudokuDifferencesRules',
  'worldSudokuExclusion',
  'worldSudokuExclusionRules',
  'worldSudokuEqualSums',
  'worldSudokuEqualSumsRules',
  'worldSudokuPlusMinus',
  'worldSudokuPlusMinusRules',
  'worldSudokuDotSum',
  'worldSudokuDotSumRules',
  'worldSudokuProducts',
  'worldSudokuProductsRules',
  'worldSudokuDivisor',
  'worldSudokuDivisorRules',
  'worldSudokuDiagonalBars',
  'worldSudokuDiagonalBarsRules',
  'worldSudokuSameParity',
  'worldSudokuSameParityRules',
  'worldSudokuAntiXv',
  'worldSudokuAntiXvRules',
  'worldSudokuFortress',
  'worldSudokuFortressRules',
  'worldSudokuSameProduct',
  'worldSudokuSameProductRules',
  'worldSudokuSameSum',
  'worldSudokuSameSumRules',
  'worldSudokuSequences',
  'worldSudokuSequencesRules',
  'worldSudokuUpperRight',
  'worldSudokuUpperRightRules',
  'worldSudokuSelfJoint',
  'worldSudokuSelfJointRules',
  'worldSudokuAlive',
  'worldSudokuAliveRules',
  'worldSudokuDisparity',
  'worldSudokuDisparityRules',
  'worldSudokuLeader',
  'worldSudokuLeaderRules',
  'worldSudokuInsideTowers',
  'worldSudokuInsideTowersRules',
  'worldSudokuPointing',
  'worldSudokuPointingRules',
  'worldSudokuPointNext',
  'worldSudokuPointNextRules',
  'worldSudokuSumDetector',
  'worldSudokuSumDetectorRules',
  'worldSudokuHundred',
  'worldSudokuHundredRules',
  'worldSudokuHundredDisjoint',
  'worldSudokuHundredDisjointRules',
  'worldSudokuHundredEdge',
  'worldSudokuHundredEdgeRules',
  'worldSudokuHundredDiagonal',
  'worldSudokuHundredDiagonalRules',
  'worldSudokuHundredOutside',
  'worldSudokuHundredOutsideRules',
  'worldSudokuHundredInequality',
  'worldSudokuHundredInequalityRules',
  'worldSudokuHundredSequence',
  'worldSudokuHundredSequenceRules',
  'worldSudokuHundredTowers',
  'worldSudokuHundredTowersRules',
  'worldSudokuCoded',
  'worldSudokuCodedRules',
  'worldSudokuParityLines',
  'worldSudokuParityLinesRules',
  'worldSudokuIndex258',
  'worldSudokuIndex258Rules',
  'worldSudokuLetterSpots',
  'worldSudokuLetterSpotsRules',
  'worldSudokuExtraZone',
  'worldSudokuExtraZoneRules',
  'worldSudokuSearchNine',
  'worldSudokuSearchNineRules',
  'worldSudokuThreeUp',
  'worldSudokuThreeUpRules',
  'worldSudokuPointingEvens',
  'worldSudokuPointingEvensRules',
  'worldSudokuPyramids',
  'worldSudokuPyramidsRules',
  'worldSudokuClocks',
  'worldSudokuClocksRules',
  'worldSudokuFractions',
  'worldSudokuFractionsRules',
  'worldSudokuNames',
  'worldSudokuNamesRules',
  'worldSudokuZeroDots',
  'worldSudokuZeroDotsRules',
  'worldSudokuZeroArrow',
  'worldSudokuZeroArrowRules',
  'worldSudokuShapes',
  'worldSudokuShapesRules',
  'worldSudokuToroidal',
  'worldSudokuToroidalRules',
  'worldSudokuShifted',
  'worldSudokuShiftedRules',
  'worldSudokuSurplus',
  'worldSudokuSurplusRules',
  'worldSudokuDeficit',
  'worldSudokuDeficitRules',
  'worldSudokuWideTiles',
  'worldSudokuWideTilesRules',
  'worldSudokuExpanded',
  'worldSudokuExpandedRules',
  'worldSudokuTenBoxes',
  'worldSudokuTenBoxesRules',
  'worldSudokuGreySums',
  'worldSudokuGreySumsRules',
  'worldSudokuEight',
  'worldSudokuEightRules',
  'worldSudokuEightSquares',
  'worldSudokuEightSquaresRules',
  'worldSudokuEightResults',
  'worldSudokuEightResultsRules',
  'worldSudokuEightQuotients',
  'worldSudokuEightQuotientsRules',
  'worldSudokuEightProducts',
  'worldSudokuEightProductsRules',
  'worldSudokuEightCages',
  'worldSudokuEightCagesRules',
  'worldSudokuPips',
  'worldSudokuPipsRules',
  'worldSudokuHalfCells',
  'worldSudokuHalfCellsRules',
  'worldSudokuHalfOutside',
  'worldSudokuHalfOutsideRules',
  'worldSudokuHalfThermo',
  'worldSudokuHalfThermoRules',
  'worldSudokuHalfCages',
  'worldSudokuHalfCagesRules',
  'worldSudokuFlower',
  'worldSudokuFlowerRules',
  'worldSudokuMastermind',
  'worldSudokuMastermindRules',
  'worldSudokuDiceLink',
  'worldSudokuDiceLinkRules',
  'worldSudokuSpotOne',
  'worldSudokuSpotOneRules',
  'worldSudokuLayers',
  'worldSudokuLayersRules',
  'worldSudokuOverlaid',
  'worldSudokuOverlaidRules',
  'worldSudokuSamuraiMix',
  'worldSudokuSamuraiMixRules',
  'worldSudokuDisjoint',
  'worldSudokuDisjointRules',
  'worldSudokuChain',
  'worldSudokuChainRules',
  'worldSudokuRing',
  'worldSudokuRingRules',
  'worldSudokuPatchwork',
  'worldSudokuPatchworkRules',
  'worldSudokuDonor',
  'worldSudokuDonorRules',
  'worldSudokuPieceDots',
  'worldSudokuPieceDotsRules',
  'worldSudokuPieceNext',
  'worldSudokuPieceNextRules',
  'worldSudokuPieceSquares',
  'worldSudokuPieceSquaresRules',
  'worldSudokuPieceCages',
  'worldSudokuPieceCagesRules',
  'worldSudokuPieceResults',
  'worldSudokuPieceResultsRules',
  'worldSudokuPieceLess',
  'worldSudokuPieceLessRules',
  'worldFieldFamily',
  'worldSudokuCue',
  'worldSudokuFamily',
  'worldMixWindows',
  'worldMixWindowsRules',
  'worldMixDottedWindows',
  'worldMixDottedWindowsRules',
  'worldMixDottedTapa',
  'worldMixDottedTapaRules',
  'worldMixDottedChain',
  'worldMixDottedChainRules',
  'worldMixDottedDominion',
  'worldMixDottedDominionRules',
  'worldMixDottedWall',
  'worldMixDottedWallRules',
  'worldMixHiddenTapa',
  'worldMixHiddenTapaRules',
  'worldMixBlackHoles',
  'worldMixBlackHolesRules',
  'worldMixTapaChess',
  'worldMixTapaChessRules',
  'worldMixTapaGuard',
  'worldMixTapaGuardRules',
  'worldMixTapaPair',
  'worldMixTapaPairRules',
  'worldMixAqreStars',
  'worldMixAqreStarsRules',
  'worldMixLitsStars',
  'worldMixLitsStarsRules',
  'worldMixLitsGuard',
  'worldMixLitsGuardRules',
  'worldMixCloneWars',
  'worldMixCloneWarsRules',
  'worldMixDoubleYin',
  'worldMixDoubleYinRules',
  'worldMixThreeRules',
  'worldMixThreeRulesRules',
  'worldMixSkyHitori',
  'worldMixSkyHitoriRules',
  'worldMixHiddenHitori',
  'worldMixHiddenHitoriRules',
  'worldMixSwords',
  'worldMixSwordsRules',
  'worldMixTawamurenga',
  'worldMixTawamurengaRules',
  'worldMixHexaHungary',
  'worldMixHexaHungaryRules',
  'worldMixHexaIslands',
  'worldMixHexaIslandsRules',
  'worldMixBinaryStars',
  'worldMixBinaryStarsRules',
  'worldMixQuadTents',
  'worldMixQuadTentsRules',
  'worldMixHiddenMagnets',
  'worldMixHiddenMagnetsRules',
  'worldMixOneWall',
  'worldMixOneWallRules',
  'worldMixBars',
  'worldMixBarsRules',
  'worldMixClonedCanal',
  'worldMixClonedCanalRules',
  'worldMixCodedPair',
  'worldMixCodedPairRules',
  'worldMixSnakesLand',
  'worldMixSnakesLandRules',
  'worldMixTraitorShade',
  'worldMixTraitorShadeRules',
  'worldMixTraitorFleet',
  'worldMixTraitorFleetRules',
  'worldMixEasy123',
  'worldMixEasy123Rules',
  'worldMixEasyStars',
  'worldMixEasyStarsRules',
  'worldMixEasyPool',
  'worldMixEasyPoolRules',
  'worldMixQuadAbc',
  'worldMixQuadAbcRules',
  'worldMixQuadTowers',
  'worldMixQuadTowersRules',
  'worldMixHiddenTowers',
  'worldMixHiddenTowersRules',
  'worldMixHiddenKropki',
  'worldMixHiddenKropkiRules',
  'worldMixSumTowers',
  'worldMixSumTowersRules',
  'worldMixNiagara',
  'worldMixNiagaraRules',
  'worldMixRingKropki',
  'worldMixRingKropkiRules',
  'worldMixHexKropki',
  'worldMixHexKropkiRules',
  'worldMixFigures',
  'worldMixFiguresRules',
  'worldMixDoubleRipple',
  'worldMixDoubleRippleRules',
  'worldMixRippleSuguru',
  'worldMixRippleSuguruRules',
  'worldMixKakuroStars',
  'worldMixKakuroStarsRules',
  'worldMixOrbits',
  'worldMixOrbitsRules',
  'worldMixPairsInRow',
  'worldMixPairsInRowRules',
  'worldMixCandy',
  'worldMixCandyRules',
  'worldMixTraitorNumbers',
  'worldMixTraitorNumbersRules',
  'worldMixSnail',
  'worldMixSnailRules',
  'worldMixCueTwo',
  'worldMixCueBar',
  'worldMixTraitorShade1',
  'worldMixTraitorShade2',
  'worldMixTraitorShade3',
  'worldMixTraitorShade4',
  'worldMixTraitorNumbers1',
  'worldMixTraitorNumbers2',
  'worldMixTraitorNumbers3',
  'worldMixTraitorNumbers4',
  'worldMixTraitorFleet1',
  'worldMixTraitorFleet2',
  'worldMixTraitorFleet3',
  'worldMixTraitorFleet4',
  'worldMixCueTent',
  'worldMixCuePick',
  'worldMixCueFall',
  'worldLoopEqualSegments',
  'worldLoopEqualSegmentsRules',
  'worldLoopLineOfSight',
  'worldLoopLineOfSightRules',
  'worldLoopPolygraph',
  'worldLoopPolygraphRules',
  'worldLoopSheepWolf',
  'worldLoopSheepWolfRules',
  'worldMixStarSudoku',
  'worldMixStarSudokuRules',
  'worldMixCrissCross',
  'worldMixCrissCrossRules',
  'worldMixDoubleCross',
  'worldMixDoubleCrossRules',
  'worldMixStory',
  'worldMixStoryRules',
  'worldMixCueStory',
  'worldKnotSquareJam',
  'worldKnotSquareJamRules',
  'worldKnotQuadJam',
  'worldKnotQuadJamRules',
  'worldKnotFiveCells',
  'worldKnotFiveCellsRules',
  'worldKnotFiveDeshon',
  'worldKnotFiveDeshonRules',
  'worldKnotHeavyDots',
  'worldKnotHeavyDotsRules',
  'worldKnotBoxBlob',
  'worldKnotBoxBlobRules',
  'worldKnotRingFill',
  'worldKnotRingFillRules',
  'worldKnotTwoFill',
  'worldKnotTwoFillRules',
  'worldKnotTwoGalaxies',
  'worldKnotTwoGalaxiesRules',
  'worldKnotFlipShikaku',
  'worldKnotFlipShikakuRules',
  'worldKnotPentaStars',
  'worldKnotPentaStarsRules',
  'worldKnotStarBuilder',
  'worldKnotStarBuilderRules',
  'worldKnotItsYours',
  'worldKnotItsYoursRules',
  'worldKnotSignFour',
  'worldKnotSignFourRules',
  'worldKnotFillHitori',
  'worldKnotFillHitoriRules',
  'worldKnotDoors',
  'worldKnotDoorsRules',
  'worldKnotKurarin',
  'worldKnotKurarinRules',
  'worldKnotKurotto',
  'worldKnotKurottoRules',
  'worldKnotBhaiBahan',
  'worldKnotBhaiBahanRules',
  'worldKnotLandSea',
  'worldKnotLandSeaRules',
  'worldKnotMukonn',
  'worldKnotMukonnRules',
  'worldKnotQuadLoop',
  'worldKnotQuadLoopRules',
  'worldKnotHappiness',
  'worldKnotHappinessRules',
  'worldKnotRetsurin',
  'worldKnotRetsurinRules',
  'worldKnotSentinels',
  'worldKnotSentinelsRules',
  'worldKnotBosnian',
  'worldKnotBosnianRules',
  'worldKnotYajilinStars',
  'worldKnotYajilinStarsRules',
  'worldKnotMasyuStars',
  'worldKnotMasyuStarsRules',
  'worldKnotAchtel',
  'worldKnotAchtelRules',
  'worldKnotFourWinds',
  'worldKnotFourWindsRules',
  'worldKnotRingWinds',
  'worldKnotRingWindsRules',
  'worldKnotStarWinds',
  'worldKnotStarWindsRules',
  'worldKnotTwoRassi',
  'worldKnotTwoRassiRules',
  'worldKnotYinLink',
  'worldKnotYinLinkRules',
  'worldKnotAnglers',
  'worldKnotAnglersRules',
  'worldKnotSquares',
  'worldKnotSquaresRules',
  'worldKnotBoxes',
  'worldKnotBoxesRules',
  'worldKnotCueStarCut',
  'worldKnotCueShadeCut',
  'worldKnotCueStarLine',
  'worldKnotCueDoor',
  'worldKnotSides',
  'worldRegionLogicFamily',
  'worldLineLogicFamily',
  'worldSudokuCueLetter',
  'worldSudokuCueFraction',
  'worldKnotRingStep',
  'worldKnotRingJoin',
  'worldMixRingStep',
  'worldCellLessonDone',
];

/// Общий экран пишет слева направо, и у арабской фразы точка уезжала вправо.
/// Знаки U+2067 и U+2069 держат направление внутри самой фразы.
String worldSay(String key) =>
    L.ui == 'ar' ? '\u2067${L.t(key)}\u2069' : L.t(key);

NativeSpatialLesson worldLoopLesson(WorldMode rule) {
  final board = worldLessonBoard(rule);
  final steps = rule.steps(board);
  WorldState after(int n) =>
      steps.take(n).fold(rule.start(board), (s, step) => step(s));
  SpatialLessonFrame frame(String text, int done, {bool won = false}) => (
    explanation: text,
    field: (context, side) => Center(
      // Порядок знаков и список правил стоят под полем: вместе им нужен квадрат.
      child: FittedBox(
        child: SizedBox(
          width: side,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _LoopStage(
                rule: rule,
                board: board,
                child: LoopField(
                  rule: rule,
                  board: board,
                  play: after(done),
                  cue: won ? null : after(done + 1),
                  won: won,
                ),
              ),
              if (_LoopStage.signs(rule, board) case final signs?) ...[
                const SizedBox(height: 8),
                SignOrder(
                  signs,
                  progress: _signProgress(rule, board, after(done), null, won),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
  final line =
      rule.ink == WorldInk.line ||
      rule is KnotRule && rule.fill == KnotFill.loop;
  // Кадры идут по ходу решения: к шву урок может дойти раньше третьего хода.
  final middle = [
    (rule.cueKey, steps.length ~/ 3),
    if (rule.ink == WorldInk.line)
      ('worldLoopLessonErase', steps.length * 2 ~/ 3),
    if (rule is KnotRule && rule.ring)
      (
        rule.fill == KnotFill.regions
            ? 'worldKnotRingJoin'
            : 'worldKnotRingStep',
        _seamStep(rule, board, [
          for (var n = 0; n <= steps.length; n++) after(n),
        ]),
      ),
    if (rule is MixRule && rule.ring)
      ('worldMixRingStep', steps.length * 2 ~/ 3),
  ]..sort((a, z) => a.$2.compareTo(z.$2));
  return NativeSpatialLesson([
    frame(worldSay(rule.ruleKey), 0),
    for (final (key, done) in middle) frame(worldSay(key), done),
    frame(
      worldSay(line ? 'worldLoopLessonDone' : 'worldCellLessonDone'),
      steps.length,
      won: true,
    ),
  ]);
}

/// Сколько ходов сделано к тому, который переходит через склеенный край.
int _seamStep(KnotRule rule, LoopBoard board, List<WorldState> states) {
  final g = board.grid;
  bool crossed(WorldState s) => [
    for (var y = 0; y < g.h; y++)
      knotLinked(rule, g, s.cells, y * g.w + g.w - 1, 0),
  ].contains(true);
  final at = states.indexWhere(crossed);
  return at < 1 ? states.length * 2 ~/ 3 : at - 1;
}

SignProgress _signProgress(
  WorldMode rule,
  LoopBoard board,
  WorldState play,
  int? tip,
  bool won,
) {
  if (rule is TrailRule) return cycleProgress(board, play.cells);
  if (!won) return signProgress(board, play.edges, tip);
  final n = board.words.join().length;
  return (done: {for (var i = 0; i < n; i++) i}, tip: null, wrong: null);
}

/// Ширина и высота поля в клетках.
(double, double) worldExtent(WorldMode rule, LoopBoard board) =>
    rule is TrailRule
    ? rule.extent(board.grid)
    : rule is MixRule
    ? mixExtent(rule, board.grid)
    : rule is KnotRule
    ? knotExtent(rule, board.grid)
    : (board.grid.w.toDouble(), board.grid.h.toDouble());

/// Поле и то, что к условию относится, но на клетки не ложится:
/// порядок знаков, вместимость, список правил предателя.
class _LoopStage extends StatelessWidget {
  const _LoopStage({
    required this.rule,
    required this.board,
    required this.child,
  });
  final WorldMode rule;
  final LoopBoard board;
  final Widget child;

  /// Ряд знаков, с которым сверяются всю партию; null — в игре его нет.
  static String? signs(WorldMode rule, LoopBoard board) => switch (rule) {
    LoopRule.sutunaLoop => board.words.join(),
    TrailRule.hexPath => cycleSigns,
    _ => null,
  };

  /// Условие под полем — его читают всю партию, поэтому буквы крупные.
  static const _noteStyle = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w700,
  );
  static const _ruleStyle = TextStyle(fontSize: 14, height: 1.25);

  static List<String> _traitorRules(WorldMode rule) => [
    for (final (i, key)
        in (rule is MixRule
                ? [for (var k = 1; k < 5; k++) '${rule.titleKey}$k']
                : const [
                    'worldLoopTraitorAll',
                    'worldLoopTraitorTurns',
                    'worldLoopTraitorOrder',
                    'worldLoopTraitorCount',
                  ])
            .indexed)
      '${i + 1}. ${L.t(key)}',
  ];

  static bool _traitor(WorldMode rule) =>
      rule == LoopRule.traitorLoops || rule is MixRule && rule.traitor;

  /// Высота условия под полем шириной [width]; 0 — его нет.
  static double extra(
    BuildContext context,
    WorldMode rule,
    double width,
    TextScaler scaler,
  ) {
    final bank = rule is MixRule && MixBank.has(rule)
        ? MixBank.height(rule) + 8
        : 0.0;
    if (!_traitor(rule)) {
      return bank +
          switch (rule) {
            LoopRule.transporter ||
            RegionRule.deshon ||
            KnotRule.boxesSquare ||
            CellRule.pentopia ||
            CellRule.quadPentopia => scaler.scale(30) + 8,
            _ => 0,
          };
    }
    var tall = 8.0;
    for (final line in _traitorRules(rule)) {
      final text = TextPainter(
        text: TextSpan(
          text: line,
          style: DefaultTextStyle.of(context).style.merge(_ruleStyle),
        ),
        textDirection: Directionality.of(context),
        textScaler: scaler,
      )..layout(maxWidth: width);
      tall += text.height;
      text.dispose();
    }
    return bank + tall + 2;
  }

  @override
  Widget build(BuildContext context) {
    final colors = GamePlaySurface.boardOf(context);
    final style = _noteStyle.copyWith(color: colors.onCell);
    final note = switch (rule) {
      LoopRule.transporter => Text(
        '${L.t('worldLoopCapacity')}: ${board.number}',
        style: style,
      ),
      RegionRule.deshon => Text(
        '${L.t('worldRegionCount')}: ${board.number}',
        style: style,
      ),
      KnotRule.boxesSquare => Text(
        '${L.t('worldKnotSides')}: ${board.words.skip(1).join(', ')}',
        style: style,
      ),
      CellRule.pentopia || CellRule.quadPentopia => Text(
        '${L.t('worldCellFigures')}: ${board.number}',
        style: style,
      ),
      _ when _traitor(rule) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final line in _traitorRules(rule))
            Text(line, style: _ruleStyle.copyWith(color: colors.onCell)),
        ],
      ),
      _ => null,
    };
    final mode = rule;
    final bank = mode is MixRule && MixBank.has(mode)
        ? MixBank(mode, board)
        : null;
    if (note == null && bank == null) return child;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        child,
        if (bank != null) ...[const SizedBox(height: 8), bank],
        if (note != null) const SizedBox(height: 8),
        if (_traitor(rule) && note != null)
          Directionality(
            textDirection: L.ui == 'ar' ? TextDirection.rtl : TextDirection.ltr,
            child: note,
          )
        else if (note != null)
          FittedBox(fit: BoxFit.scaleDown, child: note),
      ],
    );
  }
}

class WorldLoopScreen extends StatefulWidget {
  const WorldLoopScreen({super.key, required this.state, required this.rule});
  final SharedState state;
  final WorldMode rule;

  @override
  State<WorldLoopScreen> createState() => WorldLoopScreenState();
}

class WorldLoopScreenState extends State<WorldLoopScreen> {
  WorldMode get _rule => widget.rule;
  late final _boards = worldBoards(_rule);
  late final _ladder = LevelLadder(
    gameId: _rule.gameId,
    store: SharedLevelStore(widget.state),
    maxLevel: _boards.length,
  );
  late final _completion = DiogenBoardCompletion(
    widget.state,
    _ladder,
    playVictorySound: true,
  );

  late final _resume = ResumeStore(widget.state, _rule.gameId, 1);

  int? _index;
  WorldState _play = const WorldState();
  int? _picked;

  /// Конец линии под пальцем: по нему ряд знаков показывает, докуда дошли.
  int? _tip;

  /// Клетка, где набрана только первая цифра двузначного числа.
  int? _typing;

  /// Карандаш: цифры идут в пометки. Есть только у судоку.
  bool _pencil = false;
  Set<int> _bad = const {};
  Set<int> _marks = const {};
  Set<int> _broken = const {};
  bool _wrong = false, _won = false, _settled = false;
  int _hints = 0;
  final _history = <(WorldState, Set<int>)>[];

  // Один жест либо рисует, либо стирает: решает его первый участок.
  bool? _drawing;
  (WorldState, Set<int>)? _before;

  LoopBoard get _board => _boards[_index!];

  /// Текущий ход и доска — для проб.
  @visibleForTesting
  WorldState get play => _play;
  @visibleForTesting
  LoopBoard get board => _board;
  @visibleForTesting
  bool get won => _won;

  /// Готовое положение обычным ходом — для проб и съёмки.
  @visibleForTesting
  Future<void> place(WorldState next) async {
    _history.add((_play, _marks));
    setState(() => _put(next));
    await _settle();
  }

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _completion.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    await _ladder.load();
    if (!mounted) return;
    final index = _completion.playingLevel - 1;
    final saved = SpatialCourse.personal ? await _resume.load() : null;
    if (!mounted) return;
    _start(index);
    if (saved == null || saved['level'] != index) return;
    // Запись чужой доски или другого вида хода молча пропускается.
    final edges = saved['edges'],
        cells = saved['cells'],
        hints = saved['hints'];
    final fresh = _rule.start(_boards[index]);
    if (edges is! int || cells is! List || hints is! int) return;
    if (_rule.ink != WorldInk.trail && cells.length != fresh.cells.length)
      return;
    final play = WorldState(edges: edges, cells: cells.cast<int>().toList());
    if (_rule.isSolved(_boards[index], play)) return;
    setState(() {
      _play = play;
      _hints = hints;
    });
    _fault(); // Вернулся к неверной доске — видит, что не так.
  }

  /// Начатая партия переживает выход и звонок.
  void _keep() {
    if (!SpatialCourse.personal || _index == null) return;
    if (_won || _play.same(_rule.start(_board))) {
      unawaited(_resume.clear());
    } else {
      unawaited(
        _resume.save({
          'level': _index,
          'edges': _play.edges,
          'cells': _play.cells,
          'hints': _hints,
        }),
      );
    }
  }

  void _start(int index) {
    LessonUsed.reset();
    _completion.reset();
    setState(() {
      _index = index;
      _play = _rule.start(_boards[index]);
      _picked = null;
      _typing = null;
      _bad = const {};
      _marks = const {};
      _broken = const {};
      _wrong = _won = _settled = false;
      _hints = 0;
      _history.clear();
      _drawing = null;
      _before = null;
    });
  }

  /// Правка сделана: прежнее замечание снимается.
  void _put(WorldState next) {
    _play = next;
    _broken = const {};
    _bad = const {};
    _wrong = false;
  }

  void _drag(int from, int to) {
    if (_won) return;
    final step = _rule.drag(_board, _play, from, to, _drawing);
    if (step == null) return;
    final (next, draw) = step;
    _before ??= (_play, _marks);
    _drawing ??= draw;
    if (next.same(_play)) return;
    setState(() {
      _put(next);
      _tip = draw ? to : from;
      if (draw && (_marks.contains(from) || _marks.contains(to))) {
        _marks = {..._marks}
          ..remove(from)
          ..remove(to);
      }
    });
  }

  Future<void> _dragEnd() async {
    final before = _before;
    _before = null;
    _drawing = null;
    if (before == null || before.$1.same(_play)) return;
    // Перерисовка нужна кнопке «Отменить»: сам штрих уже на экране.
    setState(() => _history.add(before));
    await _settle();
  }

  /// Доска проверяется сама, как только доведена до проверяемого вида.
  Future<void> _settle() async {
    _keep();
    if (_typing != null && !_rule.isSolved(_board, _play)) {
      _completion.editAccepted(); // Двузначное число ещё набирают.
      return;
    }
    if (_rule.isReady(_board, _play) && _rule.isSolved(_board, _play)) {
      setState(() {
        _won = true;
        _picked = null;
        _typing = null;
      });
      _keep();
      await _completion.saveInlineWin(stars: math.max(1, 3 - _hints));
      if (mounted) setState(() => _settled = true);
      return;
    }
    if (!_fault()) {
      _completion.editAccepted();
      return;
    }
    await _completion.rejectBoard();
  }

  /// Показывает, что на доске не так; false — замечать пока нечего.
  bool _fault() {
    final ready = _rule.isReady(_board, _play);
    // Повтор или разрыв счёта видны сразу, не дожидаясь полного поля.
    if (!ready && _rule.ink != WorldInk.numbers) return false;
    final bad = _rule.brokenCells(_board, _play);
    if (!ready && bad.isEmpty) return false;
    setState(() {
      _wrong = true;
      _bad = bad;
      if (ready) _broken = _rule.brokenClues(_board, _play).toSet();
    });
    return true;
  }

  Future<void> _tap(int cell) async {
    if (_won) return;
    final step = _rule.tap(_board, _play, cell, _picked);
    if (step == null) {
      if (_board.blocked.contains(cell)) return;
      _history.add((_play, _marks));
      setState(() {
        _marks = {..._marks};
        if (!_marks.remove(cell)) _marks.add(cell);
      });
      _completion.editAccepted();
      return;
    }
    final (next, picked) = step;
    if (next.same(_play)) {
      final typed = _typing != null;
      setState(() {
        _picked = picked;
        _typing = null;
      });
      if (typed) await _settle();
      return;
    }
    _history.add((_play, _marks));
    setState(() {
      _put(next);
      _picked = picked;
    });
    await _settle();
  }

  /// Наибольшее число клетки; 0 — цифр в режиме не набирают.
  int _most(LoopBoard board, int cell) => switch (_rule) {
    final CellRule mode when mode.ink == WorldInk.numbers => mode.most(
      board,
      cell,
    ),
    final LogicRule mode when mode.typed => mode.most(board, cell),
    final MixRule mode when mode.keyed(board, cell) => mode.keys(board),
    final SudokuRule mode => mode.zero ? board.number : mode.digits(board).last,
    _ => 0,
  };
  bool get _typed =>
      _rule.ink == WorldInk.numbers &&
      (_rule is! LogicRule || (_rule as LogicRule).typed);

  /// Цифра с общей клавиатуры; ноль приходит кодом 10.
  Future<void> _digit(int key) async {
    final cell = _picked;
    if (_won || cell == null) return;
    if (_rule case final SudokuRule sudoku) {
      final next = _pencil
          ? sudoku.note(_board, _play, cell, key)
          : sudoku.put(_board, _play, cell, key);
      if (next.same(_play)) return;
      _history.add((_play, _marks));
      setState(() => _pencil ? _play = next : _put(next));
      if (_pencil) {
        _keep();
        _completion.editAccepted();
      } else {
        await _settle();
      }
      return;
    }
    final digit = key % 10, top = _most(_board, cell);
    final joined = _typing == cell ? _play.cells[cell] * 10 + digit : digit;
    final value = joined <= top ? joined : digit;
    if (value == 0) return;
    if (_typing != cell) _history.add((_play, _marks));
    setState(() {
      _put(_play.withCell(cell, value));
      _typing = value * 10 <= top ? cell : null;
    });
    await _settle();
  }

  Future<void> _erase() async {
    final cell = _picked;
    if (_won || cell == null || _play.cells[cell] == 0) return;
    if (_typing != cell) _history.add((_play, _marks));
    setState(() {
      _put(_play.withCell(cell, 0));
      _typing = null;
    });
    await _settle();
  }

  void _undo() {
    if (_won || _history.isEmpty) return;
    final (play, marks) = _history.removeLast();
    setState(() {
      _put(play);
      _marks = marks;
      _picked = null;
      _typing = null;
    });
    _keep();
    _completion.editAccepted();
  }

  Future<void> _hint() async {
    if (_won) return;
    final next = _rule.hint(_board, _play);
    if (next.same(_play)) return;
    _history.add((_play, _marks));
    setState(() {
      _hints++;
      _typing = null;
      _put(next);
    });
    await _settle();
  }

  @override
  Widget build(BuildContext context) => SpatialCourse(
    ladder: _ladder,
    ready: _index != null,
    rule: worldSay(_rule.ruleKey),
    prepare: (level) => _start(level - 1),
    nativeLesson: () => worldLoopLesson(_rule),
    route: _rule.route,
    preview: WorldLoopPreview(_rule, level: _index == null ? 1 : _index! + 1),
    game: _game(context),
  );

  /// Пять цифр и «стереть» помещаются в один ряд: поле получает больше места.
  bool _oneRow(LoopBoard board) =>
      _rule is MixRule && (_rule as MixRule).keys(board) < 6 ||
      _rule is SudokuRule &&
          (_rule as SudokuRule).free &&
          board.number < 6 &&
          !(_rule as SudokuRule).zero;

  Widget _keys(LoopBoard board) {
    var top = 0;
    for (var c = 0; c < board.grid.size; c++) {
      if (!board.blocked.contains(c)) top = math.max(top, _most(board, c));
    }
    return SudokuKeys(
      n: math.min(9, top),
      zero: top > 9 || (_rule is SudokuRule && (_rule as SudokuRule).zero),
      label: switch (_rule) {
        SudokuRule.fractions ||
        SudokuRule.names => (d) => (_rule as SudokuRule).label(board, d),
        final MixRule mode => (d) => d == 10 ? '0' : mode.label(board, d),
        _ => null,
      },
      firstRowCount: _oneRow(board) ? null : 5,
      maxRows: _oneRow(board) ? 1 : 2,
      enabled: _picked != null && !_won,
      onDigit: _digit,
      onErase: _erase,
      onPaint: (_) {},
      digitKey: sudokuDigitKeys('world'),
      eraseKey: const ValueKey('world-erase'),
    );
  }

  GameShell _game(BuildContext context) {
    final index = _index;
    final title = L.t(_rule.titleKey);
    return GameShell(
      title: title,
      auroraTransparentField: true,
      hud: index == null ? const [] : [spatialLevelHud(index, _boards.length)],
      onRules: () =>
          showGameRules(context, title: title, ruleKey: _rule.ruleKey),
      levelMap: SpatialCourse.personal,
      playLevel: SpatialCourse.personal
          ? (n) => SpatialCourse.play(
              context,
              _ladder,
              n,
              (level) => _start(level - 1),
            )
          : null,
      toolbar: _settled
          ? _completion.inlineResult(
              context,
              playNext: () => _start(_ladder.level - 1),
            )
          : null,
      field: (context, height) {
        if (index == null)
          return const Center(child: CircularProgressIndicator());
        final board = _board;
        return LayoutBuilder(
          builder: (context, box) {
            const cue = 44.0;
            final (wide, tall) = worldExtent(_rule, board);
            final keys = !_typed
                ? 0.0
                : _oneRow(board)
                ? 64.0
                : 124.0;
            final signs = _LoopStage.signs(_rule, board);
            final row = signs == null
                ? 0.0
                : SignOrder.height(signs.length, box.maxWidth - 12) + 8;
            // Список правил при крупном шрифте не должен съедать поле:
            // буквы уступают, пока клетка не станет не мельче 32 точек.
            var scaler = MediaQuery.textScalerOf(context);
            double under() =>
                _LoopStage.extra(context, _rule, box.maxWidth - 12, scaler);
            double left() => height - cue - keys - row - under() - 8;
            if (_LoopStage._traitor(_rule)) {
              for (final most in const [1.35, 1.2, 1.1, 1.0]) {
                if (left() / tall >= 32) break;
                scaler = scaler.clamp(maxScaleFactor: most);
              }
            }
            final below = under();
            final top = signs != null || below > 0;
            final room = left();
            final unit = math.max(
              0.0,
              // Лоскут 3×3 не растягивается на весь экран.
              math.min(96, math.min((box.maxWidth - 12) / wide, room / tall)),
            );
            final hint = SizedBox(
              height: cue,
              child: Center(
                child: Text(
                  _won
                      ? ''
                      : _wrong
                      ? L.t('spatialCutCheckFailed')
                      : worldSay(_rule.cueKey),
                  key: const ValueKey('world-loop-cue'),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: _wrong
                        ? GamePlaySurface.boardOf(context).wrong
                        : GamePlaySurface.boardOf(context).onCell,
                  ),
                ),
              ),
            );
            return CenteredGameField.list(
              children: [
                // Образец снизу, подпись сверху: поле остаётся по центру.
                if (top) hint,
                SizedBox(
                  // Список правил предателя читают во всю ширину экрана.
                  width: _LoopStage._traitor(_rule)
                      ? box.maxWidth - 12
                      : unit * wide,
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(textScaler: scaler),
                    child: _LoopStage(
                      rule: _rule,
                      board: board,
                      child: Semantics(
                        label: '$title. ${L.t(_rule.ruleKey)}',
                        child: SizedBox(
                          width: unit * wide,
                          child: LoopField(
                            rule: _rule,
                            board: board,
                            play: _play,
                            marks: _marks,
                            broken: _broken,
                            badCells: _bad,
                            picked: _picked,
                            won: _won,
                            onDrag: _won ? null : _drag,
                            onDragEnd: _dragEnd,
                            onMark: _tap,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (!top) hint,
                if (signs != null) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    width: box.maxWidth - 12,
                    child: SignOrder(
                      signs,
                      progress: _signProgress(_rule, board, _play, _tip, _won),
                    ),
                  ),
                ],
                if (keys > 0) SizedBox(height: keys, child: _keys(board)),
              ],
            );
          },
        );
      },
      auxRow: index == null
          ? null
          : AuxBar(
              children: [
                AuxAction(
                  icon: Icons.undo,
                  label: L.t('btn_undo'),
                  onPressed: _won || _history.isEmpty ? null : _undo,
                ),
                AuxAction(
                  icon: Icons.lightbulb_outline,
                  label: L.t('btn_hint'),
                  onPressed: _won ? null : _hint,
                ),
                if (_rule is SudokuRule)
                  AuxAction(
                    key: const Key('world-pencil'),
                    icon: Icons.edit_outlined,
                    jewelAssetId: 'notes',
                    label: L.t('sudokuPencilMode'),
                    active: _pencil,
                    onPressed: _won
                        ? null
                        : () => setState(() => _pencil = !_pencil),
                  ),
                AuxAction(
                  inPause: true,
                  icon: Icons.refresh,
                  label: L.t('restart'),
                  onPressed: _won && !_settled ? null : () => _start(index),
                ),
              ],
            ),
    );
  }
}

/// Доска уровня без ответа: превью входа и списка режимов.
class WorldLoopPreview extends StatelessWidget {
  const WorldLoopPreview(this.rule, {super.key, this.level = 1});
  final WorldMode rule;
  final int level;

  @override
  Widget build(BuildContext context) {
    final boards = worldBoards(rule);
    final board = boards[(level - 1).clamp(0, boards.length - 1)];
    return LayoutBuilder(
      builder: (context, box) {
        final (wide, tall) = worldExtent(rule, board);
        final unit = math.min(
          math.max(0.0, box.maxWidth - 16) / wide,
          math.max(0.0, box.maxHeight - 16) / tall,
        );
        return Center(
          child: SizedBox(
            width: unit * wide,
            height: unit * tall,
            child: LoopField(rule: rule, board: board, play: rule.start(board)),
          ),
        );
      },
    );
  }
}
