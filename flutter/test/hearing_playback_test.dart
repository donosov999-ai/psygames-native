import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/hearing_common/playback.dart';

void main() {
  test('a late success cannot enable the next prompt', () async {
    final playback = HearingPlayback();
    final late = Completer<bool>();
    final first = playback.play(() => late.future, () {});
    playback.reset();
    await playback.play(() async => false, () {});
    late.complete(true);
    await first;

    expect(playback.ready, isFalse);
    expect(playback.failed, isTrue);
    await playback.play(() async => true, () {});
    expect(playback.ready, isTrue);
    expect(playback.failed, isFalse);
  });
}
