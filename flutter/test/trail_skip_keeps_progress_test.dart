import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/span_hub/trail_credit.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/warmup_step_bridge.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 🔴 ГЕЙТ: ТРОПА НИКОГДА НЕ ОТКРЫВАЕТ ПРОЙДЕННОЕ (решение Дениса 02.01.2027).
///
/// В «Судоку» после 96-го уровня открылся второй. Чинили в одном месте, а «Конфликт внимания»
/// и «Объём памяти» после «Пропустить» так же отбрасывали к первым уровням. Поэтому правило
/// проверяется на ВСЕХ тропах приложения сразу: список берётся из `HybridApp.native`, новая
/// тропа попадает сюда сама.
///
/// Партию не играем: победу и пропуск подаём теми же вызовами, что и настоящая игра.

/// Кто ведёт личную очередь «Пропустить». Следующий шаг выбирает ОДИН код на все тропы
/// (Денис 02.01.2027: «генератор должен быть один»). Раздел объявляет задания, а не ведёт сам.
const _queueOwners = {
  'lib/shell/authored_hub_trail.dart',
  'lib/games/sudoku/screen.dart', // играет на своём экране: `sudoku_trail_queue_test.dart`
};

void main() {
  setUpAll(() => L.load('ru'));

  final trails = HybridApp.native.keys.where((route) => route.endsWith('-trail')).toList()..sort();

  test('каждая личная очередь известна этому гейту', () {
    final owners = {
      for (final file in Directory('lib').listSync(recursive: true).whereType<File>())
        if (file.path.endsWith('.dart') &&
            !file.path.endsWith('adaptive_trail_controller.dart') &&
            file.readAsStringSync().contains('AdaptiveTrailController('))
          file.path,
    };
    expect(owners, _queueOwners, reason: 'тропа ведёт себя сама: задания отдать в AuthoredHubTrail');
    expect(trails, hasLength(greaterThanOrEqualTo(12)));
  });

  final opened = <({String task, int position})>[];
  late SharedState state;
  var run = '';

  /// Тропа открыла новую партию — запомнить её задание и место в тропе.
  bool started() {
    final now = GamePreset.str('ladderRun');
    if (now.isEmpty || now == run) return false;
    run = now;
    opened.add((task: GamePreset.str('trailTask'), position: GamePreset.num('ladderLevel', 0)));
    return true;
  }

  Future<void> wait(WidgetTester t, bool Function() done) => t.runAsync(() async {
        for (var i = 0; i < 200 && !done(); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 8));
          await t.pump(const Duration(milliseconds: 60));
        }
      });

  Future<void> show(WidgetTester t, String route) async {
    rootBundle.clear();   // ответ из кэша прошлой пробы не приходит
    await t.pumpWidget(MaterialApp(home: HybridApp.native[route]!(state)));
    final map = find.byType(LevelSetupTrail, skipOffstage: false);
    await wait(t, () => map.evaluate().isNotEmpty);
    expect(map, findsOneWidget, reason: '$route: карта не открылась');
    await t.pump(const Duration(milliseconds: 400));
  }

  Future<void> open(WidgetTester t, String route, Map<String, Object> saved) async {
    opened.clear();
    run = '';
    GamePreset.clear();
    LevelLadder.newScreen();
    const audio = MethodChannel('com.ryanheise.just_audio.methods');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(audio, (_) async => <String, Object?>{});
    addTearDown(() => messenger.setMockMethodCallHandler(audio, null));
    final resolve = LevelTransition.resolve, delay = LevelTransition.closeDelay;
    LevelTransition.closeDelay = Duration.zero;
    LevelTransition.resolve = (_) => (_) => const Scaffold(body: SizedBox.expand());
    addTearDown(() {
      LevelTransition.resolve = resolve;
      LevelTransition.closeDelay = delay;
      GamePreset.clear();
    });
    SharedPreferences.setMockInitialValues({
      'language': 'ru',
      'psygames_active_profile': 'aurora',
      'psygames_sound_enabled': 'false',
      ...saved,
    });
    state = await SharedState.open();
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    await show(t, route);
  }

  Future<void> go(WidgetTester t, FutureOr<void> Function() action) async {
    final count = opened.length;
    await action();
    await wait(t, () => opened.length > count || started());
    await t.pump(const Duration(milliseconds: 400));
  }

  void win(WidgetTester t) {
    // Из игр «Объёма памяти» зачёт задания сдают только «Парные картинки», остальные — номер уровня.
    final task = opened.last.task;
    final source = task.startsWith('picture-pairs/') ? spanGuestCredit(state, task)?.task.source : null;
    if (source != null) {
      for (final e in find.byType(Scaffold, skipOffstage: false).evaluate()) {
        final report = LevelTransition.guestWinOf(e);
        if (report == null) continue;
        report(source, SavedLevelWin(level: GamePreset.num('lvl', 1), stars: 3));
        break;
      }
    }
    LevelLadder.reportOutcome(true, stars: 3);
  }

  void skip(WidgetTester t) =>
      t.widgetList<WarmupSkipScope>(find.byType(WarmupSkipScope, skipOffstage: false)).last.onSkip();

  Finder startOf(String route) {
    final named = find.byKey(Key(switch (route) {
      '/games/words-trail' => 'language-trail-start',
      '/games/spatial-trail' => 'rotation-trail-resume',
      '/games/span-trail' => 'span-trail-start',
      '/games/attention-trail' => 'attention-trail-start',
      _ => 'authored-trail-start',
    }));
    return named.evaluate().isEmpty ? find.byKey(const Key('game-start-face')) : named;
  }

  for (final route in trails) {
    testWidgets('$route: после «Пропустить» пройденное не открывается снова', (t) async {
      await open(t, route, const {});
      await go(t, () => t.tap(startOf(route)));
      expect(opened, hasLength(1), reason: '$route: партия не началась');
      final passed = <String>[];
      for (final action in [win, win, win, skip, win, win, skip, win]) {
        final task = opened.last.task, count = opened.length;
        if (action == win) passed.add(task);
        await go(t, () => action(t));
        expect(opened.length, greaterThan(count), reason: '$route: тропа остановилась, партии $opened');
        expect(passed, isNot(contains(opened.last.task)), reason: '$route: снова пройденное, партии $opened');
      }
      // Вышел, вернулся, нажал «Начать»: пройденное по личной очереди тоже позади.
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
      GamePreset.clear();
      await show(t, route);
      for (var i = 0; i < 4; i++) {
        final count = opened.length;
        final task = opened.last.task;
        if (i > 0) passed.add(task);
        await go(t, () => i == 0 ? t.tap(startOf(route)) : win(t));
        expect(opened.length, greaterThan(count), reason: '$route: второй заход остановился, партии $opened');
        expect(passed, isNot(contains(opened.last.task)), reason: '$route: второй заход открыл пройденное, партии $opened');
      }
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    });
  }

  // Случайный, но повторяемый ход: победы, пропуски, выходы и возвраты в любом порядке.
  for (final route in trails) {
    for (final seed in [1, 2]) {
      testWidgets('$route: случайный ход $seed — пройденное не открывается', (t) async {
        await open(t, route, const {});
        final random = Random(seed), passed = <String>{}, moves = <String>[];
        int total() => t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail, skipOffstage: false)).last;
        final last = total();
        var playing = false;
        for (var i = 0; i < 18 && passed.length < last - 1; i++) {
          final count = opened.length, dice = random.nextDouble();
          if (!playing) {
            moves.add('начать');
            await go(t, () => t.tap(startOf(route)));
            playing = true;
          } else if (dice < .55) {
            final task = opened.last.task;
            passed.add(task);
            moves.add('победа');
            await go(t, () => win(t));
          } else if (dice < .82) {
            moves.add('пропуск');
            await go(t, () => skip(t));
          } else {
            moves.add('выход');
            await t.pumpWidget(const SizedBox());
            await t.pump(const Duration(seconds: 5));
            GamePreset.clear();
            await show(t, route);
            playing = false;
            continue;
          }
          final story = '$route, ход $moves, партии $opened';
          expect(opened.length, greaterThan(count), reason: 'тропа остановилась: $story');
          expect(passed, isNot(contains(opened.last.task)), reason: 'открыто пройденное: $story');
        }
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 5));
      });
    }
  }

  // Переиграл старый уровень, вышел на середине: тропа стоит там же, где стояла.
  for (final route in trails) {
    testWidgets('$route: недоигранная переигровка не возвращает на старый уровень', (t) async {
      await open(t, route, const {});
      await go(t, () => t.tap(startOf(route)));
      final passed = <String>[];
      for (var i = 0; i < 3; i++) {
        passed.add(opened.last.task);
        await go(t, () => win(t));
      }
      final host = GamePreset.str('ladderGame');
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
      GamePreset.clear();
      final board = base64Url.encode(utf8.encode(passed.first)).replaceAll('=', '');
      for (final game in ['trail_$host', 'span_timed', 'spatial_guest', 'puzzles_spatial']) {
        await ResumeStore(state, '${game}_$board', 1, profile: state.activeProfile).save({'events': <Object>[], 'elapsed': 1});
      }
      await show(t, route);
      final map = t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail, skipOffstage: false));
      expect(map.current, greaterThanOrEqualTo(4), reason: '$route: карта отошла назад, партии $opened');
      await go(t, () => t.tap(startOf(route)));
      expect(passed, isNot(contains(opened.last.task)), reason: '$route: открыто пройденное, партии $opened');
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    });
  }

  // Звёзды появились позже уровней: у давнего игрока уровень есть, а звёзд за него нет.
  for (final (route, game, level) in [
    ('/games/attention-trail', 'attention_trail', 12),
    ('/games/span-trail', 'span_grid_trail', 40),
  ]) {
    for (final firstStar in [0, level - 5]) {
      testWidgets('$route: давний игрок на $level-м, звёзды ${firstStar == 0 ? 'не сохранились' : 'с $firstStar-го'}', (t) async {
        await open(t, route, {
          'psygames_${game}_level___shared__': '$level',
          'psygames_${game}_best___shared__': '$level',
          if (firstStar > 0)
            'psygames_${game}_stars___shared__': jsonEncode({for (var n = firstStar; n < level; n++) '$n': 3}),
        });
        final map = t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail, skipOffstage: false));
        expect(map.current, level, reason: 'карта стоит на сохранённом уровне');
        await go(t, () => t.tap(startOf(route)));
        expect(opened.single.position, level);
        await go(t, () => skip(t));
        expect(opened, hasLength(2));
        expect(opened.last.position, greaterThan(level), reason: 'после «Пропустить» на $level-м открыт ${opened.last}');
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 5));
      });
    }
  }

  // Прогресс общий для всех профилей (Денис 16.12.2026).
  for (final route in trails) {
    testWidgets('$route: после смены профиля пройденное не открывается снова', (t) async {
      await open(t, route, const {});
      await go(t, () => t.tap(startOf(route)));
      await go(t, () => win(t));
      await go(t, () => win(t));
      final won = {for (final step in opened.take(2)) step.task};
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
      await state.set('psygames_active_profile', 'nzt48');
      GamePreset.clear();
      LevelLadder.newScreen();
      await show(t, route);
      await go(t, () => t.tap(startOf(route)));
      expect(won, isNot(contains(opened.last.task)), reason: 'в другом профиле снова открыт ${opened.last}');
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    });
  }
}
