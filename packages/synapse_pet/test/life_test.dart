import 'dart:io';
import 'dart:math';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse_pet/synapse_pet.dart';

void main() {
  DateTime at(int hour) => DateTime(2026, 12, 30, hour, 15);
  const good = SynapseLook.neutral;
  const hungry = SynapseLook(weight: -.8), dirty = SynapseLook(dirt: 1), sad = SynapseLook(sad: 1), fat = SynapseLook(weight: 1);
  const asleep = SynapseRoutine.sleepPoses;

  /// Доля времени каждого движения и сценки за много прогонов.
  ({Map<String, double> motions, Map<String, double> scenes}) live(int hour, SynapseLook look) {
    final motions = <String, double>{}, scenes = <String, double>{};
    var all = 0.0;
    for (var seed = 0; seed < 40; seed++) {
      final r = SynapseRoutine(random: Random(seed));
      for (var i = 0; i < 50; i++) {
        final s = r.next(at(hour), look);
        for (final x in s.steps) {
          final t = x.hold.inMilliseconds / 1000;
          all += t;
          motions[x.motion] = (motions[x.motion] ?? 0) + t;
          scenes[s.id] = (scenes[s.id] ?? 0) + t;
        }
      }
    }
    return (motions: motions.map((k, v) => MapEntry(k, v / all)), scenes: scenes.map((k, v) => MapEntry(k, v / all)));
  }

  double share(Map<String, double> m, Iterable<String> keys) => keys.fold(0, (a, k) => a + (m[k] ?? 0));

  test('ночью спит, днём работает и копает, вечером веселится', () {
    final night = live(2, good), day = live(14, good), evening = live(20, good);
    expect(share(night.motions, asleep), greaterThan(.75));
    expect(share(night.motions, ['work', 'dig', 'dance', 'play']), 0);
    expect(share(day.motions, ['work', 'dig']), greaterThan(.3));
    expect(share(evening.motions, ['dance', 'play']), greaterThan(share(day.motions, ['dance', 'play'])));
    expect(share(day.motions, asleep), lessThan(.25));
  });

  test('радуется и танцует только сытый, чистый и наигранный', () {
    for (final h in [8, 14, 20]) {
      expect(live(h, good).motions['dance'], greaterThan(.03), reason: '$h ч');
      for (final bad in [hungry, dirty, sad]) {
        final m = live(h, bad).motions;
        expect(share(m, ['dance', 'play', 'lick']), 0, reason: '$h ч $bad');
        expect(m['sad'], greaterThan(.05), reason: '$h ч $bad');
      }
    }
  });

  test('перекормленный больше лежит', () {
    double lying(SynapseLook l) => share(live(14, l).motions, [...asleep, 'front-lie-lie-awake']);
    expect(lying(fat), greaterThan(lying(good) * 1.8));
  });

  test('две одинаковые сценки подряд не идут, а порядок каждый раз другой', () {
    final orders = <String>{};
    for (var seed = 0; seed < 30; seed++) {
      final r = SynapseRoutine(random: Random(seed));
      final ids = [for (var i = 0; i < 12; i++) r.next(at(14), good).id];
      for (var i = 1; i < ids.length; i++) {
        expect(ids[i], isNot(ids[i - 1]));
      }
      expect(ids.toSet().length, greaterThanOrEqualTo(5), reason: '$ids');
      orders.add(ids.join());
    }
    expect(orders, hasLength(30));
  });

  test('каждое движение есть в наборе, и круг совпадает с длиной', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final used = {...SynapseLife.loops.keys, ...asleep};
    for (final m in used) {
      expect(File('assets/synapse/vector/synapse-$m.json.gz').existsSync(), isTrue, reason: m);
      final c = await SynapseAssets.provider('assets/synapse/synapse-$m.json').load();
      expect(SynapseLife.cycle(m).inMilliseconds, closeTo(c.duration.inMilliseconds, 25), reason: m);
    }
    for (final e in SynapseMotion.cycles.entries) {
      expect(SynapseLife.cycle(e.key), e.value, reason: e.key);
    }
    for (final h in [2, 8, 14, 20]) {
      for (final l in [good, hungry, dirty, sad, fat]) {
        expect(used, containsAll(live(h, l).motions.keys));
      }
    }
    // Читает все 30+ движений: на занятом маке это дольше обычных 30 секунд.
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('уход прерывает сценку, играется целиком, затем отклик; закрытый экран замирает', () {
    fakeAsync((clock) {
      final life = SynapseLife(look: () => good, now: () => at(14), random: Random(3));
      final seen = <String>[];
      life.addListener(() => seen.add(life.motion));
      life.run(true);
      expect(life.motion, 'idle');
      clock.elapse(const Duration(seconds: 7));
      expect(life.motion, isNot('idle'));
      var done = false;
      life.act('eat', event: SynapseEvent.fed, onDone: () => done = true);
      expect([life.motion, life.busy], ['eat', true]);
      clock.elapse(const Duration(milliseconds: 3600));
      expect([life.motion, done], ['eat', false]);
      clock.elapse(const Duration(milliseconds: 100));
      expect([life.motion, done, life.busy], ['happy', true, false]);
      life.run(false);
      expect(life.motion, 'idle');
      seen.clear();
      clock.elapse(const Duration(minutes: 5));
      expect(seen, isEmpty);
      expect(clock.pendingTimers, isEmpty);
      life.dispose();
    });
  });

  test('в лоток — только после кормёжки, на которой он наелся, даже перекормленный и ночью', () {
    List<String> after(SynapseEvent e, SynapseLook l, int hour, int seed) =>
        [for (final s in SynapseRoutine(random: Random(seed)).after(e, at(hour), l).steps) s.motion];
    for (final hour in [3, 14]) {
      for (final l in [good, fat, hungry]) {
        for (var seed = 0; seed < 40; seed++) {
          expect(after(SynapseEvent.filled, l, hour, seed), contains('toilet'));
          expect(after(SynapseEvent.fed, l, hour, seed), isNot(contains('toilet')));
        }
      }
    }
    fakeAsync((clock) {
      final life = SynapseLife(look: () => good, now: () => at(14), random: Random(3))..run(true);
      var eaten = 4;
      life.act('eat', settle: () => eaten == 5 ? SynapseEvent.filled : SynapseEvent.fed);
      eaten = 5; // запись дошла, пока он жевал
      clock.elapse(const Duration(seconds: 8));
      expect(life.motion, 'toilet');
      life.dispose();
    });
  });

  test('ночью его застают спящим, а разбуженный снова засыпает', () {
    fakeAsync((clock) {
      final life = SynapseLife(look: () => good, now: () => at(3), random: Random(1))..run(true);
      expect(life.motion, isNot('idle'));
      life.act('stroke', event: SynapseEvent.petted);
      clock.elapse(const Duration(seconds: 14));
      expect(asleep, contains(life.motion));
      life.dispose();
      expect(clock.pendingTimers, isEmpty);
    });
  });
}
