import 'dart:math';

import '../languages/json_asset.dart';
import '../phonemic_fluency/model.dart';
import '../story_recall/model.dart';
import 'pilot_run.dart';
import 'reactive_lane_run.dart';
import 'road.dart';
import 'runner_cues.dart';

/// Editing an answer doesn't move the road or score. A gate commits a frozen
/// draft, with the original source validator applied at the crossing.
abstract class OpenResponseRunner extends ReactiveLaneRun {
  OpenResponseRunner(super.levelId);

  String draft = '';
  bool get acceptingDraft;
  bool get multiline;
  String get editorHintKey;
  bool get canEdit =>
      phase == RunnerPhase.running && acceptingDraft && aimedGate == null;

  void editDraft(String answer) {
    if (!canEdit) return;
    draft = answer;
    replaceStation(nextStation()!);
  }

  @override
  bool get inputUnlocked => true;

  static const empty = '—';

  @override
  bool canAim(int lane) =>
      super.canAim(lane) && question!.choices[lane] != empty;
}

enum StoryRoadStage { read, distract, recall, distractAgain, recallAgain }

class StoryRecallRoad extends OpenResponseRunner {
  StoryRecallRoad(this.story, this.lang, this.seed) : super(791) {
    restart();
  }

  static Future<StoryRecallRoad> load(int seed, String lang) async {
    final bank = await loadJsonAsset('assets/vocab/story-recall.json') as Map;
    final stories = (bank['stories'] as List).cast<Map>();
    final index = (Random(seed).nextDouble() * stories.length).floor();
    return StoryRecallRoad(Story.fromJson(stories[index]), lang, seed);
  }

  final Story story;
  final String lang;
  final int seed;
  late StoryRoadStage stage;
  late double deadline;
  late int mathIndex, immediate, delayed, mathHits;
  late StoryMath math;
  late List<int> choices;

  bool get reading => stage == StoryRoadStage.read;
  bool get distracting =>
      stage == StoryRoadStage.distract || stage == StoryRoadStage.distractAgain;
  int get secondsLeft => max(0, (deadline - elapsed).ceil());
  @override
  bool get acceptingDraft => !reading && !distracting;
  @override
  bool get multiline => true;
  @override
  String get editorHintKey => 'storyRecallPlaceholder';

  int get details => storyKeys(story.keywordsFor(lang)).length;
  @override
  int get score => immediate + delayed;
  // Source Story Recall advances on completion, independently of the score.
  @override
  int get goal => 0;
  @override
  int get possible => details * 2;
  @override
  double get progress => phase == RunnerPhase.passed
      ? 1
      : stage.index / StoryRoadStage.values.length;

  @override
  void resetBoard() {
    resetClock();
    stage = StoryRoadStage.read;
    deadline = readSecondsFor(story.readSeconds, 1).toDouble();
    draft = '';
    mathIndex = 0;
    immediate = 0;
    delayed = 0;
    mathHits = 0;
  }

  void _nextMath() {
    math = nextStoryMath(Random(seed ^ (++mathIndex * 131)).nextDouble);
    final value = math.answer;
    choices = [value, value - 1, value + 2]
      ..shuffle(Random(seed ^ (mathIndex * 347)));
  }

  void _nextStage() {
    stage = StoryRoadStage.values[stage.index + 1];
    draft = '';
    if (distracting) {
      deadline =
          elapsed +
          distractorSecondsFor(
            stage == StoryRoadStage.distract
                ? storyDistractor1Sec
                : storyDistractor2Sec,
            1,
          );
      _nextMath();
    }
  }

  @override
  RunnerQuestion nextStation() => distracting
      ? RunnerQuestion('', [...choices.map((n) => '$n'), '»'], -1)
      : const RunnerQuestion('', [
          OpenResponseRunner.empty,
          '»',
          OpenResponseRunner.empty,
        ], -1);

  @override
  bool tick(double seconds) {
    if ((reading || distracting) && elapsed + 1e-8 >= deadline) {
      _nextStage();
      aimedGate = null;
      timeoutStation(null);
      return false;
    }
    return true;
  }

  @override
  RoadStatus? submitGate(int lane) {
    if (reading || (distracting && lane == 3)) {
      _nextStage();
    } else if (distracting) {
      final ok = choices[lane] == math.answer;
      if (ok) mathHits++;
      emitCue(ok ? RunnerCueKind.gateCorrect : RunnerCueKind.gateWrong);
      _nextMath();
    } else {
      final hits = countStoryMatches(draft, story.keywordsFor(lang));
      if (stage == StoryRoadStage.recallAgain) {
        delayed = hits;
        return finish(true);
      }
      immediate = hits;
      emitCue(hits > 0 ? RunnerCueKind.gateCorrect : RunnerCueKind.gateWrong);
      _nextStage();
    }
    return null;
  }
}

class PhonemicFluencyRoad extends OpenResponseRunner {
  PhonemicFluencyRoad(this.script, this.letter) : super(792) {
    restart();
  }

  static Future<PhonemicFluencyRoad> load(int seed, String locale) async {
    final data = PhonemicData.fromJson(
      await loadJsonAsset('assets/vocab/phonemic-fluency.json') as Map,
    );
    final lang = phonemicDefaultWordLang(locale, data.wordLangs);
    final pool = data.poolFor(lang);
    final letter = pool[(Random(seed).nextDouble() * pool.length).floor()];
    return PhonemicFluencyRoad(data.scripts[phonemicScriptFor(lang)]!, letter);
  }

  final PhonemicScript script;
  final String letter;
  final List<PhonemicSaid> _said = [];
  PhonemicSaid? get last => _said.isEmpty ? null : _said.last;
  int get duration => phonemicDurations.first;
  int get secondsLeft => max(0, (duration - elapsed).ceil());
  PhonemicSummary get summary => phonemicSummary(_said, 0, duration);

  @override
  bool get acceptingDraft => true;
  @override
  bool get multiline => false;
  @override
  String get editorHintKey => 'runnerFluencyDraft';
  @override
  int get score => summary.validWords.length;
  // The source scores fluency without a maximum or pass threshold.
  @override
  int get possible => 0;
  @override
  int get goal => 0;
  @override
  double get progress => (elapsed / duration).clamp(0, 1);

  @override
  void resetBoard() {
    resetClock();
    _said.clear();
    draft = '';
  }

  @override
  RunnerQuestion nextStation() => RunnerQuestion('', [
    OpenResponseRunner.empty,
    draft.trim().isEmpty ? OpenResponseRunner.empty : '→',
    OpenResponseRunner.empty,
  ], -1);

  @override
  bool tick(double seconds) {
    if (elapsed + 1e-8 < duration) return true;
    aimedGate = null;
    timeoutStation(finish(true));
    return false;
  }

  @override
  RoadStatus? submitGate(int lane) {
    final word = draft.trim().toLowerCase();
    draft = '';
    final verdict = phonemicJudge(word, letter, script, _said);
    _said.add(
      PhonemicSaid(
        word,
        (elapsed * 1000).round(),
        verdict.valid,
        verdict.reason,
      ),
    );
    emitCue(
      verdict.valid ? RunnerCueKind.gateCorrect : RunnerCueKind.gateWrong,
    );
    return null;
  }
}
