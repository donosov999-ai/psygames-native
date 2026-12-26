/// Palette and optional scenery for the shared native road renderer.
enum RunnerRoadAvatar {
  numeral,
  paperBird,
  cargoCrate,
  waterDrop,
  sortingBall,
  sortingNut,
  hanoiDisc,
  chessKnight,
  sokobanWorker,
  sokobanPush,
  slidingTile,
  sudokuAnimal,
  cakeSlice,
  pizzaSlice,
  cakeTray,
  pizzaTray,
  queueAnimal,
  shapeToken,
  klondikeCards,
  scoutLens,
  mahjongToken,
  traitMonster,
}

enum RunnerRoadSetting { coast, lanternMarket }

class RunnerRoadTheme {
  const RunnerRoadTheme({
    required this.track,
    required this.trackAlternate,
    required this.gate,
    required this.gateSign,
    required this.horizon,
    required this.zenith,
    required this.haze,
    required this.trail,
    this.avatar = RunnerRoadAvatar.numeral,
    this.roadsideModel,
    this.setting = RunnerRoadSetting.coast,
    this.quietCheckpoints = false,
  });

  final int track, trackAlternate, gate, gateSign, horizon, zenith, haze, trail;
  final RunnerRoadAvatar avatar;
  final String? roadsideModel;
  final RunnerRoadSetting setting;
  final bool quietCheckpoints;
}

const vocabularyRoadTheme = RunnerRoadTheme(
  track: 0x354869,
  trackAlternate: 0x304361,
  gate: 0x296b80,
  gateSign: 0x102942,
  horizon: 0xeec4a4,
  zenith: 0x444a78,
  haze: 0xa999b2,
  trail: 0xf5bd6c,
  avatar: RunnerRoadAvatar.paperBird,
  setting: RunnerRoadSetting.lanternMarket,
  roadsideModel: 'assets/runner_pilot/decoration-tents.glb',
);

const sudokuRoadTheme = RunnerRoadTheme(
  track: 0x41415a,
  trackAlternate: 0x37384d,
  gate: 0x563d83,
  gateSign: 0x251639,
  horizon: 0xd1bded,
  zenith: 0x65539d,
  haze: 0xb3a8d6,
  trail: 0xe7bdff,
);

const goodsRoadTheme = RunnerRoadTheme(
  track: 0x66513e,
  trackAlternate: 0x594636,
  gate: 0x9b5838,
  gateSign: 0x402a24,
  horizon: 0xffd1a2,
  zenith: 0x3f696c,
  haze: 0xc9b19e,
  trail: 0xffcf79,
  avatar: RunnerRoadAvatar.cargoCrate,
  setting: RunnerRoadSetting.lanternMarket,
  roadsideModel: 'assets/runner_pilot/decoration-tents.glb',
);

const waterRoadTheme = RunnerRoadTheme(
  track: 0x235c6d,
  trackAlternate: 0x1e5061,
  gate: 0x2392a1,
  gateSign: 0x164353,
  horizon: 0xc6f5ee,
  zenith: 0x3f879f,
  haze: 0x8ac4cb,
  trail: 0x92f7f4,
  avatar: RunnerRoadAvatar.waterDrop,
  setting: RunnerRoadSetting.lanternMarket,
);

const ballsRoadTheme = RunnerRoadTheme(
  track: 0x473a70,
  trackAlternate: 0x3b305c,
  gate: 0x8e60bd,
  gateSign: 0x392550,
  horizon: 0xffcfec,
  zenith: 0x7363ad,
  haze: 0xc7a3d6,
  trail: 0xeab2ff,
  avatar: RunnerRoadAvatar.sortingBall,
  setting: RunnerRoadSetting.lanternMarket,
);

const nutsRoadTheme = RunnerRoadTheme(
  track: 0x444d54,
  trackAlternate: 0x384149,
  gate: 0xa36f46,
  gateSign: 0x392a27,
  horizon: 0xf1cdb0,
  zenith: 0x536d7f,
  haze: 0xa7a3a2,
  trail: 0xffce8e,
  avatar: RunnerRoadAvatar.sortingNut,
);

