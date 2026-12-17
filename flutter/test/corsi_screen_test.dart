import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/setup_controls.dart';
import 'package:psygames_flutter/games/corsi/model.dart';
import 'package:psygames_flutter/games/corsi/screen.dart';
import 'package:psygames_flutter/shell/ability_wallet.dart';
import 'package:psygames_flutter/shell/app_haptics.dart';
import 'package:psygames_flutter/shell/game_clock.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/session_store.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/boss_probe.dart';
import 'support/settings_fit.dart';

/// ПАРТИЯ ИГРАЕТСЯ ТЫЧКАМИ ПО БЛОКАМ, а не вызовом правил.
///
/// Ряд случаен, и подсмотреть его в модели было бы обманом: проба прошла бы даже
/// при сломанном показе. Поэтому ряд СЧИТЫВАЕТСЯ С ЭКРАНА — какой блок горит в
/// каждый момент показа, тот и запоминается, ровно как это делает человек.
void main() {
  late SharedState state;

  setUp(() async {
    SharedPreferences.setMockInitialValues({SharedState.gamePreferenceKey('corsi_layout_v2'): 'classic'});
    state = await SharedState.open();
    await L.load('ru');
  });

  // Паузы показа идут на игровых часах каркаса — им нужно поддельное время пробы.
  tearDown(() => gameWallMs = () => DateTime.now().millisecondsSinceEpoch);

  Future<void> boot(WidgetTester tester) async {
    gameWallMs = () => tester.binding.clock.now().millisecondsSinceEpoch;
    await tester.pumpWidget(MaterialApp(home: CorsiScreen(state: state)));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('Corsi opens Quick Count at its saved level and returns to Corsi', (tester) async {
    final levelKey = SharedState.levelKey('quick_count', state.activeProfile);
    final starsKey = '${SharedState.prefix}quick_count_stars_${SharedState.progressProfile(state.activeProfile)}';
    await state.set(levelKey, '8');
    await state.set(starsKey, '{"7":3}');
    final navKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(MaterialApp(navigatorKey: navKey, home: const Scaffold()));
    Future<HubCardTap?> open(String route) => navKey.currentState!.push<HubCardTap>(
      MaterialPageRoute(builder: (_) => HybridApp.native[route]!(state)),
    );
    final fromCorsi = open('/games/corsi');
    await tester.pumpAndSettle();
    final choice = find.byKey(const ValueKey('hub-mode-/games/quick-count'));
    final gear = find.byKey(const ValueKey('hub-mode-settings-/games/quick-count'));
    await tester.ensureVisible(choice);
    await tester.tap(gear);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('corsi-settings-quick-count')), findsOneWidget);
    expect(find.byKey(const ValueKey('quick-count-preview-8')), findsOneWidget);
    expect(tester.widget<ListTile>(choice).selected, isFalse);
    navKey.currentState!.pop();
    await tester.pumpAndSettle();
    await tester.ensureVisible(choice);
    await tester.tap(choice);
    await tester.pumpAndSettle();
    expect(tester.widget<ListTile>(choice).selected, isTrue);
    expect(find.byKey(const ValueKey('quick-count-preview-8')), findsOneWidget);
    expect(find.byKey(const Key('поле')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('game-start')).hitTestable());
    await tester.pumpAndSettle();
    final quickCountRoute = await fromCorsi;
    expect(quickCountRoute?.route, '/games/quick-count');
    expect(quickCountRoute?.launchParams, {'auto': '1', 'awaitQuickCountEntrance': '1'});

    final fromQuickCount = open(quickCountRoute!.route);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('quick-count-preview-8')), findsOneWidget);
    expect(state.get(starsKey), '{"7":3}');
    final back = find.byKey(const Key('quick-count-back-to-corsi'));
    await tester.ensureVisible(back);
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect((await fromQuickCount)?.route, '/games/corsi');
    expect(state.get(levelKey), '8');
    expect(state.get(SharedState.gamePreferenceKey('corsi_layout_v2')), 'classic');
  });

  /// Какой блок горит сейчас: его плашка залита основным цветом темы.
  int? litBlock(WidgetTester tester) {
    for (var i = 0; i < 9; i++) {
      final f = find.byKey(Key('corsi-block-$i'));
      if (f.evaluate().isEmpty) continue;
      final m = tester.widget<Material>(find.ancestor(of: f, matching: find.byType(Material)).first);
      final scheme = Theme.of(tester.element(f)).colorScheme;
      if (m.color == scheme.primary) return i;
    }
    return null;
  }

  /// Смотрит показ и записывает ряд по вспышкам, как его видит человек.
  Future<List<int>> watch(WidgetTester tester) async {
    final seen = <int>[];
    var dark = true;
    for (var i = 0; i < 80; i++) {
      final lit = litBlock(tester);
      if (lit == null) {
        dark = true;
      } else if (dark) {
        seen.add(lit);
        dark = false;
      }
      await tester.pump(const Duration(milliseconds: 50));
    }
    return seen;
  }

  /// Значение счётчика в полосе показателей — по подписи, а не по позиции: в
  /// полосе четыре счётчика, и «0» у трёх из них одинаков.
  bool hud(WidgetTester tester, String key, String value) => find
      .byWidgetPredicate((w) => w is Semantics && w.properties.label == '${L.t(key)}: $value')
      .evaluate()
      .isNotEmpty;

  testWidgets('🔴 ряд показывается по одному блоку и берётся повтором тычков', (tester) async {
    await boot(tester);
    expect(find.text(L.t('corsi')), findsOneWidget);

    await tester.tap(find.text(L.t('start')));
    await tester.pump();
    final seq = await watch(tester);
    expect(seq.length, 3, reason: 'на первом уровне ряд из трёх блоков, и каждый горит отдельно');
    expect(seq.toSet().length, 3, reason: 'блоки в ряду разные');

    for (final b in seq) {
      await tester.tap(find.byKey(Key('corsi-block-$b')));
      await tester.pump();
    }
    expect(hud(tester, 'hud_span', '3'), isTrue, reason: 'ряд повторён целиком — длина засчитана');
    expect(hud(tester, 'hud_entered', '3/3'), isTrue, reason: 'в шапке — сколько набрано из ряда, как в вебе');
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('🔴 нажатие не в тот блок — ошибка, и ряд показывается заново', (tester) async {
    await boot(tester);
    await tester.tap(find.text(L.t('start')));
    await tester.pump();
    final seq = await watch(tester);
    expect(seq, isNotEmpty);

    final wrongBlock = List.generate(9, (i) => i).firstWhere((i) => i != seq.first);
    await tester.tap(find.byKey(Key('corsi-block-$wrongBlock')));
    await tester.pump();
    expect(hud(tester, 'hud_entered', '1/3'), isTrue);
    expect(hud(tester, 'hud_span', '0'), isTrue, reason: 'непройденный ряд длину не даёт');
    await tester.pump(const Duration(milliseconds: 800));
    final again = await watch(tester);
    expect(again.length, 3, reason: 'после первого промаха — новый ряд той же длины');
    await tester.pump(const Duration(seconds: 6));
  });

  /// Партия «первый ряд верно → следующий дважды мимо»: длина взята, уровень пройден.
  Future<void> playPassedRound(WidgetTester tester) async {
    await tester.tap(find.text(L.t('start')));
    await tester.pump();
    final seq = await watch(tester);
    for (final b in seq) {
      await tester.tap(find.byKey(Key('corsi-block-$b')));
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 800));
    for (var i = 0; i < 2; i++) {
      final row = await watch(tester);
      final wrong = List.generate(9, (k) => k).firstWhere((k) => k != row.first);
      await tester.tap(find.byKey(Key('corsi-block-$wrong')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
    }
    await tester.pump(const Duration(seconds: 6));
  }

  Future<void> withWallet(WidgetTester tester, int n) async {
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'nzt48',
      if (n > 0) AbilityWallet.key: jsonEncode({'nzt48': {'practice_run': n}}),
    });
    state = await SharedState.open();
    await boot(tester);
  }

  testWidgets('🔴 пробный заход: уровень пройден, но не засчитан и не записан; списана одна штука', (tester) async {
    await withWallet(tester, 2);
    expect(find.byKey(const Key('practice-run-switch')), findsOneWidget, reason: 'переключатель на экране настройки');
    await tapSetupControl(tester, find.byKey(const Key('practice-run-switch')));
    await tester.pump();
    await playPassedRound(tester);
    expect(find.byKey(const Key('practice-run-spent')), findsOneWidget, reason: 'на итоге — «никуда не записана»');
    expect(find.byKey(const Key('level-result')), findsOneWidget, reason: 'партия дошла до итога');
    expect(state.get(SharedState.levelKey('corsi_grid', 'nzt48')), anyOf(isNull, '1'), reason: 'уровень не поднят');
    expect(state.get(SharedState.gamePreferenceKey('corsi_grid_best_span')), isNull, reason: 'рекорд размаха не записан');
    expect(AbilityWallet(state).count('practice_run'), 1);
  });

  testWidgets('без пробного захода та же партия двигает уровень, штуки целы', (tester) async {
    await withWallet(tester, 2);
    await playPassedRound(tester);
    expect(find.byKey(const Key('practice-run-spent')), findsNothing);
    expect(state.get(SharedState.levelKey('corsi_grid', 'nzt48')), '2', reason: 'уровень взят');
    expect(AbilityWallet(state).count('practice_run'), 2);
  });

  testWidgets('нет ни одной штуки — строки нет', (tester) async {
    await withWallet(tester, 0);
    expect(find.byKey(const Key('practice-run-switch')), findsNothing);
  });

  testWidgets('🔴 пока идёт показ, блоки не нажимаются', (tester) async {
    await boot(tester);
    await tester.tap(find.text(L.t('start')));
    await tester.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 9; i++) {
      await tester.tap(find.byKey(Key('corsi-block-$i')), warnIfMissed: false);
      await tester.pump();
    }
    expect(hud(tester, 'lengthLabel', '3'), isTrue, reason: 'на показе в шапке — длина ряда');
    await watch(tester);
    expect(hud(tester, 'hud_entered', '0/3'), isTrue, reason: 'нажатия во время показа не набираются');
    expect(hud(tester, 'hud_span', '0'), isTrue, reason: 'и длину не дают');
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('🔴 доска целиком помещается в поле каркаса', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await boot(tester);
    await tester.tap(find.text(L.t('start')));
    await tester.pump();
    for (var i = 0; i < 9; i++) {
      final r = tester.getRect(find.byKey(Key('corsi-block-$i')));
      expect(r.left, greaterThanOrEqualTo(0.0), reason: 'блок $i уехал за левый край');
      expect(r.right, lessThanOrEqualTo(360.0), reason: 'блок $i уехал за правый край');
      expect(r.bottom, lessThanOrEqualTo(640.0), reason: 'блок $i уехал за нижний край');
    }
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('🔴 «Показать решение» нумерует блоки в порядке ответа и уровень не трогает', (tester) async {
    await boot(tester);
    await tester.tap(find.text(L.t('start')));
    await tester.pump();
    final seq = await watch(tester);
    expect(seq.length, 3);

    await tester.tap(find.byTooltip(L.t('puzzleShowSolution')));
    await tester.pump();
    for (var k = 0; k < seq.length; k++) {
      final f = find.byKey(Key('corsi-order-${seq[k]}'));
      expect(f, findsOneWidget, reason: 'блок ${seq[k]} входит в ответ и должен показать свой номер');
      expect(tester.widget<Text>(f).data, '${k + 1}', reason: 'на первом уровне ряд повторяется в том же порядке');
    }
    expect(find.byKey(const Key('corsi-order--1')), findsNothing);
    expect(hud(tester, 'level', '1'), isTrue, reason: 'подсмотренный ряд уровень не поднимает');
    expect(hud(tester, 'hud_span', '0'), isTrue, reason: 'и длину не засчитывает');

    await tester.tap(find.byKey(const Key('level-result-next')));
    await tester.pump();
    expect(hud(tester, 'level', '1'), isTrue, reason: 'после ответа — тот же уровень заново');
  });

  testWidgets('уход с экрана гасит таймер показа', (tester) async {
    await boot(tester);
    await tester.tap(find.text(L.t('start')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.pump(const Duration(seconds: 6));
  });
  /// Открывает экран на уровне [level]: лестница читает его из общего хранилища, как в
  /// приложении. Таблица правил — заранее: догруженная посреди партии, она перестраивает
  /// шапку каркаса в случайный момент поддельного времени.
  Future<void> open(WidgetTester tester, int level) async {
    gameWallMs = () => tester.binding.clock.now().millisecondsSinceEpoch;
    SharedPreferences.setMockInitialValues({
      'psygames_corsi_level_nzt48': '$level',
      SharedState.gamePreferenceKey('corsi_layout_v2'): 'classic',
    });
    state = await SharedState.open();
    await LevelRules.load();
    await tester.pumpWidget(MaterialApp(home: CorsiScreen(key: UniqueKey(), state: state)));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('настройка показывает живую доску текущего уровня без запуска', (tester) async {
    await open(tester, 4);
    final preview = find.byKey(const Key('corsi-setup-4'));
    expect(preview, findsOneWidget);
    expect(find.descendant(of: preview, matching: find.byType(CorsiBoardView)), findsOneWidget);
    for (var i = 0; i < corsiBlocks; i++) {
      final block = find.byKey(Key('corsi-preview-block-$i'));
      expect(tester.widget<InkWell>(block).onTap, isNull);
    }
    await tester.pump(const Duration(seconds: 9));
    expect(preview, findsOneWidget);
    expect(litBlock(tester), isNull, reason: 'нет активной игровой доски');
    expect(state.get('psygames_corsi_level_nzt48'), '4');
  });

  /// Смотрит показ до конца — пока подпись «Запомни» не сменится вводом. На 3-м уровне
  /// ряд из пяти-шести блоков идёт дольше четырёх секунд окна [watch].
  Future<List<int>> watchAll(WidgetTester tester) async {
    final seen = <int>[];
    var dark = true;
    for (var i = 0; i < 400; i++) {
      final lit = litBlock(tester);
      if (lit == null) {
        dark = true;
        // The caption retains its layout even when hidden. The input action
        // is the authoritative handoff from presentation to recall.
        final firstBlock = find.byKey(const Key('corsi-block-0'));
        if (firstBlock.evaluate().isNotEmpty &&
            tester.widget<InkWell>(firstBlock).onTap != null) {
          break;
        }
      } else if (dark) {
        seen.add(lit);
        dark = false;
      }
      await tester.pump(const Duration(milliseconds: 50));
    }
    return seen;
  }

  /// Партия победой нажатиями: первый ряд — длина, с которой уровень начинается, —
  /// повторён верно; дальше два нарочных промаха, и партия кончается со взятым уровнем.
  Future<void> winByTaps(WidgetTester tester) async {
    await tester.tap(find.text(L.t('start')));
    await tester.pump();
    final first = await watchAll(tester);
    for (final b in first) {
      await tester.tap(find.byKey(Key('corsi-block-$b')));
      await tester.pump();
    }
    for (var miss = 0; miss < 2; miss++) {
      await tester.pump(const Duration(milliseconds: 800));
      final row = await watchAll(tester);
      final wrong = List.generate(9, (i) => i).firstWhere((i) => i != row.first);
      await tester.tap(find.byKey(Key('corsi-block-$wrong')));
      await tester.pump();
    }
    // Пауза после промаха (700 мс) — и партия уходит в итог.
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump();
  }

  testWidgets('grid scores independently, survives reopening and preserves classic progress', (tester) async {
    SharedPreferences.setMockInitialValues({
      'psygames_corsi_level_nzt48': '6',
      'psygames_corsi_best_nzt48': '7',
      corsiBestSpanKey: '8',
      'psygames_corsi_layout_nzt48': 'classic',
    });
    state = await SharedState.open();
    final store = SessionStore(state, legacy: const {});
    final reports = <Map<String, dynamic>>[];
    SessionReport.sink = (json) async {
      final report = jsonDecode(json) as Map<String, dynamic>;
      reports.add(report);
      await store.save(report);
    };
    addTearDown(() => SessionReport.sink = null);
    await boot(tester);
    expect(tester.widget<CorsiBoardView>(find.byType(CorsiBoardView)).layout, CorsiLayout.grid);
    final settings = find.byKey(const Key('hub-mode-settings-classic'));
    await tapSetupControl(tester, settings);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('corsi-settings-classic')), findsOneWidget);
    expect(find.descendant(
      of: find.byKey(const Key('corsi-settings-classic')),
      matching: find.byKey(const Key('corsi-setup-6')),
    ), findsOneWidget);
    expect(state.get(SharedState.gamePreferenceKey('corsi_layout_v2')), isNull);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('corsi-setup-1')), findsOneWidget);
    await tester.ensureVisible(find.text(L.t('start'))); await tester.pump();
    await winByTaps(tester);
    expect(state.get(SharedState.levelKey('corsi_grid', 'nzt48')), '2');
    expect(state.get(SharedState.gamePreferenceKey('corsi_grid_best_span')), '3');
    expect(state.get('psygames_corsi_level_nzt48'), '6');
    expect(state.get('psygames_corsi_best_nzt48'), '7');
    expect(state.get(corsiBestSpanKey), '8');
    expect(reports.single['game_type'], 'corsi');
    final saved = (jsonDecode(state.get(SessionStore.sessionsKey)!) as List).single as Map;
    expect(saved['game_type'], 'corsi');
    expect((saved['details'] as Map)['layout'], 'grid');
    final earned = (jsonDecode(state.get('psygames_earn_v1')!) as Map)['nzt48'] as Map;
    final entry = (earned['entries'] as List).single as Map;
    expect(entry['game'], 'corsi');
    expect(entry['total'] as num, greaterThan(0));
    expect(reports.single['mode'], 'grid-L1');
    expect((reports.single['details'] as Map)['layout'], 'grid');
    expect((reports.single['details'] as Map)['grid_level'], 1);
    expect((reports.single['details'] as Map).containsKey('level'), isFalse,
      reason: 'grid history cannot restore the classic level');
    expect(find.text('Сетка 3×3'), findsWidgets);
    await tester.pumpWidget(const SizedBox()); await tester.pump();
    state = await SharedState.open();
    await boot(tester);
    expect(tester.widget<CorsiBoardView>(find.byType(CorsiBoardView)).layout, CorsiLayout.grid);
    expect(find.byKey(const Key('corsi-setup-2')), findsOneWidget);
    await tapSetupControl(tester, find.text('Классика'));
    await tester.pump(); await tester.pump();
    expect(find.byKey(const Key('corsi-setup-6')), findsOneWidget);
    expect(state.get(corsiBestSpanKey), '8');
    expect(state.get('psygames_corsi_level_nzt48'), '6');
    expect(state.get(SharedState.levelKey('corsi_grid', 'nzt48')), '2');
    expect(state.get(SharedState.gamePreferenceKey('corsi_layout_v2')), 'classic');
    await tester.pumpWidget(const SizedBox()); await tester.pump();
    state = await SharedState.open();
    await boot(tester);
    expect(tester.widget<CorsiBoardView>(find.byType(CorsiBoardView)).layout, CorsiLayout.classic);
    expect(find.byKey(const Key('corsi-setup-6')), findsOneWidget);
  });

  testWidgets('grid board and error review use the same positions on a narrow screen', (tester) async {
    tester.view.physicalSize = const Size(312, 680); tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({SharedState.gamePreferenceKey('corsi_layout_v2'): 'grid'});
    state = await SharedState.open(); await boot(tester);
    expect(tester.widget<CorsiBoardView>(find.byType(CorsiBoardView)).layout, CorsiLayout.grid);
    await tester.tap(find.text(L.t('start'))); await tester.pump();
    await watchAll(tester);
    final centers = [for (var i = 0; i < 9; i++) tester.getCenter(find.byKey(Key('corsi-block-$i')))];
    expect(centers[0].dy, closeTo(centers[1].dy, .1));
    expect(centers[0].dx, closeTo(centers[3].dx, .1));
    expect(centers[1].dx - centers[0].dx, closeTo(centers[2].dx - centers[1].dx, .1));
    expect(find.byKey(const Key('corsi-order-0')), findsNothing);
    await tester.tap(find.byTooltip(L.t('puzzleShowSolution'))); await tester.pump();
    final review = tester.widget<CorsiBoardView>(find.byType(CorsiBoardView));
    expect(review.layout, CorsiLayout.grid);
    expect(find.byKey(const Key('corsi-order-0')).evaluate().isNotEmpty ||
      find.byKey(const Key('corsi-order-1')).evaluate().isNotEmpty ||
      find.byKey(const Key('corsi-order-2')).evaluate().isNotEmpty ||
      find.byKey(const Key('corsi-order-3')).evaluate().isNotEmpty ||
      find.byKey(const Key('corsi-order-4')).evaluate().isNotEmpty ||
      find.byKey(const Key('corsi-order-5')).evaluate().isNotEmpty ||
      find.byKey(const Key('corsi-order-6')).evaluate().isNotEmpty ||
      find.byKey(const Key('corsi-order-7')).evaluate().isNotEmpty ||
      find.byKey(const Key('corsi-order-8')).evaluate().isNotEmpty, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('grid keeps the reverse-order rule at level 10', (tester) async {
    SharedPreferences.setMockInitialValues({
      SharedState.gamePreferenceKey('corsi_layout_v2'): 'grid',
      'psygames_corsi_grid_level_nzt48': '10',
      LevelRules.seenKey('corsi', 'reverse'): '1',
    });
    state = await SharedState.open(); await boot(tester);
    await tester.tap(find.text(L.t('start'))); await tester.pump();
    final flashes = await watchAll(tester);
    expect(flashes, hasLength(8));
    expect(find.text(L.t('reproduceBackward')), findsOneWidget);
    for (final index in flashes.reversed) {
      await tester.tap(find.byKey(Key('corsi-block-$index'))); await tester.pump();
    }
    expect(hud(tester, 'hud_span', '8'), isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('🔴 первая вспышка — через такт, как у веб-интервала; ошибок в шапке нет', (tester) async {
    await boot(tester);
    await tester.tap(find.text(L.t('start')));
    await tester.pump();
    final tick = LevelParams.of(1).tickMs;
    // Весь отрезок до первого такта доска тёмная — время перевести взгляд (не один кадр: вспышка
    // короче такта и к его концу погасла бы и при показе «сразу»).
    for (var t = 50; t < tick; t += 50) {
      await tester.pump(const Duration(milliseconds: 50));
      expect(litBlock(tester), isNull, reason: '$t мс после «Начать» — доска ещё тёмная');
    }
    await tester.pump(const Duration(milliseconds: 100));
    expect(litBlock(tester), isNotNull, reason: 'на такте — первая вспышка');
    expect(find.byWidgetPredicate((w) => w is Semantics && (w.properties.label ?? '').startsWith('${L.t('errors')}:')),
        findsNothing, reason: 'веб нарочно не держит ошибки в шапке');
    await tester.pump(const Duration(seconds: 6));
  });

  group('итог партии', () {
    final sent = <Map<String, dynamic>>[];
    setUp(() {
      sent.clear();
      SessionReport.sink = (json) async => sent.add(jsonDecode(json) as Map<String, dynamic>);
    });
    tearDown(() {
      SessionReport.sink = null;
      gameWallMs = () => DateTime.now().millisecondsSinceEpoch;
    });

    testWidgets('🔴 отчёт — метками веба, время по игровым часам, строка итога; рекорд охвата в шапке', (tester) async {
      gameWallMs = () => tester.binding.clock.now().millisecondsSinceEpoch;
      await open(tester, 1);
      expect(find.byWidgetPredicate((w) => w is Semantics && (w.properties.label ?? '').startsWith('${L.t('hud_best')}:')),
          findsNothing, reason: 'рекорда ещё нет — и в шапке его нет');
      await winByTaps(tester);
      expect(hud(tester, 'hud_best', '3'), isTrue, reason: 'рекорд размаха поднят по ходу, как bumpPersonalBest');
      final s = sent.single;
      expect('${s['game_type']} ${s['difficulty']} / ${s['mode']}', 'corsi forward / L1');
      expect(s['details'], {'level': 1, 'span': 3, 'layout': 'classic'});
      expect('${s['score']} ${s['errors']}', '${3 * 200 - 2 * 50} 2');
      expect(s['time_seconds'] as int, inInclusiveRange(5, 60), reason: 'секунды партии по игровым часам');
      final line = tester.widget<Text>(find.byKey(const Key('level-result-score'))).data!;
      expect(line, contains('${L.t('score')}: 500'));
      expect(line, contains('${L.t('errors')}: 2'));
      expect(hud(tester, 'level', '2'), isTrue);
    });
  });

  testWidgets('вибрация на итоге ряда — только при включённом тумблере «Вибрация»', (tester) async {
    final buzz = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'HapticFeedback.vibrate') buzz.add('${c.arguments}');
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    for (final on in [true, false]) {
      buzz.clear();
      gameWallMs = () => tester.binding.clock.now().millisecondsSinceEpoch;
      SharedPreferences.setMockInitialValues({hapticKey: '$on'});
      state = await SharedState.open();
      await tester.pumpWidget(MaterialApp(home: CorsiScreen(key: UniqueKey(), state: state)));
      await tester.pump();
      await tester.pump();
      await tester.tap(find.text(L.t('start')));
      await tester.pump();
      final seq = await watch(tester);
      final wrong = List.generate(9, (i) => i).firstWhere((i) => i != seq.first);
      await tester.tap(find.byKey(Key('corsi-block-$wrong')));
      await tester.pump();
      expect(buzz.length, on ? 1 : 0, reason: 'тумблер ${on ? 'включён' : 'выключен'}: $buzz');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('🔴 веха: победа на 3-м уровне открывает бой «сложи подсвеченные», на 2-м — нет', (tester) async {
    // В вебе corsi.tsx зовёт BossRound каждые три уровня (BOSS_EVERY = 3, тип counting);
    // при переносе бой пропал молча — задача a2ecb067.
    await expectBossAfterWin(tester, won: find.descendant(of: find.byKey(const Key('level-result-next')), matching: find.textContaining(L.t('nextLabel'))), hudKey: 'bossHudCounting', play: (level) async {
      await open(tester, level);
      await winByTaps(tester);
    });
  });

  testWidgets('🔴 настройка на 360×640 по-английски и по-русски: «Начать» на первом экране (ae1d918b)', (tester) async {
    await expectSettingsFit(tester, () => boot(tester), where: 'corsi');
  });

  testWidgets('🔴 партия на 360×640: органы ответа целиком на экране (или в прокрутке поля), не меньше 48×48 (приёмка 6596a00d)',
      (tester) async {
    await expectPlayFit(tester, () async {
      await boot(tester);
      await tester.tap(find.text(L.t('start')));
      await watch(tester);
    }, where: 'corsi, ввод');
    await tester.pumpWidget(const SizedBox());
  });
}
