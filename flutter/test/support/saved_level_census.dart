import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/attention_trail/plan.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 🔴 ГЕЙТ: ИГРА ПРОДОЛЖАЕТ С ДОСТИГНУТОГО УРОВНЯ (Денис 02.01.2027, вместе с гейтом троп
/// `trail_skip_keeps_progress_test.dart`).
///
/// Каждая игра и режим приложения проходит путь человека: вход → победа → выход → вход. Второй
/// вход обязан стоять на следующем уровне, и так дважды. Уровень не подкладывается, а берётся
/// победой. Список — из `HybridApp.native`, новая игра попадает сама.
///
/// Не здесь: тропы (свой гейт), хабы (меню) и 3D-забеги: у них уровень — первый сценарий без
/// звезды (`RunnerProgressStore`), а прямой адрес открывает названный сценарий.
void savedLevelCensus(int shard, int shards) {
  setUpAll(() => L.load('ru'));
  final routes = HybridApp.native.keys.where((route) {
    final path = route.split('?').first;
    return path.startsWith('/games/') && !path.endsWith('-trail') && !path.endsWith('-hub') &&
        !path.endsWith('-runner') && !path.endsWith('-3d');
  }).toList()
    ..sort();

  for (final (index, route) in routes.indexed) {
    if (index % shards != shard) continue;
    testWidgets('$route: после победы вход стоит на следующем уровне', timeout: const Timeout(Duration(minutes: 1)), (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      addTearDown(t.view.reset);
      addTearDown(GamePreset.clear);
      const audio = MethodChannel('com.ryanheise.just_audio.methods');
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(audio, (_) async => <String, Object?>{});
      // Вёрстку и звук стерегут другие пробы, здесь только уровень. Глушим их ТОЛЬКО на время
      // показа экрана: заглушённый провал самой пробы не дошёл бы до отчёта, и она бы зависла.
      Future<void> quietly(Future<void> Function() body) async {
        final report = FlutterError.onError;
        FlutterError.onError = (_) {};
        try {
          await body();
        } finally {
          FlutterError.onError = report;
        }
      }

      late SharedState state;
      Future<LevelLadder?> enter() async {
        rootBundle.evict(AttentionPlan.asset);
        GamePreset.clear();
        LevelLadder.newScreen();
        final map = find.byType(LevelSetupTrail, skipOffstage: false);
        await quietly(() async {
          await t.pumpWidget(MaterialApp(home: HybridApp.native[route]!(state)));
          await t.runAsync(() async {
            for (var i = 0; i < 45; i++) {
              await Future<void>.delayed(const Duration(milliseconds: 8));
              await t.pump(const Duration(milliseconds: 40));
              if (LevelLadder.current != null && (map.evaluate().isNotEmpty || i > 14)) break;
            }
            for (var i = 0; i < 4; i++) {
              await Future<void>.delayed(const Duration(milliseconds: 5));
              await t.pump(const Duration(milliseconds: 40));
            }
          });
        });
        return LevelLadder.current;
      }

      int? shown() => t
          .widgetList<LevelSetupTrail>(find.byType(LevelSetupTrail, skipOffstage: false))
          .firstOrNull?.current;
      Future<void> leave() async {
        await quietly(() async {
          await t.pumpWidget(const SizedBox());
          await t.pump(const Duration(seconds: 12));
        });
        t.takeException();
      }

      SharedPreferences.setMockInitialValues({
        'language': 'ru', 'psygames_active_profile': 'aurora', 'psygames_sound_enabled': 'false',
      });
      state = await SharedState.open();
      var ladder = await enter();
      if (ladder == null) {
        // Головоломкам Тэтхэма нужен собранный движок (`tool/build_tatham.sh`).
        markTestSkipped('$route: лестницы на экране нет');
        await leave();
        return;
      }
      final id = ladder.gameId;
      for (var visit = 1; visit <= 2; visit++) {
        final from = ladder!.level, top = ladder.lastLevel ?? ladder.maxLevel;
        await t.runAsync(() => ladder!.win(stars: 3));
        await leave();
        ladder = await enter();
        final next = from < top ? from + 1 : from;
        expect(ladder?.level, next, reason: '$route ($id): победа на $from из $top, новый вход не на $next');
        expect(shown(), anyOf(isNull, next), reason: '$route ($id): карта стоит не на $next');
      }
      await leave();
    });
  }
}