const hanoiRoadTheme = RunnerRoadTheme(
  track: 0x345b50,
  trackAlternate: 0x2b4d44,
  gate: 0xad7d4b,
  gateSign: 0x393824,
  horizon: 0xf1dfa9,
  zenith: 0x6b9e77,
  haze: 0xaebf9d,
  trail: 0xc5efab,
  avatar: RunnerRoadAvatar.hanoiDisc,
);

const visualRoadTheme = RunnerRoadTheme(
  track: 0x4c4e65,
  trackAlternate: 0x414357,
  gate: 0x7168a3,
  gateSign: 0x252d4a,
  horizon: 0xd4dff6,
  zenith: 0x59618b,
  haze: 0xa5b5d3,
  trail: 0xffcf84,
  avatar: RunnerRoadAvatar.paperBird,
  setting: RunnerRoadSetting.lanternMarket,
);

const digitRoadTheme = RunnerRoadTheme(
  track: 0x354364,
  trackAlternate: 0x293853,
  gate: 0x666fb0,
  gateSign: 0x263052,
  horizon: 0xf3cdbc,
  zenith: 0x4c4f84,
  haze: 0xb4abc1,
  trail: 0xbbccff,
  avatar: RunnerRoadAvatar.paperBird,
  setting: RunnerRoadSetting.lanternMarket,
);

const phonemeRoadTheme = RunnerRoadTheme(
  track: 0x315749,
  trackAlternate: 0x2a4b44,
  gate: 0x589b7a,
  gateSign: 0x213e36,
  horizon: 0xf5d8b0,
  zenith: 0x548b81,
  haze: 0xb6c8aa,
  trail: 0xb7f1c9,
  avatar: RunnerRoadAvatar.paperBird,
  setting: RunnerRoadSetting.lanternMarket,
);

const flankerRoadTheme = RunnerRoadTheme(
  track: 0x493b58,
  trackAlternate: 0x3a314c,
  gate: 0x966aab,
  gateSign: 0x352646,
  horizon: 0xf5d1db,
  zenith: 0x715a89,
  haze: 0xaca0bc,
  trail: 0xf3c3f7,
  avatar: RunnerRoadAvatar.paperBird,
  setting: RunnerRoadSetting.lanternMarket,
);

const wordPairsRoadTheme = RunnerRoadTheme(
  track: 0x4b3e60,
  trackAlternate: 0x3d3351,
  gate: 0x795a88,
  gateSign: 0x362849,
  horizon: 0xffdab3,
  zenith: 0x72537e,
  haze: 0xc8a2b8,
  trail: 0xffcc8f,
  avatar: RunnerRoadAvatar.paperBird,
  setting: RunnerRoadSetting.lanternMarket,
  roadsideModel: 'assets/runner_pilot/decoration-tents.glb',
);

const breathRoadTheme = RunnerRoadTheme(
  track: 0x235654,
  trackAlternate: 0x204d4e,
  gate: 0x68a6a3,
  gateSign: 0x224548,
  horizon: 0xb7d5cb,
  zenith: 0x435e79,
  haze: 0x9cb5b9,
  trail: 0xb4e6d3,
  avatar: RunnerRoadAvatar.waterDrop,
  quietCheckpoints: true,
);

const scholarsRoadTheme = RunnerRoadTheme(
  track: 0x69493d,
  trackAlternate: 0x513a37,
  gate: 0x926d40,
  gateSign: 0x392722,
  horizon: 0xf5d5ae,
  zenith: 0x665371,
  haze: 0xbda2a4,
  trail: 0xffcc7e,
  avatar: RunnerRoadAvatar.chessKnight,
  setting: RunnerRoadSetting.lanternMarket,
);

const patternRoadTheme = RunnerRoadTheme(
  track: 0x304b5c,
  trackAlternate: 0x273e51,
  gate: 0x377d85,
  gateSign: 0x192e46,
  horizon: 0xf1d6af,
  zenith: 0x486b86,
  haze: 0xb4c1c3,
  trail: 0x91d8df,
  setting: RunnerRoadSetting.lanternMarket,
);

