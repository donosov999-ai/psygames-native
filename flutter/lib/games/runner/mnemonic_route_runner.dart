import 'package:flutter/services.dart';

import '../faces_names/model.dart';
import '../memory_palace/model.dart';
import 'pilot_run.dart';
import 'reactive_lane_run.dart';
import 'road.dart';

/// Transit/presentation stations wait for the player instead of imposing a
/// deadline on the source exercise. Empty lanes never submit an answer.
abstract class MnemonicRouteRunner extends ReactiveLaneRun {
  MnemonicRouteRunner(super.levelId, this.locale);

  final String locale;
  static const blank = '—';

  int get nowMs => (elapsed * 1000).round();

  @override
  double get stationGap => 10;

  @override
  bool get inputUnlocked => true;

  @override
  bool canAim(int lane) =>
      super.canAim(lane) && question!.choices[lane] != blank;

  @override
  bool tick(double seconds) => true;

  RunnerQuestion transit(String label) =>
      RunnerQuestion('', [blank, label, blank], -1);

  RunnerQuestion options(List<String> labels, {int? width}) {
    final lanes = width ?? (labels.length < 3 ? 3 : labels.length);
    return RunnerQuestion('', [
      ...labels,
      for (var i = labels.length; i < lanes; i++) blank,
    ], -1);
  }
}

/// Walk the five landmarks, place one chosen object at each one, study the
/// player's own map, then recall it in both directions using the source model.
class MemoryPalaceRunner extends MnemonicRouteRunner {
  MemoryPalaceRunner(this.content, String locale, this.seed)
    : super(770, locale) {
    restart();
  }

  final MemoryPalaceContent content;
  final int seed;
  late MemoryPalaceSession session;
  int visited = 0;
  int placed = 0;
  int page = 0;

  static const pageSize = 4;
  String t(String key) => content.s(locale, key);
  bool get recalling => session.currentDirection != null;
  PalaceLocus? get landmark => switch (session.phase) {
    MemoryPalacePhase.route => session.round.loci[visited],
    MemoryPalacePhase.place => session.round.loci[placed],
    MemoryPalacePhase.recallForward ||
    MemoryPalacePhase.recallReverse => session.currentRecallLocus,
    _ => null,
  };

  List<PalaceItem> get remaining => switch (session.phase) {
    MemoryPalacePhase.place => [
      for (final item in session.round.targetItems)
        if (!session.placements.contains(item.id)) item,
    ],
    MemoryPalacePhase.recallForward || MemoryPalacePhase.recallReverse => [
      for (final item in session.round.recallCandidates)
        if (!session.currentResponses.contains(item.id)) item,
    ],
    _ => const [],
  };

  int get pageCount => (remaining.length / pageSize).ceil();
  bool get canChangePage => recalling && pageCount > 1 && aimedGate == null;

  /// The recall bank contains seven objects; both pages remain available.
  /// The direction and position neither select nor filter the correct item.
  List<PalaceItem> get laneItems => recalling
      ? remaining.skip(page * pageSize).take(pageSize).toList()
      : remaining;

  @override
  int get score => session.result?.locationHits ?? 0;
  @override
  int get possible => session.round.lociCount * 2;
  @override
  int get goal => (possible * .6).ceil();
  @override
  double get progress =>
      (visited +
          placed +
          session.forwardResponses.length +
          session.reverseResponses.length) /
      (session.round.lociCount * 4);

  @override
  void resetBoard() {
    resetClock();
    session = MemoryPalaceSession.create(content, '$seed', 1)..start(0);
    visited = placed = page = 0;
  }

  void nextPage() {
    if (phase != RunnerPhase.running || !canChangePage) return;
    page = (page + 1) % pageCount;
    replaceStation(nextStation());
  }

