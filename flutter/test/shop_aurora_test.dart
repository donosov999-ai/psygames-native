import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/ability_wallet.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/native_tabs.dart';
import 'package:psygames_flutter/shell/profiles.dart';
import 'package:psygames_flutter/shell/screen_ui.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/shop_actions.dart';
import 'package:psygames_flutter/shell/shop_model.dart';
import 'package:psygames_flutter/shell/shop_screen.dart';
import 'package:psygames_flutter/shell/stats_screen.dart';
import 'package:psygames_flutter/shell/tab_chrome.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder key(String name) => find.byKey(ValueKey(name));

void main() {
  for (final (width, brightness, textScale) in [
    (414.0, Brightness.light, 1.0),
    (312.0, Brightness.dark, 1.35),
  ]) {
    testWidgets(
      'Progress → Aurora shop → buy → back on $width / ${brightness.name}',
      (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = Size(width, 896);
        addTearDown(t.view.reset);
        addTearDown(ScreenUi.reset);
        final owner = Object();
        addTearDown(() => TabChromeHost.unbind(owner));
        final nativeRoutes = <String>[],
            js = <String>[],
            mirrors = <List<String>>[];
        final navigator = GlobalKey<NavigatorState>();
        SharedPreferences.setMockInitialValues({
          'psygames_active_profile': 'nzt48',
          'language': 'ru',
          ShopActions.tokensKey: '{"nzt48":1240,"kids":2000}',
        });
        final state = (await t.runAsync(() async {
          await L.load('ru');
          await NativeTabs.load();
          await Profiles.load();
          await ShopData.load();
          return SharedState.open();
        }))!;
        ScreenUi.model(StatsScreen.route).value = Map<String, Object?>.from(
          jsonDecode(
            File('test/fixtures/stats_model_ru.json').readAsStringSync(),
          ) as Map,
        );
        ScreenUi.run = (message) async {
          js.add(message);
          if (message.contains('["/shop"].back(')) {
            navigator.currentState!.pop();
          }
        };
        final theme = applyUiTemplate(
          classicShellTheme(brightness),
          UiTemplate.aurora,
        );
        Widget frame(Widget content, String? active) => Scaffold(
          body: Column(
            children: [
              Expanded(child: content),
              NativeTabBar(active: active, onTap: (_) {}, accent: Colors.amber),
            ],
          ),
        );
        TabChromeHost.bind(owner, (route) {
          nativeRoutes.add(route);
          if (route != ShopScreen.route) return;
          navigator.currentState!.push(
            MaterialPageRoute<void>(
              builder: (_) => frame(
                ShopScreen(
                  origin: 'http://127.0.0.1:1',
                  state: state,
                  syncWrites: (keys) async => mirrors.add(keys),
                ),
                null,
              ),
            ),
          );
        });
        await t.pumpWidget(
          MaterialApp(
            navigatorKey: navigator,
            theme: theme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!,
            ),
            home: frame(StatsScreen(onTab: (_) {}), StatsScreen.route),
          ),
        );
        await t.pumpAndSettle();
        expect(
          t.getTopLeft(key('progress-shop-entry')).dy,
          lessThan(t.getTopLeft(key('stats-tab-summary')).dy),
        );
        await t.tap(key('progress-shop-entry'));
        await t.pumpAndSettle();
        expect(nativeRoutes, ['/shop']);
        expect(key('aurora-tab-header'), findsOneWidget);
        expect(key('native-tab-bar'), findsOneWidget);
        expect(key('shop-cat-ability'), findsOneWidget);
        expect(key('shop-cat-appearance'), findsOneWidget);
        expect(key('shop-cat-pet'), findsOneWidget);
        expect(key('shop-item-accent_gold'), findsNothing);
        expect(find.text('1240 очков'), findsOneWidget);
        final buy = key('shop-ability-buy-sudoku_hint');
        final list = find.descendant(
          of: key('shop-list'),
          matching: find.byType(Scrollable),
        );
        await t.scrollUntilVisible(buy, 140, scrollable: list);
        await t.pumpAndSettle();
        expect(buy.hitTestable(), findsOneWidget);
        await t.tap(buy);
        await t.tap(buy);
        await t.pumpAndSettle();
        expect(AbilityWallet(state).count('sudoku_hint'), 1);
        expect(jsonDecode(state.get(ShopActions.tokensKey)!), {
          'nzt48': 1090,
          'kids': 2000,
        });
        expect(mirrors, [
          [ShopActions.tokensKey, AbilityWallet.key],
        ]);
        expect(js, isEmpty, reason: 'checkout cannot call any web action');
        final catalog = key('shop-list');
        final tabs = key('shop-cat-pet');
        await t.scrollUntilVisible(tabs, -100, scrollable: list);
        await t.pumpAndSettle();
        expect(tabs.hitTestable(), findsOneWidget);
        await t.tap(tabs);
        await t.pumpAndSettle();
        expect(key('shop-ability-sudoku_hint'), findsNothing);
        expect(key('shop-item-accent_gold'), findsNothing);
        expect(catalog, findsOneWidget);
        await t.tap(key('shop-back'));
        await t.pumpAndSettle();
        expect(key('progress-shop-entry'), findsOneWidget);
        expect(js.single, contains('["/shop"].back()'));
        expect(t.takeException(), isNull);
      },
    );
  }
}
