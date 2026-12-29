import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:practice_kit/practice_kit.dart' show Practices;

import '../../shell/game_clock.dart';
import '../../shell/game_play_surface.dart';
import '../../shell/game_rules.dart';
import '../../shell/game_shell.dart';
import '../../shell/asset_json.dart';
import '../../shell/audio_host.dart';
import '../../shell/l10n.dart';
import '../../shell/listening_prompt.dart';
import '../../shell/shared_state.dart';
import '../../shell/voice.dart';
import '../cake_sort/board.dart' show CakeSkin, cakeColors;
import '../flanker/screen.dart' show FlankerRow;
import '../goods_sort/model.dart';
import '../kids_sort/model.dart' show KidsShape, KidsSize, kidsTargets;
import '../lexical_decision/model.dart' show LdTrial;
import '../number_run/road_3d.dart';
import '../puzzles/engine.dart';
import '../scholars_mate/deck.dart';
import '../semantic_sort/model.dart' show SemanticRound;
import '../semantic_sort/screen.dart' show semanticCategoryName;
import '../sort_tubes/board.dart' show PieceColor;
import '../sort_tubes/level_bank.dart';
import '../sort_tubes/model.dart' show TubeLevel, TubeLevelSet;
import '../stroop/model.dart' show stroopLabelColor;
import '../stroop/screen.dart' show stroopWord;
import '../sudoku/levels.dart';
import '../word_pairs/model.dart';
import 'breath_runner.dart';
import 'digit_span_runner.dart';
import 'attention_choice_runner.dart';
import 'attention_stream_runner.dart';
import 'board_path_runner.dart';
import 'board_path_runner_hud.dart';
import 'counter_road.dart';
import 'culinary_road_hud.dart';
import 'culinary_roads.dart';
import '../listening_span/screen.dart' show lspanTargetLangKey;
import 'counting_road_hud.dart';
import 'cloze_runner.dart';
import 'chess_blind_road.dart';
import 'chess_blind_road_hud.dart';
import 'cognitive_runner_hud.dart';
import 'cognitive_runner_kind.dart';
import 'flanker_runner.dart';
import 'find_move_road.dart';
import 'find_move_road_hud.dart';
import 'followup_runner_hud.dart';
import 'followup_runner_kind.dart';
import 'goods_runner.dart';
import 'goods_runner_hud.dart';
import 'hanoi_runner.dart';
import 'hanoi_runner_hud.dart';
import 'hearing_road.dart';
import 'hearing_road_audio.dart';
import 'hearing_road_hud.dart';
import 'hidden_character_road.dart';
import 'hidden_character_road_hud.dart';
import 'klondike_road.dart';
import 'klondike_road_hud.dart';
import 'lexical_runner.dart';
import 'linked_grid_road.dart';
import 'linked_grid_road_hud.dart';
import 'mahjong_search_road.dart';
import 'mahjong_search_hud.dart';
import 'native_board_runner.dart';
import 'native_board_runner_hud.dart';
import 'matrix_runner.dart';
import 'memory_finishing_hud.dart';
import 'memory_finishing_roads.dart';
import 'monster_trait_road.dart';
import 'nback_runner.dart';
import 'live_lane_run.dart';
import 'mnemonic_route_hud.dart';
import 'mnemonic_route_runner.dart';
import 'native_route_board_runner.dart';
import 'object_tracker_road.dart';
import 'object_tracker_road_hud.dart';
import 'open_response_hud.dart';
import 'open_response_runner.dart';
import 'pattern_runner.dart';
import 'phoneme_runner.dart';
import 'phoneme_runner_audio.dart';
import 'pilot_run.dart';
import 'picture_pairs_road.dart';
import 'picture_pairs_road_hud.dart';
import 'posner_runner.dart';
import 'proofreading_road.dart';
import 'queens_placement_road.dart';
import 'reactive_lane_run.dart';
import 'reading_runner.dart';
import 'road.dart' show decodeRoadColorAnswer, roadGateX, roadUnderpassAnswer;
import 'road_theme.dart';
import 'rotation_flight.dart';
import 'rotation_flight_hud.dart';
import 'runner_cue_badge.dart';
import 'runner_cues.dart';
import 'runner_hubs.dart';
import 'runner_media_feedback.dart';
import 'runner_result.dart';
import 'scale_runner.dart';
import 'scale_runner_hud.dart';
import 'scholars_runner.dart';
import 'scholars_runner_hud.dart';
import 'schulte_runner.dart';
import 'schulte_runner_hud.dart';
import 'search_board_hud.dart';
import 'search_board_roads.dart';
import 'set_search_road.dart';
import 'scenic_practice_runner.dart';
import 'spatial_lab_runner.dart';
import 'spatial_lab_runner_hud.dart';
import 'span_recall_road.dart';
import 'span_recall_road_hud.dart';
import 'sorting_task_hud.dart';
import 'sorting_task_roads.dart';
import 'semantic_runner.dart';
import 'sdmt_runner.dart';
import 'sokoban_runner.dart';
import 'sokoban_runner_hud.dart';
import 'solitaire_chess_road.dart';
import 'solitaire_chess_road_hud.dart';
import 'space_scene.dart';
import 'sprint_runner.dart';
import 'stroop_runner.dart';
import 'submarines_road.dart';
import 'submarines_road_hud.dart';
import 'sudoku_runner.dart';
import 'sudoku_variant_road.dart';
import 'sudoku_variant_road_hud.dart';
import 'tube_runner_mode.dart';
import 'visual_runner.dart';
import 'visual_runner_hud.dart';
import 'water_runner.dart';
import 'water_runner_hud.dart';
import 'word_pairs_runner.dart';

/// Зерно забега — 31 бит: миллисекунды целиком (больше 2³²) роняли четыре игры «Пространства».
int runnerSeed() =>
    DateTime.now().millisecondsSinceEpoch % // wall-clock: зерно забега
    0x7fffffff;
const runnerPilotEnabled = bool.fromEnvironment(
  'PSYGAMES_RUNNER_PILOT',
  defaultValue: true,
);
const vocabularyRunnerRoute = '/games/vocabulary-runner';
const spaceRunnerRoute = '/games/space-runner';
const sprintRunnerRoute = '/games/math-sprint-runner';
const sudokuRunnerRoute = '/games/sudoku-classic-runner';
const goodsRunnerRoute = '/games/goods-sort-runner';
const waterRunnerRoute = '/games/water-sort-runner';
const ballsRunnerRoute = '/games/ball-sort-runner';
const nutsRunnerRoute = '/games/nut-sort-runner';
const hanoiRunnerRoute = '/games/hanoi-runner';
const rotationFlightRoute = '/games/mental-rotation-runner';
const visualRunnerRoute = '/games/visual-search-runner';
const digitSpanRunnerRoute = '/games/digit-span-runner';
const phonemeRunnerRoute = '/games/phoneme-pairs-runner';
const flankerRunnerRoute = '/games/flanker-runner';
const wordPairsRunnerRoute = '/games/word-pairs-runner';
const breathRunnerRoute = '/games/breathing-runner';
const scholarsRunnerRoute = '/games/scholars-mate-runner';
const patternRunnerRoute = '/games/pattern-runner';
const scaleRunnerRoute = '/games/math-slider-runner';
const lexicalRunnerRoute = '/games/lexical-decision-runner';
const schulteRunnerRoute = '/games/schulte-runner';
const stroopRunnerRoute = '/games/stroop-runner';
const sokobanRunnerRoute = '/games/sokoban-runner';
const semanticRunnerRoute = '/games/semantic-sort-runner';

/// Same lifecycle, progress, input clock and end screen; scene and rules are
/// separate. Neither scene can silently switch to a 2D or WebView renderer.
class RunnerPilotScreen extends StatefulWidget {
  const RunnerPilotScreen.gates({
    super.key,
    required GateLesson lesson,
    required RunnerRoadTheme theme,
    required this.title,
    required this.instructions,
    this.sharedState,
    this.hub = RunnerHub.words,
  }) : gates = lesson,
       roadTheme = theme,
       flight = null,
       boardRun = null,
       waterPalette = const [],
       tubeMode = TubeRunnerMode.water;

  const RunnerPilotScreen.flight({
    super.key,
    required SpaceFlightLevel level,
    required this.title,
    required this.instructions,
    this.sharedState,
    this.hub = RunnerHub.spatial,
  }) : flight = level,
       gates = null,
       roadTheme = null,
       boardRun = null,
       waterPalette = const [],
       tubeMode = TubeRunnerMode.water;

  RunnerPilotScreen.sudoku({
    super.key,
    required SudokuBoard board,
    this.sharedState,
  }) : boardRun = (() => SudokuRunner(board)),
       gates = null,
       flight = null,
       roadTheme = sudokuRoadTheme,
       hub = RunnerHub.sudoku,
       title = L.t('runnerPilotSudoku'),
       instructions = L.t('runnerPilotSudokuDesc'),
       waterPalette = const [],
       tubeMode = TubeRunnerMode.water;

  RunnerPilotScreen.goods({
    super.key,
    required GoodsLevel level,
    this.sharedState,
  }) : boardRun = (() => GoodsRunner(level)),
       gates = null,
       flight = null,
       roadTheme = goodsRoadTheme,
       hub = RunnerHub.sorting,
       title = L.t('runnerPilotGoods'),
       instructions = L.t('runnerPilotGoodsDesc'),
       waterPalette = const [],
       tubeMode = TubeRunnerMode.water;

  RunnerPilotScreen.water({
    super.key,
    required TubeLevel level,
    required this.waterPalette,
    this.tubeMode = TubeRunnerMode.water,
    this.sharedState,
  }) : boardRun = (() => WaterRunner(level, roadId: tubeMode.roadId)),
       gates = null,
       flight = null,
       roadTheme = tubeMode.theme,
       hub = RunnerHub.sorting,
       title = tubeMode.title,
       instructions = tubeMode.description;

  RunnerPilotScreen.hanoi({super.key, this.sharedState})
    : boardRun = HanoiRunner.new,
      gates = null,
      flight = null,
      roadTheme = hanoiRoadTheme,
      hub = RunnerHub.sorting,
      title = L.t('runnerPilotHanoi'),
      instructions = L.t('runnerPilotHanoiDesc'),
      waterPalette = const [],
      tubeMode = TubeRunnerMode.water;

  factory RunnerPilotScreen.vocabulary({
    required GateLesson lesson,
    SharedState? state,
  }) => RunnerPilotScreen.gates(
    lesson: lesson,
    theme: vocabularyRoadTheme,
    title: L.t('runnerPilotWords'),
    instructions: L.t('runnerPilotWordsDesc'),
    sharedState: state,
  );

  RunnerPilotScreen.visual({super.key, this.sharedState, String? seed})
    : boardRun = (() => VisualRunner(
        seed ??
            DateTime.now().millisecondsSinceEpoch // wall-clock: зерно забега
                .toString(), // wall-clock: зерно забега
      )),
      gates = null,
      flight = null,
      roadTheme = visualRoadTheme,
      hub = RunnerHub.search,
      title = L.t('runnerVisualSearch'),
      instructions = L.t('runnerVisualSearchDesc'),
      waterPalette = const [],
      tubeMode = TubeRunnerMode.water;

  RunnerPilotScreen.digitSpan({super.key, this.sharedState, int? seed})
    : boardRun = (() => DigitSpanRunner(seed ?? runnerSeed())),
      gates = null,
      flight = null,
      roadTheme = digitRoadTheme,
      hub = RunnerHub.memorySpan,
      title = L.t('runnerDigitSpan'),
      instructions = L.t('runnerDigitSpanDesc'),
      waterPalette = const [],
      tubeMode = TubeRunnerMode.water;

  RunnerPilotScreen.phoneme({
    super.key,
    this.sharedState,
    required RunnerPhonemeBank bank,
    required VoiceLayer voice,
  }) : boardRun = (() => PhonemeRunner(bank, voice: voice)),
       gates = null,
       flight = null,
       roadTheme = phonemeRoadTheme,
       hub = RunnerHub.hearing,
       title = L.t('runnerPhoneme'),
       instructions = L.t('runnerPhonemeDesc'),
       waterPalette = const [],
       tubeMode = TubeRunnerMode.water;

