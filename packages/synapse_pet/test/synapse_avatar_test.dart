import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse_pet/synapse_pet.dart';

Widget host(SynapseController controller,
        {bool active = true,
        bool reduced = false,
        bool tickers = true,
        VoidCallback? onTap}) =>
    MaterialApp(
      home: MediaQuery(
          data: MediaQueryData(disableAnimations: reduced),
          child: TickerMode(
              enabled: tickers,
              child: Scaffold(
                  body: SynapseAvatar(
                controller: controller,
                active: active,
                assetsPackage: null,
                onTap: onTap,
              )))),
    );

String face(WidgetTester t) =>
    (t.widget<Image>(find.byType(Image)).image as AssetImage).assetName;

void main() {
  testWidgets('rest between finite blink bursts does not schedule frames',
      (t) async {
    final c = SynapseController(advisor: Advisor(locale: 'ru'));
    await t.pumpWidget(host(c));
    await t.pumpAndSettle();
    expect(t.binding.hasScheduledFrame, false);
    expect(face(t), endsWith('/head.png'));
    await t.pump(const Duration(seconds: 2));
    expect(t.binding.hasScheduledFrame, false);
    await t.pumpWidget(const SizedBox());
    c.dispose();
  });

  testWidgets('real canonical head blinks and returns to open face at44px',
      (t) async {
    final c = SynapseController(advisor: Advisor(locale: 'ru'));
    await t.pumpWidget(host(c));
    expect(t.getSize(find.byType(SynapseAvatar)), const Size(44, 44));
    expect(face(t), endsWith('/head.png'));
    await t.pump(const Duration(seconds: 5));
    await t.pump(const Duration(milliseconds: 360));
    expect(face(t), endsWith('/head-sleep.png'));
    await t.pump(const Duration(milliseconds: 260));
    expect(face(t), endsWith('/head.png'));
    await t.pumpWidget(const SizedBox());
    c.dispose();
    expect(t.takeException(), isNull);
  });

  testWidgets('tap uses shared greeting and leaves result memory unchanged',
      (t) async {
    final c = SynapseController(advisor: Advisor(locale: 'en'));
    final memory = c.memory.toJson();
    var taps = 0;
    await t.pumpWidget(host(c, onTap: () => taps++));
    await t.tap(find.byType(SynapseAvatar));
    await t.pump();
    expect(taps, 1);
    expect(c.pose, SynapsePose.wave);
    expect(face(t), endsWith('/head-happy.png'));
    expect(c.current, isNull);
    expect(c.memory.toJson(), memory);
    await t.pump(SynapseController.greetFor + const Duration(milliseconds: 100));
    expect(c.pose, SynapsePose.idle);
    await t.pumpWidget(const SizedBox());
    c.dispose();
  });

  testWidgets('live reduced motion and TickerMode stop actual frame scheduling',
      (t) async {
    final c = SynapseController(advisor: Advisor(locale: 'ru'));
    await t.pumpWidget(host(c));
    await t.pump(const Duration(seconds: 5));
    await t.pump(const Duration(milliseconds: 360));
    expect(face(t), endsWith('/head-sleep.png'));
    await t.pumpWidget(host(c, reduced: true));
    await t.pumpAndSettle();
    expect(face(t), endsWith('/head.png'));
    expect(t.binding.hasScheduledFrame, false);
    await t.pumpWidget(host(c, tickers: false));
    await t.pumpAndSettle();
    expect(t.binding.hasScheduledFrame, false);
    await t.pumpWidget(const SizedBox());
    c.dispose();
  });

  testWidgets('hidden, disabled and background avatars have no image or ticker',
      (t) async {
    final c = SynapseController(advisor: Advisor(locale: 'ru'));
    await t.pumpWidget(host(c));
    await t.pumpWidget(host(c, active: false));
    await t.pumpAndSettle();
    expect(find.byType(Image), findsNothing);
    expect(t.binding.hasScheduledFrame, false);
    await t.pumpWidget(host(c));
    c.enabled = false;
    await t.pumpAndSettle();
    expect(find.byType(Image), findsNothing);
    c.enabled = true;
    await t.pump();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pumpAndSettle();
    expect(find.byType(Image), findsNothing);
    expect(t.binding.hasScheduledFrame, false);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(find.byType(Image), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    c.dispose();
  });

  testWidgets(
      'controller replacement detaches old listener and disposal cancels motion',
      (t) async {
    final a = SynapseController(advisor: Advisor(locale: 'ru'));
    final b = SynapseController(advisor: Advisor(locale: 'en'));
    await t.pumpWidget(host(a));
    await t.pumpWidget(host(b));
    a.sleep();
    await t.pump();
    expect(face(t), endsWith('/head.png'));
    b.sleep();
    await t.pump();
    expect(face(t), endsWith('/head-sleep.png'));
    await t.pumpWidget(const SizedBox());
    a.dispose();
    b.dispose();
    await t.pump(const Duration(seconds: 6));
    expect(t.binding.hasScheduledFrame, false);
    expect(t.takeException(), isNull);
  });
}
