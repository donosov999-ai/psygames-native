import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/flanker/model.dart';
import 'package:psygames_flutter/games/runner/digit_span_runner.dart';
import 'package:psygames_flutter/games/runner/flanker_runner.dart';
import 'package:psygames_flutter/games/runner/phoneme_runner.dart';
import 'package:psygames_flutter/games/runner/pilot_screen.dart';
import 'package:psygames_flutter/games/runner/word_pairs_runner.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/voice.dart';
import 'package:psygames_flutter/shell/voice_system.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'runner_new_native_test.dart' show openPilot;
import 'runner_pilot_native_test.dart' show key, until;

const _timeout = Timeout(Duration(minutes: 3));
Finder _lane(int i) => key('runner-pilot-lane-$i').hitTestable();

Finder _textAt(String id, String text) => find.byWidgetPredicate(
  (w) => w is Text && w.key == ValueKey(id) && w.data == text,
  description: '$id = $text',
);

String? _read(WidgetTester tester, String id) =>
    tester.widgetList<Text>(key(id)).firstOrNull?.data;

class _PackagedVoiceWitness implements VoiceBackend, AssetVoiceBackend {
  final _native = SystemVoiceBackend();
  final played = <String>[];
  var networkAttempts = 0;

  @override
  Future<bool> playAsset(String path, double rate) async {
    final ok = await _native.playAsset(path, rate);
    if (ok) played.add(path);
    return ok;
  }

  @override
  Future<void> cancel() => _native.cancel();

  @override
  Future<bool> hasSystemVoice(String bcp47) async => false;

  @override
  Future<bool> playUrl(String url, double rate) async {
    networkAttempts++;
    return false;
  }

