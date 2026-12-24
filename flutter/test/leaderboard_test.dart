import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/schulte/screen.dart';
import 'package:psygames_flutter/shell/app_look.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/friends_screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/gem_palette_material.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/leaderboard.dart';
import 'package:psygames_flutter/shell/leaderboard_panel.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/profiles.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/supabase_rpc.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Кадры снимаются только с `--dart-define=RANK_OUT=… --dart-define=RANK_FONTS=…`.
const _out = String.fromEnvironment('RANK_OUT');
const _fonts = String.fromEnvironment('RANK_FONTS');

/// Сервер-образец: хранит одно лучшее на доску, как настоящий. Сеть не трогается.
class _Server {
  bool online = true;
  final sent = <(String, num)>[];
  final all = <String, List<(String, num)>>{};
  final circle = <String, List<(String, num)>>{};
  final mine = <String, num>{};
  static const generated = 'Calm_Lynx_0999';
  String me = generated;

  Future<({int status, List<int> body})> call(Uri url, Map<String, String> headers, String body) async {
    if (!online) throw const SocketException('нет сети');
    final a = (jsonDecode(body) as Map).cast<String, Object?>();
    final game = a['p_game_id'] as String?;
    Object? data;
    switch (url.pathSegments.last) {
      case 'psygames_submit_score':
        sent.add((game!, a['p_score']! as num));
        mine[game] = a['p_score']! as num;
        data = {'ok': true, 'improved': true, 'player_name': me};
      case 'psygames_leaderboard_top':
        data = [
          // Настоящий сервер режет выдачу на 50 строках, сколько ни попроси.
          for (final r in [...?all[game], if (mine[game] case final v?) (me, v)].take(50)) {'player_name': r.$1, 'score': r.$2},
        ];
      case 'psygames_anon_name':
        data = me;
      case 'psygames_friends_top':
        data = [
          for (final r in [...?circle[game], if (mine[game] case final v?) (me, v)])
            {'f_id': r.$1, 'f_name': r.$1, 'score': r.$2, 'is_me': r.$1 == me},
        ];
    }
    return (status: 200, body: utf8.encode(jsonEncode(data)));
  }
}

const _level = RankBoard('schulte_table_level');

