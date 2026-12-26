import 'dart:async';

import '../../shell/listening_prompt.dart';
import '../../shell/voice.dart';
import 'phoneme_runner.dart';
import 'pilot_run.dart';

/// Binds the existing listening controller to a station, not to a timer.
/// Failed, interrupted, or obsolete audio cannot advance this road.
class PhonemeRunnerAudio {
  PhonemeRunnerAudio(this.run, {required this.visible, required this.changed}) {
    controller = ListeningPromptController(
      isVisible: () => visible() && run.phase == RunnerPhase.running,
      onChange: () {
        final station = _presented;
        if (station != null && controller.canAnswer && !controller.failed) {
          run.confirmHeard(station);
        } else {
          run.lockPrompt();
        }
        changed();
      },
    );
  }

  final PhonemeRunner run;
  final bool Function() visible;
  final void Function() changed;
  late final ListeningPromptController controller;
  int? _presented;
  Future<void> _cancelled = Future.value();

  bool get soundOn => run.voice?.soundOn() ?? false;

  void sync() {
    final station = run.station, asset = run.currentClip;
    if (station == null ||
        asset == null ||
        station == _presented ||
        run.phase != RunnerPhase.running) {
      return;
    }
    _presented = station;
    controller.present(
      ListeningPrompt(
        playbackLimit: const Duration(seconds: 12),
        play: (current) async {
          await _cancelled;
          final backend = run.voice?.backend;
          if (!current() || !soundOn || backend is! AssetVoiceBackend) {
            return false;
          }
          final played = await (backend as AssetVoiceBackend).playAsset(
            asset,
            run.rate,
          );
          return played && current() && soundOn;
        },
        cancelPlayback: _cancel,
      ),
    );
  }

  void replay() {
    controller.replay();
  }

  Future<void> _cancel() async {
    try {
      await run.voice?.cancel().timeout(const Duration(milliseconds: 600));
    } catch (_) {
      /* cancellation cannot prevent a subsequent explicit retry */
    }
  }

  void stop() {
    _presented = null;
    run.lockPrompt();
    _cancelled = _cancel();
    controller.clear();
  }

  void dispose() {
    controller.dispose();
    unawaited(_cancel());
  }
}