  @override
  RunnerQuestion nextStation() => switch (session.phase) {
    MemoryPalacePhase.route => transit(landmark!.title(locale)),
    MemoryPalacePhase.place => options([
      for (final item in laneItems) item.title(locale),
    ], width: 5),
    MemoryPalacePhase.study => transit(t('startRecall')),
    MemoryPalacePhase.transition => transit(t('continueReverse')),
    MemoryPalacePhase.recallForward || MemoryPalacePhase.recallReverse =>
      options([for (final item in laneItems) item.title(locale)], width: 4),
    _ => throw StateError('No palace station for ${session.phase}'),
  };

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    switch (session.phase) {
      case MemoryPalacePhase.route:
        visited++;
        if (visited == session.round.lociCount) session.continueToPlacement();
      case MemoryPalacePhase.place:
        final item = laneItems[lane];
        session.selectItem(item.id);
        session.selectLocus(placed++);
        if (session.placementComplete) session.confirmPlacements();
      case MemoryPalacePhase.study:
        session.startRecall();
      case MemoryPalacePhase.transition:
        session.continueToReverse();
      case MemoryPalacePhase.recallForward:
      case MemoryPalacePhase.recallReverse:
        final item = laneItems[lane];
        session.selectRecallItem(item.id, nowMs);
        page = 0;
        if (session.result case final result?) return finish(result.passed);
      default:
        throw StateError('Unexpected palace phase ${session.phase}');
    }
    return null;
  }

  static Future<MemoryPalaceContent> loadContent() async =>
      MemoryPalaceContent.fromJsonString(
        await rootBundle.loadString('assets/memory-palace.json', cache: false),
      );
}

/// Source level one uses two study portraits, one arithmetic distraction,
/// and then separate face-recognition and name-recall gates for each person.
class FacesNamesRunner extends MnemonicRouteRunner {
  FacesNamesRunner(this.library, String locale, this.seed)
    : super(771, locale) {
    restart();
  }

  final FacesNamesLibrary library;
  final int seed;
  late FacesNamesSession session;

  String t(String key) => library.s(locale, key);
  String name(Person p) =>
      p.script(locale) == null ? p.name : '${p.name} · ${p.script(locale)}';

  Person? get profile => switch (session.phase) {
    FacesNamesPhase.study => session.currentStudied,
    FacesNamesPhase.nameRecall || FacesNamesPhase.factRecall =>
      session.puzzle.person(session.currentTrial!.targetPersonId),
    _ => null,
  };

  List<Person> get portraits => session.phase == FacesNamesPhase.recognition
      ? [
          for (final id in session.currentTrial!.recognitionPersonIds)
            session.puzzle.person(id)!,
        ]
      : const [];

  static const signs = ['A', 'B', 'C', 'D'];
  int get submitted =>
      session.answers.length +
      session.answers.where((a) => a.nameCorrect != null).length;
  @override
  int get score =>
      session.answers.where((a) => a.recognitionCorrect).length +
      session.answers.where((a) => a.nameCorrect == true).length;
  @override
  int get possible => session.puzzle.trials.length * 2;
  @override
  int get goal => possible;
  @override
  double get progress => submitted / possible;

  @override
  void resetBoard() {
    resetClock();
    session = FacesNamesSession.create(library, '$seed', 1)..start(0);
  }

  @override
  RunnerQuestion nextStation() => switch (session.phase) {
    FacesNamesPhase.study => transit(t('nextPerson')),
    FacesNamesPhase.interference => options([
      for (final option in session.currentPrompt!.options) '$option',
    ]),
    FacesNamesPhase.recognition => options(
      signs.take(portraits.length).toList(),
    ),
    FacesNamesPhase.nameRecall => options([
      for (final id in session.currentTrial!.namePersonIds)
        name(session.puzzle.person(id)!),
    ]),
    FacesNamesPhase.factRecall => options([
      for (final id in session.currentTrial!.factIds)
        library.factText(locale, id),
    ]),
    _ => throw StateError('No face station for ${session.phase}'),
  };

  @override
  RoadStatus? submitGate(int lane) {
    if (!canAim(lane)) return null;
    switch (session.phase) {
      case FacesNamesPhase.study:
        session.advanceStudy();
      case FacesNamesPhase.interference:
        final prompt = session.currentPrompt!;
        session.answerInterference(prompt.options[lane]);
      case FacesNamesPhase.recognition:
        // No response feedback here: it would expose whether the selected
        // face was a foil immediately before the name-recall task.
        session.selectRecognizedFace(portraits[lane].id);
      case FacesNamesPhase.nameRecall:
        final trial = session.currentTrial!;
        session.selectRecalledName(trial.namePersonIds[lane], nowMs);
      case FacesNamesPhase.factRecall:
        final trial = session.currentTrial!;
        session.selectRecalledFact(trial.factIds[lane], nowMs);
      default:
        throw StateError('Unexpected face phase ${session.phase}');
    }
    if (session.result case final result?) return finish(result.passed);
    return null;
  }

  static Future<FacesNamesLibrary> loadLibrary() async =>
      FacesNamesLibrary.fromJsonString(
        await rootBundle.loadString('assets/faces-names.json', cache: false),
      );
}