  RunnerPilotScreen.flanker({super.key, this.sharedState, int? seed})
    : boardRun = (() => FlankerRunner(seed ?? runnerSeed())),
      gates = null,
      flight = null,
      roadTheme = flankerRoadTheme,
      hub = RunnerHub.attention,
      title = L.t('runnerFlanker'),
      instructions = L.t('runnerFlankerDesc'),
      waterPalette = const [],
      tubeMode = TubeRunnerMode.water;

  RunnerPilotScreen.wordPairs({
    super.key,
    this.sharedState,
    required WordPairsContent content,
    int? seed,
  }) : boardRun = (() =>
           WordPairsRunner(content, L.locale, seed ?? runnerSeed())),
       gates = null,
       flight = null,
       roadTheme = wordPairsRoadTheme,
       hub = RunnerHub.mnemonics,
       title = L.t('runnerWordPairs'),
       instructions = L.t('runnerWordPairsDesc'),
       waterPalette = const [],
       tubeMode = TubeRunnerMode.water;

  RunnerPilotScreen.breath({
    super.key,
    this.sharedState,
    required Practices practices,
  }) : boardRun = (() => BreathRunner(practices)),
       gates = null,
       flight = null,
       roadTheme = breathRoadTheme,
       hub = RunnerHub.relaxation,
       title = L.t('runnerBreath'),
       instructions = L.t('runnerBreathDesc'),
       waterPalette = const [],
       tubeMode = TubeRunnerMode.water;

  RunnerPilotScreen.scholars({
    super.key,
    this.sharedState,
    required ScholarsCorpus corpus,
    int? seed,
  }) : boardRun = (() => ScholarsRunner(
         corpus,
         seed ??
             DateTime.now().millisecondsSinceEpoch % // wall-clock: зерно забега
                 100000, // wall-clock: зерно забега
       )),
       gates = null,
       flight = null,
       roadTheme = scholarsRoadTheme,
       hub = RunnerHub.chess,
       title = L.t('runnerScholars'),
       instructions = L.t('runnerScholarsDesc'),
       waterPalette = const [],
       tubeMode = TubeRunnerMode.water;

  RunnerPilotScreen.pattern({super.key, this.sharedState, String? seed})
    : boardRun = (() => PatternRunner(
        seed ??
            DateTime.now().millisecondsSinceEpoch // wall-clock: зерно забега
                .toString(), // wall-clock: зерно забега
      )),
      gates = null,
      flight = null,
      roadTheme = patternRoadTheme,
      hub = RunnerHub.counting,
      title = L.t('runnerPattern'),
      instructions = L.t('runnerPatternDesc'),
      waterPalette = const [],
      tubeMode = TubeRunnerMode.water;

  RunnerPilotScreen.scale({super.key, this.sharedState, String? seed})
    : boardRun = (() => ScaleRunner(seed ?? 'math-slider-1')),
      gates = null,
      flight = null,
      roadTheme = scaleRoadTheme,
      hub = RunnerHub.counting,
      title = L.t('runnerScale'),
      instructions = L.t('runnerScaleDesc'),
      waterPalette = const [],
      tubeMode = TubeRunnerMode.water;

  RunnerPilotScreen.lexical({
    super.key,
    this.sharedState,
    required List<LdTrial> trials,
  }) : boardRun = (() => LexicalRunner(
         trials,
         yes: L.t('ldWordBtn'),
         no: L.t('ldNonwordBtn'),
       )),
       gates = null,
       flight = null,
       roadTheme = lexicalRoadTheme,
       hub = RunnerHub.words,
       title = L.t('runnerLexical'),
       instructions = L.t('runnerLexicalDesc'),
       waterPalette = const [],
       tubeMode = TubeRunnerMode.water;

  RunnerPilotScreen.schulte({super.key, this.sharedState, int? seed})
    : boardRun = (() => SchulteRunner(seed ?? runnerSeed())),
      gates = null,
      flight = null,
      roadTheme = schulteRoadTheme,
      hub = RunnerHub.search,
      title = L.t('runnerSchulte'),
      instructions = L.t('runnerSchulteDesc'),
      waterPalette = const [],
      tubeMode = TubeRunnerMode.water;

  RunnerPilotScreen.stroop({super.key, this.sharedState, int? seed})
    : boardRun = (() => StroopRunner(seed ?? runnerSeed(), label: stroopWord)),
      gates = null,
      flight = null,
      roadTheme = stroopRoadTheme,
      hub = RunnerHub.attention,
      title = L.t('runnerStroop'),
      instructions = L.t('runnerStroopDesc'),
      waterPalette = const [],
      tubeMode = TubeRunnerMode.water;

  RunnerPilotScreen.sokoban({
    super.key,
    this.sharedState,
    required SokobanRunner run,
  }) : boardRun = (() => run),
       gates = null,
       flight = null,
       roadTheme = sokobanRoadTheme,
       hub = RunnerHub.spatial,
       title = L.t('runnerSokoban'),
       instructions = L.t('runnerSokobanDesc'),
       waterPalette = const [],
       tubeMode = TubeRunnerMode.water;

  RunnerPilotScreen.nativeBoard({
    super.key,
    this.sharedState,
    required NativeBoardRunner run,
  }) : boardRun = (() => run),
       gates = null,
       flight = null,
       roadTheme = switch (run.kind) {
         NativeBoardKind.flood => floodRoadTheme,
         NativeBoardKind.sameGame => sameGameRoadTheme,
         NativeBoardKind.fifteen => fifteenRoadTheme,
         NativeBoardKind.flip => flipRoadTheme,
       },
       hub = run.kind.hub,
       title = L.t(run.kind.titleKey),
       instructions = L.t(run.kind.descriptionKey),
       waterPalette = const [],
       tubeMode = TubeRunnerMode.water;

  RunnerPilotScreen.cognitive({
    super.key,
    this.sharedState,
    required LanePilotRun run,
    required CognitiveRunnerKind kind,
  }) : boardRun = (() => run),
       gates = null,
       flight = null,
       roadTheme = kind.theme,
       hub = kind.hub,
       title = L.t(kind.titleKey),
       instructions = L.t(kind.descriptionKey),
       waterPalette = const [],
       tubeMode = TubeRunnerMode.water;

  RunnerPilotScreen.followup({
    super.key,
    this.sharedState,
    required LanePilotRun run,
    required RunnerScenario kind,
  }) : boardRun = (() => run),
       gates = null,
       flight = null,
       roadTheme = kind.theme,
       hub = kind.hub,
       title = L.t(kind.titleKey),
       instructions = L.t(kind.descriptionKey),
       waterPalette = const [],
       tubeMode = TubeRunnerMode.water;

  RunnerPilotScreen.semantic({
    super.key,
    this.sharedState,
    required List<SemanticRound> rounds,
  }) : boardRun = (() =>
           SemanticRunner(rounds, category: semanticCategoryName)),
       gates = null,
       flight = null,
       roadTheme = semanticRoadTheme,
       hub = RunnerHub.words,
       title = L.t('runnerSemantic'),
       instructions = L.t('runnerSemanticDesc'),
       waterPalette = const [],
       tubeMode = TubeRunnerMode.water;

  factory RunnerPilotScreen.orbit({SharedState? state}) =>
      RunnerPilotScreen.flight(
        level: spacePilot,
        title: L.t('runnerPilotFlight'),
        instructions: L.t('runnerPilotFlightDesc'),
        sharedState: state,
      );

  factory RunnerPilotScreen.rotationFlight({
    SharedState? state,
    String? seed,
  }) => RunnerPilotScreen.flight(
    level: buildRotationFlight(
      seed:
          seed ??
          DateTime.now().millisecondsSinceEpoch // wall-clock: зерно забега
              .toString(), // wall-clock: зерно забега
    ),
    title: L.t('runnerRotationFlight'),
    instructions: L.t('runnerRotationFlightDesc'),
    sharedState: state,
  );

  factory RunnerPilotScreen.sprint({SharedState? state}) =>
      RunnerPilotScreen.gates(
        lesson: makeSprintRunner(
          seed:
              DateTime.now().millisecondsSinceEpoch % // wall-clock: зерно забега
              1000000, // wall-clock: зерно забега
        ),
        theme: sprintRoadTheme,
        title: L.t('runnerPilotSprint'),
        instructions: L.t('runnerPilotSprintDesc'),
        hub: RunnerHub.counting,
        sharedState: state,
      );

  final GateLesson? gates;
  final RunnerRoadTheme? roadTheme;
  final SpaceFlightLevel? flight;
  final LanePilotRun Function()? boardRun;
  final List<PieceColor> waterPalette;
  final TubeRunnerMode tubeMode;
  final SharedState? sharedState;
  final RunnerHub hub;
  final String title, instructions;

  @override
  State<RunnerPilotScreen> createState() => _RunnerPilotScreenState();
}

