import 'chess_blind_road.dart';
import 'followup_runner_kind.dart' show RunnerScenario;
import 'find_move_road.dart';
import 'hidden_character_road.dart';
import 'monster_trait_road.dart';
import 'native_route_board_runner.dart';
import 'object_tracker_road.dart';
import 'pilot_run.dart';
import 'proofreading_road.dart';
import 'queens_placement_road.dart';
import 'road_theme.dart';
import 'runner_hubs.dart';
import 'solitaire_chess_road.dart';
import 'submarines_road.dart';

const labRunnerKeys = [
  'runnerObjectTracker',
  'runnerObjectTrackerDesc',
  'runnerMonsterTraits',
  'runnerMonsterTraitsDesc',
  'runnerHiddenCharacter',
  'runnerHiddenCharacterDesc',
  'runnerProofreading',
  'runnerProofreadingDesc',
  'runnerSubmarines',
  'runnerSubmarinesDesc',
  'runnerMapColour',
  'runnerMapColourDesc',
  'runnerDominoPair',
  'runnerDominoPairDesc',
  'runnerPegJump',
  'runnerPegJumpDesc',
  'runnerSignpostLink',
  'runnerSignpostLinkDesc',
  'runnerInertiaSlide',
  'runnerInertiaSlideDesc',
  'runnerFindMove',
  'runnerFindMoveDesc',
  'runnerSolitaireChess',
  'runnerSolitaireChessDesc',
  'runnerQueensPlacement',
  'runnerQueensPlacementDesc',
  'runnerChessBlind',
  'runnerChessBlindDesc',
];

/// These entries belong to the standalone laboratory. Adding one here
/// deliberately cannot register a card or route in the shipping app.
enum LabRunnerKind implements RunnerScenario {
  tracker(
    'object-tracker',
    'runnerObjectTracker',
    RunnerHub.search,
    trackerTheme,
  ),
  traits(
    'monster-traits',
    'runnerMonsterTraits',
    RunnerHub.search,
    monsterTheme,
  ),
  hidden(
    'hidden-character',
    'runnerHiddenCharacter',
    RunnerHub.search,
    hiddenTheme,
  ),
  proofread(
    'proofreading',
    'runnerProofreading',
    RunnerHub.search,
    proofreadingTheme,
  ),
  submarines(
    'submarines',
    'runnerSubmarines',
    RunnerHub.search,
    submarinesTheme,
  ),
  map('map', 'runnerMapColour', RunnerHub.search, mapRoadTheme),
  domino('dominosa', 'runnerDominoPair', RunnerHub.search, dominoRoadTheme),
  pegs('pegs', 'runnerPegJump', RunnerHub.chess, pegRoadTheme),
  signpost(
    'signpost',
    'runnerSignpostLink',
    RunnerHub.chess,
    signpostRoadTheme,
  ),
  inertia('inertia', 'runnerInertiaSlide', RunnerHub.chess, iceRoadTheme),
  tactics('find-move', 'runnerFindMove', RunnerHub.chess, tacticRoadTheme),
  solitaire(
    'solitaire-chess',
    'runnerSolitaireChess',
    RunnerHub.chess,
    solitaireRoadTheme,
  ),
  queens(
    'knights-queens',
    'runnerQueensPlacement',
    RunnerHub.chess,
    queensRoadTheme,
  ),
  blind('chess-blind', 'runnerChessBlind', RunnerHub.chess, blindRoadTheme);

  const LabRunnerKind(this.slug, this.titleKey, this.hub, this.theme);

  @override
  final String slug, titleKey;
  @override
  final RunnerHub hub;
  @override
  final RunnerRoadTheme theme;
  @override
  String get route => '/games/$slug-runner';
  @override
  String get descriptionKey => '${titleKey}Desc';

  @override
  Future<LanePilotRun> load(int seed) async => switch (this) {
    tracker => ObjectTrackerRoad(),
    traits => MonsterTraitRoad(seed),
    hidden => HiddenCharacterRoad(seed),
    proofread => ProofreadingRoad.load(seed),
    submarines => SubmarinesRoad(seed),
    map => NativeRouteBoardRunner.load(NativeRouteBoardKind.map),
    domino => NativeRouteBoardRunner.load(NativeRouteBoardKind.domino),
    pegs => NativeRouteBoardRunner.load(NativeRouteBoardKind.pegs),
    signpost => NativeRouteBoardRunner.load(NativeRouteBoardKind.signpost),
    inertia => NativeRouteBoardRunner.load(NativeRouteBoardKind.inertia),
    tactics => FindMoveRoad.load(seed),
    solitaire => SolitaireChessRoad.load(seed),
    queens => QueensPlacementRoad.load(seed),
    blind => ChessBlindRoad.load(seed),
  };
}

const trackerTheme = RunnerRoadTheme(
  track: 0x314959,
  trackAlternate: 0x293c50,
  gate: 0x6e9aa7,
  gateSign: 0x324858,
  horizon: 0xe8e9e0,
  zenith: 0x6078a3,
  haze: 0x91adc4,
  trail: 0xa0d9df,
  avatar: RunnerRoadAvatar.scoutLens,
);