const scaleRoadTheme = RunnerRoadTheme(
  track: 0x25494d,
  trackAlternate: 0x203e45,
  gate: 0x248071,
  gateSign: 0x1e3d47,
  horizon: 0xcce9db,
  zenith: 0x48737d,
  haze: 0xa8c6c0,
  trail: 0x88e4ce,
  avatar: RunnerRoadAvatar.sortingBall,
  setting: RunnerRoadSetting.lanternMarket,
);

const lexicalRoadTheme = RunnerRoadTheme(
  track: 0x514269,
  trackAlternate: 0x413456,
  gate: 0x864f82,
  gateSign: 0x322645,
  horizon: 0xf1c8ba,
  zenith: 0x585b89,
  haze: 0xc2a6bd,
  trail: 0xf6b7d2,
  avatar: RunnerRoadAvatar.paperBird,
  setting: RunnerRoadSetting.lanternMarket,
);

const schulteRoadTheme = RunnerRoadTheme(
  track: 0x35495f,
  trackAlternate: 0x303e50,
  gate: 0x477ba0,
  gateSign: 0x203549,
  horizon: 0xc5d9eb,
  zenith: 0x546587,
  haze: 0xb1bfd0,
  trail: 0xa1d6ed,
);

const stroopRoadTheme = RunnerRoadTheme(
  track: 0x533a53,
  trackAlternate: 0x413142,
  gate: 0x914c76,
  gateSign: 0x3a2846,
  horizon: 0xf4d3d0,
  zenith: 0x665482,
  haze: 0xb89ab6,
  trail: 0xf6bcda,
  avatar: RunnerRoadAvatar.paperBird,
  setting: RunnerRoadSetting.lanternMarket,
);

const sokobanRoadTheme = RunnerRoadTheme(
  track: 0x4e535e,
  trackAlternate: 0x424650,
  gate: 0x566a81,
  gateSign: 0x2e3346,
  horizon: 0xdec4b2,
  zenith: 0x555c72,
  haze: 0xb6abaf,
  trail: 0xffc881,
  avatar: RunnerRoadAvatar.sokobanWorker,
);

const semanticRoadTheme = RunnerRoadTheme(
  track: 0x526959,
  trackAlternate: 0x40584e,
  gate: 0x77944d,
  gateSign: 0x264635,
  horizon: 0xffdfb0,
  zenith: 0x7b865a,
  haze: 0xbcc6a3,
  trail: 0xe8f58e,
  avatar: RunnerRoadAvatar.cargoCrate,
  setting: RunnerRoadSetting.lanternMarket,
  roadsideModel: 'assets/runner_pilot/decoration-tents.glb',
);

const floodRoadTheme = RunnerRoadTheme(
  track: 0x41657e,
  trackAlternate: 0x36576e,
  gate: 0x788ea7,
  gateSign: 0x314557,
  horizon: 0xe4e8ff,
  zenith: 0x6f91c4,
  haze: 0x94bad4,
  trail: 0x9beaf2,
  avatar: RunnerRoadAvatar.sortingBall,
);

const sameGameRoadTheme = RunnerRoadTheme(
  track: 0x584564,
  trackAlternate: 0x493955,
  gate: 0x9861a8,
  gateSign: 0x3f294d,
  horizon: 0xf8d7cd,
  zenith: 0x82629a,
  haze: 0xc4a8bf,
  trail: 0xf7c48e,
  avatar: RunnerRoadAvatar.cargoCrate,
  setting: RunnerRoadSetting.lanternMarket,
);

const fifteenRoadTheme = RunnerRoadTheme(
  track: 0x394b64,
  trackAlternate: 0x304057,
  gate: 0x5d83b1,
  gateSign: 0x263550,
  horizon: 0xbfdbf2,
  zenith: 0x6786bb,
  haze: 0xa6bdd6,
  trail: 0x8ae0ff,
  avatar: RunnerRoadAvatar.slidingTile,
);

const flipRoadTheme = RunnerRoadTheme(
  track: 0x62533e,
  trackAlternate: 0x504330,
  gate: 0xbe9955,
  gateSign: 0x514126,
  horizon: 0xf9deb3,
  zenith: 0x9896af,
  haze: 0xd9c5ae,
  trail: 0xffe4a8,
  avatar: RunnerRoadAvatar.paperBird,
);
