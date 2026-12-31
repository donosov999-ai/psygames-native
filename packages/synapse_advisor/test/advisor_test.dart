import 'package:synapse_advisor/synapse_advisor.dart';
import 'dart:async';
import 'dart:convert';

import 'package:test/test.dart';

final schulte = GameInfo(id: 'schulte_table', name: 'Таблицы Шульте', category: 'attention');
final proof = GameInfo(id: 'proofreading', name: 'Корректура', category: 'attention');
final catalog = [schulte, proof];
DateTime at(int min) => DateTime(2026, 10, 7, 10).add(Duration(minutes: min));
SessionFact g(int min, {int? score, int? errors, int? level, int? levelBefore, Outcome o = Outcome.won, int? hints, String? diff}) =>
    SessionFact(gameId: 'schulte_table', outcome: o, at: at(min), score: score, errors: errors,
        level: level, levelBefore: levelBefore, hintsUsed: hints, difficulty: diff);

void main() {
  final ru = Advisor(locale: 'ru');

  test('lesson and unknown outcomes stay silent', () {
    final m = AdvisorMemory();
    expect(ru.react(g(0, o: Outcome.lesson), [], game: schulte, memory: m), isEmpty);
    expect(ru.react(g(0, o: Outcome.unknown), [], game: schulte, memory: m), isEmpty);
  });

  test('first game says first, not record', () {
    final lines = ru.react(g(0, score: 50), [], game: schulte, memory: AdvisorMemory());
    expect(lines.first.semanticId, startsWith('first:'));
    expect(lines.any((l) => l.semanticId.startsWith('record')), isFalse);
  });

  test('record only against comparable games and with real numbers', () {
    final hist = [g(0, score: 40), g(5, score: 45), g(6, score: 90, diff: 'hard')];
    final lines = ru.react(g(10, score: 47), hist, game: schulte, memory: AdvisorMemory());
    final rec = lines.firstWhere((l) => l.semanticId.startsWith('record'));
    expect(rec.text, contains('47'));
    expect(rec.text, contains('45')); // previous best among SAME difficulty, not 90
  });

  test('lower-is-better scores (time) beat by being smaller', () {
    SessionFact t(int m, int s) => SessionFact(gameId: 'schulte_table', outcome: Outcome.won, at: at(m), score: s, higherIsBetter: false);
    final lines = ru.react(t(10, 30), [t(0, 40), t(5, 35)], game: schulte, memory: AdvisorMemory());
    expect(lines.first.text, contains('30'));
    expect(lines.first.text, contains('35'));
  });

  test('no record claimed with fewer than two earlier games — only "better than last"', () {
    final lines = ru.react(g(10, score: 99), [g(0, score: 10)], game: schulte, memory: AdvisorMemory());
    expect(lines.any((l) => l.semanticId.startsWith('record')), isFalse);
    expect(lines.first.semanticId, startsWith('better'));
  });

  test('a unit ending with a dot does not make a double full stop', () {
    SessionFact t(int m, int s) => SessionFact(gameId: 'schulte_table', outcome: Outcome.won, at: at(m), score: s, unit: 'очк.');
    final lines = ru.react(t(10, 31), [t(0, 22), t(5, 27)], game: schulte, memory: AdvisorMemory());
    expect(lines.first.text, contains('31 очк.'));
    expect(lines.every((l) => !RegExp(r'(?<!\.)\.\.(?!\.)').hasMatch(l.text)), isTrue);
  });

  test('units go with numbers', () {
    SessionFact t(int m, int s) => SessionFact(gameId: 'schulte_table', outcome: Outcome.won, at: at(m), score: s, higherIsBetter: false, unit: 'с');
    final lines = ru.react(t(10, 30), [t(0, 40), t(5, 35)], game: schulte, memory: AdvisorMemory());
    expect(lines.first.text, contains('30 с'));
    expect(lines.first.text, contains('35 с'));
  });

  test('level up keeps the next step even when there is much to praise', () {
    final hist = [g(0, score: 1, errors: 1), g(1, score: 2, errors: 1)];
    final lines = ru.react(g(10, score: 9, errors: 0, level: 3, levelBefore: 2), hist, game: schulte, memory: AdvisorMemory());
    expect(lines.any((l) => l.kind == LineKind.nextStep), isTrue);
  });

  test('level up gives praise and next step', () {
    final lines = ru.react(g(10, level: 4, levelBefore: 3), [g(0)], game: schulte, memory: AdvisorMemory());
    expect(lines.map((l) => l.kind), containsAll([LineKind.praise, LineKind.nextStep]));
    expect(lines.firstWhere((l) => l.kind == LineKind.nextStep).text, contains('5'));
  });

  test('rough game: support with own best, no diagnosis words', () {
    final hist = [g(0, errors: 1), g(1, errors: 2), g(2, errors: 1), g(3, errors: 0)];
    final lines = ru.react(g(10, errors: 6), hist, game: schulte, memory: AdvisorMemory());
    final s = lines.firstWhere((l) => l.kind == LineKind.support);
    expect(s.text, contains('0'));
    for (final bad in ['устал', 'мозг', 'diagnos', 'tired']) {
      expect(s.text.toLowerCase(), isNot(contains(bad)));
    }
  });

  test('switch suggestion after a long run, to a game of the same skill', () {
    final hist = [for (var i = 0; i < 5; i++) g(i)];
    final lines = ru.react(g(10), hist, game: schulte, catalog: catalog, memory: AdvisorMemory());
    final sw = lines.firstWhere((l) => l.semanticId.startsWith('switch'));
    expect(sw.text, contains('Корректура'));
  });

  test('no repeats: the same news is not said twice, wording rotates', () {
    final m = AdvisorMemory();
    final hist = [g(0, errors: 2), g(1, errors: 1)];
    final a = ru.react(g(10, errors: 0), hist, game: schulte, memory: m);
    final b = ru.react(g(20, errors: 0), [...hist, g(10, errors: 0)], game: schulte, memory: m);
    expect(a.any((l) => l.semanticId.startsWith('clean')), isTrue);
    expect(b.any((l) => l.semanticId.startsWith('clean')), isFalse); // same day, same news
    final tipsA = a.where((l) => l.kind == LineKind.technique).map((l) => l.text);
    final tipsB = b.where((l) => l.kind == LineKind.technique).map((l) => l.text);
    expect(tipsB.toSet().intersection(tipsA.toSet()), isEmpty);
  });

  test('at most three lines and none with an unfilled slot', () {
    final hist = [for (var i = 0; i < 6; i++) g(i, score: i, errors: 1, hints: 1)];
    final lines = ru.react(g(10, score: 99, errors: 0, hints: 0, level: 3, levelBefore: 2), hist,
        game: schulte, catalog: catalog, memory: AdvisorMemory());
    expect(lines.length, lessThanOrEqualTo(3));
    expect(lines.every((l) => !l.text.contains('{')), isTrue);
  });

  test('every meaning has RU and EN, and uses only slots the code fills', () {
    final slot = RegExp(r'\{(\w+)\}');
    const filled = {
      'finished': {'game'},
      'first': {'game'}, 'record': {'game', 'score', 'prev'}, 'better': {'game', 'score', 'prev'}, 'level': {'game', 'level'},
      'clean': {'game'}, 'nohints': {'game'}, 'rough': {'game', 'best'}, 'next_level': {'level'},
      'switch': {'game', 'other', 'count'},
    };
    defaultPhrases.forEach((meaning, byLocale) {
      expect(byLocale.keys.toSet(), containsAll(['ru', 'en']), reason: meaning);
      final allowed = filled[meaning] ?? <String>{};
      for (final v in [...byLocale['ru']!, ...byLocale['en']!]) {
        expect(allowed.containsAll(slot.allMatches(v).map((m) => m[1]!)), isTrue, reason: '$meaning: $v');
      }
    });
  });

  test('finished never praises records or levels, in any supported language', () {
    for (final locale in synapseLocales) {
      final result = SessionFact(gameId: schulte.id, outcome: Outcome.finished, at: at(10),
          score: 99, errors: 0, hintsUsed: 0, level: 5, levelBefore: 4);
      final lines = Advisor(locale: locale).react(result,
          [g(0, score: 1, errors: 1, hints: 1), g(5, score: 2, errors: 1, hints: 1)],
          game: schulte, catalog: catalog, memory: AdvisorMemory());
      expect(lines.first.semanticId, startsWith('finished:'), reason: locale);
      expect(lines.every((l) => l.kind == LineKind.technique), isTrue, reason: locale);
      expect(lines.every((l) => !l.text.contains('{')), isTrue, reason: locale);
    }
  });

  test('memory survives a round trip and a broken store', () {
    final m = AdvisorMemory();
    ru.react(g(0, score: 1), [], game: schulte, memory: m);
    final again = AdvisorMemory.fromJson(m.toJson());
    expect(ru.react(g(1, score: 1), [], game: schulte, memory: again, now: at(1)).any((l) => l.semanticId.startsWith('first')), isFalse);
    expect(AdvisorMemory.fromJson('{broken').toJson(), '[]');
  });

  test('RU: a game name always follows the word «игра/игре/игру», never declined itself', () {
    // brainkit 07.10: «попробуй «Корректура»» — название в кавычках не склоняется, падеж ломался
    for (final v in [for (final m in defaultPhrases.values) ...?m['ru']]) {
      for (final slot in ['{game}', '{other}']) {
        final i = v.indexOf('«$slot»');
        if (i < 0) continue;
        expect(v.substring(0, i).trimRight(), matches(RegExp(r'игр[аеуы]$')), reason: v);
      }
    }
  });

  test('all 18 standard languages are present, with the same slots as English', () {
    expect(synapseLocales.toSet().length, 18);
    final slot = RegExp(r'\{(\w+)\}');
    Set<String> slots(String v) => slot.allMatches(v).map((m) => m[1]!).toSet();
    defaultPhrases.forEach((meaning, byLocale) {
      expect(byLocale.keys.toSet(), synapseLocales.toSet(), reason: meaning);
      final en = byLocale['en']!;
      final known = en.map((v) => (slots(v).toList()..sort()).join(',')).toSet();
      byLocale.forEach((locale, variants) {
        expect(variants.length, greaterThanOrEqualTo(meaning == 'finished' ? 1 : 2), reason: '$meaning/$locale');
        expect(variants.toSet().length, variants.length, reason: '$meaning/$locale repeats itself');
        for (final v in variants) {
          expect(known, contains((slots(v).toList()..sort()).join(',')), reason: '$meaning/$locale: $v');
          if (locale != 'en') expect(en, isNot(contains(v)), reason: '$meaning/$locale is English');
        }
      });
    });
  });

  test('every spelling of a language code finds its own phrases', () {
    const spellings = {
      'zh-Hant': ['zh-Hant', 'zh_Hant', 'zh-hant', 'zh_TW', 'zh-HK', 'zh_Hant_TW', 'zh-MO'],
      'zh': ['zh', 'zh_CN', 'zh-Hans', 'zh_Hans_HK', 'zh-SG'],
      'pt': ['pt', 'pt_BR', 'pt-PT'], 'id': ['id', 'in', 'in_ID', 'id-ID'], 'es': ['es_419'],
      'th': ['th_TH'], 'tr': ['tr-TR'], 'vi': ['vi_VN'], 'pl': ['pl_PL'], 'ar': ['ar-EG'],
      'en': ['en_GB', 'xx', ''],
    };
    spellings.forEach((want, codes) {
      for (final code in codes) {
        expect(synapseLocale(code), want, reason: code);
        final lines = Advisor(locale: code).react(g(0, score: 1), [], game: schulte, memory: AdvisorMemory());
        // the phrase and the tip both come in this language
        expect(lines.first.text, defaultPhrases['first']![want]![0].replaceAll('{game}', schulte.name), reason: code);
        expect(lines.last.text, defaultPhrases['tip:attention']![want]![0], reason: code);
      }
    });
  });

  test("an app's own phrases under its own spelling of the code win", () {
    final bank = {for (final e in defaultPhrases.entries) e.key: Map.of(e.value)};
    bank['first']!['zh_Hant'] = ['自訂 {game}'];
    final line = Advisor(locale: 'zh_Hant', phrases: bank).react(g(0, score: 1), [], game: schulte, memory: AdvisorMemory()).first;
    expect(line.text, '自訂 ${schulte.name}');
  });

  group('Paraphraser (stage 2, brainkit)', () {
    Line rec() {
      final hist = [g(0, score: 40), g(5, score: 45)];
      return Advisor(locale: 'ru').react(g(10, score: 47), hist, game: schulte, memory: AdvisorMemory())
          .firstWhere((l) => l.semanticId.startsWith('record'));
    }
    Paraphraser fake(Future<String?> Function(Map body) answer, {Duration timeout = const Duration(seconds: 3)}) =>
        Paraphraser(token: 't', timeout: timeout, post: (url, headers, body) {
          expect(headers['Authorization'], 'Bearer t');
          return answer(jsonDecode(body) as Map);
        });

    test('model answer with the same numbers and names replaces the line', () async {
      final l = rec();
      expect(l.keep, contains('игре «Таблицы Шульте»'));
      final p = fake((b) async {
        expect(b['line'], l.text);
        expect(b['keep'], contains('игре «Таблицы Шульте»'));
        return jsonEncode({'text': 'Рекорд в игре «Таблицы Шульте»: 47, а было 45!', 'source': 'model', 'reason': 'ok'});
      });
      final out = await p.rephrase(l, 'ru');
      expect(out.source, 'model');
      expect(out.text, startsWith('Рекорд'));
    });

    test('a changed number, a lost name, local source, junk or a long text keep the core line', () async {
      final l = rec();
      for (final ans in [
        {'text': 'Рекорд в игре «Таблицы Шульте»: 48, было 45', 'source': 'model'},
        {'text': 'Рекорд: 47, было 45', 'source': 'model'},
        {'text': 'Новый рекорд в «Таблицы Шульте»: 47. Старый — 45.', 'source': 'cache'}, // живой ответ 08.10: «игре» выброшено
        {'text': 'что угодно 47 45 «Таблицы Шульте»', 'source': 'local'},
        {'text': '', 'source': 'model'},
        {'text': '«Таблицы Шульте» 47 45 ${'а' * 160}', 'source': 'model'},
      ]) {
        final out = await fake((_) async => jsonEncode(ans)).rephrase(l, 'ru');
        expect(out.text, l.text, reason: '$ans');
        expect(out.source, 'local');
      }
      expect((await fake((_) async => 'not json').rephrase(l, 'ru')).text, l.text);
      expect((await fake((_) async => null).rephrase(l, 'ru')).text, l.text);
      expect((await fake((_) async => throw StateError('net')).rephrase(l, 'ru')).text, l.text);
    });

    test('timeout keeps the core line and does not wait longer than the limit', () async {
      final l = rec();
      final sw = Stopwatch()..start();
      final out = await fake((_) => Completer<String?>().future, timeout: const Duration(milliseconds: 200)).rephrase(l, 'ru');
      expect(out.text, l.text);
      expect(sw.elapsedMilliseconds, lessThan(1500));
    });

    test('languages brainkit does not rephrase make no network call', () async {
      var calls = 0;
      final p = fake((_) async { calls++; return null; });
      final de = Advisor(locale: 'de').react(g(0, score: 1), [], game: schulte, memory: AdvisorMemory()).first;
      expect((await p.rephrase(de, 'de')).text, de.text);
      expect(calls, 0);
    });
  });
}
