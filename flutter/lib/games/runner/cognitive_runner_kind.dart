import '../../shell/l10n.dart';
import 'cloze_runner.dart';
import 'hearing_road.dart';
import 'hearing_road_audio.dart';
import 'matrix_runner.dart';
import 'memory_finishing_roads.dart';
import 'nback_runner.dart';
import 'picture_pairs_road.dart';
import 'pilot_run.dart';
import 'posner_runner.dart';
import 'road_theme.dart';
import 'runner_hubs.dart';
import 'sdmt_runner.dart';
import 'span_recall_road.dart';

const cognitiveRunnerKeys = <String>[
  'runnerCloze',
  'runnerClozeDesc',
  'runnerSdmt',
  'runnerSdmtDesc',
  'runnerPosner',
  'runnerPosnerDesc',
  'runnerNback',
  'runnerNbackDesc',
  'runnerMatrix',
  'runnerMatrixDesc',
  'runnerMatrixWatch',
  'runnerMatrixDone',
  'runnerMatrixMiss',
  'runnerReadingSpan',
  'runnerReadingSpanDesc',
  'runnerOspan',
  'runnerOspanDesc',
  'runnerListeningSpan',
  'runnerListeningSpanDesc',
  'runnerPicturePairs',
  'runnerPicturePairsDesc',
  'runnerTargetsRoad',
  'runnerTargetsRoadDesc',
  'runnerMnemoOrder',
  'runnerMnemoOrderDesc',
];

enum CognitiveRunnerKind {
  cloze('cloze', 'runnerCloze', RunnerHub.words, clozeTheme),
  sdmt('sdmt', 'runnerSdmt', RunnerHub.search, sdmtTheme),
  posner('posner', 'runnerPosner', RunnerHub.attention, posnerTheme),
  nback('n-back', 'runnerNback', RunnerHub.memorySpan, nbackTheme),
  matrix('memory-matrix', 'runnerMatrix', RunnerHub.memorySpan, matrixTheme),
  readingSpan(
    'reading-span',
    'runnerReadingSpan',
    RunnerHub.memorySpan,
    readingSpanTheme,
  ),
  ospan('ospan', 'runnerOspan', RunnerHub.memorySpan, ospanTheme),
  listeningSpan(
    'listening-span',
    'runnerListeningSpan',
    RunnerHub.memorySpan,
    listeningSpanTheme,
  ),
  picturePairs(
    'picture-pairs',
    'runnerPicturePairs',
    RunnerHub.memorySpan,
    picturePairsTheme,
  ),
  targets('targets', 'runnerTargetsRoad', RunnerHub.memorySpan, targetsTheme),
  mnemoOrder(
    'mnemonics',
    'runnerMnemoOrder',
    RunnerHub.memorySpan,
    mnemoOrderTheme,
  );

  const CognitiveRunnerKind(this.slug, this.titleKey, this.hub, this.theme);
  final String slug, titleKey;
  final RunnerHub hub;
  final RunnerRoadTheme theme;
  String get descriptionKey => '${titleKey}Desc';
  String get route => '/games/$slug-runner';

  Future<LanePilotRun> load(int seed, {String? listeningTarget}) async =>
      switch (this) {
        cloze => ClozeRunner(await ClozeRunner.loadRounds('$seed')),
        sdmt => SdmtRunner(seed),
        posner => PosnerRunner(seed),
        nback => NbackRunner(seed),
        matrix => MatrixRunner(seed),
        readingSpan => ReadingSpanRoad.load(seed, L.locale),
        ospan => OspanRoad(seed, L.locale),
        listeningSpan => ListeningSpanRoad.load(
          seed,
          L.locale,
          target: listeningTarget,
          recordingsFor: bundledRoadSpeech,
        ),
        picturePairs => PicturePairsRoad.load(seed),
        targets => TargetsRoad(seed),
        mnemoOrder => MnemoOrderRoad.load(seed, L.locale),
      };
}

