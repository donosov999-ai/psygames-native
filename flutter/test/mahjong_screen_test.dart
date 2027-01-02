import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/game_time_strip.dart';
import 'package:psygames_flutter/games/mahjong/model.dart';
import 'package:psygames_flutter/games/mahjong/resume.dart';
import 'package:psygames_flutter/games/mahjong/screen.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/setup_scroll.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ПАРТИЯ ИГРАЕТСЯ НАЖАТИЯМИ ПО ПЛИТКАМ, а не вызовом правил.
///
/// Какие плитки свободны и что на них нарисовано, проба узнаёт из ПОДПИСЕЙ на
/// экране (Semantics), а не из модели: так проверяется ровно то, что видит человек.
void main() {
  setUpAll(() async {
    // Подписи — из общего словаря, как в приложении (экран переведён на L.t, задача 4b6f863e).
    TestWidgetsFlutterBinding.ensureInitialized();
    await L.load('ru');
  });

  late SharedState state;
  tearDown(() => SessionReport.sink = null);

  /// Зерно у экрана и у пробы ОДНО: проба знает ту же доску, что видит человек,
  /// и потому может сыграть её нажатиями, а не пересказом правил.
  const seed = 7;

  final setupStart = find.byKey(const Key('mahjong-start'));

  Future<void> reopen(
    WidgetTester tester, {
    int rngSeed = seed,
    bool start = true,
  }) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          home: MahjongScreen(state: state, rnd: Random(rngSeed)),
        ),
      );
      for (var i = 0; i < 60; i += 1) {
        await tester.pump(const Duration(milliseconds: 50));
        await Future<void>.delayed(const Duration(milliseconds: 20));
        if (setupStart.evaluate().isNotEmpty ||
            find.byKey(const Key('плитка0')).evaluate().isNotEmpty) {
          break;
        }
      }
    });
    await tester.pump();
    if (start && setupStart.evaluate().isNotEmpty) {
      await tester.tap(setupStart);
      await tester.pump();
    }
  }

  Future<void> open(
    WidgetTester tester, {
    int level = 1,
    Map<String, String> saves = const {},
    bool start = true,
  }) async {
    SharedPreferences.setMockInitialValues({
      if (level != 1) '${SharedState.prefix}mahjong_level___shared__': '$level',
      // Со словарём каркас объявляет правило уровня карточкой поверх доски, и она
      // перехватила бы нажатия. Правила здесь не предмет пробы — помечены как показанные.
      for (final k in [
        'layers2',
        'layers3',
        'layers4',
        'layers5',
        'hidden',
        'timelimit',
      ])
        LevelRules.seenKey('mahjong', k): '1',
      ...saves,
    });
    state = await SharedState.open();
    // Ресурс раскладок читается с диска — ждём по-настоящему, как в пробе «Одной линии».
    await reopen(tester, start: start);
  }

  /// Живые плитки на экране: индекс → подпись.
  Map<int, String> tilesOnScreen(WidgetTester tester) {
    final out = <int, String>{};
    for (var i = 0; i < 200; i += 1) {
      final f = find.byKey(Key('плитка$i'));
      if (f.evaluate().isEmpty) continue;
      final s = tester.widget<Semantics>(
        find.descendant(of: f, matching: find.byType(Semantics)).first,
      );
      out[i] = s.properties.label ?? '';
    }
    return out;
  }

  void enableAutoAdvance() {
    final old = LevelResult.autoAdvance;
    LevelResult.autoAdvance = true;
    addTearDown(() => LevelResult.autoAdvance = old);
  }

  testWidgets('🔴 доска разбирается нажатиями: пара за парой до конца уровня', (
    tester,
  ) async {
    enableAutoAdvance();
    // Та же раздача, что у экрана: одно зерно, один алгоритм. Порядок снятия из
    // раздачи — это готовое решение доски; проба играет его ТЫЧКАМИ по плиткам.
    final layouts = MahjongLayouts.fromJson(
      File('assets/levels/mahjong_layouts.json').readAsStringSync(),
    );
    final deal = dealSolvable(
      layouts.forLevel(1)!.places,
      36,
      rnd: Random(seed).nextDouble,
    );

    await open(tester);
    expect(find.text(L.t('mahjong')), findsOneWidget);
    expect(
      tilesOnScreen(tester).length,
      deal.tiles.length,
      reason: 'на экране ровно та доска, что раздал генератор',
    );

    for (final pair in deal.peelOrder) {
      final shown = tilesOnScreen(tester);
      expect(
        shown[pair[0]],
        contains('свободна'),
        reason: 'плитка ${pair[0]} обязана быть свободной',
      );
      expect(
        shown[pair[1]],
        contains('свободна'),
        reason: 'плитка ${pair[1]} обязана быть свободной',
      );
      await tester.tap(find.byKey(Key('плитка${pair[0]}')));
      await tester.pump();
      await tester.tap(find.byKey(Key('плитка${pair[1]}')));
      await tester.pump();
    }

    expect(tilesOnScreen(tester), isEmpty, reason: 'доска разобрана до конца');
    expect(
      find.byKey(const Key('level-result-next')),
      findsOneWidget,
      reason: 'итог — общий каркаса',
    );
    expect(find.text(L.t('levelDone').replaceAll('{n}', '1')), findsOneWidget);
    expect(find.byKey(const Key('level-result-countdown')), findsOneWidget);
    expect(state.get('psygames_mahjong_level___shared__'), '2');
  });

  testWidgets('🔴 занятую плитку снять нельзя — она остаётся на доске', (
    tester,
  ) async {
    await open(tester, level: 4); // три слоя: накрытые плитки точно есть
    final shown = tilesOnScreen(tester);
    final busy = shown.entries.firstWhere((e) => !e.value.contains('свободна'));
    await tester.tap(find.byKey(Key('плитка${busy.key}')));
    await tester.pump();
    expect(
      find.byKey(Key('плитка${busy.key}')),
      findsOneWidget,
      reason: 'плитка под другой не снимается ни выбором, ни парой',
    );
  });

  testWidgets('🔴 две разные плитки парой не снимаются', (tester) async {
    await open(tester);
    final shown = tilesOnScreen(tester);
    final free = shown.entries
        .where((e) => e.value.contains('свободна'))
        .toList();
    final a = free.first;
    final b = free.firstWhere(
      (e) => e.value.split(',').first != a.value.split(',').first,
    );
    await tester.tap(find.byKey(Key('плитка${a.key}')));
    await tester.pump();
    await tester.tap(find.byKey(Key('плитка${b.key}')));
    await tester.pump();
    expect(find.byKey(Key('плитка${a.key}')), findsOneWidget);
    expect(find.byKey(Key('плитка${b.key}')), findsOneWidget);
  });

  /// Решение доски первого уровня — то же зерно, что у экрана.
  Deal firstDeal() => dealSolvable(
    MahjongLayouts.fromJson(
      File('assets/levels/mahjong_layouts.json').readAsStringSync(),
    ).forLevel(1)!.places,
    36,
    rnd: Random(seed).nextDouble,
  );

  Future<void> tapTile(WidgetTester t, int i) async {
    await t.tap(find.byKey(Key('плитка$i')));
    await t.pump();
  }

  testWidgets('🔴 выбрать другую плитку — не ошибка: победа на три звезды', (t) async {
    final reports = <Map<String, dynamic>>[];
    SessionReport.sink = (v) async => reports.add(jsonDecode(v) as Map<String, dynamic>);
    await open(t);
    final deal = firstDeal();
    final wrong = deal.tiles.indexWhere((x) =>
        x.symbol != deal.tiles[deal.peelOrder.first[0]].symbol &&
        isFree(deal.tiles, List.filled(deal.tiles.length, true), x.id));
    await tapTile(t, wrong);
    for (final pair in deal.peelOrder) {
      for (final i in pair) {
        await tapTile(t, i);
      }
    }
    await t.pump();
    expect(reports.single['errors'], 0);
    expect(state.get('psygames_mahjong_stars___shared__'), '{"1":3}');
  });

  testWidgets('🔴 подсказка подсвечивает пару, считается один раз и стоит звезды', (t) async {
    await open(t);
    MahjongBoard board() => t.widget<MahjongBoard>(find.byType(MahjongBoard));
    final hint = find.byKey(const Key('mahjong-hint'));
    await t.tap(hint);
    await t.pump();
    final pair = board().hint;
    expect(pair, hasLength(2));
    expect(board().tiles[pair[0]].symbol, board().tiles[pair[1]].symbol);
    await t.tap(hint);
    await t.pump();
    expect((await ResumeStore(state, 'mahjong', 1).load())?['hintsUsed'], 1);
    for (final i in pair) {
      await tapTile(t, i);
    }
    expect(board().hint, isEmpty);
    while (find.byType(MahjongBoard).evaluate().isNotEmpty) {
      for (final i in mahjongHint(board().tiles, board().alive)!) {
        await tapTile(t, i);
      }
    }
    await t.pump();
    expect(state.get('psygames_mahjong_stars___shared__'), '{"1":2}');
  });

  testWidgets('🔴 отмена без ограничения: пять пар подряд возвращаются', (t) async {
    await open(t);
    final deal = firstDeal();
    for (final pair in deal.peelOrder.take(5)) {
      for (final i in pair) {
        await tapTile(t, i);
      }
    }
    expect(tilesOnScreen(t), hasLength(deal.tiles.length - 10));
    for (var n = 0; n < 5; n++) {
      await t.tap(find.byKey(const Key('mahjong-undo')));
      await t.pump();
    }
    expect(tilesOnScreen(t), hasLength(deal.tiles.length));
    expect(
      MahjongResume.read(await ResumeStore(state, 'mahjong', 1).load())?.undosUsed,
      5,
      reason: 'партия с пятью отменами поднимается из хранилища',
    );
  });

  testWidgets('🔴 яркость значит «можно снять», а не уровень плитки', (t) async {
    // Слой 0: свободная плитка в стороне. Слой 1: ряд из трёх, средняя заперта.
    final tiles = [
      Tile(id: 0, x: 8, y: 0, layer: 0, symbol: 1),
      for (var i = 0; i < 3; i++) Tile(id: i + 1, x: i * 2, y: 0, layer: 0, symbol: 2),
      for (var i = 0; i < 3; i++) Tile(id: i + 4, x: i * 2, y: 0, layer: 1, symbol: 3),
    ];
    final paper = GlobalKey();
    await t.pumpWidget(MaterialApp(
      home: Center(
        child: RepaintBoundary(
          key: paper,
          child: SizedBox(
            width: 380,
            height: 200,
            child: MahjongBoard(
              tiles: tiles, alive: List.filled(7, true), selected: null,
              blockers: const [], hidden: false, won: false, height: 200,
            ),
          ),
        ),
      ),
    ));
    final box = t.getRect(find.byKey(paper));
    late ByteData bytes;
    late int width;
    await t.runAsync(() async {
      final image = await (paper.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
      width = image.width;
      bytes = (await image.toByteData())!;
    });
    /// Светлота кости у левого края лица, где нет ни рисунка, ни тени соседа.
    double light(int i) {
      final r = t.getRect(find.byKey(Key('плитка$i'))).shift(-box.topLeft);
      final at = ((r.center.dy.round() * width) + (r.left + r.width * .12).round()) * 4;
      return (bytes.getUint8(at) + bytes.getUint8(at + 1) + bytes.getUint8(at + 2)) / 765;
    }

    expect(light(0), closeTo(light(4), .03), reason: 'свободная внизу светла так же, как свободная наверху');
    expect(light(0) - light(5), greaterThan(.25), reason: 'запертая наверху заметно темнее свободной внизу');
  });

  testWidgets('🔴 на скрытом уровне накрытые плитки лежат лицом вниз', (
    tester,
  ) async {
    expect(mahjongHidden(10), isTrue, reason: 'десятый — первый скрытый');
    await open(tester, level: 10);
    final shown = tilesOnScreen(tester);
    expect(
      shown.values.where((v) => v.contains('скрыта')),
      isNotEmpty,
      reason: 'накрытые лица не показываются',
    );
    expect(
      shown.values.where(
        (v) => v.contains('свободна') && !v.contains('скрыта'),
      ),
      isNotEmpty,
      reason: 'свободные плитки видно',
    );
  });

  testWidgets(
    '🔴 ПОТОЛКА НЕТ: на 29-м часы идут с первого нажатия, время вышло — уровень не засчитан',
    (tester) async {
      // Правило Дениса 06.09.2026: с 29-го на доску 15:00, с каждым уровнем на 4 % меньше.
      gameWallMs = () => tester.binding.clock.now().millisecondsSinceEpoch;
      addTearDown(
        () => gameWallMs = () => DateTime.now().millisecondsSinceEpoch,
      );
      final timeUp = L.f('mjTimeUp', {'limit': '15:00'});
      final strip = find.byKey(const Key('game-time-strip'));
      GameTimeProgress progress() => tester.widget<GameTimeStrip>(strip).progress;
      await open(tester, level: 29);
      final boardSlot = tester.getRect(strip);
      expect(progress().totalMs, 900000);
      expect(
        find.text('15:00'),
        findsOneWidget,
        reason: 'в полосе показателей — остаток времени',
      );
      await tester.pump(const Duration(seconds: 1000));
      expect(progress().elapsedMs, 0);
      expect(
        find.text(timeUp),
        findsNothing,
        reason: 'без первого нажатия часы стоят: взгляд на доску не в счёт',
      );

      final free = tilesOnScreen(tester).entries
          .firstWhere((e) => e.value.contains('свободна'))
          .key;
      await tester.tap(find.byKey(Key('плитка$free')));
      await tester.pump();
      expect(tester.getRect(strip), boardSlot, reason: 'first touch does not move the board');
      await tester.pump(const Duration(seconds: 898));
      expect(progress().elapsedMs, 898000);
      expect(find.text(timeUp), findsNothing, reason: 'до лимита партия идёт');
      await tester.pump(const Duration(seconds: 3));
      expect(
        find.text(timeUp),
        findsOneWidget,
        reason: 'лимит вышел — доска встала',
      );
      expect(find.text(L.t('retry')), findsOneWidget);
      expect(strip, findsNothing);
      expect(
        state.get('${SharedState.prefix}mahjong_level___shared__'),
        '29',
        reason: 'уровень не засчитан',
      );
    },
  );

  testWidgets('в тихом шаге лимита нет даже на 29-м', (tester) async {
    GamePreset.set({'calm': '1'});
    addTearDown(GamePreset.clear);
    await open(tester, level: 29);
    expect(find.byKey(const Key('game-time-strip')), findsNothing);
    expect(
      find.text('15:00'),
      findsNothing,
      reason: 'вечерний слот времени не считает',
    );
  });

  const resumeKey = 'psygames_resume_mahjong___shared__';
  String webSave(Map<String, Object?> payload, {int version = 1}) =>
      jsonEncode({
        'v': version,
        'savedAt': DateTime.now().millisecondsSinceEpoch,
        'state': payload,
      });

  Future<void> removePair(WidgetTester t, List<int> pair) async {
    for (final i in pair) {
      await t.tap(find.byKey(Key('плитка$i')));
      await t.pump();
    }
  }

  testWidgets('главная не трогает таймер; Продолжить берёт точную доску', (
    t,
  ) async {
    t.view.physicalSize = const Size(360, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    gameWallMs = () => t.binding.clock.now().millisecondsSinceEpoch;
    addTearDown(() => gameWallMs = () => DateTime.now().millisecondsSinceEpoch);
    final snapshot = webSave({
      'level': 29,
      'matched': 1,
      'pairsTotal': 2,
      'score': 20,
      'elapsed': 899,
      'errors': 2,
      'shufflesUsed': 0,
      'tiles': [
        {'id': 2, 'x': 0, 'y': 0, 'layer': 0, 'symbol': 17},
        {'id': 3, 'x': 2, 'y': 0, 'layer': 0, 'symbol': 17},
      ],
    });
    final reports = <String>[];
    SessionReport.sink = (v) async => reports.add(v);
    await open(t, level: 29, saves: {resumeKey: snapshot}, start: false);
    await t.pump(const Duration(seconds: 3));
    final preview = find.byType(GameSetupPreview);
    final trail = find.byKey(const Key('setup-level-trail'));
    final settings = find.byKey(const Key('mahjong-level-settings'));
    final previewBoard = t.widget<MahjongBoard>(
      find.byKey(const Key('mahjong-setup-resume')),
    );
    expect(previewBoard.tiles.map((tile) => (tile.id, tile.symbol)), [(2, 17), (3, 17)]);
    expect(previewBoard.onTap, isNull);
    expect(find.byType(GameTimeStrip), findsNothing);
    expect(t.getRect(preview).bottom, lessThan(t.getRect(trail).top));
    expect(t.getRect(trail).bottom, lessThan(t.getRect(settings).top));
    expect(find.text(L.t('exitConfirmStay')).hitTestable(), findsOneWidget);
    expect(tilesOnScreen(t), isEmpty);
    expect(state.get(resumeKey), snapshot);
    expect(reports, isEmpty);

    await t.tap(setupStart);
    await t.pump();
    final running = t.widget<MahjongBoard>(find.byType(MahjongBoard));
    expect(running.tiles, same(previewBoard.tiles));
    expect(running.frame, previewBoard.frame);
    expect(tilesOnScreen(t).length, 2);
    expect(find.text('1/2'), findsOneWidget);
    expect(find.text('0:01'), findsOneWidget);
    expect(trail, findsNothing);
    expect(state.get(resumeKey), snapshot);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets(
    'все 144 плитки видны в пассивном поле при ширине 312',
    (t) async {
      t.view.physicalSize = const Size(312, 650);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await open(t, level: 29, start: false);
      final preview = find.byKey(const Key('mahjong-setup-sample'));
      final board = t.widget<MahjongBoard>(preview);
      expect(board.tiles, hasLength(144));
      final frame = t.getRect(preview).inflate(0.01);
      for (var i = 0; i < board.tiles.length; i++) {
        final tile = t.getRect(find.byKey(Key('setup-плитка$i')));
        expect(frame.contains(tile.topLeft), isTrue);
        expect(frame.contains(tile.bottomRight), isTrue);
      }
      expect(setupStart.hitTestable(), findsOneWidget);
      expect(tilesOnScreen(t), isEmpty);
      expect(state.get(resumeKey), isNull);
    },
  );

  testWidgets(
    'смена ступени и отмена старта оставляют сохранение без изменений',
    (t) async {
      final snapshot = webSave({
        'level': 2,
        'matched': 0,
        'pairsTotal': 1,
        'elapsed': 6,
        'score': 0,
        'errors': 0,
        'shufflesUsed': 0,
        'tiles': [
          {'id': 0, 'x': 0, 'y': 0, 'layer': 0, 'symbol': 1},
          {'id': 1, 'x': 2, 'y': 0, 'layer': 0, 'symbol': 1},
        ],
      });
      await open(
        t,
        level: 2,
        saves: {resumeKey: snapshot, 'psygames_mahjong_stars___shared__': '{"1":2}'},
        start: false,
      );
      expect(find.text(L.t('exitConfirmStay')).hitTestable(), findsOneWidget);
      expect(find.byKey(const Key('setup-level-stars-1')), findsOneWidget);
      await t.tap(find.byKey(const Key('level-node-1')));
      await t.pump();
      final previewBoard = t.widget<MahjongBoard>(
        find.byKey(const Key('mahjong-setup-sample')),
      );
      expect(previewBoard.tiles, hasLength(mahjongLevel(1).pairs * 2));
      expect(find.text(L.t('start')).hitTestable(), findsOneWidget);
      expect(state.get(resumeKey), snapshot);
      await t.tap(setupStart);
      await t.pumpAndSettle();
      await t.tap(find.text(L.t('btn_cancel')));
      await t.pumpAndSettle();
      expect(setupStart, findsOneWidget);
      expect(tilesOnScreen(t), isEmpty);
      expect(state.get(resumeKey), snapshot);
      expect(state.get('psygames_mahjong_level___shared__'), '2');
      expect(state.get('psygames_mahjong_stars___shared__'), '{"1":2}');

      await t.tap(setupStart);
      await t.pumpAndSettle();
      await t.tap(find.text(L.t('sudokuSupportRestart')));
      await t.pumpAndSettle();
      expect(tilesOnScreen(t).length, mahjongLevel(1).pairs * 2);
      expect(t.widget<MahjongBoard>(find.byType(MahjongBoard)).tiles, same(previewBoard.tiles));
      final backups = state.snapshot().keys.where(
        (k) => k.startsWith('${resumeKey}_backup_'),
      );
      expect(backups, hasLength(1));
      expect(state.get(backups.single), snapshot);
      expect(state.get('psygames_mahjong_level___shared__'), '2');
    },
  );

  testWidgets(
    'снять пару → отменить → снять → выйти → та же доска и счёт',
    (t) async {
      await open(t);
      final layouts = MahjongLayouts.fromJson(
        File('assets/levels/mahjong_layouts.json').readAsStringSync(),
      );
      final deal = dealSolvable(
        layouts.forLevel(1)!.places,
        36,
        rnd: Random(seed).nextDouble,
      );
      final pair = deal.peelOrder.first;
      final store = ResumeStore(state, 'mahjong', 1);
      await removePair(t, pair);
      expect((await store.load())?['score'], 20);
      await t.tap(find.byKey(const Key('mahjong-undo')));
      await t.pump();
      expect((await store.load())?['score'], 0);
      await removePair(t, pair);
      final before = (await store.load())!;
      final layout = t.widget<MahjongBoard>(find.byType(MahjongBoard)).frame;
      expect(before['undosUsed'], 1);
      expect(before['matched'], 1);
      expect(before['score'], 20);
      expect(before['tiles'], hasLength(deal.tiles.length - 2));
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(minutes: 3));
      await reopen(t, rngSeed: 124);
      final restored = t.widget<MahjongBoard>(find.byType(MahjongBoard));
      expect(restored.frame, layout);
      expect(restored.tiles, hasLength(deal.tiles.length - 2));
      final byId = {
        for (final tile in restored.tiles)
          tile.id: (tile.x, tile.y, tile.layer, tile.symbol),
      };
      expect(byId, {
        for (final (idx, tile) in deal.tiles.indexed)
          if (!pair.contains(idx))
            tile.id: (tile.x, tile.y, tile.layer, tile.symbol),
      });
      expect(find.text('1/${deal.tiles.length ~/ 2}'), findsOneWidget);
    },
  );

  testWidgets(
    'старый веб-снимок: победа записывает один счёт, время и ошибки',
    (t) async {
      final reports = <Map<String, dynamic>>[];
      SessionReport.sink = (v) async =>
          reports.add(jsonDecode(v) as Map<String, dynamic>);
      final snapshot = <String, Object?>{
        'level': 1, 'matched': 1, 'pairsTotal': 2, 'score': 20, 'elapsed': 12.4,
        'errors': 2,
        'shufflesUsed': 0, // v1 predates undosUsed on some installations.
        'tiles': [
          {'id': 2, 'x': 0, 'y': 0, 'layer': 0, 'symbol': 17},
          {'id': 3, 'x': 2, 'y': 0, 'layer': 0, 'symbol': 17},
        ],
      };
      await open(t, saves: {resumeKey: webSave(snapshot)});
      expect(find.text('1/2'), findsOneWidget);
      await removePair(t, [0, 1]);
      await t.pump();
      expect(reports, hasLength(1));
      expect(reports.single['score'], closeTo(475, 2));
      expect(reports.single['time_seconds'], 12);
      expect(reports.single['errors'], 2);
      expect(reports.single['mode'], 'lvl1');
      expect(state.get(resumeKey), isNull);
    },
  );

  testWidgets(
    'неизвестный формат и шаг зарядки не перезаписывают личную партию',
    (t) async {
      final original = webSave({
        'field_from_future_version': 'keep',
      }, version: 9);
      await open(t, saves: {resumeKey: original});
      expect(
        find.widgetWithText(AlertDialog, L.t('sudokuSupportSavedTitle')),
        findsOneWidget,
      );
      await t.tap(find.text(L.t('sudokuSupportRestart')));
      await t.pumpAndSettle();
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await t.pump();
      final prefs = await SharedPreferences.getInstance();
      final backups = prefs.getKeys().where(
        (k) => k.startsWith('${resumeKey}_backup_'),
      );
      expect(backups, hasLength(1));
      expect(state.get(backups.single), original);
      final free = tilesOnScreen(t).entries
          .firstWhere((e) => e.value.contains('свободна'))
          .key;
      await t.tap(find.byKey(Key('плитка$free')));
      await t.pump();
      final newSave = state.get(resumeKey);
      expect(newSave, isNotNull);
      expect(newSave, isNot(original));
      await t.pumpWidget(const SizedBox());
      await t.pump();
      final personalAfterExit = state.get(resumeKey);
      GamePreset.set({'wu': '1', 'calm': '1'});
      addTearDown(GamePreset.clear);
      await reopen(t);
      expect(setupStart, findsNothing, reason: 'зарядка запускается сразу');
      final another = tilesOnScreen(t).entries
          .firstWhere((e) => e.value.contains('свободна'))
          .key;
      await t.tap(find.byKey(Key('плитка$another')));
      await t.pump();
      await t.pumpWidget(const SizedBox());
      expect(state.get(resumeKey), personalAfterExit);
      expect(state.get(backups.single), original);
    },
  );

  testWidgets(
    'снимок другого уровня восстанавливается без смены личного уровня',
    (t) async {
      const levelKey = 'psygames_mahjong_level___shared__';
      final snapshot = webSave({
        'level': 3,
        'matched': 1,
        'pairsTotal': 2,
        'score': 20,
        'elapsed': 4,
        'errors': 0,
        'shufflesUsed': 1,
        'undosUsed': 2,
        'tiles': [
          {'id': 10, 'x': 0, 'y': 0, 'layer': 0, 'symbol': 1},
          {'id': 11, 'x': 2, 'y': 0, 'layer': 0, 'symbol': 1},
        ],
      });
      await open(t, level: 7, saves: {resumeKey: snapshot});
      expect(find.text('1/2'), findsOneWidget);
      expect(state.get(levelKey), '7');
      final board = t.widget<MahjongBoard>(find.byType(MahjongBoard));
      expect(board.tiles.map((x) => x.id), [10, 11]);
    },
  );

  test('метрики скрытой партии переживают сериализацию и читаются из веба', () {
    final json = <String, Object?>{
      'level': 10,
      'matched': 0,
      'pairsTotal': 1,
      'score': 0,
      'elapsed': 7,
      'errors': 0,
      'shufflesUsed': 0,
      'undosUsed': 1,
      'tiles': [
        {'id': 0, 'x': 0, 'y': 0, 'layer': 0, 'symbol': 1},
        {'id': 1, 'x': 2, 'y': 0, 'layer': 0, 'symbol': 1},
      ],
      'hiddenStats': {
        'firstMoveMs': 2400,
        'planRevisions': 1,
        'movesBeforeFirstReveal': 2,
        'moves': 3,
      },
    };
    final first = MahjongResume.read(json)!;
    final restored = MahjongResume.read(first.toJson())!;
    expect(restored.firstMoveMs, 2400);
    expect(restored.planRevisions, 1);
    expect(restored.movesBeforeFirstReveal, 2);
    expect(restored.moves, 3);
  });

  testWidgets('потраченное перемешивание сохраняется после выхода', (t) async {
    final snapshot = webSave({
      'level': 7,
      'matched': 0,
      'pairsTotal': 2,
      'score': 0,
      'elapsed': 4,
      'errors': 0,
      'shufflesUsed': 0,
      'undosUsed': 0,
      'tiles': [
        for (var i = 0; i < 4; i++)
          {'id': i, 'x': i * 2, 'y': 0, 'layer': 0, 'symbol': i ~/ 2},
      ],
    });
    await open(t, level: 7, saves: {resumeKey: snapshot});
    await t.tap(find.byTooltip(L.t('shuffleBtn')).hitTestable().first);
    await t.pump();
    expect((await ResumeStore(state, 'mahjong', 1).load())?['shufflesUsed'], 1);
    await t.pumpWidget(const SizedBox());
    await t.pump();
    await reopen(t);
    expect((await ResumeStore(state, 'mahjong', 1).load())?['shufflesUsed'], 1);
  });

  testWidgets('скрытая статистика из веб-снимка сохраняется в итог', (t) async {
    final reports = <Map<String, dynamic>>[];
    SessionReport.sink = (v) async =>
        reports.add(jsonDecode(v) as Map<String, dynamic>);
    final snapshot = webSave({
      'level': 10,
      'matched': 0,
      'pairsTotal': 1,
      'score': 0,
      'elapsed': 4,
      'errors': 0,
      'shufflesUsed': 0,
      'undosUsed': 1,
      'hiddenStats': {
        'firstMoveMs': 2400,
        'planRevisions': 1,
        'movesBeforeFirstReveal': 2,
        'moves': 3,
      },
      'tiles': [
        {'id': 0, 'x': 0, 'y': 0, 'layer': 0, 'symbol': 1},
        {'id': 1, 'x': 2, 'y': 0, 'layer': 0, 'symbol': 1},
      ],
    });
    await open(t, level: 10, saves: {resumeKey: snapshot});
    await removePair(t, [0, 1]);
    await t.pump();
    expect(reports, hasLength(1));
    expect(reports.single['details']['time_to_first_move_ms'], 2400);
    expect(reports.single['details']['plan_revisions'], 1);
    expect(reports.single['details']['moves_before_first_reveal'], 2);
  });

  testWidgets('разобранная партия после повторного входа не засчитывается', (
    t,
  ) async {
    enableAutoAdvance();
    final snapshot = webSave({
      'level': 1,
      'matched': 0,
      'pairsTotal': 1,
      'score': 0,
      'elapsed': 1,
      'errors': 0,
      'shufflesUsed': 0,
      'practice': true,
      'tiles': [
        for (var i = 0; i < 2; i++)
          {'id': i, 'x': i * 2, 'y': 0, 'layer': 0, 'symbol': 2},
      ],
    });
    await open(t, saves: {resumeKey: snapshot});
    await removePair(t, [0, 1]);
    await t.pump();
    expect(state.get('psygames_mahjong_level___shared__'), isNull);
    expect(state.get('psygames_mahjong_stars___shared__'), isNull);
    expect(state.get(resumeKey), isNull);
    expect(find.byKey(const Key('level-result-countdown')), findsNothing);
    expect(find.text(L.f('levelDone', {'n': '1'})), findsNothing);
  });

  testWidgets('победа в переигровке не запускает переход на новую ступень', (
    t,
  ) async {
    enableAutoAdvance();
    final snapshot = webSave({
      'level': 1,
      'matched': 0,
      'pairsTotal': 1,
      'elapsed': 6,
      'score': 0,
      'errors': 0,
      'shufflesUsed': 0,
      'tiles': [
        {'id': 0, 'x': 0, 'y': 0, 'layer': 0, 'symbol': 1},
        {'id': 1, 'x': 2, 'y': 0, 'layer': 0, 'symbol': 1},
      ],
    });
    await open(t, level: 2, saves: {resumeKey: snapshot});
    await removePair(t, [0, 1]);
    await t.pump();
    expect(find.text(L.f('levelDone', {'n': '1'})), findsOneWidget);
    expect(find.byKey(const Key('level-result-countdown')), findsNothing);
    expect(state.get('psygames_mahjong_level___shared__'), '2');
    expect(state.get('psygames_mahjong_stars___shared__'), '{"1":3}');
  });

  testWidgets(
    'исчерпанный тупик: одно поражение на попытку; уровень падает после пятого',
    (t) async {
      const levelKey = 'psygames_mahjong_level___shared__';
      const bestKey = 'psygames_mahjong_best___shared__';
      final reports = <Map<String, dynamic>>[];
      SessionReport.sink = (v) async =>
          reports.add(jsonDecode(v) as Map<String, dynamic>);
      final snapshot = webSave({
        'level': 7,
        'matched': 0,
        'pairsTotal': 2,
        'score': 0,
        'elapsed': 45,
        'errors': 0,
        'shufflesUsed': mahjongLevel(7).shuffles,
        'undosUsed': 3,
        'tiles': [
          for (var i = 0; i < 4; i++)
            {'id': i, 'x': i * 2, 'y': 0, 'layer': 0, 'symbol': i ~/ 2},
        ],
      });
      await open(t, level: 7, saves: {resumeKey: snapshot, bestKey: '8'});
      for (var attempt = 1; attempt <= 5; attempt++) {
        if (attempt > 1) {
          await t.pumpWidget(const SizedBox());
          await state.set(resumeKey, snapshot);
          await reopen(t);
        }
        await t.tap(find.byKey(const Key('mj-stuck-restart')));
        await t.pump();
        expect(reports, hasLength(attempt));
        expect(reports.last['details']['stuck'], true);
        expect(state.get(levelKey), attempt < 5 ? '7' : '6');
        expect(state.get(bestKey), '8');
      }
    },
  );

  testWidgets('новая доска с тем же числом плиток получает свою тень, а не прежнюю', (t) async {
    // Так меняется расклад на экране выбора уровня: виджет тот же, места другие.
    Future<CustomPainter> shadowOf(List<int> columns) async {
      await t.pumpWidget(MaterialApp(
        home: MahjongBoard(
          tiles: [
            for (final (i, x) in columns.indexed) Tile(id: i, x: x, y: 0, layer: 0, symbol: 0),
          ],
          alive: List<bool>.filled(columns.length, true),
          selected: null,
          blockers: const [],
          hidden: false,
          won: false,
          height: 224,
        ),
      ));
      return t
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((w) => w.painter)
          .whereType<CustomPainter>()
          .firstWhere((p) => '${p.runtimeType}' == '_LayerShadow');
    }

    final before = await shadowOf([0, 2, 8]);
    final same = await shadowOf([0, 2, 8]);
    expect(same.shouldRepaint(before), isFalse, reason: 'та же доска — перерисовывать нечего');
    final after = await shadowOf([0, 6, 8]);
    expect(after.shouldRepaint(before), isTrue, reason: 'плитка переехала, тень обязана переехать с ней');
  });
}
