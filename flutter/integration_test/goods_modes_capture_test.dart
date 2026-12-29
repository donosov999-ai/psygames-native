import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/goods_sort/board.dart';
import 'package:psygames_flutter/games/goods_sort/challenges.dart';
import 'package:psygames_flutter/games/goods_sort/screen.dart';
import 'package:psygames_flutter/games/sorting_hub/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_map.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder key(String name) => find.byKey(ValueKey(name));

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Goods opens each mode through the standard hub', (t) async {
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    await L.load('ru');
    const outputPath = String.fromEnvironment('GOODS_MODE_OUTPUT');
    final output = outputPath.isEmpty
        ? Directory('${Directory.systemTemp.path}/goods-modes')
        : Directory(outputPath);

    Future<void> capture(String name) async {
      await t.pump(const Duration(milliseconds: 300));
      await t.pumpAndSettle();
      final bytes = await binding.takeScreenshot(name);
      await output.create(recursive: true);
      await File('${output.path}/$name.png').writeAsBytes(bytes);
    }

    Future<void> tap(Finder finder) async {
      for (var i = 0; i < 40 && finder.evaluate().isEmpty; i++) {
        await t.pump(const Duration(milliseconds: 30));
        await Future<void>.delayed(const Duration(milliseconds: 15));
      }
      await t.ensureVisible(finder);
      await t.pumpAndSettle();
      await t.tap(finder.hitTestable());
      await t.pumpAndSettle();
    }

    HubCardTap? launch;
    Future<void> openHub(Brightness brightness) async {
      launch = null;
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpAndSettle();
      await t.pumpWidget(
        MaterialApp(
          theme: appShellTheme(
            state,
            brightness: brightness,
            templateOverride: UiTemplate.aurora,
          ),
          debugShowCheckedModeBanner: false,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                key: const Key('open-sorting-hub'),
                onPressed: () async {
                  launch = await Navigator.of(context).push<HubCardTap>(
                    MaterialPageRoute(
                      builder: (_) => SortingHubScreen(
                        state: state,
                        isNative: HybridApp.native.containsKey,
                      ),
                    ),
                  );
                  if (!context.mounted || launch == null) return;
                  final route = launch!.route;
                  GamePreset.set(launch!.launchParams);
                  LevelLadder.newScreen();
                  await Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) => AuroraGameScope(
                        route: route,
                        child: HybridApp.native[route]!(state),
                      ),
                    ),
                  );
                  GamePreset.clear();
                },
                child: const Text('Сортировки'),
              ),
            ),
          ),
        ),
      );
      await tap(key('open-sorting-hub'));
      await tap(key('hub-card-$goodsClassicRoute'));
    }

    await openHub(Brightness.light);
    for (final route in [
      goodsClassicRoute,
      goodsDailyRoute,
      goodsWorkshopRoute,
    ]) {
      expect(key('hub-mode-$route'), findsOneWidget);
    }
    expect(find.byType(GoodsSortScreen), findsNothing);
    await capture('goods-entry-light');
    await tap(key('hub-mode-$goodsDailyRoute'));
    await tap(key('hub-mode-play'));
    expect(key('hub-mode-home'), findsOneWidget);
    expect(find.byType(LevelSetupTrail), findsNothing);
    expect(find.byType(GoodsSortScreen), findsNothing);
    await capture('daily-home-light');
    await tap(key('hub-mode-home-start'));
    expect(launch?.route, goodsDailyRoute);
    expect(launch?.launchParams['goodsDay'], isNotNull);
    final today = (await GoodsDailyBank.load()).on(DateTime.now())!;
    expect(
      t.widget<GoodsField>(find.byType(GoodsField)).level.cols,
      today.level.cols,
    );
    await capture('daily-board-light');

    await openHub(Brightness.dark);
    await tap(key('hub-mode-$goodsWorkshopRoute'));
    await tap(key('hub-mode-play'));
    final trail = t.widget<LevelSetupTrail>(find.byType(LevelSetupTrail));
    expect(trail.last, 12);
    expect(trail.current, 1);
    await capture('workshop-home-dark');
    await tap(key('hub-mode-home-start'));
    expect(launch?.route, goodsWorkshopRoute);
    await tap(key('item-0-1'));
    await tap(key('niche-1'));
    await tap(key('item-0-0'));
    await tap(key('niche-2'));
    await t.pump(const Duration(milliseconds: 1500));
    await t.pumpAndSettle();
    expect(await SharedLevelStore(state).readInt('$goodsWorkshopId.level'), 2);
    await capture('workshop-complete-dark');
    GamePreset.clear();
  });
}
