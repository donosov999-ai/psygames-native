import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/puzzles/engine.dart';
import 'package:psygames_flutter/games/sudoku/junior.dart';
import 'package:psygames_flutter/games/sudoku/modes.dart';
import 'package:psygames_flutter/games/sudoku/one_map.dart';
import 'package:psygames_flutter/games/sudoku/recorded_progress.dart';
import 'package:psygames_flutter/games/sudoku/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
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
/// Экраны без уровней: у каждого причина.
const _noLevels = {
  '/games/anagrams?mode=guess': 'одно слово дня на всех',
  '/games/sudoku?mode=free': 'размер и вид поля выбирает игрок',
};

/// Победа режима «Судоку» — той же записью, что делает экран (`_finiteWin`).
Future<void> _winSudokuMode(SharedState state, SudokuScreen screen, int from, int last) async {
  final mode = screen.mode;
  if (mode == SideMode.classic) {
    await SudokuMapProgress.classic(state).recordWin(from, 3);
  } else if (screen.junior) {
    final map = juniorOneMap(await KidsBoards.load(), await SideModes.load());
    await SudokuMapProgress.junior(state, map).recordWin(from, 3);
  } else {
    final track = SideProgress(state, mode!,
        sizeGrowth: last == sudokuGrowthSteps && prefersSudokuGrowth(state, mode));
    await recordFiniteSudokuWin(state: state, gameId: track.gameId, stepKey: track.key,
        played: from, current: from, last: last, stars: 3);
  }
}

void savedLevelCensus(int shard, int shards) {
  // Головоломкам нужен собранный движок; нет его — они и только они пропускаются явно.
  final engine = '${Directory.current.path}/build/tatham/${TathamEngine.libraryName}';
  final hasEngine = File(engine).existsSync();
  setUpAll(() async {
    await L.load('ru');
    if (hasEngine) TathamEngine.debugLibraryPath = engine;
  });
  tearDownAll(() => TathamEngine.debugLibraryPath = null);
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
      final map = find.byType(LevelSetupTrail, skipOffstage: false);
      int? shown() => t.widgetList<LevelSetupTrail>(map).firstOrNull?.current;
      // Свой счётчик ступени вместо общей лестницы — только у режимов «Судоку».
      SudokuScreen? sudokuMode() => t
          .widgetList<SudokuScreen>(find.byType(SudokuScreen, skipOffstage: false))
          .where((screen) => screen.mode != null || screen.junior).firstOrNull;

      Future<LevelLadder?> enter() async {
        // Недочитанный прошлой пробой файл остался бы в общем кэше навсегда «грузящимся».
        rootBundle.clear();
        GamePreset.clear();
        LevelLadder.newScreen();
        await quietly(() async {
          await t.pumpWidget(MaterialApp(home: HybridApp.native[route]!(state)));
          await t.runAsync(() async {
            // Ждём саму карту уровней: у больших банков заданий она приходит не сразу. Экран
            // без карты, но с лестницей получает 15 кадров, дальше карты у него и нет.
            final wait = Stopwatch()..start();
            for (var i = 0; map.evaluate().isEmpty && wait.elapsed < const Duration(seconds: 8); i++) {
              if (LevelLadder.current != null && i > 14 && sudokuMode() == null) break;
              await Future<void>.delayed(const Duration(milliseconds: 8));
              await t.pump(const Duration(milliseconds: 40));
            }
            for (var i = 0; i < 4; i++) {
              await Future<void>.delayed(const Duration(milliseconds: 5));
              await t.pump(const Duration(milliseconds: 40));
            }
          });
        });
        return LevelLadder.current;
      }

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

      // Молча пропускать нельзя: нет уровней — либо это раздел, либо игра в списке с причиной.
      if (find.byType(HubScreen).evaluate().isNotEmpty || _noLevels.containsKey(route)) {
        expect(shown(), isNull, reason: '$route: карта уровней появилась — убрать из исключений');
        await leave();
        return;
      }

      if (sudokuMode() case final screen?) {
        for (var visit = 1; visit <= 2; visit++) {
          final from = shown(), last = t.widgetList<LevelSetupTrail>(map).firstOrNull?.last;
          expect(from, isNotNull, reason: '$route: карты уровней на экране нет');
          await t.runAsync(() => _winSudokuMode(state, screen, from!, last!).timeout(const Duration(seconds: 10)));
          await leave();
          await enter();
          expect(shown(), from! < last! ? from + 1 : from, reason: '$route: победа на $from из $last');
        }
        await leave();
        return;
      }

      if (ladder == null && !hasEngine && route.startsWith('/games/puzzles')) {
        markTestSkipped('$route: нет движка головоломок, собрать `tool/build_tatham.sh`');
        await leave();
        return;
      }
      expect(ladder, isNotNull, reason: '$route: лестницы на экране нет');
      final id = ladder!.gameId;
      for (var visit = 1; visit <= 2; visit++) {
        final from = ladder!.best, top = ladder.lastLevel ?? ladder.maxLevel;
        // «Логический флот» сохраняет открытую доску сразу, и вход стоит на ней. Здесь победа взята
        // без решения доски, поэтому достигнутый уровень выбирается на карте, как сделал бы игрок.
        final fleet = id.startsWith('logical_fleet');
        if (fleet) ladder.selectForSetup(from);
        // Срок стоит ВНУТРИ runAsync: зависшая игра краснеет сама, а не вешает все следующие.
        await t.runAsync(() => ladder!.win(stars: 3).timeout(const Duration(seconds: 10)));
        await leave();
        ladder = await enter();
        final next = from < top ? from + 1 : from;
        expect(ladder?.best, next, reason: '$route ($id): победа на $from из $top, новый вход не на $next');
        if (fleet) continue;
        expect(ladder?.level, next, reason: '$route ($id): достигнут $next, а вход не на нём');
        expect(shown(), anyOf(isNull, next), reason: '$route ($id): карта стоит не на $next');
      }
      await leave();
    });
  }
}
