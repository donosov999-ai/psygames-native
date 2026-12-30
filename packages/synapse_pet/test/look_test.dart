import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';
import 'package:synapse_pet/synapse_pet.dart';

Future<void> settle(WidgetTester t, bool Function() ok) async {
  for (var i = 0; i < 600 && !ok(); i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pump();
  }
  expect(ok(), isTrue);
}

void main() {
  test('вещь держится на голове в каждой позе, а незнакомая не мешает', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final pose in const ['idle', 'side-walk', 'sleep-back', 'get-up']) {
      for (final wear in SynapseWear.all) {
        final c = await SynapseAssets.provider('assets/synapse/synapse-$pose.json', look: SynapseLook(wear: wear)).load();
        expect(c.images.values.single.loadedImage, isNotNull, reason: '$pose $wear');
        final layer = c.layers.singleWhere((l) => l.name == 'wear');
        expect(layer.parentId, 100);
      }
    }
    final shades = await SynapseAssets.provider('assets/synapse/synapse-dance.json', look: const SynapseLook(wear: 'glasses')).load();
    expect(shades.images, isEmpty, reason: 'в танце свои очки');
    final odd = await SynapseAssets.provider('assets/synapse/synapse-idle.json', look: const SynapseLook(wear: 'tail')).load();
    expect(odd.images, isEmpty);
    expect(const SynapseLook(wear: 'bow').copyWith(weight: 1).wear, 'bow');
    expect(const SynapseLook(wear: 'bow').copyWith(bare: true).wear, isNull);
  });
  testWidgets('движение без контроллера: играет, замирает и держит размер', (t) async {
    Future<void> show(String motion, {bool still = false}) => t.pumpWidget(MaterialApp(
        home: Center(child: SynapseMotion(motion: motion, size: 90, still: still, look: const SynapseLook(wear: 'bow', dirt: .5)))));
    await show('idle', still: true);
    await settle(t, () => find.byType(Lottie).evaluate().isNotEmpty);
    expect(t.getSize(find.byType(SynapseMotion)), const Size(90, 90));
    expect(t.widget<Lottie>(find.byType(Lottie)).controller!.value, 0);
    await t.pump(const Duration(seconds: 1));
    expect(t.widget<Lottie>(find.byType(Lottie)).controller!.value, 0);
    await show('dance');
    await settle(t, () => (t.widget<Lottie>(find.byType(Lottie)).controller! as AnimationController).isAnimating);
    for (final e in SynapseMotion.cycles.entries) {
      final c = (await t.runAsync(() => SynapseAssets.provider('assets/synapse/synapse-${e.key}.json').load()))!;
      expect((c.duration - e.value).inMilliseconds.abs(), lessThan(60), reason: e.key);
    }
  });
  testWidgets('уход можно подключить позже', (t) async {
    final now = DateTime(2026, 12, 30, 12);
    final c = SynapseController(advisor: Advisor(locale: 'en'), clock: () => now);
    addTearDown(c.dispose);
    expect(c.look.isNeutral, isTrue);
    c.care = SynapseCare.fresh(now.subtract(const Duration(days: 21)));
    expect(c.look.dirt, 1);
    expect(c.look.weight, -1);
  });

  testWidgets('мордочка держит свой размер в колонке и до загрузки', (t) async {
    await t.pumpWidget(const MaterialApp(home: SingleChildScrollView(child: Column(children: [SynapseFace(coat: Color(0xff3fae5a), size: 120)]))));
    expect(t.getSize(find.byType(SynapseFace)), const Size(120, 120));
    await settle(t, () => find.byType(Lottie).evaluate().isNotEmpty);
    expect(t.getSize(find.byType(SynapseFace)), const Size(120, 120));
    expect(t.takeException(), isNull);
  });

  testWidgets('окрас: любой цвет, кот и мордочка в шапке перекрашены, вес при этом не меняется', (t) async {
    final c = SynapseController(advisor: Advisor(locale: 'ru'));
    await t.pumpWidget(MaterialApp(home: Column(children: [SynapsePet(controller: c), SynapseAvatar(controller: c)])));
    await settle(t, () => find.byType(Lottie).evaluate().length == 1);
    final before = t.widget<Lottie>(find.byType(Lottie)).composition;
    c.look = c.look.copyWith(coat: SynapseCoats.black);
    await t.pump();
    await settle(t, () => find.byType(Lottie).evaluate().length == 2);
    await settle(t, () => t.widgetList<Lottie>(find.byType(Lottie)).first.composition != before);
    expect(c.look.copyWith(nativeCoat: true), SynapseLook.neutral);
    c.look = SynapseLook.neutral;
    await t.pump();
    expect(find.byType(Lottie), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    c.dispose();
  });

  testWidgets('весёлые движения: свой файл, ровно один цикл, потом покой', (t) async {
    final c = SynapseController(advisor: Advisor(locale: 'ru'));
    for (final (go, pose, length) in [
      (c.toilet, SynapsePose.toilet, SynapseController.toiletFor),
      (c.dance, SynapsePose.dance, SynapseController.danceFor),
      (c.work, SynapsePose.work, SynapseController.workFor),
      (c.dig, SynapsePose.dig, SynapseController.digFor),
      (c.lick, SynapsePose.lick, SynapseController.lickFor),
      (c.bath, SynapsePose.bath, SynapseController.bathFor),
      (c.meditate, SynapsePose.meditate, SynapseController.meditateFor),
      (c.phone, SynapsePose.phone, SynapseController.phoneFor),
      (c.stroke, SynapsePose.stroke, SynapseController.strokeFor),
    ]) {
      final comp = await t.runAsync(() => SynapseAssets.provider('assets/synapse/synapse-$pose.json').load());
      expect(comp!.duration.inMilliseconds, closeTo(length.inMilliseconds, 2), reason: pose);
      go();
      expect(c.pose, pose);
      await t.pump(length + const Duration(milliseconds: 5));
      expect(c.pose, SynapsePose.idle);
    }
    c.dispose();
  });

  LottieComposition? shown(WidgetTester t) {
    final l = t.widgetList<Lottie>(find.byType(Lottie));
    return l.isEmpty ? null : l.first.composition;
  }

  AnimationController motion(WidgetTester t) => t.widget<Lottie>(find.byType(Lottie)).controller! as AnimationController;

  test('шкала ухода: шаг 0,1 и сравнение по значению', () {
    expect(const SynapseLook(weight: .31, dirt: .96).stepped, const SynapseLook(weight: .3, dirt: 1));
    final c = SynapseController(advisor: Advisor(locale: 'ru'));
    var calls = 0;
    c.addListener(() => calls++);
    c.look = const SynapseLook(weight: .5);
    c.look = const SynapseLook(weight: .52);
    expect(calls, 1);
    expect(c.pose, SynapsePose.idle);
    expect(c.current, isNull);
    c.dispose();
    c.look = const SynapseLook(sad: 1);
    expect(calls, 1);
  });

  testWidgets('кормёжка: кот толстеет за один проход, потом та же поза с новым весом; пустого кадра нет', (t) async {
    final c = SynapseController(advisor: Advisor(locale: 'ru'));
    await t.pumpWidget(MaterialApp(home: Center(child: SynapsePet(controller: c))));
    await settle(t, () => shown(t) != null);
    final plain = shown(t);
    c.look = const SynapseLook(weight: 1);
    await t.pump();
    expect(shown(t), same(plain));
    await settle(t, () => shown(t) != plain);
    final growing = shown(t);
    await t.pump(const Duration(seconds: 2));
    expect(shown(t), same(growing));
    await t.pump(const Duration(seconds: 4));
    await settle(t, () => shown(t) != growing);
    expect(motion(t).isAnimating, isTrue);
    await t.pump(const Duration(seconds: 11));
    expect(motion(t).isAnimating, isTrue);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    c.dispose();
  });

  testWidgets('смена позы: старая на экране, пока собирается новая; «привет» доигрывает до конца', (t) async {
    final c = SynapseController(advisor: Advisor(locale: 'ru'))..look = const SynapseLook(dirt: 1, sad: 1);
    await t.pumpWidget(MaterialApp(home: Center(child: SynapsePet(controller: c))));
    await settle(t, () => shown(t) != null);
    final idle = shown(t);
    c.greet();
    await t.pump();
    expect(shown(t), same(idle));
    await settle(t, () => shown(t) != idle);
    final wave = shown(t);
    await t.pump(const Duration(milliseconds: 2400));
    c.idle();
    await t.pump();
    expect(shown(t), same(wave));
    await t.pump(const Duration(milliseconds: 500));
    await t.pump();
    expect(shown(t), same(idle));
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    c.dispose();
  });

  testWidgets('без анимаций вес меняется сразу и ничего не крутится', (t) async {
    final c = SynapseController(advisor: Advisor(locale: 'en'));
    await t.pumpWidget(MaterialApp(
        builder: (_, child) => MediaQuery(data: const MediaQueryData(disableAnimations: true), child: child!),
        home: Center(child: SynapsePet(controller: c))));
    await settle(t, () => shown(t) != null);
    final plain = shown(t);
    c.look = const SynapseLook(weight: -1);
    await t.pump();
    await settle(t, () => shown(t) != plain);
    expect(motion(t).isAnimating, isFalse);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    c.dispose();
  });
}
