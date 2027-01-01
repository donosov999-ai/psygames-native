import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/submarines/screen.dart';
import 'package:psygames_flutter/shell/first_entry_rules.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/game_pet.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_rules.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Правило само открывается при первом входе в игру — один раз (отзыв efaf5286 по «Морскому бою»).
void main() {
  const route = '/games/submarines';
  final window = find.byKey(const Key('game-rules'));
  late SharedState state;

  Future<void> boot(WidgetTester t, {String at = route, Map<String, String> preset = const {}}) async {
    SharedPreferences.setMockInitialValues({'psygames_active_profile': 'nzt48'});
    await t.runAsync(() async {
      await L.load('ru');
      await GameRules.load();
      state = await SharedState.open();
    });
    PetHost.bind(state, state, 'http://127.0.0.1:1', const AlwaysStoppedAnimation(0));
    GameRules.currentRoute = at;
    GamePreset.set(preset);
    addTearDown(() {
      PetHost.unbind(state);
      GameRules.currentRoute = null;
      GamePreset.clear();
    });
  }

  Future<void> show(WidgetTester t, Widget home) async {
    await t.pumpWidget(MaterialApp(home: home));
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 60));
    }
  }

  Widget shell({String level = '1', bool home = false}) => GameShell(
        key: UniqueKey(),
        title: 'Игра',
        hud: [HudItem(label: L.t('level'), value: level, icon: Icons.flag)],
        startAction: home ? GameStartAction(key: const Key('go'), onTap: () {}) : null,
        field: (_, _) => const SizedBox.expand(),
      );

  // Решение Дениса 01.01.2027: «Закрыть», «ПОНЯТНО», «Начать» на одном и том же окне.
  testWidgets('окно правил закрывается одной кнопкой «Понятно»: первый вход и справка', (t) async {
    await boot(t);
    for (final intro in [true, false]) {
      late BuildContext host;
      await t.pumpWidget(MaterialApp(home: Builder(builder: (context) {
        host = context;
        return const Scaffold();
      })));
      showGameRules(host, title: 'Игра', ruleText: 'Правило', intro: intro);
      await t.pumpAndSettle();
      expect(find.descendant(of: window, matching: find.text('Понятно')), findsOneWidget, reason: 'intro=$intro');
      await t.tap(find.text('Понятно'));
      await t.pumpAndSettle();
      expect(window, findsNothing);
    }
  });

  test('игра, которая рисует окно правил сама, закрывает его той же кнопкой', () {
    for (final (file, rule) in [
      ('lib/games/cats/screen.dart', "L.t('catsRuleTouch')"),
      ('lib/games/spatial_lab/screen.dart', "Key('правила-текст')"),
      ('lib/games/mental_rotation/screen.dart', 'prismReview() : reviewHint(kind)'),
      ('lib/games/sudoku/rule_help.dart', "Key('sudoku-rule-ok')"),
      ('lib/shell/level_rules.dart', "Key('level-rule-ok')"),
    ]) {
      final code = File(file).readAsStringSync();
      final at = code.indexOf(rule);
      expect(at, greaterThan(0), reason: file);
      expect(code.substring(at, at + 400), contains("L.t('btn_got_it')"), reason: file);
    }
  });

  testWidgets('🔴 «Морской бой»: первый вход говорит, что нажимать; второй — молчит', (t) async {
    await boot(t);
    await show(t, SubmarinesScreen(state: state));
    expect(window, findsOneWidget);
    expect(find.textContaining('Нажми на клетку'), findsOneWidget);
    expect(isGameHeld(), isTrue, reason: 'пока читают правило, часы партии стоят');

    await t.tap(find.byKey(const Key('game-rules-close')));
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 60));
    }
    expect(window, findsNothing);
    expect(isGameHeld(), isFalse, reason: 'окно закрыто — партия идёт');

    await show(t, const SizedBox());
    await show(t, SubmarinesScreen(state: state));
    expect(window, findsNothing);
  });

  testWidgets('первое окно — суть, а не вся справка: таблица уровней остаётся за «Правилами»', (t) async {
    await boot(t, at: '/games/schulte');
    await show(t, shell());
    final shown = t.widget<Text>(find.byKey(const Key('game-rules-text'))).data!;
    final full = L.t(GameRules.fullKeyFor('/games/schulte')!);
    expect(shown.length, lessThan(full.length));
    expect(shown.length, greaterThan(40));
    expect(shown.endsWith(':'), isFalse, reason: 'подводка к отрезанному списку');
  });

  testWidgets('🔴 у каждой головоломки полное правило, а не подпись карточки', (t) async {
    await boot(t);
    final modes = (jsonDecode(File('assets/puzzles/modes.json').readAsStringSync()) as Map).values.toList();
    expect(modes.length, greaterThan(35));
    for (final lang in ['ru', 'en', 'es', 'de', 'zh', 'hi', 'pt', 'fr', 'it', 'ja', 'ko', 'ar']) {
      final words = (jsonDecode(File('assets/l10n/$lang.json').readAsStringSync()) as Map).cast<String, String>();
      for (final m in modes.cast<Map<String, dynamic>>()) {
        final key = GameRules.fullKeyFor('/games/puzzles?mode=${m['engineName']}');
        expect(key, isNot(m['descKey']), reason: '${m['engineName']}: правило = подпись карточки');
        expect(words[key!], isNotEmpty, reason: '$lang/$key');
        expect(words[key], isNot(contains('puzzleSecond')), reason: '$lang/$key');
      }
    }
  });

  testWidgets('кто уже дальше первого уровня, окна не видит', (t) async {
    await boot(t);
    await show(t, shell(level: '7/20'));
    expect(window, findsNothing);
    expect(state.get(FirstEntryRules.seenKey(route)), '1');
  });

  testWidgets('ступень тропы: уровень назначила тропа, незнакомую игру объясняем', (t) async {
    await boot(t, preset: {'ladderGame': 'trail', 'lvl': '7', 'auto': '1'});
    await show(t, shell(level: '7'));
    expect(window, findsOneWidget);
  });

  testWidgets('развилка и меню тропы правил игры не показывают', (t) async {
    for (final at in ['/games/sudoku-hub', '/games/attention-conflict', '/games/span-trail']) {
      await boot(t, at: at);
      await show(t, shell());
      expect(window, findsNothing, reason: at);
    }
  });

  testWidgets('закрыли экран вместе с окном — часы не остаются на паузе', (t) async {
    await boot(t);
    await show(t, shell());
    expect(isGameHeld(), isTrue);
    await t.pumpWidget(const SizedBox());
    expect(isGameHeld(), isFalse);
  });

  test('правило режима — своё, а не подпись карточки', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await L.load('ru');
    await GameRules.load();
    expect(GameRules.fullKeyFor('/games/anagrams?mode=guess'), 'anagramGuessIntroDesc');
    expect(GameRules.introFor('/games/sudoku?mode=junior'), contains('зверь'));
    // Вступление без правила («классический тренажёр…») дополняется следующим абзацем.
    expect(GameRules.introFor('/games/n-back')!.length, greaterThan(100));
  });
}