  @override
  Future<bool> speakSystem(String text, String bcp47, double rate) async =>
      false;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('digit span hides the prompt and scores only complete rows', (
    tester,
  ) async {
    final model = DigitSpanRunner(174)..resume();
    await openPilot(tester, 'digit', waitForSteering: false);
    final preview = key('runner-digit-stimulus');
    await until(tester, preview);
    expect(_lane(0), findsNothing);
    await tester.tap(find.byTooltip(L.t('runnerPilotPause')));
    await until(tester, key('runner-pilot-start'));
    expect(preview, findsNothing);
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(key('runner-pilot-start'));
    for (var row = 0; row < 3; row++) {
      final digits = model.visibleDigits;
      try {
        await until(
          tester,
          _textAt('runner-digit-stimulus', digits.join('  ')),
        );
      } catch (_) {
        fail(
          'Digit row $row expected $digits, '
          'visible=${_read(tester, 'runner-digit-stimulus')} '
          'progress=${_read(tester, 'runner-digit-progress')} '
          'score=${_read(tester, 'runner-pilot-score')}',
        );
      }
      expect(_lane(0), findsNothing);
      for (var i = 0; i < 100 && !model.inputUnlocked; i++) {
        model.advance(.1);
      }
      for (final (entry, digit) in digits.indexed) {
        final correct = model.visibleChoices.indexOf(digit);
        expect(correct, isNonNegative);
        final lane = row > 0 && entry == 0 ? (correct + 1) % 3 : correct;
        await until(tester, _lane(lane));
        expect(preview, findsNothing);
        expect(
          find.descendant(
            of: _lane(lane),
            matching: find.text(
              '${model.question!.choices[lane]} · ${model.visibleChoices[lane]}',
            ),
          ),
          findsOneWidget,
          reason: 'digit row $row entry $entry',
        );
        await tester.tap(_lane(lane));
        final before = model.road.nextRow;
        model.choose(lane);
        for (var i = 0; i < 50 && model.road.nextRow == before; i++) {
          model.advance(.1);
        }
        if (entry + 1 < digits.length) {
          await until(
            tester,
            _textAt('runner-digit-progress', '${entry + 1} / ${digits.length}'),
          );
          expect(key('runner-pilot-last-answer'), findsNothing);
          expect(
            _textAt('runner-pilot-score', row == 0 ? '0/12' : '4/12'),
            findsOneWidget,
          );
        }
      }
    }
    await until(tester, find.text(L.t('runnerPilotPassed')));
    expect(_textAt('runner-pilot-score', '4/12'), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, timeout: _timeout);

  testWidgets('phonemes wait for successful offline playback on native iOS', (
    tester,
  ) async {
    await L.load('ru');
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final shared = SharedState(prefs);
    addTearDown(shared.dispose);
    final backend = _PackagedVoiceWitness();
    var enabled = false;
    final bank = await RunnerPhonemeBank.load(174);
    await tester.pumpWidget(
      MaterialApp(
        home: PhonemeRunnerEntry(
          state: shared,
          seed: 174,
          voice: VoiceLayer(backend: backend, soundOn: () => enabled),
        ),
      ),
    );
    await until(tester, key('nr-road-3d'));
    await until(tester, key('runner-pilot-start').hitTestable());
    await tester.tap(key('runner-pilot-start'));
    await until(tester, key('runner-phoneme-error'));
    expect(_lane(0), findsNothing);
    expect(backend.played, isEmpty);
    enabled = true;
    await tester.tap(key('runner-phoneme-replay'));
    for (final (i, trial) in bank.trials.indexed) {
      final lane = (i == 0 ? 1 - trial.correctIdx : trial.correctIdx) * 2;
      await until(tester, _lane(lane));
      expect(backend.played, hasLength(i + 1));
      expect(backend.played.last, bank.assets[trial.spoken]);
      expect(
        tester.widget<OutlinedButton>(key('runner-pilot-lane-1')).onPressed,
        isNull,
      );
      await tester.tap(_lane(lane));
      if (i == 0) {
        await until(
          tester,
          _textAt(
            'runner-pilot-last-answer',
            '× ${lane == 0 ? trial.words.$1 : trial.words.$2}',
          ),
        );
      } else {
        await until(tester, _textAt('runner-pilot-score', '$i/8'));
      }
    }
    await until(tester, find.text(L.t('runnerPilotPassed')));
    expect(backend.networkAttempts, 0);
    expect(tester.takeException(), isNull);
  }, timeout: _timeout);

  testWidgets('flanker waits for fixation and passes 16 of 20 genuine trials', (
    tester,
  ) async {
    final model = FlankerRunner(174);
    await openPilot(tester, 'flanker', waitForSteering: false);
    for (final (i, prompt) in model.prompts.indexed) {
      await until(tester, key('runner-flanker-fixation'));
      expect(_lane(0), findsNothing);
      await until(tester, key('flanker-stimulus'));
      final correct = flankerCorrect(prompt.trial) == FlankerDirection.left
          ? 0
          : 2;
      await tester.tap(_lane(i < 4 ? 2 - correct : correct));
      await tester.pump();
    }
    await until(tester, find.text(L.t('runnerPilotPassed')));
    expect(_textAt('runner-pilot-score', '16/20'), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, timeout: _timeout);

  testWidgets(
    'word pairs keeps four pairs secret and waits for a lane choice',
    (tester) async {
      final content = await WordPairsRunner.loadContent();
      await openPilot(tester, 'word-pairs', waitForSteering: false);
      final model = WordPairsRunner(content, L.locale, 174)..resume();
      final partners = {for (final p in model.studyPairs) p.left: p.right};
      await until(tester, key('runner-word-pairs-study-0'));
      expect(_lane(0), findsNothing);
      model.advance(28);
      final first = model.question!.prompt;
      await until(tester, _textAt('runner-word-pairs-cue', first), seconds: 55);
      expect(key('runner-word-pairs-study-0'), findsNothing);
      final waiting = Stopwatch()..start();
      while (waiting.elapsed < const Duration(seconds: 3)) {
        await tester.pump(const Duration(milliseconds: 75));
      }
      expect(_textAt('runner-word-pairs-cue', first), findsOneWidget);
      expect(_textAt('runner-pilot-score', '0/4'), findsOneWidget);
      expect(
        _textAt('runner-word-pairs-errors', '${L.t('errors')}: 0 / 1'),
        findsOneWidget,
      );

      Future<void> cross(int lane) async {
        await tester.tap(_lane(lane));
        final row = model.road.nextRow;
        model.choose(lane);
        for (var ticks = 0; ticks < 45 && model.road.nextRow == row; ticks++) {
          model.advance(.1);
        }
        expect(model.road.nextRow, row + 1);
      }

      await cross(model.visibleOptions.indexWhere((w) => w != partners[first]));
      await until(
        tester,
        _textAt('runner-word-pairs-errors', '${L.t('errors')}: 1 / 1'),
      );
      expect(_textAt('runner-word-pairs-cue', first), findsOneWidget);
      while (model.question != null) {
        final prompt = model.question!.prompt;
        await until(tester, _textAt('runner-word-pairs-cue', prompt));
        final word = partners[prompt];
        if (!model.visibleOptions.contains(word)) {
          await tester.tap(key('runner-word-pairs-rotate'));
          await tester.pump();
          model.rotateChoices();
        }
        final lane = model.visibleOptions.indexOf(word);
        expect(lane, isNonNegative);
        expect(
          find.descendant(of: _lane(lane), matching: find.text(word!)),
          findsOneWidget,
        );
        await cross(lane);
      }
      await until(tester, find.text(L.t('runnerPilotPassed')));
      expect(_textAt('runner-pilot-score', '3/4'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    timeout: _timeout,
  );
}