const monsterTheme = RunnerRoadTheme(
  track: 0x54495f,
  trackAlternate: 0x423951,
  gate: 0xb69bd3,
  gateSign: 0x4a375f,
  horizon: 0xfbe8dd,
  zenith: 0xa285b4,
  haze: 0xb59ec7,
  trail: 0xf4c49c,
  avatar: RunnerRoadAvatar.scoutLens,
  setting: RunnerRoadSetting.lanternMarket,
);

const hiddenTheme = RunnerRoadTheme(
  track: 0x394d46,
  trackAlternate: 0x2e423c,
  gate: 0xafc780,
  gateSign: 0x294c3f,
  horizon: 0xf5dbaf,
  zenith: 0x4c7c76,
  haze: 0x9bba9f,
  trail: 0xebe097,
  avatar: RunnerRoadAvatar.scoutLens,
  setting: RunnerRoadSetting.lanternMarket,
);

const proofreadingTheme = RunnerRoadTheme(
  track: 0x375965,
  trackAlternate: 0x2e4e5a,
  gate: 0x93d3ca,
  gateSign: 0x214652,
  horizon: 0xeee3cf,
  zenith: 0x436b91,
  haze: 0xadc9ca,
  trail: 0xa8f4d9,
  avatar: RunnerRoadAvatar.scoutLens,
);

const submarinesTheme = RunnerRoadTheme(
  track: 0x264b74,
  trackAlternate: 0x1d4167,
  gate: 0x6ac9e5,
  gateSign: 0x1e476a,
  horizon: 0xc2e4ee,
  zenith: 0x294d81,
  haze: 0x7aa6cc,
  trail: 0x80d6f6,
  avatar: RunnerRoadAvatar.waterDrop,
);

const mapRoadTheme = RunnerRoadTheme(
  track: 0x585841,
  trackAlternate: 0x494d37,
  gate: 0xcec491,
  gateSign: 0x454d35,
  horizon: 0xf4e3b9,
  zenith: 0x6f8875,
  haze: 0xb6b599,
  trail: 0xd5e8ad,
  avatar: RunnerRoadAvatar.shapeToken,
  setting: RunnerRoadSetting.lanternMarket,
);

const dominoRoadTheme = RunnerRoadTheme(
  track: 0x434051,
  trackAlternate: 0x3a3648,
  gate: 0xd3b9da,
  gateSign: 0x53476c,
  horizon: 0xf4eee6,
  zenith: 0x646489,
  haze: 0xa89fc5,
  trail: 0xeed1de,
  avatar: RunnerRoadAvatar.klondikeCards,
);

const pegRoadTheme = RunnerRoadTheme(
  track: 0x654c45,
  trackAlternate: 0x523f38,
  gate: 0xedbb8d,
  gateSign: 0x5f463a,
  horizon: 0xffe5bf,
  zenith: 0x6e7999,
  haze: 0xb3958c,
  trail: 0xf4cfa2,
  avatar: RunnerRoadAvatar.hanoiDisc,
  setting: RunnerRoadSetting.lanternMarket,
);

const signpostRoadTheme = RunnerRoadTheme(
  track: 0x43535f,
  trackAlternate: 0x394953,
  gate: 0xd4d7f5,
  gateSign: 0x34395e,
  horizon: 0xe5d8e9,
  zenith: 0x546482,
  haze: 0x9c9bb1,
  trail: 0xd2bffc,
  avatar: RunnerRoadAvatar.chessKnight,
);

const iceRoadTheme = RunnerRoadTheme(
  track: 0x497995,
  trackAlternate: 0x3e6885,
  gate: 0x93dff1,
  gateSign: 0x285674,
  horizon: 0xe2f5fc,
  zenith: 0x3c6b9b,
  haze: 0xb4cede,
  trail: 0xbdfff3,
  avatar: RunnerRoadAvatar.waterDrop,
);

const tacticRoadTheme = RunnerRoadTheme(
  track: 0x525956,
  trackAlternate: 0x454d46,
  gate: 0xe0bf8e,
  gateSign: 0x4a513e,
  horizon: 0xe8d1a9,
  zenith: 0x526f6b,
  haze: 0x989c8b,
  trail: 0xecd6a1,
  avatar: RunnerRoadAvatar.chessKnight,
  setting: RunnerRoadSetting.lanternMarket,
);

const solitaireRoadTheme = RunnerRoadTheme(
  track: 0x4e4765,
  trackAlternate: 0x3d3855,
  gate: 0xd9c0f5,
  gateSign: 0x463663,
  horizon: 0xede0f5,
  zenith: 0x61527d,
  haze: 0xaa9db9,
  trail: 0xffe3af,
  avatar: RunnerRoadAvatar.chessKnight,
);

const queensRoadTheme = RunnerRoadTheme(
  track: 0x4c3755,
  trackAlternate: 0x402d4c,
  gate: 0xf0bccc,
  gateSign: 0x5a365f,
  horizon: 0xf9dacd,
  zenith: 0x725a87,
  haze: 0xc397af,
  trail: 0xffd5ad,
  avatar: RunnerRoadAvatar.chessKnight,
  setting: RunnerRoadSetting.lanternMarket,
);

const blindRoadTheme = RunnerRoadTheme(
  track: 0x323e5b,
  trackAlternate: 0x2b354f,
  gate: 0xa4cbe9,
  gateSign: 0x303b69,
  horizon: 0xd0cde9,
  zenith: 0x3f4a76,
  haze: 0x8a92b3,
  trail: 0xeedca7,
  avatar: RunnerRoadAvatar.chessKnight,
);
