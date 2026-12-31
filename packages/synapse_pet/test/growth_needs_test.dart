import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse_pet/src/age.dart' show AgeShape;
import 'package:synapse_pet/src/pose_codec.dart';
import 'package:synapse_pet/synapse_pet.dart';

void main() {
  final t0 = DateTime(2026, 12, 1, 9);

  test('a new cat is a kitten and grows only on days spent together', () {
    var c = SynapseCare.fresh(t0);
    expect(c.age, SynapseAge.kitten);
    for (var d = 0; d < 6; d++) {
      c = c.fed(t0.add(Duration(days: d))).played(t0.add(Duration(days: d, hours: 2)));
    }
    expect(c.days, 6);
    expect(c.age, SynapseAge.kitten);
    // Месяц без человека не взрослит.
    c = c.petted(t0.add(const Duration(days: 40)));
    expect(c.days, 7);
    expect(c.age, SynapseAge.child);
    for (var d = 41; d < 55; d++) {
      c = c.washed(t0.add(Duration(days: d)));
    }
    expect(c.age, SynapseAge.teen);
    for (var d = 55; d < 94; d++) {
      c = c.played(t0.add(Duration(days: d)));
    }
    expect(c.age, SynapseAge.adult);
    expect(SynapseCare.fromJson(jsonDecode(jsonEncode(c.toJson())))!.days, c.days);
  });

  test('a cat saved by the previous version stays adult and keeps its care', () {
    final old = SynapseCare.fresh(t0).fed(t0).toJson()..removeWhere((k, _) => const {'needs', 'days', 'lastDay'}.contains(k));
    final c = SynapseCare.fromJson(old)!;
    expect(c.age, SynapseAge.adult);
    expect(c.look(t0).age, SynapseAge.adult);
    expect(c.need(SynapseNeed.food, t0.add(const Duration(hours: 12))), closeTo(.5, .01));
  });

  test('scales drain by themselves and are refilled by their own care', () {
    var c = SynapseCare.fresh(t0);
    double v(SynapseNeed n, int hours) => c.need(n, t0.add(Duration(hours: hours)));
    expect(SynapseNeed.stored.map((n) => v(n, 0)), everyElement(1));
    expect(v(SynapseNeed.food, 6), closeTo(.75, .01));
    expect(v(SynapseNeed.love, 30), 0);
    expect(v(SynapseNeed.clean, 48), closeTo(.5, .01));
    final at = t0.add(const Duration(hours: 24));
    c = c.fed(at);
    expect(c.need(SynapseNeed.food, at), closeTo(.5, .01));
    expect(c.need(SynapseNeed.love, at), 0);
    c = c.petted(at).washed(at).played(at);
    expect(c.need(SynapseNeed.love, at), closeTo(.4, .01));
    expect(c.need(SynapseNeed.clean, at), 1);
    expect(c.need(SynapseNeed.toilet, at, belly: 4), closeTo(.2, .01));
    expect(c.urgent(at, belly: 4), SynapseNeed.toilet);
  });

  test('energy runs out by night, returns by morning, without jumps', () {
    expect(SynapseNeed.energyAt(DateTime(2026, 1, 1, 7)), closeTo(1, .01));
    expect(SynapseNeed.energyAt(DateTime(2026, 1, 1, 22, 59)), closeTo(.12, .01));
    for (var m = 0; m < 24 * 60; m++) {
      final a = SynapseNeed.energyAt(DateTime(2026, 1, 1, 0, m)), b = SynapseNeed.energyAt(DateTime(2026, 1, 1, 0, m + 1));
      expect((a - b).abs(), lessThan(.01), reason: '$m');
    }
  });

  test('a clock set back or broken numbers do not break the scales', () {
    final c = SynapseCare.fresh(t0);
    expect(c.need(SynapseNeed.food, t0.subtract(const Duration(days: 3))), 1);
    final j = c.toJson()..['needs'] = {'food': ['x', 1], 'fun': [double.nan, 2]};
    expect(SynapseCare.fromJson(j)!.need(SynapseNeed.food, t0), 1);
  });

  test('every age is a valid pose; the adult is the untouched drawing', () {
    const root = 'assets/synapse/vector';
    final art = File('$root/art.json.gz').readAsBytesSync();
    for (final pose in ['idle', 'eat', 'sleep-side', 'dance']) {
      final gz = File('$root/synapse-$pose.json.gz').readAsBytesSync();
      String build(SynapseAge? age) => utf8.decode(buildPose(age == null
          ? PoseJob(pose, gz, false, art, null, 0, null, 0, 0)
          : PoseJob(pose, gz, false, art, null, 0, null, 0, 0, null, null, age)));
      final adult = build(null);
      expect(build(SynapseAge.adult), adult);
      expect(AgeShape.of.keys.toSet(), {SynapseAge.kitten, SynapseAge.child, SynapseAge.teen});
      for (final age in AgeShape.of.keys) {
        final p = build(age);
        expect(p, isNot(adult));
        expect(p, isNot(contains('NaN')));
      }
    }
  });

  test('scale names exist in all 18 languages', () {
    for (final l in synapseLocales) {
      final names = [for (final n in SynapseNeed.values) n.label(l)];
      expect(names.toSet().length, 6, reason: l);
      if (l != 'en') expect(names.first, isNot('Food'), reason: l);
    }
  });

  for (final locale in ['ru', 'de', 'ar']) {
    testWidgets('$locale bars and bubble fit a 300 px card at large text', (t) async {
      t.view.physicalSize = const Size(320, 900);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      SynapseNeed? tapped;
      await t.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(size: Size(320, 900), textScaler: TextScaler.linear(1.6)),
          child: Scaffold(
            body: Column(children: [
              const SynapseBubble(text: 'Не потому не решаемся, что трудно. Трудно, потому что не решаемся. Сенека.'),
              SynapseNeedBars(care: SynapseCare.fresh(t0), locale: locale, belly: 4, clock: () => t0.add(const Duration(hours: 20)), onTap: (n) => tapped = n),
            ]),
          ),
        ),
      ));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      await t.tap(find.byKey(const ValueKey('synapse-need-love')));
      expect(tapped, SynapseNeed.love);
    });
  }
}
