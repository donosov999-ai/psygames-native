import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';
import 'package:synapse_pet/synapse_pet.dart';

void main() {
  testWidgets('side-view grooming loads the explicit front fallback',
      (t) async {
    await t.runAsync(() => SynapseAssets.provider(
            'assets/synapse/synapse-wash.json',
            package: 'synapse_pet')
        .load());
    final c = SynapseController(advisor: Advisor(locale: 'en'));
    c.wash();
    await t.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: SynapsePet(controller: c, view: SynapseView.side),
      ),
    ));
    Lottie? player;
    for (var i = 0; i < 20; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump();
      final widgets = t.widgetList<Lottie>(find.byType(Lottie));
      if (widgets.isNotEmpty && widgets.first.composition != null) {
        player = widgets.first;
        break;
      }
    }
    expect(player?.composition, isNotNull,
        reason: 'Missing side asset must not silently hide the pet');
    expect(player!.composition!.duration.inMilliseconds,
        closeTo(SynapseController.washFor.inMilliseconds, 2));
    expect(c.pose, SynapsePose.wash);
    expect((player.controller! as AnimationController).isAnimating, isFalse);
    await t.pump(SynapseController.washFor);
    expect(c.pose, SynapsePose.idle);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
    c.dispose();
  });
}
