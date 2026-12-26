import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/runner/runner_hubs.dart';
import 'package:psygames_flutter/games/runner/catalogue.dart';
import 'package:psygames_flutter/games/phonemic_fluency/screen.dart';
import 'package:psygames_flutter/games/runner/open_response_runner.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/games/runner/pilot_screen.dart';
import 'package:psygames_flutter/games/story_recall/model.dart';
import 'package:psygames_flutter/games/story_recall/screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'runner_counting_new_test.dart' show tickCounting;
import 'runner_reading_test.dart' show cross;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Words adds the separate runner entrances only with the pilot flag',
    () async {
      SharedPreferences.setMockInitialValues({'language': 'ru'});
      final state = await SharedState.open();
      expect(
        HybridApp.native['/games/story-recall']!(state),
        isA<StoryRecallScreen>(),
      );
      expect(
        HybridApp.native['/games/phonemic-fluency']!(state),
        isA<PhonemicFluencyScreen>(),
      );
      for (final path in ['story-recall', 'phonemic-fluency']) {
        final route = '/games/$path-runner';
        expect(
          runnersOf(RunnerHub.words).any((card) => card.route == route),
          runnerPilotEnabled,
        );
        expect(HybridApp.native.containsKey(route), runnerPilotEnabled);
      }
    },
  );

  test(
    'Story runs the real two recalls, using source story, timer and stems',
    () async {
      final run = await StoryRecallRoad.load(334, 'ru')
        ..resume();
      expect(run.story.textFor('ru'), isNotEmpty);
      expect(run.secondsLeft, readSecondsFor(run.story.readSeconds, 1));
      expect(run.canEdit, isFalse);
      final targets = storyKeys(run.story.keywordsFor('ru'));
      expect(targets.length, greaterThan(2));
      run.pause();
      final clock = run.elapsed;
      tickCounting(run, 120);
      expect(run.elapsed, clock);
      run.resume();
      tickCounting(run, run.story.readSeconds.toDouble());
      expect(run.stage, StoryRoadStage.distract);
      expect(run.secondsLeft, 30);
      cross(run, run.choices.indexOf(run.math.answer));
      expect(run.mathHits, 1);
      final misses = run.choices.indexWhere((n) => n != run.math.answer);
      cross(run, misses);
      expect(run.mathHits, 1);
      cross(run, 3);
      expect(run.stage, StoryRoadStage.recall);
      final first = '${targets.first} ${targets.first}';
      run.editDraft(first);
      expect(run.score, 0);
      cross(run, 1);
      expect(run.immediate, countStoryMatches(first, targets));
      expect(run.stage, StoryRoadStage.distractAgain);
      expect(run.draft, isEmpty);
      final crossings = run.road.nextRow;
      tickCounting(run, 91);
      expect(run.road.nextRow, crossings);
      expect(run.stage, StoryRoadStage.recallAgain);
      run.editDraft(targets.join(' '));
      cross(run, 1);
      expect(run.delayed, targets.length);
      expect(run.phase, RunnerPhase.passed);
      expect(run.score, run.immediate + run.delayed);
      run.restart();
      expect(run.stage, StoryRoadStage.read);
      expect(run.score, 0);
    },
  );

  test(
    'Fluency: open production, native rejects and exact 60-second finish',
    () async {
      final run = await PhonemicFluencyRoad.load(281, 'en')
        ..resume();
      final initial = run.letter.toLowerCase();
      expect(run.canAim(1), isFalse);
      run.editDraft('  ${initial}able  ');
      expect(run.canAim(1), isTrue);
      expect(run.score, 0);
      cross(run, 1);
      expect(run.last!.valid, isTrue);
      expect(run.draft, isEmpty);
      run.editDraft('${initial}able');
      cross(run, 1);
      expect(run.last!.reason, 'repetition');
      run.editDraft(initial == 'q' ? 'writer' : 'quiet');
      cross(run, 1);
      expect(run.last!.reason, 'wrong_letter');
      tickCounting(run, 32);
      run.editDraft('${initial}eron');
      cross(run, 1);
      expect(run.summary.firstHalf, 1);
      expect(run.summary.secondHalf, 1);
      expect(run.score, 2);
      final count = run.road.nextRow;
      tickCounting(run, 59.9 - run.elapsed);
      run.editDraft('${initial}inder');
      run.choose(1);
      tickCounting(run, .2);
      expect(run.road.nextRow, count);
      expect(run.phase, RunnerPhase.passed);
      expect(run.summary.validWords, hasLength(2));
      expect(run.summary.repetitions, 1);
    },
  );

  test(
    'Completion does not impose a word quota or reveal story keywords',
    () async {
      final fluency = await PhonemicFluencyRoad.load(281, 'ru')
        ..resume();
      tickCounting(fluency, 61);
      expect(fluency.phase, RunnerPhase.passed);
      expect(fluency.score, 0);
      final story = await StoryRecallRoad.load(334, 'en')
        ..resume();
      cross(story, 1);
      cross(story, 3);
      expect(story.question!.choices, [
        OpenResponseRunner.empty,
        '»',
        OpenResponseRunner.empty,
      ]);
      cross(story, 1);
      cross(story, 3);
      cross(story, 1);
      expect(story.score, 0);
      expect(story.phase, RunnerPhase.passed);
    },
  );
}
