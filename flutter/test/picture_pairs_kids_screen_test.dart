import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/setup_controls.dart';
import 'package:psygames_flutter/games/picture_pairs/model.dart';
import 'package:psygames_flutter/games/picture_pairs/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 🧸 «ПАРНЫЕ КАРТИНКИ», РЕЖИМ «МАЛЫШИ» — НАЖАТИЯМИ (задача cd9685ec, движок MindLab «Пары»).
///
/// За ребёнка играет проба с идеальной памятью, открывающая карты по порядку, — это ровно
/// стратегия эталона [idealMemoryMoves]: её ходы равны идеальным, эффективность 1, три звезды.
void main() {
  late SharedState state;
  final sent = <Map<String, dynamic>>[];
  final themesJson = jsonDecode(File('assets/pairs/themes.json').readAsStringSync()) as Map<String, dynamic>;
  final sprites = (themesJson['sprites'] as Map<String, dynamic>)['brain'] as List;
  final theme = PairsTheme.fromJson(themesJson, 'nzt48');
  const resumeKey = 'psygames_resume_picture_pairs___shared__';
  const levelKey = 'psygames_picture_pairs_level___shared__';
  const kidsKey = 'psygames_picture_pairs_kids_step___shared__';
  const kidsStarsKey = 'psygames_picture_pairs_kids_stars___shared__';

  setUpAll(() async => L.load('ru'));

  tearDown(() {
    gameWallMs = () => DateTime.now().millisecondsSinceEpoch;
    GamePreset.clear();
    SessionReport.sink = null;
  });

  Future<void> boot(WidgetTester tester, {
    int level = 5,
    int? kidsStep,
    String? profile,
    Brightness? brightness,
  }) async {
    gameWallMs = () => tester.binding.clock.now().millisecondsSinceEpoch;
    SharedPreferences.setMockInitialValues({
      levelKey: '$level',
      'psygames_active_profile': ?profile,
      if (kidsStep != null)
        'psygames_picture_pairs_kids_step___shared__': '$kidsStep',
    });
    state = await SharedState.open();
    sent.clear();
    SessionReport.sink = (json) async => sent.add(jsonDecode(json) as Map<String, dynamic>);
    await tester.pumpWidget(MaterialApp(
      theme: brightness == null ? null : appShellTheme(
        state,
        templateOverride: UiTemplate.aurora,
        brightness: brightness,
      ),
      home: PicturePairsScreen(key: UniqueKey(), state: state, rnd: Random(5), theme: theme),
    ));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  }

  int cardCount() => find.byWidgetPredicate((w) => w.key is ValueKey<String> &&
      (w.key! as ValueKey<String>).value.startsWith('карта')).evaluate().length;

  testWidgets('opening Picture Pairs in the kids profile selects Kids', (tester) async {
    await boot(tester, profile: 'kids');
    expect(find.byKey(const Key('pp-kids-step')), findsOneWidget);
    expect(cardCount(), 0, reason: 'still on the settings screen, not autostarted');
    await leave(tester);
  });

  testWidgets('preschool playlist selects Kids without autostart', (tester) async {
    GamePreset.set({'pairsMode': 'kids'});
    await boot(tester, profile: 'preschool');
    expect(find.byKey(const Key('pp-kids-step')), findsOneWidget);
    expect(tester.widget<ChoiceChip>(find.byKey(const Key('pp-mode-kids'))).selected, isTrue);
    expect(cardCount(), 0);
    await leave(tester);
  });

  testWidgets('school-age playlist selects Levels despite the legacy Kids default', (tester) async {
    GamePreset.set({'pairsMode': 'levels'});
    await boot(tester, profile: 'kids');
    expect(tester.widget<ChoiceChip>(find.byKey(const Key('pp-mode-levels'))).selected, isTrue);
    expect(find.byKey(const Key('pp-kids-step')), findsNothing);
    expect(cardCount(), 0);
    await leave(tester);
  });

  /// Что видно на открытой карте: картинка и, у жёлтого двойника, ещё карточка — как номер
  /// карты в модели ([pairsSpriteOf], [pairsIsTwin]). Закрытая — −1.
  int face(WidgetTester tester, int i, {String prefix = ''}) {
    final f = find.byKey(Key('$prefixлицо$i'));
    if (f.evaluate().isEmpty) return -1;
    final img = tester.widget<Image>(find.descendant(of: f, matching: find.byType(Image)));
    final yellow = (tester.widget<Container>(f).decoration! as BoxDecoration).color == pairsTwinColor;
    return sprites.indexOf((img.image as AssetImage).assetName) + (yellow ? pairsSpriteCount : 0);
  }

  bool hud(String key) => find
      .byWidgetPredicate((w) => w is Semantics && (w.properties.label ?? '').startsWith('${L.t(key)}: '))
      .evaluate()
      .isNotEmpty;

  testWidgets('preschool workout starts the first Kids field despite older progress', (tester) async {
    GamePreset.set({
      'wu': '1', 'preschoolWarmup': '1', 'level': '1', 'pairsMode': 'kids',
    });
    await boot(tester, profile: 'preschool', kidsStep: 5);
    expect(cardCount(), pairsKidsSteps.first.pairs * 2);
    expect(hud('time'), isFalse);
    expect(state.get(kidsKey), '5');
    await leave(tester);
  });

  Future<void> open(WidgetTester tester, int i) async {
    await tester.ensureVisible(find.byKey(Key('карта$i')));
    await tester.tap(find.byKey(Key('карта$i')));
    await tester.pump(const Duration(milliseconds: 16));
  }

  /// Идеальная память по порядку мест: известная пара — снять; иначе первая незнакомая, к ней
  /// известная пара или следующая незнакомая. Ровно стратегия эталона.
  Future<int> playIdeal(WidgetTester tester) async {
    final seen = <int, int>{};
    var moves = 0;
    bool closed(int i) => face(tester, i) < 0;
    while (find.byKey(const Key('pp-kids-stars')).evaluate().isEmpty &&
        find.byKey(const Key('level-victory-celebration')).evaluate().isEmpty) {
      final n = cardCount();
      final known = <int, List<int>>{};
      for (final e in seen.entries) {
        if (closed(e.key)) known.putIfAbsent(e.value, () => []).add(e.key);
      }
      final pair = known.values.where((v) => v.length >= 2).firstOrNull;
      int a;
      int b;
      if (pair != null) {
        a = pair[0];
        b = pair[1];
        await open(tester, a);
      } else {
        a = List.generate(n, (i) => i).firstWhere((i) => closed(i) && !seen.containsKey(i));
        await open(tester, a);
        seen[a] = face(tester, a);
        final mate = seen.entries.where((e) => e.key != a && e.value == seen[a] && closed(e.key)).firstOrNull;
        b = mate?.key ?? List.generate(n, (i) => i).firstWhere((i) => closed(i) && !seen.containsKey(i));
      }
      await open(tester, b);
      seen[b] = face(tester, b);
      moves++;
      await tester.pump(const Duration(milliseconds: 900));
      if (moves > 200) fail('партия не кончилась за 200 ходов');
    }
    return moves;
  }

  testWidgets('🔴 «Малыши»: ступень 1 — 4 пары без показа и без часов; идеальная игра — три звезды и ступень 2',
      (tester) async {
    await boot(tester);
    await tapSetupControl(tester, find.text(L.t('pairsModeKids')));
    await tester.pump();
    expect(tester.widget<Text>(find.byKey(const Key('pp-kids-step'))).data,
        L.t('pairsKidsStep').replaceAll('{n}', '1').replaceAll('{m}', '${pairsKidsSteps.length}').replaceAll('{p}', '4'));
    await tester.tap(find.byKey(const Key('pp-start')));
    await tester.pump();
    expect(cardCount(), 8, reason: 'ступень 1 — четыре пары');
    expect([for (var i = 0; i < 8; i++) face(tester, i)].every((s) => s < 0), isTrue, reason: 'показа нет');
    expect(hud('time'), isFalse, reason: 'часов у «Малышей» нет');
    expect(hud('level'), isFalse, reason: 'лестницы тоже');

    final moves = await playIdeal(tester);
    expect(tester.widget<LevelAwardStars>(find.byKey(const Key('pp-kids-stars'))).earned, 3);
    expect(find.byKey(const Key('pp-kids-up')), findsOneWidget, reason: 'объявлена новая ступень');
    expect(state.get(kidsKey), '1', reason: 'ступень сохранена у профиля');
    expect(state.get(kidsStarsKey), '{"1":3}', reason: 'звёзды записаны для пройденной ступени');
    final result = tester.widget<LevelResult>(find.byType(LevelResult));
    expect(result.recordedJourney?.unlock, (from: 1, to: 2, stars: 3));
    expect(state.get(levelKey), '5', reason: 'лестница уровней не тронута');
    expect(state.get(resumeKey), isNull, reason: 'снимком «Малыши» не пишутся');
    final s = sent.single;
    final d = s['details'] as Map;
    expect('${s['mode']} / ${s['difficulty']} / ступень ${d['step']} / звёзд ${d['stars']}', 'kids / 4 pairs / ступень 1 / звёзд 3');
    expect(d['moves'], moves);
    expect(d['ideal_moves'], moves, reason: 'стратегия пробы — ровно эталон');
    expect(d['efficiency'], 1.0);

    await tester.tap(find.byKey(const Key('level-result-settings')));
    await tester.pump();
    expect(tester.widget<Text>(find.byKey(const Key('pp-kids-step'))).data,
        L.t('pairsKidsStep').replaceAll('{n}', '2').replaceAll('{m}', '${pairsKidsSteps.length}').replaceAll('{p}', '8'));
    expect(find.byKey(const Key('setup-level-stars-1')), findsOneWidget);
    await tapSetupControl(tester, find.byKey(const Key('level-node-1')));
    await tester.pump();
    expect(state.get(kidsKey), '1', reason: 'выбор переигровки не откатывает ступень');
    await tester.tap(find.byKey(const Key('pp-start')));
    await tester.pump();
    expect(cardCount(), 8, reason: 'выбор запускает ту же пройденную ступень');
    await playIdeal(tester);
    expect(state.get(kidsKey), '1');
    expect(state.get(kidsStarsKey), '{"1":3}');
    expect(find.byKey(const Key('pp-kids-up')), findsNothing);
    expect(tester.widget<LevelResult>(find.byType(LevelResult)).recordedJourney, isNull);
    await leave(tester);
  });

  testWidgets('ступень берётся из профиля: третья — 12 пар', (tester) async {
    await boot(tester, kidsStep: 2);
    await tapSetupControl(tester, find.text(L.t('pairsModeKids')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('pp-start')));
    await tester.pump();
    expect(cardCount(), 24);
    await leave(tester);
  });

  testWidgets('🔴 ступень 4 — похожие пары: правило и образец ДО партии, идеальная игра различает цвет — три звезды', (
    tester,
  ) async {
    await boot(tester, kidsStep: 3);
    await tapSetupControl(tester, find.text(L.t('pairsModeKids')));
    await tester.pump();
    expect(
      tester.widget<Text>(find.byKey(const Key('pp-kids-step'))).data,
      L.t('pairsKidsStep').replaceAll('{n}', '4').replaceAll('{m}', '${pairsKidsSteps.length}').replaceAll('{p}', '12'),
    );
    expect(tester.widget<Text>(find.byKey(const Key('pp-kids-twins'))).data, L.t('pairsKidsTwins'));
    // Образец — карты самой игры: одна картинка на обычной и на жёлтой карточке.
    final plain = face(tester, 0, prefix: 'twin-');
    final twin = face(tester, pairsSpriteCount, prefix: 'twin-');
    expect(
      '${pairsIsTwin(plain)} ${pairsIsTwin(twin)} ${pairsSpriteOf(plain) == pairsSpriteOf(twin)}',
      'false true true',
    );

    await tester.tap(find.byKey(const Key('pp-start')));
    await tester.pump();
    expect(cardCount(), 24, reason: 'двенадцать пар');
    final moves = await playIdeal(tester);
    expect(tester.widget<LevelAwardStars>(find.byKey(const Key('pp-kids-stars'))).earned, 3);
    final d = sent.single['details'] as Map;
    expect(
      'ступень ${d['step']} · пар ${d['pairs']} · жёлтых ${d['twins']} · ходов ${d['moves'] == moves} · '
          'идеально ${d['ideal_moves'] == moves}',
      'ступень 4 · пар 12 · жёлтых 2 · ходов true · идеально true',
    );
    await leave(tester);
  });

  testWidgets('🔴 жёлтый двойник — другая пара: обычная и жёлтая карта одной картинки закрываются промахом', (
    tester,
  ) async {
    await boot(tester, kidsStep: 5);
    await tapSetupControl(tester, find.text(L.t('pairsModeKids')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('pp-start')));
    await tester.pump();
    // Разведка парами мест подряд, пока не увидены обычная и жёлтая карта одной картинки.
    final seen = <int, int>{};
    (int, int)? couple() {
      for (final a in seen.entries) {
        for (final b in seen.entries) {
          if (!pairsIsTwin(a.value) &&
              b.value == a.value + pairsSpriteCount &&
              face(tester, a.key) < 0 &&
              face(tester, b.key) < 0) {
            return (a.key, b.key);
          }
        }
      }
      return null;
    }

    for (var i = 0; couple() == null; i += 2) {
      if (i + 1 >= cardCount()) fail('за проход по полю двойник не встретился');
      for (final j in [i, i + 1]) {
        if (face(tester, j) < 0) {
          await open(tester, j);
          seen[j] = face(tester, j);
        }
      }
      await tester.pump(const Duration(milliseconds: 900));
    }
    final (a, b) = couple()!;
    final matchedBefore = find
        .byWidgetPredicate((w) => w is Container && (w.decoration as BoxDecoration?)?.color == const Color(0xFF22C55E))
        .evaluate()
        .length;
    await open(tester, a);
    await open(tester, b);
    await tester.pump(const Duration(milliseconds: 900));
    expect(
      '${face(tester, a)} ${face(tester, b)}',
      '-1 -1',
      reason: 'картинка одна, карточки разные — промах, обе закрылись',
    );
    final matchedAfter = find
        .byWidgetPredicate((w) => w is Container && (w.decoration as BoxDecoration?)?.color == const Color(0xFF22C55E))
        .evaluate()
        .length;
    expect(matchedAfter, matchedBefore, reason: 'ничего не собрано');
    await leave(tester);
  });

  testWidgets('🔴 четыре режима фишками на 360×640: все в окне, «Начать» видна', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await boot(tester);
    for (final m in PairsMode.values) {
      final r = tester.getRect(find.byKey(Key('pp-mode-${m.name}')));
      expect(r.left >= 0 && r.right <= 360, isTrue, reason: '${m.name}: $r');
    }
    await tapSetupControl(tester, find.text(L.t('pairsModeKids')));
    await tester.pump();
    expect(tester.getRect(find.byKey(const Key('pp-start'))).bottom, lessThanOrEqualTo(640.0));
    await leave(tester);
  });

  testWidgets('🔴 ступень с похожими парами на 360×640: правило и образец не выталкивают «Начать»', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await boot(tester, kidsStep: pairsKidsSteps.length - 1);
    await tapSetupControl(tester, find.text(L.t('pairsModeKids')));
    await tester.pump();
    expect(find.byKey(const Key('pp-kids-twins')), findsOneWidget);
    expect(tester.getRect(find.byKey(const Key('pp-start'))).bottom, lessThanOrEqualTo(640.0));
    expect(tester.takeException(), isNull, reason: 'без переполнения');
    await tester.tap(find.byKey(const Key('pp-start')));
    await tester.pump();
    expect(cardCount(), 48, reason: 'последняя ступень — 24 пары');
    expect(tester.takeException(), isNull, reason: 'поле 48 карт без переполнения');
    await leave(tester);
  });

  for (final brightness in Brightness.values) {
    testWidgets('Kids profile ${brightness.name}: finishing all 24 pairs celebrates without level 10', (
      tester,
    ) async {
      LevelResult.effects = true;
      addTearDown(() => LevelResult.effects = false);
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final finalStep = pairsKidsSteps.length;
      await boot(
        tester, profile: 'kids', kidsStep: finalStep - 1, brightness: brightness,
      );
      await tester.tap(find.byKey(const Key('pp-start')));
      await tester.pump();
      expect(cardCount(), 48);
      expect(find.byKey(const Key('pp-kids-stars')), findsNothing);
      await playIdeal(tester);
      final sparks = find.byKey(const Key('level-result-sparks'));
      expect(sparks, findsOneWidget);
      expect(find.byKey(const Key('pp-kids-stars')), findsNothing);
      await tester.pumpAndSettle();
      expect(find.text(L.f('levelDone', {'n': '$finalStep'})), findsOneWidget);
      expect(sparks, findsNothing);
      expect(tester.widget<LevelAwardStars>(find.byKey(const Key('pp-kids-stars'))).earned, 3);
      expect(state.get('psygames_picture_pairs_kids_step___shared__'), '${finalStep - 1}');
      expect(state.get('psygames_picture_pairs_kids_stars___shared__'), '{"$finalStep":3}');
      await tester.pump(const Duration(seconds: 4));
      expect(find.byKey(const Key('level-advance-trail')), findsNothing);
      expect(find.byKey(const Key('level-result-open-map')), findsNothing);
      expect(find.byKey(const Key('pp-kids-up')), findsNothing);
      expect(find.byKey(const Key('level-result-next')).hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await leave(tester);
    });
  }
}
