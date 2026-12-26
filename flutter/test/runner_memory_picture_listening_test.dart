import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/listening_span/model.dart';
import 'package:psygames_flutter/games/picture_pairs/model.dart';
import 'package:psygames_flutter/games/runner/hearing_road.dart';
import 'package:psygames_flutter/games/runner/hearing_road_audio.dart';
import 'package:psygames_flutter/games/runner/picture_pairs_road.dart';
import 'package:psygames_flutter/games/runner/pilot_run.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/voice.dart';

import 'runner_counting_new_test.dart' show tickCounting;
import 'runner_counting_puzzles_test.dart' show crossCounting;
import 'runner_hearing_road_test.dart' show RecordingVoice;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final misses in [0, 1, 2]) {
    test(
      'two source listening rounds: exact order, no text before complete speech ($misses misses)',
      () async {
        const seed = 256;
        final run = await ListeningSpanRoad.load(
          seed,
          'ru',
          target: 'es',
          recordingsFor: (_) async => {},
        );
        expect(run.lang, 'es');
        expect(run.wordGap.inMilliseconds, 700);
        expect(run.possible, 2);
        expect(run.goal, 1);
        run.resume();
        final random = Random(seed);
        var seen = <String>[];
        expect(run.hasPrompt, isFalse);
        tickCounting(run, .97);
        expect(run.hasPrompt, isFalse);
        tickCounting(run, .06);
        expect(run.hasPrompt, isTrue);
        for (var round = 1; round <= 2; round++) {
          final source = lspanDealRound(
            run.pool,
            seen,
            3,
            0,
            random.nextDouble,
          );
          seen = source.seen;
          expect(run.round, round);
          expect(run.lines.map((line) => line.text), source.spoken);
          expect(run.question!.choices.toSet(), {'—'});
          final roadRow = run.road.nextRow;
          run.choose(0);
          tickCounting(run, 1.4);
          expect(
            run.road.nextRow,
            roadRow,
            reason: 'a pending spoken row cannot take an answer',
          );
          run.noteSpoken(run.promptId, 2);
          run.confirmSound(run.promptId);
          expect(run.inputUnlocked, isFalse);
          run.noteSpoken(run.promptId, 3);
          run.confirmSound(run.promptId - 1);
          expect(
            run.inputUnlocked,
            isFalse,
            reason: 'late completion from previous audio is ignored',
          );
          run.confirmSound(run.promptId);
          expect(run.inputUnlocked, isTrue);
          expect(run.question!.choices, source.grid);
          if (round <= misses) {
            final wrongOrder = source.grid.indexOf(source.spoken.last);
            crossCounting(run, wrongOrder);
            expect(run.lastRoundCorrect, isFalse);
            expect(run.pickedCount, 0);
          } else {
            for (final token in source.spoken) {
              final lane = source.grid.indexOf(token);
              crossCounting(run, lane);
              expect(
                run.question!.choices[lane],
                '—',
                reason: 'a picked word cannot count twice',
              );
            }
            expect(run.lastRoundCorrect, isTrue);
          }
          expect(run.inputUnlocked, isFalse);
          tickCounting(run, 1.03);
        }
        expect(run.wonRounds, 2 - misses);
        expect(run.errors, misses);
        expect(run.sourceScore, 750 - misses * 50);
        expect(
          run.phase,
          misses == 2 ? RunnerPhase.missed : RunnerPhase.passed,
        );
      },
    );
  }

  testWidgets(
    'a dropped word stays locked; retry speaks the complete sequence at native intervals',
    (tester) async {
      final run = ListeningSpanRoad(
        seed: 1,
        lang: 'en',
        pool: ['green', 'dog', 'house', 'ball', 'moon', 'car', 'door', 'blue'],
        localRecordings: const {},
      )..resume();
      final backend = RecordingVoice();
      final audio = HearingRoadAudio(
        run,
        VoiceLayer(
          backend: backend,
          soundOn: () => true,
          live: {
            'en': {for (final line in run.lines) line.text: 'never-used.opus'},
          },
        ),
        visible: () => true,
        changed: () {},
      );
      tickCounting(run, 1.01);
      audio.sync();
      await tester.pump();
      expect(backend.local, hasLength(1));
      backend.local.last.complete(true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 699));
      expect(backend.local, hasLength(1));
      expect(run.question!.choices.toSet(), {'—'});
      await tester.pump(const Duration(milliseconds: 1));
      expect(backend.local, hasLength(2));
      backend.local.last.complete(false);
      await tester.pump();
      expect(audio.controller.failed, isTrue);
      expect(run.inputUnlocked, isFalse);
      audio.replay();
      await tester.pump();
      for (var i = 0; i < 3; i++) {
        expect(backend.local, hasLength(3 + i));
        backend.local.last.complete(true);
        await tester.pump();
        expect(run.inputUnlocked, isFalse);
        await tester.pump(run.wordGap);
      }
      expect(run.inputUnlocked, isTrue);
      expect(run.spokenCount, 3);
      expect(backend.networkStarts, 0);
      expect(
        audio.canReplay,
        isFalse,
        reason: 'no hints after a successful presentation',
      );
      audio.dispose();
      await tester.pump();
    },
  );

  test(
    'pairs use the original 2-pair deal and waits for match/miss settlement',
    () async {
      final run = await PicturePairsRoad.load(79);
      final source = PairsGame.common(1, Random(99));
      run.resume();
      expect(run.boardKey, source.boardKey);
      expect((run.possible, run.cardCount, run.previewMs), (2, 4, 2800));
      final known = [
        for (var i = 0; i < run.cardCount; i++) run.visibleSymbol(i),
      ];
      expect(known, source.cards.map((card) => card.symbol));
      final first = known.first;
      final wrong = known.indexWhere((symbol) => symbol != first);
      run.choose(0);
      tickCounting(run, 2.5);
      run.pause();
      tickCounting(run, 12);
      expect(run.visibleSymbol(0), first);
      expect(run.road.nextRow, 0);
      run.resume();
      tickCounting(run, .31);
      expect(run.previewing, isFalse);
      expect(run.visibleSymbol(0), isNull);
      crossCounting(run, 0);
      expect(run.visibleSymbol(0), first);
      expect(run.gates[0], '—');
      crossCounting(run, wrong);
      expect(run.errors, 1);
      expect(run.feedback, TapResult.groupMissed);
      run.advance(.79);
      expect(run.visibleSymbol(0), first);
      run.advance(.011);
      expect(run.visibleSymbol(0), isNull);
      expect(run.visibleSymbol(wrong), isNull);
      for (final image in known.toSet()) {
        final before = run.score;
        for (final (i, symbol) in known.indexed) {
          if (symbol == image) crossCounting(run, i);
        }
        expect(run.feedback, TapResult.groupMatched);
        run.advance(.39);
        expect(run.score, before);
        run.advance(.012);
        expect(run.score, before + 1);
      }
      expect(run.moves, 3);
      expect(run.errors, 1);
      expect(run.sourceScore, greaterThan(50));
      expect(run.phase, RunnerPhase.passed);
    },
  );

  test(
    'both branches include their RU and EN instructions and results',
    () async {
      for (final lang in ['ru', 'en']) {
        await L.load(lang);
        for (final key in [
          'runnerListeningSpan',
          'runnerListeningSpanDesc',
          'runnerListeningSpanResult',
          'runnerListeningSpanRecall',
          'runnerPicturePairs',
          'runnerPicturePairsDesc',
          'runnerPairsWatch',
          'runnerPairsResult',
        ]) {
          expect(L.t(key), isNot(key));
        }
      }
    },
  );
}
