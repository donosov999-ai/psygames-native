import 'dart:math';

import 'package:synapse_advisor/src/talk_bank.dart';
import 'package:synapse_advisor/synapse_advisor.dart';
import 'package:test/test.dart';

void main() {
  final ru = talkBank['ru']!;
  final day = DateTime(2026, 12, 31, 14);

  test('999 different lines in each of the 18 languages, in the same places', () {
    expect(talkBank.keys.toSet(), synapseLocales.toSet());
    String tags(String l) => RegExp(r'^(@\w+ )*').stringMatch(l)!;
    for (final MapEntry(key: locale, value: bank) in talkBank.entries) {
      final all = [for (final l in bank.values) ...l];
      expect(all.toSet().length, 999, reason: locale);
      expect(bank.keys.toList(), ru.keys.toList(), reason: locale);
      for (final topic in ru.keys) {
        // Память хранит номера: сменил язык — уже сказанное не звучит снова в переводе.
        expect([for (final l in bank[topic]!) tags(l)], [for (final l in ru[topic]!) tags(l)], reason: '$locale $topic');
      }
      for (final l in all) {
        expect(l.length, lessThanOrEqualTo(108), reason: l);
        expect(l, isNot(contains('{')), reason: l);
      }
      expect(SynapseTalk(locale: locale).ready, isTrue);
    }
  });

  test('a player of 60 days sees no line twice, and never two of one topic only', () {
    final m = TalkMemory(), talk = SynapseTalk(locale: 'ru', random: Random(5)), seen = <String>{};
    var losses = 0;
    final r = Random(9);
    for (var i = 0; i < 300; i++) {
      final won = r.nextDouble() < .6, days = i ~/ 5;
      final line = talk.afterGame(
          TalkMoment(now: day.add(Duration(hours: i * 5)), age: days < 7 ? TalkAge.baby : days < 21 ? TalkAge.child : TalkAge.teen, lossesBefore: losses, need: i % 6 == 0 ? 'hungry' : null),
          m, won: won)!;
      losses = won ? 0 : losses + 1;
      expect(seen.add(line), isTrue, reason: 'game $i: $line');
      expect(line, isNot(startsWith('@')));
    }
  });

  test('memory survives saving after every line and stays small', () {
    var stored = '';
    final seen = <String>{}, talk = SynapseTalk(locale: 'ru_RU', random: Random(1));
    for (var i = 0; i < 130; i++) {
      final m = TalkMemory.fromJson(stored);
      expect(seen.add(talk.afterGame(TalkMoment(now: day), m, won: true)!), isTrue);
      stored = m.toJson();
    }
    expect(stored.length, lessThan(600));
    expect(TalkMemory.fromJson('{broken').toJson(), TalkMemory().toJson());
  });

  test('when a topic runs out it starts over instead of going silent', () {
    final m = TalkMemory(), talk = SynapseTalk(locale: 'ru', random: Random(2));
    final fed = [for (var i = 0; i < ru['fed']!.length * 2; i++) talk.afterCare(TalkMoment(now: day), m, 'fed')!];
    expect(fed.take(ru['fed']!.length).toSet().length, ru['fed']!.length);
    expect(fed.skip(ru['fed']!.length).toSet().length, ru['fed']!.length);
  });

  test('a kitten does not quote philosophers and does not remember being a kitten', () {
    final wise = {...ru['wisdom']!, ...ru['adult']!, for (final l in ru.values) for (final x in l) if (x.startsWith('@teen ')) x.substring(6)};
    final m = TalkMemory(), talk = SynapseTalk(locale: 'ru', random: Random(3));
    for (var i = 0; i < 400; i++) {
      expect(wise, isNot(contains(talk.afterGame(TalkMoment(now: day, age: TalkAge.baby), m, won: i.isEven))));
    }
  });

  test('a loss is never met with a victory line, and a win never with comfort', () {
    final talk = SynapseTalk(locale: 'ru', random: Random(4)), m = TalkMemory();
    for (var i = 0; i < 300; i++) {
      final lost = talk.afterGame(TalkMoment(now: day, lossesBefore: i % 5), m, won: false);
      final won = talk.afterGame(TalkMoment(now: day, lossesBefore: i % 5), m, won: true);
      expect([...ru['win']!, ...ru['comeback']!], isNot(contains(lost)));
      expect([...ru['lose']!, ...ru['losing']!], isNot(contains(won)));
    }
  });

  test('an unknown language gets English; an empty bank stays silent', () {
    final line = SynapseTalk(locale: 'xx').afterCare(TalkMoment(now: day), TalkMemory(), 'fed');
    expect(talkBank['en']!['fed'], contains(line));
    final none = SynapseTalk(locale: 'ru', bank: const {});
    expect(none.ready, isFalse);
    expect(none.afterGame(TalkMoment(now: day), TalkMemory(), won: true), isNull);
  });
}
