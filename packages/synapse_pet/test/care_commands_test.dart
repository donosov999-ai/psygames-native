import 'package:flutter_test/flutter_test.dart';
import 'package:synapse_pet/synapse_pet.dart';

void main() {
  for (final pose in [SynapsePose.play, SynapsePose.wash]) {
    void start(SynapseController c) =>
        pose == SynapsePose.play ? c.play() : c.wash();
    final duration = pose == SynapsePose.play
        ? SynapseController.playFor
        : SynapseController.washFor;
    testWidgets('$pose completes its full cycle without facts or speech',
        (t) async {
      final c = SynapseController(advisor: Advisor(locale: 'en'));
      c.sleep();
      start(c);
      expect(c.asleep, isFalse);
      expect(c.pose, pose);
      expect(c.current, isNull);
      final memory = c.memory.toJson().toString();
      await t.pump(duration - const Duration(milliseconds: 1));
      expect(c.pose, pose);
      await t.pump(const Duration(milliseconds: 1));
      expect(c.pose, SynapsePose.idle);
      expect(c.memory.toJson().toString(), memory);
      c.dispose();
    });
    for (final stop in ['idle', 'sleep', 'disable', 'dispose']) {
      testWidgets('$pose $stop invalidates its pending timer', (t) async {
        final c = SynapseController(advisor: Advisor(locale: 'en'));
        start(c);
        switch (stop) {
          case 'idle':
            c.idle();
          case 'sleep':
            c.sleep();
          case 'disable':
            c.enabled = false;
          case 'dispose':
            c.dispose();
        }
        final after = c.pose;
        await t.pump(duration + const Duration(seconds: 1));
        expect(c.pose, after);
        if (stop != 'dispose') c.dispose();
      });
    }
    testWidgets('$pose cannot start while disabled or after disposal',
        (t) async {
      final c =
          SynapseController(advisor: Advisor(locale: 'en'), enabled: false);
      start(c);
      expect(c.pose, SynapsePose.idle);
      c.dispose();
      start(c);
      await t.pump(duration);
      expect(c.pose, SynapsePose.idle);
    });
  }
  testWidgets('old play timer cannot end a newer wash', (t) async {
    final c = SynapseController(advisor: Advisor(locale: 'en'));
    c.play();
    await t.pump(const Duration(seconds: 4));
    c.wash();
    await t.pump(const Duration(seconds: 1));
    expect(c.pose, SynapsePose.wash);
    await t.pump(const Duration(seconds: 5));
    expect(c.pose, SynapsePose.idle);
    c.dispose();
  });
}