void main() {
  late SharedState state;
  late _Server server;
  late Leaderboard board;
  final boundary = GlobalKey();

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await L.load('ru');
    if (_out.isEmpty) return;
    await GemPaletteEngine.initialize();
    await (FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    final roboto = FontLoader('Roboto');
    for (final n in ['Regular', 'Medium', 'Bold', 'Black']) {
      roboto.addFont(Future.value(File('$_fonts/Roboto-$n.ttf').readAsBytesSync().buffer.asByteData()));
    }
    await roboto.load();
  });

  Future<void> boot({String profile = 'free', String mode = 'light', Map<String, Object> extra = const {}}) async {
    SharedPreferences.setMockInitialValues({
      uiTemplateKey: 'aurora_v1',
      AppLook.overrideKey: mode,
      'psygames_active_profile': profile,
      '${SharedState.prefix}language': 'ru',
      ...extra,
    });
    state = await SharedState.open();
    await AppLook.load(state);
    await Profiles.load();
    LevelLadder.newScreen();
    server = _Server();
    board = Leaderboard.bind(state, rpc: SupabaseRpc(state, transport: server.call));
    addTearDown(Leaderboard.unbind);
  }

  Future<LevelLadder> ladder([String id = 'schulte_table']) async {
    final l = LevelLadder(gameId: id, store: SharedLevelStore(state));
    await l.load();
    return l;
  }

  group('зачёт', () {
    test('засчитанный уровень уходит на доску уровня один раз', () async {
      await boot();
      final l = await ladder();
      await l.win(report: false);
      await pumpEventQueue();
      expect(server.sent, [('schulte_table_level', 1)]);
      await board.sync(_level);
      expect(server.sent, hasLength(1), reason: 'тот же рекорд второй раз не шлём');
    });

    test('зарядка и шаг тропы в таблицу не идут', () async {
      for (final params in [
        {'wu': '1'},
        {'wu': '1', 'progress': '1'},
        {'ladderGame': 'sudoku', 'ladderLevel': '3'},
      ]) {
        GamePreset.set(params);
        addTearDown(GamePreset.clear);
        await boot();
        final l = await ladder();
        await l.win(report: false);
        await pumpEventQueue();
        expect(server.sent, isEmpty, reason: '$params');
        expect(board.own(_level), isNull, reason: '$params');
      }
    });

    test('игра вне пилота ничего не отправляет', () async {
      await boot();
      final l = await ladder('corsi');
      await l.win(report: false);
      await pumpEventQueue();
      expect(server.sent, isEmpty);
    });

    test('детский профиль: рекорд на устройстве, на сервер ничего', () async {
      await boot(profile: 'kids');
      final l = await ladder();
      await l.win(report: false);
      await pumpEventQueue();
      expect(board.own(_level), 1);
      expect(server.sent, isEmpty);
    });

    test('без сети рекорд остаётся и уходит при следующем входе', () async {
      await boot();
      server.online = false;
      await board.record(_level, 7);
      expect(board.own(_level), 7);
      expect(await board.friends(_level), isNull);
      server.online = true;
      await board.friends(_level);
      expect(server.sent, [('schulte_table_level', 7)]);
    });

    test('прогресс до обновления — по звёздам, а не по достигнутому уровню', () async {
      await boot(extra: {'${SharedState.prefix}schulte_table_level___shared__': '20'});
      final l = await ladder();
      expect(await board.ownLevel(_level, l), isNull);
      await SharedLevelStore(state).writeStars('schulte_table', {12: 3});
      expect(await board.ownLevel(_level, l), 12);
    });

    test('время: меньше — лучше, неправдоподобное не пишется', () async {
      await boot();
      await board.record(schulteTimeBoard, 24.8);
      await board.record(schulteTimeBoard, 31.0);
      await board.record(schulteTimeBoard, 0.4);
      expect(board.own(schulteTimeBoard), 24.8);
      expect(server.sent, [('schulte_table_5x5', 24.8)]);
    });
  });

  group('места', () {
    test('порядок уровня и времени, свой ряд один', () async {
      await boot();
      server.all['schulte_table_level'] = [('A', 31), ('B', 9)];
      await board.record(_level, 12);
      final t = (await board.everyone(_level))!;
      expect([for (final r in t.rows) (r.place, r.score, r.me)], [(1, 31, false), (2, 12, true), (3, 9, false)]);
      server.all['schulte_table_5x5'] = [('A', 40), ('B', 20)];
      await board.record(schulteTimeBoard, 24.8);
      expect([for (final r in (await board.everyone(schulteTimeBoard))!.rows) r.score], [20, 24.8, 40]);
    });

    test('ниже пятидесятого — место не выдумывается', () async {
      await boot();
      server.all['schulte_table_level'] = [for (var i = 0; i < 50; i++) ('P$i', 150)];
      await board.record(_level, 3);
      final t = (await board.everyone(_level))!;
      expect(t.rows, hasLength(50));
      expect((t.mine!.place, t.mine!.score), (0, 3));
    });

    test('ник закрепили после отправки — свой ряд один', () async {
      await boot();
      server.all['schulte_table_level'] = [('A', 31)];
      await board.record(_level, 12);
      server.me = 'ODV999';
      final t = (await board.everyone(_level))!;
      expect([for (final r in t.rows) (r.place, r.score, r.me)], [(1, 31, false), (2, 12, true)]);
    });
  });

  Future<void> show(WidgetTester t, Widget Function() home, {String mode = 'light'}) async {
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: appShellTheme(state, brightness: mode == 'dark' ? Brightness.dark : Brightness.light),
      builder: (_, child) => RepaintBoundary(key: boundary, child: child),
      home: home(),
    ));
    await _settle(t);
  }

  Future<void> shot(WidgetTester t, String name) async {
    if (_out.isEmpty) return;
    for (var i = 0; i < 8; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 50));
    }
    await t.runAsync(() async {
      final image = await (boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$_out/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  void people() {
    server.circle['schulte_table_level'] = [('Bright_Falcon_0486', 15), ('Quiet_Wolf_7672', 9), ('Quick_Owl_1403', 4)];
    const names = ['Sharp_Wolf_9442', 'Bold_Heron_2210', 'Swift_Otter_3318', 'Calm_Raven_6652', 'Keen_Fox_7140', 'Wise_Bear_1093', 'Brave_Swan_8874'];
    server.all['schulte_table_level'] = [
      for (final (i, v) in [31, 28, 26, 24, 23, 21, 20, 18, 17, 16, 15, 14, 13].indexed) (names[i % 7], v),
    ];
  }

  testWidgets('экран игры: карточка с рекордом и местом открывает таблицу', (t) async {
    await t.runAsync(() => boot(extra: {
      '${SharedState.prefix}schulte_table_level___shared__': '13',
      '${SharedState.prefix}schulte_table_best___shared__': '13',
      Leaderboard.bestKey(_level): '12',
    }));
    people();
    await show(t, () => SchulteScreen(state: state));
    expect(find.byKey(const Key('rank-home-card')), findsOneWidget);
    expect(find.text('Место среди друзей: 2'), findsOneWidget);
    await shot(t, '1-game');
    await t.ensureVisible(find.byKey(const Key('rank-home-card')));
    await t.tap(find.byKey(const Key('rank-home-card')));
    await _settle(t);
    expect(find.byType(LeaderboardScreen), findsOneWidget);
    expect(find.text('Вы'), findsOneWidget);
    expect(find.text('Sharp Wolf 9442'), findsNothing);
    await shot(t, '3-friends');
    await t.tap(find.byKey(const Key('rank-who-1')));
    await _settle(t);
    expect(find.text('Sharp Wolf 9442'), findsWidgets);
    expect(find.descendant(of: find.byKey(const Key('rank-mine')), matching: find.text('14')), findsOneWidget);
    await shot(t, '4-all');
    GameShell.leaveFrom(t.element(find.byKey(const Key('rank-list'))));
    await _settle(t);
    expect(find.byType(LeaderboardScreen), findsNothing);
    expect(find.byKey(const Key('rank-home-card')), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('новичок и детский профиль', (t) async {
    await t.runAsync(boot);
    await show(t, () => SchulteScreen(state: state));
    expect(find.byKey(const Key('rank-home-card')), findsNothing, reason: 'рекорда ещё нет');
    await t.pumpWidget(const SizedBox());
    await t.runAsync(() => boot(profile: 'kids', extra: {Leaderboard.bestKey(_level): '3'}));
    await show(t, () => const LeaderboardScreen(gameId: 'schulte_table'));
    expect(find.byKey(const Key('rank-who-1')), findsNothing, reason: 'общая таблица детям не показывается');
    expect(server.sent, isEmpty);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('нет сети: свой рекорд виден, есть «повторить»; потом круг друзей', (t) async {
    await t.runAsync(() => boot(extra: {Leaderboard.bestKey(_level): '12'}));
    people();
    server.online = false;
    await show(t, () => const LeaderboardScreen(gameId: 'schulte_table'));
    expect(find.text(L.t('ranksOffline')), findsOneWidget);
    expect(find.byKey(const Key('rank-mine')), findsOneWidget);
    await shot(t, '6-offline');
    server.online = true;
    await t.tap(find.byKey(const Key('rank-retry')));
    await _settle(t);
    expect(find.text(L.t('ranksOffline')), findsNothing);
    await t.tap(find.byKey(const Key('rank-invite')));
    await _settle(t);
    expect(find.byType(FriendsScreen), findsOneWidget);
    await t.tap(find.byKey(const Key('friends-back')));
    await _settle(t);
    expect(find.byType(FriendsScreen), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('итог: новый рекорд, прежний и место; таблица останавливает автопереход', (t) async {
    await t.runAsync(() => boot(extra: {
      '${SharedState.prefix}schulte_table_level___shared__': '12',
      Leaderboard.bestKey(_level): '11',
    }));
    people();
    final l = (await t.runAsync(ladder))!;
    LevelResult.autoAdvance = true;
    addTearDown(() => LevelResult.autoAdvance = false);
    var next = 0;
    await show(t, () => GameShell(
      title: 'Шульте: внимание',
      levelMap: false,
      field: (_, h) => SizedBox(height: h, child: LevelResult.adapt(LevelOutcomeAdapter(
        passed: true,
        playedLevel: 12,
        advanceLadder: l,
        score: 'Таблица собрана за 24,8 с, ошибок 0',
        playNext: () => next++,
      ))),
    ));
    expect(find.byKey(const Key('rank-result-card')), findsNothing, reason: 'победа ещё не записана');
    await t.runAsync(() => l.win(report: false));
    await _settle(t, frames: 4);
    expect(find.text('Новый личный рекорд'), findsOneWidget);
    expect(find.textContaining('было Ур. 11', findRichText: true), findsOneWidget);
    expect(find.text('Место среди друзей: 2'), findsOneWidget);
    await t.tap(find.byKey(const Key('rank-result-card')));
    await _settle(t);
    expect(find.byType(LeaderboardScreen), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
    expect(next, 0, reason: 'пока смотрят таблицу, игра не уходит дальше');
    GameShell.leaveFrom(t.element(find.byKey(const Key('rank-list'))));
    await _settle(t);
    await shot(t, '2-result');
    expect(next, 0);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('тёмная тема и крупный шрифт на узком экране не ломают строки', (t) async {
    await t.runAsync(() => boot(mode: 'dark', extra: {Leaderboard.bestKey(_level): '12'}));
    people();
    await show(t, () => const LeaderboardScreen(gameId: 'schulte_table'), mode: 'dark');
    await t.tap(find.byKey(const Key('rank-who-1')));
    await _settle(t);
    await shot(t, '5-all-dark');
    t.view.physicalSize = const Size(640, 1136);
    t.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(t.platformDispatcher.clearAllTestValues);
    await _settle(t);
    expect(t.takeException(), isNull);
    await shot(t, '7-small');
    await t.pumpWidget(const SizedBox());
  });
}

Future<void> _settle(WidgetTester t, {int frames = 10}) async {
  for (var i = 0; i < frames; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
    await t.pump(const Duration(milliseconds: 80));
  }
}
