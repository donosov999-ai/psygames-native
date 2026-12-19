import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/n_back/model.dart';

/// 🔴 N-BACK: ПЕРЕНОС СВЕРЯЕТСЯ С ЭТАЛОНОМ ЖИВОГО TS, А НЕ С САМИМ СОБОЙ.
///
/// Эталон `test/fixtures/n-back-reference.json` снимает экспортёр
/// `frontend/src/games/n-back/tools/record-flutter-reference.gen.ts` прогоном веб-кода.
/// Блоки ряда сверяются на ЗАПИСАННОМ потоке случайных чисел: Dart обязан дать те же
/// позиции и съесть ровно столько же чисел — иначе порядок вызовов ГПСЧ разошёлся, и
/// доля целей поплыла бы между платформами молча.
void main() {
  final ref = jsonDecode(File('test/fixtures/n-back-reference.json').readAsStringSync()) as Map<String, dynamic>;

  test('правила уровней L1…L60 — как в вебе', () {
    expect(nbVolumeTop, ref['volumeTop']);
    expect(nbMatchRate, ref['matchRate']);
    final bad = <String>[];
    for (final source in (ref['levels'] as List).cast<Map<String, dynamic>>()) {
      final level = source['level'] as int;
      final p = NbLevelParams.of(level);
      final got = '${p.n} ${p.modality.name} ${p.gridSize} ${p.showMs} ${p.gapMs} ${p.lureRate} ${p.switchEvery}';
      final want = '${source['n']} ${source['modality']} ${source['gridSize']} ${source['showMs']} ${source['gapMs']} ${(source['lureRate'] as num?)?.toDouble()} '
          '${source['switchEvery']}';
      if (got != want) bad.add('L$level: $got ≠ $want');
    }
    expect(bad, isEmpty);
  });

  test('уровни не повторяют друг друга (клонов 0 на L1…L60)', () {
    final seen = <String, int>{};
    final clones = <String>[];
    for (var level = 1; level <= 60; level++) {
      final p = NbLevelParams.of(level);
      final key = '${p.n} ${p.modality} ${p.showMs} ${p.gapMs} ${p.lureRate} ${p.switchEvery} ${NbLevelParams.gridSizeFor(level)} ${p.farLures}';
      if (seen.containsKey(key)) clones.add('L$level = L${seen[key]}');
      seen[key] = level;
    }
    expect(clones, isEmpty);
  });

  test('каждый N проходит весь круг размеров без раннего скачка глубины', () {
    for (var index = 0; index < 7; index++) {
      final p = NbLevelParams.of(index + 1);
      expect(p.n, 1, reason: 'L${index + 1}');
      expect(p.gridSize, index + 3, reason: 'L${index + 1}');
      expect(p.modality, NbModality.single, reason: 'L${index + 1}');
      expect(p.showMs, 700, reason: 'L${index + 1}');
      expect(p.gapMs, 1100, reason: 'L${index + 1}');
    }
    final voiceIntro = NbLevelParams.of(8);
    expect(voiceIntro.n, 1);
    expect(voiceIntro.gridSize, 9);
    expect(voiceIntro.modality, NbModality.dual);
    for (var n = 2; n <= 6; n++) {
      final start = 9 + (n - 2) * 7;
      final first = NbLevelParams.of(start);
      for (var index = 0; index < 7; index++) {
        final p = NbLevelParams.of(start + index);
        expect(p.n, n, reason: 'L${start + index}');
        expect(p.gridSize, index + 3, reason: 'L${start + index}');
        expect(p.modality, NbModality.dual, reason: 'L${start + index}');
        expect(p.showMs, first.showMs, reason: 'L${start + index}');
        expect(p.gapMs, first.gapMs, reason: 'L${start + index}');
      }
    }
  });

  test('доли приманок по глубине и разбор режима шага', () {
    for (final e in (ref['lures'] as List).cast<Map<String, dynamic>>()) {
      expect(lureRateFor(e['n'] as int), (e['rate'] as num).toDouble(), reason: 'n=${e['n']}');
    }
    for (final e in (ref['modes'] as List).cast<Map<String, dynamic>>()) {
      expect(nFromModeParam(e['s'] as String), e['n'], reason: '«${e['s']}»');
    }
  });

  test('🔴 блоки ряда — те же позиции на том же потоке случайных чисел', () {
    final bad = <String>[];
    final cases = (ref['sequences'] as List).cast<Map<String, dynamic>>();
    for (final c in cases) {
      final randoms = (c['randoms'] as List).map((e) => (e as num).toDouble()).toList();
      var used = 0;
      double rng() => randoms[used++];
      final s = buildNbackSequence(c['trials'] as int, c['n'] as int, c['alphabet'] as int, rng,
          (c['lureRate'] as num?)?.toDouble());
      final tag = 't${c['trials']} n${c['n']} a${c['alphabet']} l${c['lureRate']}';
      if (s.items.join(',') != (c['items'] as List).join(',')) bad.add('$tag: стимулы');
      if (s.matchAt.join(',') != (c['matchAt'] as List).join(',')) bad.add('$tag: цели');
      if (s.lureAt.join(',') != (c['lureAt'] as List).join(',')) bad.add('$tag: приманки');
      if (used != randoms.length) bad.add('$tag: съедено ${randoms.length} чисел в вебе, $used здесь');
      if (countMatches(s.items, c['n'] as int) != c['matches']) bad.add('$tag: счёт целей');
      if (countLures(s.items, c['n'] as int) != c['lures']) bad.add('$tag: счёт приманок');
    }
    expect(cases.length, greaterThan(40));
    expect(bad, isEmpty);
  });

  test('🔴 ось 9: план глубины — как в вебе (N и N − 1 отрезками по switchEvery)', () {
    final bad = <String>[];
    for (final c in (ref['plans'] as List).cast<Map<String, dynamic>>()) {
      final every = c['switchEvery'] as int;
      final got = nbPlanFor(c['trials'] as int, c['n'] as int, every == 0 ? null : every).join('');
      final want = (c['plan'] as List).join('');
      if (got != want) bad.add('t${c['trials']} n${c['n']} e$every: $got ≠ $want');
    }
    expect(bad, isEmpty);
  });

  test('🔴 ось 9: блоки с глубиной на позицию — те же позиции на том же потоке', () {
    final bad = <String>[];
    final cases = (ref['varSequences'] as List).cast<Map<String, dynamic>>();
    for (final c in cases) {
      final randoms = (c['randoms'] as List).map((e) => (e as num).toDouble()).toList();
      var used = 0;
      double rng() => randoms[used++];
      final plan = (c['plan'] as List).cast<int>();
      final s = buildNbackSequenceVar(c['trials'] as int, plan, c['alphabet'] as int, rng,
          (c['lureRate'] as num?)?.toDouble());
      final tag = 'L${c['level']} t${c['trials']} a${c['alphabet']}';
      if (s.items.join(',') != (c['items'] as List).join(',')) bad.add('$tag: стимулы');
      if (s.matchAt.join(',') != (c['matchAt'] as List).join(',')) bad.add('$tag: цели');
      if (s.lureAt.join(',') != (c['lureAt'] as List).join(',')) bad.add('$tag: приманки');
      if (used != randoms.length) bad.add('$tag: съедено ${randoms.length} чисел в вебе, $used здесь');
      if (countMatchesVar(s.items, plan) != c['matches']) bad.add('$tag: счёт целей');
      if (countLuresVar(s.items, plan) != c['lures']) bad.add('$tag: счёт приманок');
    }
    expect(cases.length, 30);
    expect(bad, isEmpty);
  });

  test('ось 9 в партии: ответ сверяется с глубиной ТЕКУЩЕЙ пробы, смена объявлена', () {
    final g = NbackGame(n: 6, trials: 20, modality: NbModality.single, lureRate: 0.45, switchEvery: 4, rng: Random(3).nextDouble);
    expect(g.plan.join(''), '66665555666655556666');
    var switches = 0;
    var hits = 0;
    while (g.next()) {
      if (g.switchedHere) switches += 1;
      if (g.isVisualMatch) {
        expect(g.pressVisual(), NbPress.hit, reason: 'проба ${g.index}: совпадение на глубине ${g.nHere}');
        hits += 1;
      }
      g.closeTrial();
    }
    expect(switches, 4, reason: 'смена глубины на пробах 4, 8, 12, 16');
    expect(hits, countMatchesVar(g.visual.items, g.plan));
    expect(g.accuracy, 100, reason: 'жал ровно на совпадениях по текущей глубине');
  });

  test('d′ и точность — как в вебе, включая пустой поток и идеальную партию', () {
    for (final e in (ref['signals'] as List).cast<Map<String, dynamic>>()) {
      final c = e['counts'] as Map<String, dynamic>;
      final counts = NbCounts(
        hits: c['hits'] as int,
        misses: c['misses'] as int,
        falseAlarms: c['falseAlarms'] as int,
        correctRejections: c['correctRejections'] as int,
      );
      final s = nbSignalDetection(counts);
      expect(s.answered, e['answered']);
      expect(s.hitRate, closeTo((e['hitRate'] as num).toDouble(), 1e-12));
      expect(s.falseAlarmRate, closeTo((e['falseAlarmRate'] as num).toDouble(), 1e-12));
      expect(s.dPrime, (e['dPrime'] as num).toDouble(), reason: '$c');
      expect(nbAccuracyPercent(counts, 0), e['accuracy0']);
      expect(nbAccuracyPercent(counts, 100), e['accuracy100']);
    }
  });

  group('партия', () {
    /// Ряд, который знают ответы: стимулы идут из настоящего генератора на фиксированном потоке.
    NbackGame game({NbModality modality = NbModality.single, int n = 2, int trials = 20}) {
      // Поток на ЦЕЛОМ состоянии: на дроби он сходится к ≈0,22 и выдаёт почти одно и то же (01.10.2026).
      var st = 137;
      double rng() {
        st = (st * 9301 + 49297) % 233280;
        return st / 233280;
      }
      return NbackGame(n: n, trials: trials, modality: modality, rng: rng);
    }

    test('идеальная игра: жмёт ровно на совпадениях — 100 % и зачёт', () {
      final g = game();
      while (g.next()) {
        if (g.isVisualMatch) expect(g.pressVisual(), NbPress.hit);
        g.closeTrial();
      }
      expect(g.misses + g.falseAlarms, 0);
      expect(g.hits, countMatches(g.visual.items, 2));
      expect(g.accuracy, 100);
      expect(g.passed, isTrue);
    });

    test('первые n проб без ответа: нажатие не считается, отказ тоже', () {
      final g = game(n: 3)..next();
      expect(g.pressVisual(), NbPress.ignored);
      g.closeTrial();
      expect(g.visualCounts.answered, 0);
    });

    test('второе нажатие в той же пробе не считается', () {
      final g = game();
      while (g.next() && !g.canMatch) {}
      g.pressVisual();
      expect(g.pressVisual(), NbPress.ignored);
    });

    test('молчание всю партию — промахи и верные отказы; зачёт только при доле ≥ 80 %', () {
      final g = game();
      while (g.next()) {
        g.closeTrial();
      }
      final matches = countMatches(g.visual.items, 2);
      expect(g.misses, matches);
      expect(g.correctRejections, 18 - matches);
      expect(g.passed, g.accuracy >= nbPassAccuracy);
    });

    test('двойной поток: итог по ХУДШЕМУ потоку, а не среднему', () {
      final g = game(modality: NbModality.dual);
      while (g.next()) {
        if (g.isVisualMatch) g.pressVisual();   // клетки — идеально, буквы — молчание
        g.closeTrial();
      }
      expect(g.accuracy, 100);
      expect(g.audioAccuracy, lessThan(100));
      expect(g.combinedAccuracy, g.audioAccuracy);
      expect(g.letter, isNull, reason: 'после конца партии буквы нет');
    });

    test('разброс паузы: ±15 %, не больше 200 мс и не меньше 300 мс', () {
      expect(jitteredGapMs(1100, () => 0.5), 1100);
      expect(jitteredGapMs(1100, () => 0.0), 1100 - 165);
      expect(jitteredGapMs(3900, () => 0.999999), 4100);
      expect(jitteredGapMs(300, () => 0.0), 300);
    });
  });

  test('live depth and match hint have templates in all 12 languages', () {
    for (final lang in const [
      'ru', 'en', 'es', 'de', 'zh', 'hi', 'pt', 'fr', 'it', 'ja', 'ko', 'ar',
    ]) {
      final dict = jsonDecode(
        File('assets/l10n/$lang.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      expect(dict['nBackStepsBack'], contains('{n}'), reason: lang);
      expect(dict['nBackMatchWhenSame'], contains('{match}'), reason: lang);
    }
  });

  /// Справка двойного потока называет кнопки так, как они подписаны на экране
  /// (`suiteModeSimon` и `label_sound`), во всех 12 языках: подсказка в партии, правило
  /// уровня и его пример. Висели «👁 Position» и «🔊 Sound», когда на кнопке уже «Позиция».
  test('🔴 подсказка и правило двойного потока называют кнопки их подписями — 12 языков', () {
    final bad = <String>[];
    for (final lang in const ['ru', 'en', 'es', 'de', 'zh', 'hi', 'pt', 'fr', 'it', 'ja', 'ko', 'ar']) {
      final d = jsonDecode(File('assets/l10n/$lang.json').readAsStringSync()) as Map<String, dynamic>;
      final buttons = [d['suiteModeSimon'] as String, d['label_sound'] as String];
      for (final key in const ['nBackDualHint', 'lr_n_back_dual_rule', 'lr_n_back_dual_example']) {
        final text = d[key] as String;
        for (final b in buttons) {
          if (!text.contains(b)) bad.add('$lang.$key без «$b»');
        }
        if (lang != 'en' && text.contains('Sound')) bad.add('$lang.$key: «Sound»');
      }
    }
    expect(bad, isEmpty);
  });
  test('grid grows on its own step and generator uses every position', () {
    for (final entry in {1: 3, 7: 9, 8: 9, 9: 3, 15: 9, 16: 3, 43: 9, 44: 3}.entries) {
      expect(NbLevelParams.gridSizeFor(entry.key), entry.value);
    }
    for (final level in [10, 17, 24, 31, 38]) {
      final before = NbLevelParams.of(level - 1), after = NbLevelParams.of(level);
      expect([after.n, after.showMs, after.gapMs, after.lureRate],
          [before.n, before.showMs, before.gapMs, before.lureRate]);
    }
    for (final side in [3, 4, 5, 7, 9]) {
      final seen = <int>{};
      var state = 123;
      double rng() { state = (state * 9301 + 49297) % 233280; return state / 233280; }
      for (var i = 0; i < 100; i++) {
        final game = NbackGame(n: 3, trials: 20, modality: NbModality.single, gridSize: side, rng: rng);
        seen.addAll(game.visual.items);
        expect(game.visual.items, everyElement(inInclusiveRange(0, side * side - 1)));
        expect(countMatchesVar(game.visual.items, game.plan), game.visual.matchAt.length);
      }
      expect(seen.length, side * side);
    }
  });

  test('L41–43 switch depth faster without changing timing', () {
    final base = NbLevelParams.of(40);
    for (final entry in {41: 3, 42: 2, 43: 1}.entries) {
      final p = NbLevelParams.of(entry.key);
      expect(p.switchEvery, entry.value);
      expect([p.n, p.modality, p.showMs, p.gapMs, p.lureRate],
          [base.n, base.modality, base.showMs, base.gapMs, base.lureRate]);
    }
    expect(NbLevelParams.of(41).gridSize, 7);
    expect(NbLevelParams.of(42).gridSize, 8);
    expect(NbLevelParams.of(43).gridSize, 9);
    expect(nbPlanFor(8, 6, 1), [6, 5, 6, 5, 6, 5, 6, 5]);
    expect(NbLevelParams.of(44).gapMs, greaterThan(base.gapMs));
  });

  test('2N lures appear without being scored as matches', () {
    expect(NbLevelParams.of(44).farLures, isFalse);
    expect(NbLevelParams.of(45).farLures, isTrue);
    expect(NbLevelParams.of(45).gapMs, NbLevelParams.of(44).gapMs);
    var far = 0;
    for (var seed = 0; seed < 100; seed++) {
      final game = NbackGame(n: 6, trials: 20, modality: NbModality.dual,
          gridSize: 9, switchEvery: 1, lureRate: .45, farLures: true, rng: Random(seed).nextDouble);
      for (var trial = 0; trial < game.trials; trial++) {
        game.next();
        final n = game.nHere;
        if (trial >= 2 * n && game.visual.lureAt.contains(trial) &&
            game.visual.items[trial] == game.visual.items[trial - 2 * n]) {
          expect(game.isVisualMatch, isFalse);
          expect(game.pressVisual(), NbPress.falseAlarm);
        }
        game.closeTrial();
      }
      for (final seq in [game.visual, game.audio]) {
        expect(countMatchesVar(seq.items, game.plan), seq.matchAt.length);
        expect(countLuresVar(seq.items, game.plan, true), seq.lureAt.length);
        for (final i in seq.lureAt) {
          final n = game.plan[i];
          expect(seq.items[i] == seq.items[i - n], isFalse);
          if (i >= 2 * n && seq.items[i] == seq.items[i - 2 * n] &&
              (i < n - 1 || seq.items[i] != seq.items[i - (n - 1)]) &&
              (i < n + 1 || seq.items[i] != seq.items[i - (n + 1)])) { far++; }
        }
      }
    }
    expect(far, greaterThan(0));
  });

  test('color stream is independent and scores its own matches', () {
    var visualAndColorDiffer = 0;
    for (var seed = 0; seed < 100; seed++) {
      final game = NbackGame(n: 2, trials: 20, modality: NbModality.dual,
          gridSize: 3, colorEnabled: true, lureRate: .3, rng: Random(seed).nextDouble);
      final sequence = game.color!;
      expect(sequence.items, everyElement(inInclusiveRange(0, nbColorCount - 1)));
      expect(countMatchesVar(sequence.items, game.plan), sequence.matchAt.length);
      expect(countLuresVar(sequence.items, game.plan), sequence.lureAt.length);
      for (var trial = 0; trial < game.trials; trial++) {
        expect(game.next(), isTrue);
        if (game.canMatch && game.isVisualMatch != game.isColorMatch) visualAndColorDiffer++;
        if (game.isVisualMatch) expect(game.pressVisual(), NbPress.hit);
        if (game.isAudioMatch) expect(game.pressAudio(), NbPress.hit);
        if (game.isColorMatch) expect(game.pressColor(), NbPress.hit);
        game.closeTrial();
      }
      expect(game.colorAccuracy, 100);
      expect(game.combinedAccuracy, 100);
    }
    expect(visualAndColorDiffer, greaterThan(0));
    final ordinary = NbackGame(n: 1, trials: 20, modality: NbModality.single);
    expect(ordinary.color, isNull);
    expect(ordinary.pressColor(), NbPress.ignored);
  });

  test('color stream keeps match and lure counts at maximum depth', () {
    for (var seed = 0; seed < 100; seed++) {
      final game = NbackGame(n: 6, trials: 20, modality: NbModality.dual,
          gridSize: 9, colorEnabled: true, lureRate: .45, farLures: true,
          switchEvery: 1, rng: Random(seed).nextDouble);
      expect(countMatchesVar(game.color!.items, game.plan), game.color!.matchAt.length, reason: 'seed $seed');
      expect(countLuresVar(game.color!.items, game.plan, true), game.color!.lureAt.length, reason: 'seed $seed');
    }
  });

  test('two position streams never overlap and score independently', () {
    var disagreements = 0;
    for (final config in [(3, 1, false), (3, 6, true), (9, 6, true)]) {
      for (var seed = 0; seed < 100; seed++) {
        final game = NbackGame(n: config.$2, trials: 20, modality: NbModality.single,
            gridSize: config.$1, multiEnabled: true, farLures: config.$3,
            switchEvery: config.$2 > 1 ? 1 : null, rng: Random(seed).nextDouble);
        final second = game.secondVisual!;
        expect(countMatchesVar(second.items, game.plan), second.matchAt.length);
        expect(countLuresVar(second.items, game.plan, config.$3), second.lureAt.length);
        for (var trial = 0; trial < game.trials; trial++) {
          expect(game.next(), isTrue);
          expect(game.cell, isNot(game.secondCell));
          if (game.canMatch && game.isVisualMatch != game.isSecondMatch) disagreements++;
          if (game.isVisualMatch) expect(game.pressVisual(), NbPress.hit);
          if (game.isSecondMatch) expect(game.pressSecond(), NbPress.hit);
          game.closeTrial();
        }
        expect(game.accuracy, 100);
        expect(game.secondAccuracy, 100);
        expect(game.combinedAccuracy, 100);
      }
    }
    expect(disagreements, greaterThan(0));
  });

  test('two-object positions remain distinct even with a constant random source', () {
    final g = NbackGame(n: 1, trials: 20, modality: NbModality.single, gridSize: 3,
        multiEnabled: true, rng: () => 0.0);
    expect(List.generate(g.trials, (i) => g.visual.items[i] != g.secondVisual!.items[i]), everyElement(isTrue));
    expect(countMatchesVar(g.secondVisual!.items, g.plan), g.secondVisual!.matchAt.length);
  });

  test('cross-modal matching compares each channel against the other N steps back', () {
    var directionsDiffer = 0;
    for (final n in [1, 2, 6]) {
      for (var seed = 0; seed < 100; seed++) {
        final game = NbackGame(n: n, trials: 20, modality: NbModality.dual,
            crossEnabled: true, switchEvery: n > 1 ? 1 : null, rng: Random(seed).nextDouble);
        var visualMatches = 0, audioMatches = 0;
        for (var trial = 0; trial < game.trials; trial++) {
          expect(game.next(), isTrue);
          expect(game.visualLetter, nbAudioLetters[game.visual.items[trial]]);
          expect(game.letter, nbAudioLetters[game.audio.items[trial]]);
          if (game.canMatch) {
            final compare = trial - game.nHere;
            final v = game.visual.items[trial] == game.audio.items[compare];
            final a = game.audio.items[trial] == game.visual.items[compare];
            expect(game.isVisualMatch, v);
            expect(game.isAudioMatch, a);
            if (v != a) directionsDiffer++;
            if (v) { visualMatches++; expect(game.pressVisual(), NbPress.hit); }
            if (a) { audioMatches++; expect(game.pressAudio(), NbPress.hit); }
          }
          game.closeTrial();
        }
        expect(visualMatches, game.visual.matchAt.length);
        expect(audioMatches, game.audio.matchAt.length);
        expect(game.accuracy, 100);
        expect(game.audioAccuracy, 100);
      }
    }
    expect(directionsDiffer, greaterThan(0));
    expect(() => NbackGame(n: 1, trials: 20, modality: NbModality.single, crossEnabled: true), throwsArgumentError);
  });

  test('reverse-block comparison follows the preceding block backwards', () {
    expect([for (var i = 0; i < 9; i++) nbReverseTargetIndex(i, 3)],
        [null, null, null, 2, 1, 0, 5, 4, 3]);
    var differsFromNormal = 0;
    for (final n in [2, 3, 6]) {
      for (var seed = 0; seed < 100; seed++) {
        final game = NbackGame(n: n, trials: 20, modality: NbModality.single,
            reverseEnabled: true, rng: Random(seed).nextDouble);
        var matches = 0;
        for (var i = 0; i < game.trials; i++) {
          expect(game.next(), isTrue);
          final ref = nbReverseTargetIndex(i, n);
          final expected = ref != null && game.visual.items[i] == game.visual.items[ref];
          expect(game.isVisualMatch, expected);
          if (i >= n && expected != (game.visual.items[i] == game.visual.items[i - n])) differsFromNormal++;
          if (expected) { matches++; expect(game.pressVisual(), NbPress.hit); }
          game.closeTrial();
        }
        expect(matches, game.visual.matchAt.length);
        expect(game.accuracy, 100);
      }
    }
    expect(differsFromNormal, greaterThan(0));
    expect(() => NbackGame(n: 1, trials: 20, modality: NbModality.single, reverseEnabled: true), throwsArgumentError);
  });

  test('arithmetic uses prior operand in order and offers unique shuffled choices', () {
    var negative = 0;
    final ranks = <int>{};
    for (final n in [1, 2, 6]) {
      for (var seed = 0; seed < 100; seed++) {
        final g = NbArithmeticGame(n: n, trials: 20, rng: Random(seed).nextDouble);
        for (var i = 0; i < n; i++) { g.next(); expect(g.canAnswer, isFalse); }
        g.next();
        while (!g.finished) {
          final i = g.index;
          final expected = (i - n).isEven ? g.values[i - n] + g.values[i] : g.values[i - n] - g.values[i];
          expect(g.correct, expected);
          expect(g.choices.toSet().length, 4);
          expect(g.choices, contains(expected));
          ranks.add((g.choices.toList()..sort()).indexOf(expected));
          if (expected < 0) negative++;
          g.answer(expected);
        }
        expect(g.correctCount, 20 - n);
      }
    }
    expect(negative, greaterThan(0));
    expect(ranks.length, greaterThan(1));
  });

  test('two-object generator handles the previously failing long block', () {
    final g = NbackGame(n: 5, trials: 30, modality: NbModality.single, gridSize: 3,
        multiEnabled: true, farLures: true, switchEvery: 4, rng: Random(31).nextDouble);
    expect(List.generate(g.trials, (i) => g.visual.items[i] != g.secondVisual!.items[i]), everyElement(isTrue));
    expect(countMatchesVar(g.secondVisual!.items, g.plan), g.secondVisual!.matchAt.length);
    expect(countLuresVar(g.secondVisual!.items, g.plan, true), g.secondVisual!.lureAt.length);
  });

  test('shape stream keeps nine identities independent of the spatial grid', () {
    final game = NbackGame(
      n: 2,
      trials: 30,
      modality: NbModality.single,
      gridSize: 7,
      shapeEnabled: true,
      rng: Random(19).nextDouble,
    );
    expect(game.gridSize, 7);
    expect(game.visual.items, everyElement(inInclusiveRange(0, 8)));
    expect(game.visual.items.toSet().length, greaterThan(1));
    expect(
      countMatchesVar(game.visual.items, game.plan),
      game.visual.matchAt.length,
    );
  });
}