class _RunnerPilotScreenState extends State<RunnerPilotScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final PilotRun _run;
  late final Ticker _ticker;
  late final VoidCallback _removeHoldListener;
  RunnerMediaFeedback? _feedback;
  PhonemeRunnerAudio? _phonemeAudio;
  HearingRoadAudio? _hearingAudio;
  RunnerCue? _badge;
  GameTimer? _badgeTimer;
  List<RunnerCue> _frameCues = const [];
  Duration? _lastFrame;
  bool _ready = false;
  late bool _error;
  final _focus = FocusNode(debugLabel: 'Runner pilot controls');
  DialogRoute<String>? _draftRoute;

  bool get _flight => widget.flight != null;
  bool get _running => _run.phase == RunnerPhase.running;
  bool get _cognitive =>
      _run is ClozeRunner ||
      _run is SdmtRunner ||
      _run is PosnerRunner ||
      _run is NbackRunner ||
      _run is MatrixRunner;
  bool get _followup =>
      _run is ScenicPracticeRunner ||
      _run is CptRunner ||
      _run is InhibitionRunner ||
      _run is WcstRunner ||
      _run is PrlRunner ||
      _run is RollBankRunner ||
      _run is AnagramRunner ||
      _run is EmotionRunner ||
      _run is OpenResponseRunner;
  bool get _inputReady => switch (_run) {
    RunnerInputGate(:final inputUnlocked) => inputUnlocked,
    _ => true,
  };

  /// Свой счёт звёзд есть у шести игр; у остальных — доля верных ответов.
  int? get _ownStars => switch (_run) {
    HanoiRunner(:final stars) ||
    SliceSortRoad(:final stars) ||
    CakePlaceRoad(:final stars) ||
    LondonRoad(:final stars) ||
    HiddenCharacterRoad(:final stars) => stars,
    KidsSortRoad(:final session) => session.stars,
    _ => null,
  };
  int get _earnedStars => (_ownStars ?? runnerStars(_run)).clamp(1, 3);
  String get _title => widget.title;
  String get _instructions => widget.instructions;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_run case final CakePlaceRoad run) {
      run.reducedMotion = MediaQuery.disableAnimationsOf(context);
    }
  }

  int _foodColor(int type) =>
      cakeColors[type % cakeColors.length].toARGB32() & 0xffffff;

  @override
  void initState() {
    super.initState();
    _run = switch ((widget.flight, widget.boardRun)) {
      (final flight?, _) => SpaceRun(flight),
      (_, final create?) => create(),
      _ => GateRun(widget.gates!),
    };
    if (widget.sharedState case final shared?) {
      _feedback = RunnerMediaFeedback(shared, profile: widget.hub.feedback);
    }
    if (_run case final PhonemeRunner run) {
      _phonemeAudio = PhonemeRunnerAudio(
        run,
        visible: () =>
            mounted &&
            _ready &&
            !_error &&
            (ModalRoute.of(context)?.isCurrent ?? true),
        changed: () {
          if (mounted) setState(() {});
        },
      );
    }
    if (_run case final HearingRoad run) {
      _hearingAudio = HearingRoadAudio(
        run,
        AudioHost.offlineVoice(widget.sharedState),
        visible: () =>
            mounted &&
            _ready &&
            !_error &&
            (ModalRoute.of(context)?.isCurrent ?? true),
        changed: () {
          if (mounted) setState(() {});
        },
      );
    }
    _error = _flight ? !Road3d.nativePlatform : !Road3d.available;
    WidgetsBinding.instance.addObserver(this);
    _ticker = createTicker((now) {
      final previous = _lastFrame ?? now;
      _lastFrame = now;
      final seconds =
          (now - previous).inMicroseconds / Duration.microsecondsPerSecond;
      setState(() {
        // The observer handles real app interruption. A cold shader or audio
        // frame on a foreground screen should neither jump through a gate nor
        // force an extra tap on Resume.
        if (_hearingAudio case final audio?
            when !audio.soundOn &&
                audio.run.heard &&
                audio.run.needsSoundAfterPrompt) {
          audio.run.lockSound();
        }
        _run.advance(seconds > .8 ? 0 : seconds);
        _frameCues = _run.takeCues();
        for (final cue in _frameCues) {
          if (RunnerCueBadge.isVisible(cue.kind)) _showBadge(cue);
        }
      });
      _feedback?.present(_frameCues);
      _phonemeAudio?.sync();
      _hearingAudio?.sync();
      if (!_running) {
        _stopTicker();
        RunnerResultScope.report(context, _run, stars: _earnedStars);
        _dismissDraft();
        _hearingAudio?.stop();
        if (_run.phase == RunnerPhase.paused) _silence();
      }
    });
    _removeHoldListener = onGameHold((held) {
      if (!_running) return;
      if (held) {
        _stopTicker();
        if (_run case final SpaceRun flight) flight.firing = false;
        _phonemeAudio?.stop();
        _hearingAudio?.pause();
        unawaited(_feedback?.suspend(true));
      } else {
        unawaited(_feedback?.suspend(false));
        _phonemeAudio?.sync();
        _hearingAudio?.resume();
        if (!_ticker.isActive) _ticker.start();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _removeHoldListener();
    _ticker.dispose();
    _badgeTimer?.cancel();
    unawaited(_feedback?.dispose());
    _phonemeAudio?.dispose();
    _hearingAudio?.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) return;
    if (_running) {
      _pause();
    } else {
      _silence();
    }
  }

  void _showBadge(RunnerCue cue) {
    _badge = cue;
    _badgeTimer?.cancel();
    _badgeTimer = gameTimeout(const Duration(milliseconds: 870), () {
      if (mounted) setState(() => _badge = null);
    });
  }

  void _silence() {
    unawaited(_feedback?.suspend(true));
    _badgeTimer?.cancel();
    if (mounted && _badge != null) setState(() => _badge = null);
  }

  void _stopTicker() {
    _ticker.stop();
    _lastFrame = null;
  }

  void _begin() {
    if (!_ready) return;
    setState(() {
      if (_run.phase == RunnerPhase.passed ||
          _run.phase == RunnerPhase.missed) {
        _run.restart();
        _feedback?.reset();
        _frameCues = const [];
        _badgeTimer?.cancel();
        _badge = null;
      }
      _run.resume();
    });
    _focus.requestFocus();
    unawaited(_feedback?.suspend(false));
    _phonemeAudio?.sync();
    _hearingAudio?.resume();
    if (_running && !_ticker.isActive) _ticker.start();
  }

  void _pause() {
    _stopTicker();
    setState(_run.pause);
    _phonemeAudio?.stop();
    _hearingAudio?.pause();
    _dismissDraft();
    _silence();
  }

  Future<void> _showRules() async {
    final resumeClock = holdGame();
    try {
      await showGameRules(context, title: _title, ruleText: _instructions);
    } finally {
      resumeClock();
    }
  }

  Future<void> _editDraft(OpenResponseRunner run) async {
    if (!run.canEdit || _draftRoute != null) return;
    final route = DialogRoute<String>(
      context: context,
      builder: (_) => RunnerDraftDialog(run: run),
    );
    _draftRoute = route;
    final answer = await Navigator.of(context).push(route);
    if (identical(_draftRoute, route)) _draftRoute = null;
    if (!mounted || answer == null || !run.canEdit) return;
    setState(() => run.editDraft(answer));
  }

  void _dismissDraft() {
    final route = _draftRoute;
    if (route != null && route.isActive) route.navigator?.removeRoute(route);
  }

  String get _scoreText => _run is PhonemicFluencyRoad
      ? '${_run.score}'
      : '${_run.score}/${_run.possible}';

  void _sceneReady() {
    if (mounted) setState(() => _ready = true);
  }

  void _sceneError() {
    if (mounted) setState(() => _error = true);
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (!_running || isGameHeld()) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final left = key == LogicalKeyboardKey.arrowLeft;
    final right = key == LogicalKeyboardKey.arrowRight;
    if (_run case final RhythmRoad rhythm
        when key == LogicalKeyboardKey.space &&
            event is KeyDownEvent &&
            rhythm.inputUnlocked) {
      setState(rhythm.tap);
      return KeyEventResult.handled;
    }
    if (_run case final ScaleRunner scale
        when key == LogicalKeyboardKey.enter && event is KeyDownEvent) {
      setState(scale.depart);
      return KeyEventResult.handled;
    }
    if (_run case final LanePilotRun gates when _inputReady) {
      if ((left || right) && event is! KeyUpEvent) {
        setState(() => gates.steer(left ? -1 : 1));
        return KeyEventResult.handled;
      }
    }
    if (_run case final SpaceRun space) {
      if (key == LogicalKeyboardKey.space && !space.level.autoFire) {
        setState(() {
          space.firing = event is! KeyUpEvent;
          if (space.firing) space.fire();
        });
        return KeyEventResult.handled;
      }
      final up = key == LogicalKeyboardKey.arrowUp;
      final down = key == LogicalKeyboardKey.arrowDown;
      if ((left || right || up || down) && event is! KeyUpEvent) {
        setState(
          () => space.aim(
            space.targetX / SpaceRun.maxX +
                (left
                    ? -.23
                    : right
                    ? .23
                    : 0),
            space.targetY / SpaceRun.maxY +
                (up
                    ? .23
                    : down
                    ? -.23
                    : 0),
          ),
        );
        return KeyEventResult.handled;
      }
    }
    if (key == LogicalKeyboardKey.escape && event is KeyDownEvent) {
      _pause();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Widget _scene() {
    if (_error) return const SizedBox.expand();
    return switch (_run) {
      final LanePilotRun gates => Road3d(
        course: gates.course,
        state: gates.road,
        theme: widget.roadTheme,
        avatarOverride: switch (gates) {
          final MonsterTraitRoad run when run.aimedMonster != null =>
            RunnerRoadAvatar.traitMonster,
          SokobanRunner(pushing: true) => RunnerRoadAvatar.sokobanPush,
          SliceSortRoad(skin: CakeSkin.pizza, carriedType: final int _) =>
            RunnerRoadAvatar.pizzaSlice,
          SliceSortRoad(carriedType: final int _) => RunnerRoadAvatar.cakeSlice,
          _ => null,
        },
        avatarFoodColors: switch (gates) {
          CakePlaceRoad(:final cargo?) => cargo.map(_foodColor).toList(),
          _ => const [],
        },
        avatarLabel: gates is MahjongSearchRoad
            ? MahjongSearchHud.cargoFace(gates)
            : null,
        trackingOrbs: gates is ObjectTrackerRoad && _running
            ? gates.visibleOrbs
            : const [],
        avatarNumber: switch (gates) {
          MonsterTraitRoad(:final aimedMonster?) =>
            aimedMonster.body * 3 + aimedMonster.eyes - 1,
          KlondikeRoad(:final cargo)
              when cargo.isNotEmpty &&
                  gates.aimedGate != KlondikeRoad.stockLane =>
            cargo.first.id + 52 * (cargo.length - 1),
          AnimalQueueRoad(:final drivingAnimal?) => drivingAnimal,
          KidsSortRoad(:final card?) =>
            (card.shape == KidsShape.square ? 1 : 0) |
                (card.size == KidsSize.big ? 2 : 0),
          SudokuRunner() => int.tryParse(gates.question?.prompt ?? ''),
          final SudokuVariantRoad run =>
            run.animals ? run.animalId : run.cargo ?? 0,
          DigitPaneRoad(:final cargo) => cargo ?? 0,
          CounterRoad(:final sum) => sum,
          TargetsRoad(:final avatarSymbol) => avatarSymbol,
          CatsPaneRoad() => 0,
          HanoiRunner(:final carried) => carried,
          PatternRunner(:final current?) => current.items.last,
          SchulteRunner(:final target) => target,
          SdmtRunner(:final aimedGate?) => gates.digits[aimedGate],
          NativeBoardRunner(
            kind: NativeBoardKind.fifteen,
            :final selectedGate?,
          ) =>
            int.tryParse(gates.question!.choices[selectedGate]),
          _ => null,
        },
        avatarTint: switch (gates) {
          MonsterTraitRoad(:final aimedMonster?) => const [
            0xe53935,
            0x1e88e5,
            0xfdd835,
          ][aimedMonster.color],
          SetSearchRoad() => 0xedb374,
          DifferencesRoad() => 0x83c6e2,
          OddFindRoad() => 0xb694db,
          MapColourRoad(:final aimedGate?) => gates.roadColors[aimedGate],
          LondonRoad(:final cargo) => SortingTaskHud.ballRgb(cargo),
          KidsSortRoad(:final card?) =>
            SortingTaskHud.cardColor(card.color).toARGB32() & 0xffffff,
          SliceSortRoad(:final carriedType?) => _foodColor(carriedType),
          TargetsRoad(:final avatarColor?) => TargetsRoad.rgbOf(avatarColor),
          final GuessCodeRoad run when (run.carry ?? 0) > 0 =>
            Color.fromARGB(
                  255,
                  run.colours[run.carry! + 5][0],
                  run.colours[run.carry! + 5][1],
                  run.colours[run.carry! + 5][2],
                ).toARGB32() &
                0xffffff,
          WaterRunner(:final carriedColor?) =>
            widget.waterPalette[carriedColor].fill.toARGB32() & 0xffffff,
          HanoiRunner(:final carried?) =>
            hanoiDiscColors[carried - 1].toARGB32() & 0xffffff,
          ScholarsRunner(:final whiteBottom) =>
            whiteBottom ? 0xf1d7aa : 0x55455e,
          FindMoveRoad(:final whiteBottom) => whiteBottom ? 0xf1d7aa : 0x55455e,
          ScaleRunner() => 0x72cdba,
          NativeBoardRunner(kind: NativeBoardKind.flood) =>
            NativeBoardRunner.floodGateColors[gates.cells.first - 2],
          _ => null,
        },
        gateColors: switch (gates) {
          NativeBoardRunner(kind: NativeBoardKind.flood) =>
            NativeBoardRunner.floodGateColors,
          KidsSortRoad() => KidsSortRoad.gatePalette,
          MapColourRoad() => gates.roadColors,
          _ => const [],
        },
        screenReadouts: true,
        guided: gates is ScenicPracticeRunner,
        guide: gates is ScenicPracticeRunner && _running ? gates.marker : null,
        rivalLead: gates is RollBankRunner ? gates.rivalLead : null,
        extendStagedTrack: gates is LiveLaneRun,
        hidePlaceholderGates:
            gates is ScholarsRunner ||
            gates is LexicalRunner ||
            gates is PosnerRunner ||
            gates is NbackRunner ||
            gates is CptRunner ||
            gates is InhibitionRunner ||
            gates is PrlRunner ||
            gates is RollBankRunner ||
            gates is AnagramRunner ||
            gates is OpenResponseRunner ||
            gates is MnemonicRouteRunner ||
            gates is SpatialLabRunner ||
            gates is BoardPathRunner ||
            gates is SemanticRunner ||
            gates is SchulteRunner,
        answerParticles:
            !_cognitive &&
            !_followup &&
            gates is! MnemonicRouteRunner &&
            gates is! SpatialLabRunner &&
            gates is! BoardPathRunner &&
            gates is! DigitSpanRunner &&
            gates is! BreathRunner &&
            gates is! ScaleRunner &&
            gates is! StroopRunner &&
            gates is! SchulteRunner &&
            gates is! SokobanRunner &&
            gates is! NativeBoardRunner &&
            gates is! ScholarsRunner,
        fallback: const SizedBox.expand(),
        onReady: _sceneReady,
        onError: _sceneError,
      ),
      final SpaceRun space => RunnerSpaceScene(
        run: space,
        cues: _frameCues,
        onReady: _sceneReady,
        onError: _sceneError,
      ),
      _ => const SizedBox.expand(),
    };
  }

  Widget _steering(BoxConstraints layout) {
    if (!_running || !_inputReady) return const SizedBox.shrink();
    void aim(Offset point) {
      final x = point.dx / layout.maxWidth;
      final margin = (layout.maxHeight * .1).clamp(0.0, 70.0);
      final y = (point.dy - margin) / (layout.maxHeight - 2 * margin);
      setState(() {
        if (_run case final ScaleRunner scale) {
          scale.aim(x);
        } else if (_run case final LanePilotRun gates) {
          final count = gates.question?.choices.length ?? 3;
          gates.choose((x * count).floor().clamp(0, count - 1));
        }
        if (_run case final SpaceRun space) space.aim(x * 2 - 1, 1 - y * 2);
      });
    }

    return ExcludeSemantics(
      child: GestureDetector(
        key: const Key('runner-pilot-steering'),
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) => aim(d.localPosition),
        onPanStart: (d) => aim(d.localPosition),
        onPanUpdate: (d) => aim(d.localPosition),
        child: const SizedBox.expand(),
      ),
    );
  }

  Widget _strip(Color ink) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Row(
        children: [
          Icon(Icons.flag_outlined, color: ink, size: 18),
          const SizedBox(width: 6),
          Expanded(
            child: LinearProgressIndicator(
              value: _run.progress,
              minHeight: 6,
              borderRadius: BorderRadius.circular(4),
              semanticsLabel: L.t('level'),
            ),
          ),
          const SizedBox(width: 10),
          if (_run is LanePilotRun && _run is! MnemonicRouteRunner)
            Text(
              _scoreText,
              key: const Key('runner-pilot-score'),
              style: TextStyle(color: ink),
            ),
          if (_run case final SpaceRun flight) ...[
            Icon(
              Icons.star_rounded,
              color: GamePlaySurface.boardOf(context).reward,
              size: 17,
            ),
            Text(
              ' ${flight.points}',
              key: const Key('orbit-points'),
              style: TextStyle(color: ink),
            ),
            const SizedBox(width: 10),
            Icon(Icons.shield_outlined, color: ink, size: 18),
            Text(' ${flight.shields}', style: TextStyle(color: ink)),
          ],
        ],
      ),
      if (_run case final LanePilotRun gates) ...[
        if (gates is GateRun && gates.lesson.streak != null)
          Text(
            '${L.t('score')}: ${gates.points}',
            style: TextStyle(color: ink, fontWeight: FontWeight.w700),
          ),
        if (!_cognitive &&
            !_followup &&
            gates is! MnemonicRouteRunner &&
            gates is! SpatialLabRunner &&
            gates is! BoardPathRunner &&
            gates is! GoodsRunner &&
            gates is! WaterRunner &&
            gates is! HanoiRunner &&
            gates is! VisualRunner &&
            gates is! DigitSpanRunner &&
            gates is! PhonemeRunner &&
            gates is! WordPairsRunner &&
            gates is! ScholarsRunner &&
            gates is! PatternRunner &&
            gates is! SchulteRunner &&
            gates is! StroopRunner &&
            gates is! SokobanRunner &&
            gates is! NativeBoardRunner &&
            gates is! FlankerRunner)
          if (gates.question case final question?)
            Text(
              question.prompt,
              key: const Key('runner-pilot-prompt'),
              style: TextStyle(
                color: ink,
                fontWeight: FontWeight.w800,
                fontSize: 26,
              ),
            ),
        if (!_cognitive &&
            !_followup &&
            gates is! MnemonicRouteRunner &&
            gates is! SpatialLabRunner &&
            gates is! BoardPathRunner &&
            gates is! WaterRunner &&
            gates is! DigitSpanRunner &&
            gates is! StroopRunner &&
            gates is! SchulteRunner &&
            gates is! SokobanRunner &&
            gates is! NativeBoardRunner &&
            gates is! ScholarsRunner)
          if (gates.lastAnswer case final answer?)
            Text(
              '${answer.ok == true ? '✓' : '×'} ${answer.value}',
              key: const Key('runner-pilot-last-answer'),
              style: TextStyle(color: ink, fontWeight: FontWeight.w700),
            ),
        if (_running && gates is SudokuRunner) _sudokuGrid(gates),
        if (_running && gates is TargetsRoad)
          MemoryFinishingHud(targets: gates, ink: ink),
        if (_running && gates is MnemoOrderRoad)
          MemoryFinishingHud(mnemo: gates, ink: ink),
        if (_running && gates is PicturePairsRoad)
          PicturePairsRoadHud(run: gates, ink: ink),
        if (_running && gates is SpanRecallRoad)
          SpanRecallRoadHud(run: gates, ink: ink, updated: setState),
        if (_running && gates is LinkedGridRoad)
          LinkedGridRoadHud(run: gates, ink: ink, updated: setState),
        if (_running &&
            (gates is CounterRoad ||
                gates is MinesRoad ||
                gates is GuessCodeRoad))
          CountingRoadHud(run: gates, ink: ink, updated: setState),
        if (_running && gates is SudokuVariantRoad)
          SudokuVariantRoadHud(
            run: gates,
            ink: ink,
            onCarry: (value) => setState(() => gates.carry(value)),
            onLineUp: (row, col) => setState(() => gates.lineUp(row, col)),
            onUndo: () => setState(gates.undo),
          ),
        if (_running && _cognitive)
          CognitiveRunnerHud(
            run: gates,
            ink: ink,
            selectRow: (row) => setState(() {
              if (gates is MatrixRunner) gates.selectRow(row);
            }),
          ),
        if (_running && gates is HearingRoad)
          if (_hearingAudio case final audio?)
            HearingRoadHud(
              run: gates,
              audio: audio,
              ink: ink,
              onDraft: () => _editDraft(gates),
              onTapRhythm: () {
                if (gates is RhythmRoad) setState(gates.tap);
              },
              onUndoChar: () {
                if (gates is DictationRoad) setState(gates.undoChar);
              },
            ),
        if (_running && gates is OpenResponseRunner && gates is! HearingRoad)
          OpenResponseHud(
            run: gates,
            ink: ink,
            onEdit: () => _editDraft(gates),
          ),
        if (_running && _followup && gates is! OpenResponseRunner)
          FollowupRunnerHud(
            run: gates,
            ink: ink,
            onClear: gates is AnagramRunner
                ? () => setState(gates.clearLetters)
                : null,
            onSkip: gates is AnagramRunner
                ? () => setState(gates.skipWord)
                : null,
          ),
        if (_running && gates is MnemonicRouteRunner)
          MnemonicRouteHud(
            run: gates,
            ink: ink,
            onNextPage: gates is MemoryPalaceRunner
                ? () => setState(gates.nextPage)
                : null,
          ),
        if (_running && gates is SpatialLabRunner)
          SpatialLabRunnerHud(
            run: gates,
            ink: ink,
            onCell: (cell) => setState(() => gates.selectCell(cell)),
            onUndo: () => setState(gates.undo),
            onRedo: () => setState(gates.redo),
          ),
        if (_running && gates is SliceSortRoad)
          CulinaryRoadHud(sort: gates, ink: ink, updated: setState),
        if (_running && gates is CakePlaceRoad)
          CulinaryRoadHud(placeRoad: gates, ink: ink, updated: setState),
        if (_running && gates is KlondikeRoad)
          KlondikeRoadHud(run: gates, ink: ink, updated: setState),
        if (_running && gates is SearchBoardRoad)
          SearchBoardHud(run: gates, ink: ink, updated: setState),
        if (_running && gates is HiddenCharacterRoad)
          HiddenCharacterRoadHud(run: gates, ink: ink, updated: setState),
        if (_running && gates is ObjectTrackerRoad)
          ObjectTrackerRoadHud(run: gates, ink: ink, updated: setState),
        if (_running && gates is MahjongSearchRoad)
          MahjongSearchHud(run: gates, ink: ink, updated: setState),
        if (_running &&
            (gates is LondonRoad ||
                gates is AnimalQueueRoad ||
                gates is KidsSortRoad))
          SortingTaskHud(run: gates, ink: ink, updated: setState),
        if (_running &&
            gates is BoardPathRunner &&
            gates is! FindMoveRoad &&
            gates is! ChessBlindRoad &&
            gates is! SolitaireChessRoad &&
            gates is! HiddenCharacterRoad &&
            gates is! ObjectTrackerRoad &&
            gates is! MahjongSearchRoad &&
            gates is! SearchBoardRoad &&
            gates is! KlondikeRoad &&
            gates is! LondonRoad &&
            gates is! AnimalQueueRoad &&
            gates is! KidsSortRoad &&
            gates is! SliceSortRoad &&
            gates is! CakePlaceRoad &&
            gates is! SudokuVariantRoad &&
            gates is! CounterRoad &&
            gates is! MinesRoad &&
            gates is! GuessCodeRoad &&
            gates is! TargetsRoad &&
            gates is! MnemoOrderRoad &&
            gates is! PicturePairsRoad &&
            gates is! SpanRecallRoad &&
            gates is! LinkedGridRoad)
          BoardPathRunnerHud(
            run: gates,
            ink: ink,
            onPick: switch (gates) {
              final TrafficPathRunner traffic => (i) => setState(
                () => traffic.selectCar(i),
              ),
              final DotsPathRunner dots => (i) => setState(
                () => dots.beginIndex(i),
              ),
              _ => null,
            },
            onUndo: switch (gates) {
              final TrafficPathRunner traffic => () => setState(traffic.undo),
              final OneLinePathRunner line => () => setState(line.undo),
              final NativeRouteBoardRunner native => () => setState(
                native.undoNative,
              ),
              _ => null,
            },
            onClear: switch (gates) {
              final DotsPathRunner dots => () => setState(dots.cancelEdit),
              final OneLinePathRunner line => () => setState(line.erase),
              final UntangleRouteRunner untangle => () => setState(
                untangle.clearDrag,
              ),
              final SignpostLinkRoad signs => () => setState(signs.clearStaged),
              final FillingAreaRoad fill => () => setState(fill.clearArea),
              final RectangleAreaRoad rect => () => setState(rect.clearArea),
              _ => null,
            },
            onBoardPick: gates is NativeRouteBoardRunner
                ? (point) => setState(() => gates.selectBoardPoint(point))
                : null,
            onNextPage: switch (gates) {
              final SlideRouteRunner slide => () => setState(slide.nextPage),
              final FillingAreaRoad fill => () => setState(fill.nextPage),
              _ => null,
            },
            onTool: switch (gates) {
              final TentsAreaRoad tents => () => setState(tents.changeTool),
              final NonogramMarkRoad pic => () => setState(pic.changeTool),
              final GridPortsRouteRunner ports => () => setState(
                ports.changeTool,
              ),
              final KeyedSudokuCellRoad puzzle => () => setState(
                puzzle.changeTool,
              ),
              final MapColourRoad map => () => setState(map.changeTool),
              final InertiaSlideRoad ice => () => setState(ice.changeBank),
              _ => null,
            },
          ),
        if (_running && gates is GoodsRunner) GoodsRunnerHud(run: gates),
        if (_running && gates is VisualRunner)
          if (gates.current case final row?) VisualRunnerHud(row: row),
        if (_running && gates is WaterRunner)
          WaterRunnerHud(
            run: gates,
            palette: widget.waterPalette,
            mode: widget.tubeMode,
            onSource: (index) => setState(() => gates.selectSource(index)),
            onCycle: () => setState(gates.cycleGates),
            onUndo: () => setState(gates.undoPour),
          ),
        if (_running && gates is HanoiRunner)
          HanoiRunnerHud(
            run: gates,
            onSource: (index) => setState(() => gates.selectSource(index)),
            onUndo: () => setState(gates.undoMove),
          ),
        if (_running && gates is DigitSpanRunner) _digitReadout(gates, ink),
        if (_running && gates is WordPairsRunner) _wordPairsReadout(gates, ink),
        if (_running && gates is BreathRunner) _breathReadout(gates, ink),
        if (_running && gates is PatternRunner) _patternReadout(gates, ink),
        if (_running && gates is ScaleRunner) ScaleRunnerHud(gates, ink: ink),
        if (_running && gates is SchulteRunner)
          SchulteRunnerHud(
            run: gates,
            ink: ink,
            onRow: (row) => setState(() => gates.selectRow(row)),
          ),
        if (_running && gates is SokobanRunner)
          SokobanRunnerHud(
            run: gates,
            ink: ink,
            onUndo: () => setState(gates.undoMove),
          ),
        if (_running && gates is NativeBoardRunner)
          NativeBoardRunnerHud(
            run: gates,
            ink: ink,
            onRow: (row) => setState(() => gates.selectRow(row)),
            onUndo: () => setState(gates.undoMove),
          ),
        if (_running && gates is StroopRunner)
          if (gates.stimulus case final stimulus?)
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                stroopWord(stimulus.word),
                key: const Key('runner-stroop-stimulus'),
                style: TextStyle(
                  color: _hexColor(stimulus.ink.hex),
                  fontSize: 35,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
        if (_running && gates is FindMoveRoad)
          FindMoveRoadHud(run: gates, ink: ink, updated: setState),
        if (_running && gates is SolitaireChessRoad)
          SolitaireChessRoadHud(run: gates, ink: ink, updated: setState),
        if (_running && gates is ChessBlindRoad)
          ChessBlindRoadHud(run: gates, ink: ink, updated: setState),
        if (_running && gates is ScholarsRunner)
          ScholarsRunnerHud(
            run: gates,
            ink: ink,
            onSource: (square) => setState(() => gates.select(square)),
            onPage: () => setState(gates.nextPage),
          ),
        if (_running && gates is PhonemeRunner)
          if (_phonemeAudio case final audio?) _phonemeReadout(audio, ink),
        if (_running && gates is FlankerRunner)
          if (gates.stimulus case final stimulus?)
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: FlankerRow(
                  trial: stimulus,
                  gapPx: FlankerRunner.params.gapPx,
                  centerColor: ink,
                ),
              ),
            )
          else
            Text(
              '+',
              key: const Key('runner-flanker-fixation'),
              style: TextStyle(color: ink, fontSize: 28),
            ),
      ],
      if (_run case final SpaceRun flight)
        if (flight.station?.rotation case final task?)
          RotationFlightHud(task: task),
      if (_run case final SpaceRun flight)
        if (flight.level.stations.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (flight.station case final station?
                    when station.rotation == null)
                  Flexible(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            L.t('runnerPilotFindGate'),
                            style: TextStyle(
                              color: ink,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          switch (station.prompt) {
                            FlightGlyph.ring => Icons.circle_outlined,
                            FlightGlyph.diamond => Icons.diamond_outlined,
                            FlightGlyph.triangle =>
                              Icons.change_history_rounded,
                          },
                          key: ValueKey('orbit-glyph-${station.prompt.name}'),
                          color: GamePlaySurface.boardOf(context).reward,
                          size: 28,
                        ),
                      ],
                    ),
                  ),
                Text(
                  '${flight.passedGates}/${flight.level.stations.length}',
                  key: const Key('orbit-gate-score'),
                  style: TextStyle(color: ink, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
    ],
  );

  Widget _sudokuGrid(SudokuRunner run) {
    const blockLine = Color(0xff9889bd), cellLine = Color(0xff544a6a);
    const side = BorderSide(color: blockLine, width: 1.3);
    const thin = BorderSide(color: cellLine, width: .6);
    final board = run.board;
    final lanes = board.current?.lanes ?? const [];
    return SizedBox(
      width: 185,
      key: const Key('runner-sudoku-board'),
      child: Column(
        children: [
          for (var row = 0; row < 9; row++)
            Row(
              children: [
                for (var col = 0; col < 9; col++)
                  Expanded(
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: Builder(
                        builder: (_) {
                          final cell = (row: row, col: col);
                          final number = board.valueAt(cell);
                          final active = lanes.contains(cell);
                          final label =
                              '${String.fromCharCode(65 + col)}${row + 1}';
                          return Semantics(
                            label: number == 0 ? label : '$label: $number',
                            excludeSemantics: true,
                            child: Container(
                              key: ValueKey('runner-sudoku-cell-$label'),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: active
                                    ? const Color(0xff7354a1)
                                    : const Color(0xff292139),
                                border: Border(
                                  top: row % 3 == 0 ? side : thin,
                                  left: col % 3 == 0 ? side : thin,
                                  right: col == 8 ? side : BorderSide.none,
                                  bottom: row == 8 ? side : BorderSide.none,
                                ),
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  number == 0
                                      ? (active ? label : '')
                                      : '$number',
                                  style: TextStyle(
                                    fontSize: number == 0 ? 9 : 13,
                                    fontWeight: FontWeight.w700,
                                    color: number != 0 && !board.isGiven(cell)
                                        ? const Color(0xff7ff2cc)
                                        : Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _digitReadout(DigitSpanRunner run, Color ink) {
    final shown = run.visibleDigits;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          run.isPreview
              ? L.t('runnerDigitMemorize')
              : run.isHolding
              ? L.t('runnerDigitGetReady')
              : L.t('runnerDigitRecall'),
          style: TextStyle(color: ink, fontWeight: FontWeight.w700),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            shown.isEmpty
                ? '${run.enteredCount} / ${run.rowLength}'
                : shown.join('  '),
            key: ValueKey(
              shown.isEmpty ? 'runner-digit-progress' : 'runner-digit-stimulus',
            ),
            style: TextStyle(
              color: ink,
              fontWeight: FontWeight.w800,
              fontSize: 25,
            ),
          ),
        ),
      ],
    );
  }

  Widget _wordPairsReadout(WordPairsRunner run, Color ink) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (run.inputUnlocked) ...[
        Text(
          run.question?.prompt ?? '',
          key: const Key('runner-word-pairs-cue'),
          textAlign: TextAlign.center,
          style: TextStyle(
            color: ink,
            fontWeight: FontWeight.w800,
            fontSize: 24,
          ),
        ),
        Text(
          '${L.t('errors')}: ${run.errors} / ${run.allowedErrors}',
          key: const Key('runner-word-pairs-errors'),
          style: TextStyle(color: ink),
        ),
        if (run.canRotate)
          TextButton(
            key: const Key('runner-word-pairs-rotate'),
            onPressed: () => setState(run.rotateChoices),
            style: TextButton.styleFrom(foregroundColor: ink),
            child: Text(L.t('runnerWordPairsMore')),
          ),
      ] else ...[
        Text(
          '${L.t('runnerWordPairsStudy')} · ${run.studySeconds}',
          style: TextStyle(color: ink),
        ),
        for (final pair in run.studyPairs)
          Text(
            '${pair.left} — ${pair.right}',
            key: ValueKey('runner-word-pairs-study-${pair.id}'),
            textAlign: TextAlign.center,
            style: TextStyle(color: ink, fontWeight: FontWeight.w700),
          ),
      ],
    ],
  );

  Widget _patternReadout(PatternRunner run, Color ink) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      key: const Key('runner-pattern-sequence'),
      children: [
        for (final term in [...?run.current?.items.map((n) => '$n'), '?'])
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
            decoration: BoxDecoration(
              color: term == '?'
                  ? const Color(0xff4c7983)
                  : const Color(0xff304e62),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              term,
              style: TextStyle(
                color: ink,
                fontSize: 24,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ],
    ),
  );

  Widget _breathReadout(BreathRunner run, Color ink) {
    final cue = run.cue;
    final inhale = cue.id == 'inhale';
    final fill = inhale ? cue.progress : 1 - cue.progress;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox.square(
          dimension: 48,
          child: Center(
            child: Transform.scale(
              scale: MediaQuery.disableAnimationsOf(context)
                  ? 1
                  : .60 + fill * .40,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [Color(0xffe0fff3), Color(0xff5db6a8)],
                  ),
                ),
                child: SizedBox.square(dimension: 37),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            '${inhale ? L.t('brInhale') : L.t('brExhale')} · ${cue.leftSeconds}',
            key: ValueKey('runner-breath-${cue.id}'),
            style: TextStyle(
              color: ink,
              fontWeight: FontWeight.w800,
              fontSize: 20,
            ),
          ),
        ),
      ],
    );
  }

  Widget _phonemeReadout(PhonemeRunnerAudio audio, Color ink) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        L.t('runnerPhonemeListen'),
        style: TextStyle(color: ink, fontWeight: FontWeight.w700),
      ),
      ListeningPromptStatus(
        controller: audio.controller,
        soundOn: audio.soundOn,
        errorKey: const Key('runner-phoneme-error'),
      ),
      TextButton(
        key: const Key('runner-phoneme-replay'),
        onPressed: audio.controller.playing ? null : audio.replay,
        style: TextButton.styleFrom(foregroundColor: ink),
        child: Text(L.t('runnerPhonemeReplay')),
      ),
    ],
  );

  Color _hexColor(String hex) =>
      Color(0xff000000 | int.parse(hex.substring(1), radix: 16));

  bool _selectedGate(LanePilotRun gates, int lane, int count) {
    if (gates is ReactiveLaneRun) return gates.aimedGate == lane;
    if (gates is NbackRunner) return lane == 0 && gates.aimedMatch;
    if (gates is NativeBoardRunner) return gates.selectedGate == lane;
    if (gates is StroopRunner) return gates.currentChoice == lane;
    if (gates is SchulteRunner && !gates.canChoose) return false;
    return (gates.road.target - (count > 3 ? roadGateX(lane, count) : lane - 1))
            .abs() <
        .00001;
  }

  Widget _gateCaption(LanePilotRun gates, int lane, String choice, int count) {
    if (gates is ObjectTrackerRoad && choice != BoardPathRunner.blank) {
      return Text(
        choice,
        semanticsLabel: switch (choice) {
          ObjectTrackerRoad.startLabel => L.t('start'),
          ObjectTrackerRoad.sendLabel => L.t('runnerTrackerConfirm'),
          _ => L.f('runnerTrackerOrb', {'n': choice}),
        },
        style: const TextStyle(fontSize: 20),
      );
    }
    if (gates is KlondikeRoad && choice != BoardPathRunner.blank) {
      final meaning = switch (lane) {
        KlondikeRoad.stockLane => L.t(
          choice == KlondikeRoad.recycleSign
              ? 'runnerKlondikeRecycle'
              : 'runnerKlondikeDraw',
        ),
        KlondikeRoad.homeLane => L.t('runnerKlondikeHome'),
        _ => L.f('teachCol', {'n': choice}),
      };
      return Text(
        choice,
        semanticsLabel: meaning,
        style: const TextStyle(fontSize: 20),
      );
    }
    if (gates is AnimalQueueRoad && choice != BoardPathRunner.blank) {
      return Text(choice, style: const TextStyle(fontSize: 21));
    }
    if (gates is KidsSortRoad) {
      if (KidsSortRoad.boxForLane(lane) case final box?) {
        return SortingTaskHud.token(kidsTargets[box], size: 27);
      }
    }
    if (gates is TargetsRoad) {
      if (choice == roadUnderpassAnswer) {
        return Text(L.t('runnerTargetsBypass'), textAlign: TextAlign.center);
      }
      if (decodeRoadColorAnswer(choice) case final paint?) {
        final color = Color(0xff000000 | paint.rgb);
        return Container(
          width: 32,
          height: 27,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            '${paint.symbol}',
            semanticsLabel: L.f('runnerTargetsGate', {'n': '${paint.symbol}'}),
            style: TextStyle(
              color: color.computeLuminance() > .35
                  ? Colors.black
                  : Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
        );
      }
    }
    if (gates is SpatialLabRunner && choice != SpatialLabRunner.blank) {
      final action = gates.shifts
          ? switch (lane) {
              0 => L.t('spatialLabShiftRowLeft'),
              1 => L.t('spatialLabShiftColUp'),
              2 => L.t('spatialLabShiftColDown'),
              _ => L.t('spatialLabShiftRowRight'),
            }
          : lane == 0
          ? L.t('spatialLabTurnLeft')
          : L.t('spatialLabTurnRight');
      return Text(
        choice,
        semanticsLabel: action,
        style: const TextStyle(fontSize: 24),
      );
    }
    final label = Text(switch (gates) {
      DigitSpanRunner() => '$choice · ${gates.visibleChoices[lane]}',
      InhibitionRunner() when lane == 2 => L.t('runnerInhibitionBrake'),
      RollBankRunner() when lane == 0 => L.t('rbRoll'),
      RollBankRunner() when lane == 2 => L.t('rbBank'),
      SpanRecallRoad() when choice == SpanRecallRoad.yesMark => L.t(
        gates.mathJudgment ? 'hud_correct' : 'makesSense',
      ),
      SpanRecallRoad() when choice == SpanRecallRoad.noMark => L.t(
        gates.mathJudgment ? 'a11yWrong' : 'nonsense',
      ),
      SpanRecallRoad() when choice == SpanRecallRoad.commitMark => L.t(
        'runnerCodeSend',
      ),
      MnemoOrderRoad() when choice == MnemoOrderRoad.departMark => L.t(
        'runnerMnemoDepart',
      ),
      StoryRecallRoad() when choice == '»' && gates.reading => L.t(
        'storyReadDone',
      ),
      StoryRecallRoad() when choice == '»' && gates.distracting => L.t(
        'storyReadyRecall',
      ),
      OpenResponseRunner() when choice == '»' || choice == '→' => L.t(
        'runnerOpenCommit',
      ),
      UndeadCellRoad() when lane == 0 && choice != BoardPathRunner.blank => L.t(
        'puzzleUndeadGhost',
      ),
      UndeadCellRoad() when lane == 1 && choice != BoardPathRunner.blank => L.t(
        'puzzleUndeadVampire',
      ),
      UndeadCellRoad() when lane == 2 && choice != BoardPathRunner.blank => L.t(
        'puzzleUndeadZombie',
      ),
      RectangleAreaRoad() when choice == SudokuCellRoad.erase => L.t(
        'runnerRectangleClear',
      ),
      SudokuCellRoad() when choice == SudokuCellRoad.erase => L.t('a11yErase'),
      TentsAreaRoad() when choice == '⛺' => L.t('runnerTentsTent'),
      TentsAreaRoad() when choice == '▧' => L.t('puzzleSecondGrass'),
      RectangleAreaRoad() when choice == '▭' => L.t('runnerRectangleDraw'),
      ThreeMarkRoad() || NonogramMarkRoad()
          when choice == ThreeMarkRoad.shade =>
        L.t('runnerShadeCell'),
      ThreeMarkRoad() || NonogramMarkRoad()
          when choice == ThreeMarkRoad.white =>
        L.t('puzzleSecondWhite'),
      LightUpMarkRoad() when choice == '☀' => L.t('runnerPlaceLight'),
      LightUpMarkRoad() when choice == '·' => L.t('runnerNoLight'),
      MagnetPairRoad() when choice == '00' => L.t('runnerNeutralPair'),
      MagnetPairRoad() when choice == '?' => L.t('runnerNonNeutralPair'),
      _ => choice,
    }, textAlign: TextAlign.center);
    return count > 3 ? FittedBox(fit: BoxFit.scaleDown, child: label) : label;
  }

  Widget _controls(LanePilotRun gates, RunnerQuestion q) => Row(
    textDirection: TextDirection.ltr,
    children: [
      for (final (lane, choice) in q.choices.indexed)
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: OutlinedButton(
              key: ValueKey('runner-pilot-lane-$lane'),
              onPressed:
                  (gates is BinaryGateRun && lane == 1) ||
                      (gates is ReactiveLaneRun && !gates.canAim(lane)) ||
                      (gates is NbackRunner && lane != 0) ||
                      (gates is SemanticRunner && lane == 1) ||
                      (gates is ScholarsRunner && !gates.canChoose(lane)) ||
                      (gates is SchulteRunner && !gates.canChoose) ||
                      (gates is NativeBoardRunner && !gates.canChoose) ||
                      (gates is WordPairsRunner &&
                          gates.visibleOptions[lane] == null)
                  ? null
                  : () => setState(() => gates.choose(lane)),
              style: OutlinedButton.styleFrom(
                backgroundColor: gates is StroopRunner
                    ? _hexColor(gates.palette[lane].hex)
                    : gates is NativeBoardRunner &&
                          gates.kind == NativeBoardKind.flood
                    ? Color(
                        0xff000000 | NativeBoardRunner.floodGateColors[lane],
                      )
                    : _selectedGate(gates, lane, q.choices.length)
                    ? const Color(0xff087c70)
                    : const Color(0xff183c42),
                foregroundColor: gates is StroopRunner
                    ? _hexColor(stroopLabelColor(gates.palette[lane].hex))
                    : Colors.white,
                side:
                    (q.choices.length > 3 || gates is NativeBoardRunner) &&
                        _selectedGate(gates, lane, q.choices.length)
                    ? const BorderSide(color: Colors.white, width: 2)
                    : null,
                padding: const EdgeInsets.symmetric(horizontal: 4),
              ),
              child: _gateCaption(gates, lane, choice, q.choices.length),
            ),
          ),
        ),
    ],
  );

  Widget _fireControl(SpaceRun flight) => Align(
    alignment: AlignmentDirectional.centerEnd,
    child: Listener(
      onPointerDown: (_) {
        flight.firing = true;
        flight.fire();
      },
      onPointerUp: (_) => flight.firing = false,
      onPointerCancel: (_) => flight.firing = false,
      child: FilledButton.icon(
        key: const Key('runner-pilot-fire'),
        onPressed: flight.fire,
        icon: const Icon(Icons.bolt_rounded),
        label: Text(L.t('runnerPilotFire')),
      ),
    ),
  );

  Widget _spanResult(SpanRecallRoad span) {
    final values = {
      'j': '${span.judgeHits}/${span.possible}',
      'r': '${span.score}/${span.possible}',
      'e': '${span.recallErrors ?? 0}',
    };
    return Text(
      span.mathJudgment
          ? L.f('runnerOspanResults', values)
          : L.f('runnerReadingSpanResults', values),
      key: const Key('runner-span-result'),
      textAlign: TextAlign.center,
    );
  }

  Widget _panel() {
    final colors = Theme.of(context).colorScheme;
    final phase = _run.phase;
    final ended = phase == RunnerPhase.passed || phase == RunnerPhase.missed;
    final title = _error
        ? _title
        : switch (phase) {
            RunnerPhase.paused => L.t('teachPause'),
            RunnerPhase.passed => L.t('runnerPilotPassed'),
            RunnerPhase.missed => L.t('runnerPilotMissed'),
            _ => _title,
          };
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Card(
            color: colors.surface,
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: DefaultTextStyle(
                style: TextStyle(fontSize: 15, color: colors.onSurface),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (_error) ...[
                      const SizedBox(height: 10),
                      Text(L.t('runnerPilotGpuUnavailable'), textAlign: TextAlign.center),
                    ],
                    if (!_error) ...[
                      const SizedBox(height: 10),
                      if (phase == RunnerPhase.ready)
                        Text(_instructions, textAlign: TextAlign.center),
                      if (phase == RunnerPhase.passed && _ownStars == null)
                        RunnerStars(_earnedStars, size: 34),
                      if (ended)
                        Text(
                          _run is SpaceRun
                              ? '${L.t('score')}: ${_run.points}'
                              : '${L.t('score')}: $_scoreText',
                        ),
                      if (_run case final StoryRecallRoad story when ended)
                        Text(
                          '${L.t('runnerStoryImmediate')}: ${story.immediate}/${story.details} · '
                          '${L.t('runnerStoryDelayed')}: ${story.delayed}/${story.details}',
                          key: const Key('runner-story-result'),
                          textAlign: TextAlign.center,
                        ),
                      if (_run case final SpanRecallRoad span when ended)
                        _spanResult(span),
                      if (_run case final TargetsRoad game when ended)
                        Text(
                          L.f('runnerTargetsResults', {
                            'h': '${game.hits}',
                            'b': '${game.bypasses}',
                            'w': '${game.commissions}',
                            'm': '${game.omissions}',
                            's': '${game.sourceScore}',
                          }),
                          key: const Key('runner-targets-result'),
                          textAlign: TextAlign.center,
                        ),
                      if (_run case final MnemoOrderRoad game when ended)
                        Text(
                          L.f('runnerMnemoResults', {
                            'e': '${game.errors}',
                            't': '${game.sourceSeconds}',
                            'p': '${game.penaltySeconds}',
                            's': '${game.sourceScore}',
                          }),
                          key: const Key('runner-mnemo-result'),
                          textAlign: TextAlign.center,
                        ),
                      if (_run case final ListeningSpanRoad span when ended)
                        Text(
                          L.f('runnerListeningSpanResult', {
                            'r': '${span.wonRounds}/${span.possible}',
                            'e': '${span.errors}',
                            's': '${span.sourceScore}',
                          }),
                          key: const Key('runner-listening-span-result'),
                          textAlign: TextAlign.center,
                        ),
                      if (_run case final PicturePairsRoad pairs when ended)
                        Text(
                          L.f('runnerPairsResult', {
                            'm': '${pairs.moves}',
                            'e': '${pairs.errors}',
                            's': '${pairs.sourceScore}',
                          }),
                          key: const Key('runner-pairs-result'),
                          textAlign: TextAlign.center,
                        ),
                      if (_run case final PhonemicFluencyRoad fluency
                          when ended)
                        Text(
                          L.f('runnerFluencyResult', {
                            'a': '${fluency.summary.firstHalf}',
                            'b': '${fluency.summary.secondHalf}',
                            'r': '${fluency.summary.repetitions}',
                          }),
                          key: const Key('runner-fluency-result'),
                          textAlign: TextAlign.center,
                        ),
                      if (_run case final DictationRoad dictation when ended)
                        Text(
                          L.f('runnerDictationResult', {
                            'a': '${dictation.metrics.accuracy}',
                            'n': '${dictation.typos}',
                          }),
                          key: const Key('runner-dictation-result'),
                        ),
                      if (_run case HearingChoiceRoad(:final feedback?)
                          when ended)
                        Text(
                          feedback,
                          key: const Key('runner-hearing-final-recap'),
                        ),
                      if (phase == RunnerPhase.passed)
                        if (_run case final HanoiRunner hanoi)
                          Text(
                            '${L.t('runnerHanoiMoves')} ${hanoi.moves} · '
                            '${'★' * hanoi.stars} · ${hanoi.points}',
                            key: const Key('runner-hanoi-result'),
                          ),
                      if (phase == RunnerPhase.passed)
                        if (_run is SliceSortRoad || _run is CakePlaceRoad)
                          Text(
                            L.f('runnerCulinaryResult', switch (_run) {
                              SliceSortRoad(:final moves, :final stars) ||
                              CakePlaceRoad(
                                :final moves,
                                :final stars,
                              ) => {'m': '$moves', 's': '★' * stars},
                              _ => const {},
                            }),
                            key: const Key('runner-culinary-result'),
                          ),
                      if (_run case ObjectTrackerRoad(:final metrics?)
                          when ended)
                        Text(
                          L.f(
                            phase == RunnerPhase.passed
                                ? 'trkResultWin'
                                : 'trkResultFail',
                            {
                              'hits': '${metrics.hits}',
                              'total': '${metrics.hits + metrics.misses}',
                              'extra': '${metrics.falseSelections}',
                            },
                          ),
                          key: const Key('runner-tracker-result'),
                          textAlign: TextAlign.center,
                        ),
                      if (_run case MonsterTraitRoad(:final grade?) when ended)
                        Text(
                          L.f('runnerTraitsResult', {
                            'm': '${grade.missed.length}',
                            'e': '${grade.extras.length}',
                          }),
                          key: const Key('runner-traits-result'),
                          textAlign: TextAlign.center,
                        ),
                      if (_run case final HiddenCharacterRoad hidden when ended)
                        Text(
                          L.f('runnerHiddenCharacterResult', {
                            's': '${hidden.stars}',
                            'q': '${hidden.deal.asked.length}',
                            'e': '${hidden.deal.mistakes}',
                            'a': HiddenCharacterRoad.suspectName(
                              hidden.deal.target,
                            ),
                          }),
                          key: const Key('runner-hidden-result'),
                          textAlign: TextAlign.center,
                        ),
                      if (_run case final ProofreadingRoad proof when ended)
                        Text(
                          L.f('runnerProofreadingResult', {
                            'h': '${proof.score}',
                            'n': '${proof.possible}',
                            'm': '${proof.source.omissionPct}',
                            'e': '${proof.source.errors}',
                            'a': '${proof.source.hints}',
                          }),
                          key: const Key('runner-proofreading-result'),
                          textAlign: TextAlign.center,
                        ),
                      if (_run case final SubmarinesRoad sea when ended) ...[
                        Text(
                          L.f('runnerSubmarinesResult', {'p': '${sea.points}'}),
                          key: const Key('runner-sea-result'),
                          textAlign: TextAlign.center,
                        ),
                        SubmarinesRoadHud(
                          run: sea,
                          ink: colors.onSurface,
                        ),
                      ],
                      if (_run case FindMoveRoad(:final source) when ended)
                        Text(
                          L.f('runnerFindMoveResult', {
                            'c': '${source.result!.clean}',
                            'n': '${source.result!.total}',
                            'h': '${source.result!.hints}',
                          }),
                          key: const Key('runner-find-move-result'),
                          textAlign: TextAlign.center,
                        ),
                      if (_run case SolitaireChessRoad(:final source)
                          when ended)
                        Text(
                          L.f('runnerSolitaireResult', {
                            'c': '${source.result!.clean}',
                            's': '${source.result!.solved}',
                            'n': '${source.result!.total}',
                          }),
                          key: const Key('runner-solitaire-result'),
                          textAlign: TextAlign.center,
                        ),
                      if (_run case QueensPlacementRoad(:final source)
                          when ended)
                        Text(
                          L.f('runnerSolitaireResult', {
                            'c': '${source.result!.clean}',
                            's': '${source.result!.solved}',
                            'n': '${source.result!.total}',
                          }),
                          key: const Key('runner-queens-result'),
                          textAlign: TextAlign.center,
                        ),
                      if (_run case ChessBlindRoad(:final source) when ended)
                        Text(
                          L.f('runnerBlindResult', {
                            'r': '${source.right}',
                            'n': '${source.total}',
                            'e': '${source.errors}',
                          }),
                          key: const Key('runner-blind-result'),
                          textAlign: TextAlign.center,
                        ),
                      if (_run case final SetSearchRoad table when ended)
                        Text(
                          L.f('runnerSetResult', {
                            'h': '${table.hits}',
                            'n': '${table.possible}',
                            'e': '${table.errors}',
                          }),
                          key: const Key('runner-set-result'),
                          textAlign: TextAlign.center,
                        ),
                      if (_run case final MahjongSearchRoad board when ended)
                        Text(
                          L.f('runnerMahjongResult', {
                            'p': '${board.score}',
                            'n': '${board.possible}',
                            'e': '${board.errors}',
                          }),
                          key: const Key('runner-mahjong-result'),
                          textAlign: TextAlign.center,
                        ),
                      if (_run case final OddFindRoad odd when ended)
                        Text(
                          '${L.t('errors')}: ${odd.errors}',
                          key: const Key('runner-odd-result'),
                          textAlign: TextAlign.center,
                        ),
                      if (_run case final DifferencesRoad diff when ended)
                        Text(
                          '${L.t('round')}: ${diff.cleared}/${diff.possible}',
                          key: const Key('runner-diff-result'),
                          textAlign: TextAlign.center,
                        ),
                      if (_run case final KlondikeRoad cards when ended)
                        Text(
                          L.f('runnerKlondikeResult', {
                            'm': '${cards.moves}',
                            'h': '${cards.hints}',
                            'u': '${cards.undos}',
                          }),
                          key: const Key('runner-klondike-result'),
                          textAlign: TextAlign.center,
                        ),
                      if (_run case final LondonRoad london when ended)
                        Text(
                          L.f('runnerLondonResult', {
                            'r': '${london.cleared}',
                            'e': '${london.extra}',
                            'w': '${london.errors}',
                            's': '★' * london.stars,
                          }),
                          key: const Key('runner-london-result'),
                          textAlign: TextAlign.center,
                        ),
                      if (_run case final AnimalQueueRoad queue when ended)
                        Text(
                          '${L.t('errors')}: ${queue.errors}',
                          key: const Key('runner-queue-result'),
                        ),
                      if (_run case KidsSortRoad(:final session) when ended)
                        Text(
                          '${L.t('errors')}: ${session.errors} · '
                          '${L.t('kidsSortPersev')}: ${session.perseverative} · '
                          '${'★' * session.stars}',
                          key: const Key('runner-kids-result'),
                          textAlign: TextAlign.center,
                        ),
                      if (_run case final SdmtRunner sdmt when ended)
                        Text(
                          '${(sdmt.accuracy * 100).round()}% · ${L.t('hud_errors')}: ${sdmt.errors}',
                          key: const Key('runner-sdmt-result'),
                        ),
                      if (_run case final PrlRunner prl when ended)
                        Text(
                          '${L.t('runnerPrlAdaptation')}: ${(prl.adaptation * 100).round()}%',
                          key: const Key('runner-prl-result'),
                        ),
                      const SizedBox(height: 16),
                      if (phase == RunnerPhase.passed &&
                          RunnerResultScope.of(context)?.onNext != null)
                        FilledButton(
                          key: const Key('runner-pilot-next'),
                          onPressed: RunnerResultScope.of(context)!.onNext,
                          child: Text(L.t('softEntryContinue')),
                        ),
                      if (_ready &&
                          phase == RunnerPhase.passed &&
                          RunnerResultScope.of(context)?.onNext != null)
                        TextButton(
                          key: const Key('runner-pilot-start'),
                          onPressed: _begin,
                          child: Text(L.t('retry')),
                        )
                      else if (_ready)
                        FilledButton(
                          key: const Key('runner-pilot-start'),
                          onPressed: _begin,
                          child: Text(switch (phase) {
                            RunnerPhase.paused => L.t('runnerPilotResume'),
                            RunnerPhase.passed ||
                            RunnerPhase.missed => L.t('retry'),
                            _ => L.t('start'),
                          }),
                        )
                      else
                        const CircularProgressIndicator(),
                      if (ended && Navigator.canPop(context))
                        TextButton(
                          key: const Key('runner-pilot-back'),
                          onPressed: () => Navigator.maybePop(context),
                          child: Text(L.t('back')),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final backdrop = _flight
        ? const Color(0xff090c24)
        : const Color(0xff263c44);
    final levels = RunnerResultScope.of(context)?.onLevels;
    return GameRuleText(
      text: _instructions,
      child: Focus(
        focusNode: _focus,
        autofocus: true,
        onKeyEvent: _onKey,
        onFocusChange: (hasFocus) {
          if (!hasFocus && _run is SpaceRun) _run.firing = false;
        },
        child: GameShell(
          title: _title,
          fieldOnly: true,
          fieldOnlyPauseBottom: true,
          levelMap: false,
          onRules: _showRules,
          pauseActions: [
            if (_ready && !_error)
              PauseAction(
                label: L.t('restart'),
                icon: Icons.refresh,
                onPressed: () {
                  _stopTicker();
                  _run.restart();
                  _feedback?.reset();
                  _frameCues = const [];
                  _badgeTimer?.cancel();
                  _badge = null;
                  _begin();
                },
              ),
            if (levels != null)
              PauseAction(
                key: const Key('runner-pilot-levels'),
                label: L.t('levelMap'),
                icon: Icons.grid_view_rounded,
                group: 'levels',
                onPressed: () {
                  if (_running) _pause();
                  levels();
                },
              ),
          ],
          field: (_, _) => LayoutBuilder(
            builder: (context, bounds) => Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(
                  color: backdrop,
                  child: RepaintBoundary(child: _scene()),
                ),
                if (_run case EyePracticeRunner(palming: true) when _running)
                  const Positioned.fill(
                    child: ColoredBox(color: Color(0xee0d1517)),
                  ),
                _steering(bounds),
                if (!_error && _ready)
                  Positioned(
                    left: 10,
                    right: 10,
                    top: 6,
                    child: SafeArea(
                      bottom: false,
                      child: Material(
                        color: backdrop.withValues(alpha: .93),
                        borderRadius: BorderRadius.circular(14),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          child: _strip(Colors.white),
                        ),
                      ),
                    ),
                  ),
                if (_running)
                  Positioned(
                    left: 10,
                    right: 10,
                    bottom: GameShell.fieldOnlyPauseClear,
                    child: SafeArea(
                      top: false,
                      child: switch (_run) {
                        final ScaleRunner scale => ScaleRunnerControls(
                          scale,
                          onAim: (fraction) =>
                              setState(() => scale.aim(fraction)),
                          onDepart: () => setState(scale.depart),
                        ),
                        final LanePilotRun gates
                            when gates.question != null && _inputReady =>
                          _controls(gates, gates.question!),
                        final SpaceRun flight when !flight.level.autoFire =>
                          _fireControl(flight),
                        _ => const SizedBox.shrink(),
                      },
                    ),
                  ),
                if (_ready && _running)
                  if (_badge case final visible?)
                    Positioned(
                      left: 15,
                      right: 15,
                      bottom:
                          GameShell.fieldOnlyPauseClear + (_flight ? 52 : 86),
                      child: Center(
                        child: RunnerCueBadge(
                          key: ValueKey('runner-cue-${visible.kind.name}'),
                          cue: visible,
                        ),
                      ),
                    ),
                if (!_running || _error) _panel(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class VocabularyRunnerEntry extends StatefulWidget {
  const VocabularyRunnerEntry({super.key, this.state, this.seed});
  final SharedState? state;
  final String? seed;

  @override
  State<VocabularyRunnerEntry> createState() => _VocabularyRunnerEntryState();
}

class _VocabularyRunnerEntryState extends State<VocabularyRunnerEntry> {
  late final _lesson = _load();

  Future<GateLesson> _load() async => vocabularyLesson(
    [
      for (final e
          in await loadJsonListAsset('assets/vocab/translation-vocab.json'))
        (e as Map).map((key, value) => MapEntry('$key', '$value')),
    ],
    L.locale,
    widget.seed ?? '${runnerSeed()}',
  );

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _lesson,
    builder: (_, snapshot) => switch (snapshot.data) {
      final lesson? => RunnerPilotScreen.vocabulary(
        lesson: lesson,
        state: widget.state,
      ),
      _ => GameShell(
        title: L.t('runnerPilotWords'),
        allowPause: false,
        levelMap: false,
        field: (_, _) => Center(
          child: snapshot.connectionState == ConnectionState.done
              ? Text(L.t('runnerLexicalUnavailable'))
              : const CircularProgressIndicator(),
        ),
      ),
    },
  );
}

class SemanticRunnerEntry extends StatefulWidget {
  const SemanticRunnerEntry({super.key, this.state, this.seed});
  final SharedState? state;
  final String? seed;

  @override
  State<SemanticRunnerEntry> createState() => _SemanticRunnerEntryState();
}

class _SemanticRunnerEntryState extends State<SemanticRunnerEntry> {
  late final _rounds = SemanticRunner.loadRounds(
    widget.seed ??
        DateTime.now().millisecondsSinceEpoch // wall-clock: зерно забега
            .toString(), // wall-clock: зерно забега
  );

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _rounds,
    builder: (_, snapshot) => switch (snapshot.data) {
      final rounds? => RunnerPilotScreen.semantic(
        rounds: rounds,
        sharedState: widget.state,
      ),
      _ => GameShell(
        title: L.t('runnerSemantic'),
        allowPause: false,
        levelMap: false,
        field: (_, _) => Center(
          child: snapshot.connectionState == ConnectionState.done
              ? Text(L.t('runnerLexicalUnavailable'))
              : const CircularProgressIndicator(),
        ),
      ),
    },
  );
}

class SokobanRunnerEntry extends StatefulWidget {
  const SokobanRunnerEntry({super.key, this.state});
  final SharedState? state;

  @override
  State<SokobanRunnerEntry> createState() => _SokobanRunnerEntryState();
}

class NativeBoardRunnerEntry extends StatefulWidget {
  const NativeBoardRunnerEntry({super.key, required this.kind, this.state});
  final NativeBoardKind kind;
  final SharedState? state;

  @override
  State<NativeBoardRunnerEntry> createState() => _NativeBoardRunnerEntryState();
}

class CognitiveRunnerEntry extends StatefulWidget {
  const CognitiveRunnerEntry({
    super.key,
    required this.kind,
    this.state,
    this.seed,
  });
  final CognitiveRunnerKind kind;
  final SharedState? state;
  final int? seed;

  @override
  State<CognitiveRunnerEntry> createState() => _CognitiveRunnerEntryState();
}

class FollowupRunnerEntry extends StatefulWidget {
  const FollowupRunnerEntry({
    super.key,
    required this.kind,
    this.state,
    this.seed,
  });
  final RunnerScenario kind;
  final SharedState? state;
  final int? seed;

  @override
  State<FollowupRunnerEntry> createState() => _FollowupRunnerEntryState();
}

class _FollowupRunnerEntryState extends State<FollowupRunnerEntry> {
  late final _run = widget.kind.load(widget.seed ?? runnerSeed());

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _run,
    builder: (_, snapshot) => switch (snapshot.data) {
      final run? => RunnerPilotScreen.followup(
        run: run,
        kind: widget.kind,
        sharedState: widget.state,
      ),
      _ => GameShell(
        title: L.t(widget.kind.titleKey),
        allowPause: false,
        levelMap: false,
        field: (_, _) => Center(
          child: snapshot.hasError
              ? Text(L.t('runnerCognitiveUnavailable'))
              : const CircularProgressIndicator(),
        ),
      ),
    },
  );
}

class _CognitiveRunnerEntryState extends State<CognitiveRunnerEntry> {
  late final _run = widget.kind.load(
    widget.seed ?? runnerSeed(),
    listeningTarget: widget.state?.get(lspanTargetLangKey),
  );

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _run,
    builder: (_, snapshot) => switch (snapshot.data) {
      final run? => RunnerPilotScreen.cognitive(
        run: run,
        kind: widget.kind,
        sharedState: widget.state,
      ),
      _ => GameShell(
        title: L.t(widget.kind.titleKey),
        allowPause: false,
        levelMap: false,
        field: (_, _) => Center(
          child: snapshot.hasError
              ? Text(L.t('runnerCognitiveUnavailable'))
              : const CircularProgressIndicator(),
        ),
      ),
    },
  );
}

class _NativeBoardRunnerEntryState extends State<NativeBoardRunnerEntry> {
  late final _run = _load();

  Future<NativeBoardRunner> _load() async {
    final task = await NativeBoardRunner.loadTask(widget.kind);
    return NativeBoardRunner(widget.kind, TathamEngine.openPlatform(), task);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _run,
    builder: (_, snapshot) => switch (snapshot.data) {
      final run? => RunnerPilotScreen.nativeBoard(
        run: run,
        sharedState: widget.state,
      ),
      _ => GameShell(
        title: L.t(widget.kind.titleKey),
        allowPause: false,
        levelMap: false,
        field: (_, _) => Center(
          child: snapshot.hasError
              ? Text(L.t('runnerNativeBoardUnavailable'))
              : const CircularProgressIndicator(),
        ),
      ),
    },
  );
}

class _SokobanRunnerEntryState extends State<SokobanRunnerEntry> {
  late final _run = _load();

  Future<SokobanRunner> _load() async {
    final tasks = await SokobanRunner.loadTasks();
    return SokobanRunner(TathamEngine.openPlatform(), tasks.intro, tasks.main);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _run,
    builder: (_, snapshot) => switch (snapshot.data) {
      final run? => RunnerPilotScreen.sokoban(
        run: run,
        sharedState: widget.state,
      ),
      _ => GameShell(
        title: L.t('runnerSokoban'),
        allowPause: false,
        levelMap: false,
        field: (_, _) => Center(
          child: snapshot.connectionState == ConnectionState.done
              ? Text(L.t('runnerSokobanUnavailable'))
              : const CircularProgressIndicator(),
        ),
      ),
    },
  );
}

class LexicalRunnerEntry extends StatefulWidget {
  const LexicalRunnerEntry({super.key, this.state, this.seed});
  final SharedState? state;
  final String? seed;

  @override
  State<LexicalRunnerEntry> createState() => _LexicalRunnerEntryState();
}

class _LexicalRunnerEntryState extends State<LexicalRunnerEntry> {
  late final _trials = LexicalRunner.loadTrials(
    widget.seed ??
        DateTime.now().millisecondsSinceEpoch // wall-clock: зерно забега
            .toString(), // wall-clock: зерно забега
  );

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _trials,
    builder: (_, snapshot) => switch (snapshot.data) {
      final trials? => RunnerPilotScreen.lexical(
        trials: trials,
        sharedState: widget.state,
      ),
      _ => GameShell(
        title: L.t('runnerLexical'),
        allowPause: false,
        levelMap: false,
        field: (_, _) => Center(
          child: snapshot.connectionState == ConnectionState.done
              ? Text(L.t('runnerLexicalUnavailable'))
              : const CircularProgressIndicator(),
        ),
      ),
    },
  );
}

class ScholarsRunnerEntry extends StatefulWidget {
  const ScholarsRunnerEntry({super.key, this.state, this.seed});

  final SharedState? state;
  final int? seed;

  @override
  State<ScholarsRunnerEntry> createState() => _ScholarsRunnerEntryState();
}

class _ScholarsRunnerEntryState extends State<ScholarsRunnerEntry> {
  late final _corpus = ScholarsCorpus.load();

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _corpus,
    builder: (_, snapshot) => switch (snapshot.data) {
      final corpus? => RunnerPilotScreen.scholars(
        corpus: corpus,
        seed: widget.seed,
        sharedState: widget.state,
      ),
      _ => GameShell(
        title: L.t('runnerScholars'),
        allowPause: false,
        levelMap: false,
        field: (_, _) => Center(
          child: snapshot.connectionState == ConnectionState.done
              ? Text(L.t('runnerScholarsUnavailable'))
              : const CircularProgressIndicator(),
        ),
      ),
    },
  );
}

class BreathRunnerEntry extends StatefulWidget {
  const BreathRunnerEntry({super.key, this.state});

  final SharedState? state;

  @override
  State<BreathRunnerEntry> createState() => _BreathRunnerEntryState();
}

class _BreathRunnerEntryState extends State<BreathRunnerEntry> {
  late final _practice = BreathRunner.load();

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _practice,
    builder: (_, snapshot) => switch (snapshot.data) {
      final practices? => RunnerPilotScreen.breath(
        practices: practices,
        sharedState: widget.state,
      ),
      _ => GameShell(
        title: L.t('runnerBreath'),
        allowPause: false,
        levelMap: false,
        field: (_, _) => Center(
          child: snapshot.connectionState == ConnectionState.done
              ? Text(L.t('runnerBreathUnavailable'))
              : const CircularProgressIndicator(),
        ),
      ),
    },
  );
}

class WordPairsRunnerEntry extends StatefulWidget {
  const WordPairsRunnerEntry({super.key, this.state, this.seed});

  final SharedState? state;
  final int? seed;

  @override
  State<WordPairsRunnerEntry> createState() => _WordPairsRunnerEntryState();
}

class _WordPairsRunnerEntryState extends State<WordPairsRunnerEntry> {
  late final _content = WordPairsRunner.loadContent();

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _content,
    builder: (_, snapshot) => switch (snapshot.data) {
      final content? => RunnerPilotScreen.wordPairs(
        content: content,
        seed: widget.seed,
        sharedState: widget.state,
      ),
      _ => GameShell(
        title: L.t('runnerWordPairs'),
        allowPause: false,
        levelMap: false,
        field: (_, _) => Center(
          child: snapshot.connectionState == ConnectionState.done
              ? Text(L.t('runnerWordPairsUnavailable'))
              : const CircularProgressIndicator(),
        ),
      ),
    },
  );
}

class PhonemeRunnerEntry extends StatefulWidget {
  const PhonemeRunnerEntry({
    super.key,
    required this.state,
    this.seed,
    this.voice,
  });
  final SharedState state;
  final int? seed;
  final VoiceLayer? voice;

  @override
  State<PhonemeRunnerEntry> createState() => _PhonemeRunnerEntryState();
}

class _PhonemeRunnerEntryState extends State<PhonemeRunnerEntry> {
  late final _load = _loadData();
  Future<({RunnerPhonemeBank bank, VoiceLayer voice})> _loadData() async => (
    bank: await RunnerPhonemeBank.load(widget.seed ?? runnerSeed()),
    voice: widget.voice ?? await AudioHost.voice(widget.state),
  );

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _load,
    builder: (_, snapshot) => switch (snapshot.data) {
      final data? => RunnerPilotScreen.phoneme(
        bank: data.bank,
        voice: data.voice,
        sharedState: widget.state,
      ),
      _ => GameShell(
        title: L.t('runnerPhoneme'),
        allowPause: false,
        levelMap: false,
        field: (_, _) => Center(
          child: snapshot.connectionState == ConnectionState.done
              ? Text(L.t('runnerPhonemeUnavailable'))
              : const CircularProgressIndicator(),
        ),
      ),
    },
  );
}

