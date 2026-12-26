import '../navigator/scoring.dart';
import '../navigator/session.dart';
import '../navigator/strings.dart';
import '../navigator/types.dart';
import 'board_path_runner.dart';
import 'road.dart';
import 'runner_cues.dart';

/// The normal first Navigator level: study the authored map, then use
/// directional gates to reproduce it with the study trace turned off.
class NavigatorRouteRunner extends BoardPathRunner {
  NavigatorRouteRunner(this.strings, {this.seed = 'navigator-1'}) : super(780) {
    restart();
  }

  final NavigatorStrings strings;
  final String seed;
  late NavigatorSession session;
  int get nowMs => (elapsed * 1000).round();
  bool get showingRoute => session.phase == NavigatorPhase.study;
  bool get showingMap =>
      showingRoute ||
      (session.phase == NavigatorPhase.recall &&
          !session.round.hideMapDuringRecall);

  static const directions = [
    Cardinal.west,
    Cardinal.north,
    Cardinal.south,
    Cardinal.east,
  ];
  static const arrows = ['←', '↑', '↓', '→'];

  @override
  int get score => session.routeHits;
  @override
  int get possible => session.round.routeSteps;
  @override
  int get goal => possible;
  @override
  double get progress => score / possible;
  @override
  List<String> get gates => switch (session.phase) {
    NavigatorPhase.study => [
      BoardPathRunner.blank,
      strings.t('ready'),
      BoardPathRunner.blank,
    ],
    NavigatorPhase.delay => [
      BoardPathRunner.blank,
      strings.t('ready'),
      BoardPathRunner.blank,
    ],
    _ => arrows,
  };

  @override
  void resetBoard() {
    resetClock();
    session = startNavigatorRound(
      createNavigatorSession(NavigatorSessionConfig(seed: seed, level: 1)),
      0,
    );
  }

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    switch (session.phase) {
      case NavigatorPhase.study:
        session = completeNavigatorStudy(session);
        break;
      case NavigatorPhase.delay:
        session = advanceNavigatorDelay(session);
        break;
      case NavigatorPhase.recall:
        final hits = session.routeHits;
        session = inputNavigatorRouteDirection(
          session,
          directions[lane],
          nowMs,
        );
        if (session.result case final result?) return finish(isPassed(result));
        emitCue(
          session.routeHits > hits
              ? RunnerCueKind.gateCorrect
              : RunnerCueKind.gateWrong,
        );
        break;
      default:
        break;
    }
    return null;
  }
}