const clozeTheme = RunnerRoadTheme(
  track: 0x425871,
  trackAlternate: 0x354962,
  gate: 0xce8b55,
  gateSign: 0x2b4059,
  horizon: 0xf5d7b2,
  zenith: 0x779ab7,
  haze: 0x9db9c9,
  trail: 0xffd789,
  setting: RunnerRoadSetting.lanternMarket,
  avatar: RunnerRoadAvatar.paperBird,
);
const sdmtTheme = RunnerRoadTheme(
  track: 0x324f62,
  trackAlternate: 0x274253,
  gate: 0x507fa0,
  gateSign: 0x213748,
  horizon: 0xcbeeea,
  zenith: 0x68949d,
  haze: 0xa4c9ce,
  trail: 0x90e9d8,
  avatar: RunnerRoadAvatar.slidingTile,
);
const posnerTheme = RunnerRoadTheme(
  track: 0x4b465d,
  trackAlternate: 0x383347,
  gate: 0x9a769c,
  gateSign: 0x493554,
  horizon: 0xf5c4a9,
  zenith: 0x776aa1,
  haze: 0xa295b0,
  trail: 0xe4b6df,
  avatar: RunnerRoadAvatar.paperBird,
  setting: RunnerRoadSetting.lanternMarket,
);
const nbackTheme = RunnerRoadTheme(
  track: 0x3f4270,
  trackAlternate: 0x35365d,
  gate: 0x75a488,
  gateSign: 0x283b50,
  horizon: 0xcdd4fb,
  zenith: 0x66698b,
  haze: 0xa6a9c6,
  trail: 0x79ead5,
  avatar: RunnerRoadAvatar.sortingBall,
);
const matrixTheme = RunnerRoadTheme(
  track: 0x514365,
  trackAlternate: 0x3e344e,
  gate: 0xad8ce2,
  gateSign: 0x372948,
  horizon: 0xf5c4e4,
  zenith: 0x88659e,
  haze: 0xc3a2c4,
  trail: 0xf1acda,
  avatar: RunnerRoadAvatar.cargoCrate,
);

const readingSpanTheme = RunnerRoadTheme(
  track: 0x4b5761,
  trackAlternate: 0x39484c,
  gate: 0xc6924b,
  gateSign: 0x38283a,
  horizon: 0xffdf9d,
  zenith: 0x8078a5,
  haze: 0xb3a1b4,
  trail: 0xffc15b,
  setting: RunnerRoadSetting.lanternMarket,
  avatar: RunnerRoadAvatar.paperBird,
);

const ospanTheme = RunnerRoadTheme(
  track: 0x365172,
  trackAlternate: 0x25394e,
  gate: 0x76c9c6,
  gateSign: 0x163148,
  horizon: 0xacc9ed,
  zenith: 0x546187,
  haze: 0x8eaec4,
  trail: 0x8df0d4,
  avatar: RunnerRoadAvatar.slidingTile,
);

const listeningSpanTheme = RunnerRoadTheme(
  track: 0x37395b,
  trackAlternate: 0x2b2c49,
  gate: 0xac86c6,
  gateSign: 0x393053,
  horizon: 0xf7bc96,
  zenith: 0x6d6692,
  haze: 0x9d87a8,
  trail: 0xffcf86,
  avatar: RunnerRoadAvatar.paperBird,
  setting: RunnerRoadSetting.lanternMarket,
);

const picturePairsTheme = RunnerRoadTheme(
  track: 0x385867,
  trackAlternate: 0x2d4854,
  gate: 0x70ba9d,
  gateSign: 0x173843,
  horizon: 0xe8dcb0,
  zenith: 0x688b88,
  haze: 0xa8c4ac,
  trail: 0xc8f2a9,
  avatar: RunnerRoadAvatar.cargoCrate,
);

const targetsTheme = RunnerRoadTheme(
  track: 0x535e68,
  trackAlternate: 0x364652,
  gate: 0x72aaa5,
  gateSign: 0x2c3c4a,
  horizon: 0xf3dbaf,
  zenith: 0x587184,
  haze: 0xa4bec4,
  trail: 0xddf0ac,
  avatar: RunnerRoadAvatar.numeral,
);

const mnemoOrderTheme = RunnerRoadTheme(
  track: 0x565063,
  trackAlternate: 0x403858,
  gate: 0xbf9464,
  gateSign: 0x443149,
  horizon: 0xf4c395,
  zenith: 0x76648d,
  haze: 0xb899aa,
  trail: 0xf7cf87,
  avatar: RunnerRoadAvatar.paperBird,
  setting: RunnerRoadSetting.lanternMarket,
);