class SudokuRunnerEntry extends StatefulWidget {
  const SudokuRunnerEntry({super.key, this.state, this.seed = 29});
  final SharedState? state;
  final int seed;

  @override
  State<SudokuRunnerEntry> createState() => _SudokuRunnerEntryState();
}

class _SudokuRunnerEntryState extends State<SudokuRunnerEntry> {
  late final Future<SudokuBoard?> _load = SudokuLevels.load().then(
    (levels) => levels.boardFor(5, seed: widget.seed),
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<SudokuBoard?>(
    future: _load,
    builder: (_, snapshot) => switch (snapshot.data) {
      final board? => RunnerPilotScreen.sudoku(
        board: board,
        sharedState: widget.state,
      ),
      _ => GameShell(
        title: L.t('runnerPilotSudoku'),
        allowPause: false,
        levelMap: false,
        field: (_, _) => Center(
          child: snapshot.connectionState == ConnectionState.done
              ? Text(L.t('runnerPilotSudokuUnavailable'))
              : const CircularProgressIndicator(),
        ),
      ),
    },
  );
}

class GoodsRunnerEntry extends StatefulWidget {
  const GoodsRunnerEntry({super.key, this.state});
  final SharedState? state;

  @override
  State<GoodsRunnerEntry> createState() => _GoodsRunnerEntryState();
}

class _GoodsRunnerEntryState extends State<GoodsRunnerEntry> {
  late final Future<GoodsLevel> _load = loadGoodsRunnerLevel();

  @override
  Widget build(BuildContext context) => FutureBuilder<GoodsLevel>(
    future: _load,
    builder: (_, snapshot) => switch (snapshot.data) {
      final level? => RunnerPilotScreen.goods(
        level: level,
        sharedState: widget.state,
      ),
      _ => GameShell(
        title: L.t('runnerPilotGoods'),
        allowPause: false,
        levelMap: false,
        field: (_, _) => Center(
          child: snapshot.connectionState == ConnectionState.done
              ? Text(L.t('runnerPilotGoodsUnavailable'))
              : const CircularProgressIndicator(),
        ),
      ),
    },
  );
}

class WaterRunnerEntry extends StatefulWidget {
  const WaterRunnerEntry({
    super.key,
    this.state,
    this.mode = TubeRunnerMode.water,
  });
  final SharedState? state;
  final TubeRunnerMode mode;
  @override
  State<WaterRunnerEntry> createState() => _WaterRunnerEntryState();
}

class _WaterRunnerEntryState extends State<WaterRunnerEntry> {
  late final Future<({TubeLevelSet bank, List<PieceColor> palette})> _load =
      loadTubeLevelBank();

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _load,
    builder: (_, snapshot) => switch (snapshot.data) {
      final data? => RunnerPilotScreen.water(
        level: data.bank.byLevel(1),
        waterPalette: data.palette,
        sharedState: widget.state,
        tubeMode: widget.mode,
      ),
      _ => GameShell(
        title: widget.mode.title,
        allowPause: false,
        levelMap: false,
        field: (_, _) => Center(
          child: snapshot.connectionState == ConnectionState.done
              ? Text(L.t('runnerPilotWaterUnavailable'))
              : const CircularProgressIndicator(),
        ),
      ),
    },
  );
}
