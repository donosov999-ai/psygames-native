import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/corsi/screen.dart';
import 'package:psygames_flutter/games/quick_count/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/asset_server.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_rules.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder _key(String key) => find.byKey(ValueKey(key));

Future<void> _see(WidgetTester t, Finder f) async {
  final watch = Stopwatch()..start();
  while (f.evaluate().isEmpty && watch.elapsed < const Duration(seconds: 18)) {
    await t.pump(const Duration(milliseconds: 100));
  }
  expect(f, findsOneWidget);
}

Future<void> _tap(WidgetTester t, Finder f) async {
  await _see(t, f);
  await t.ensureVisible(f);
  await t.pump(const Duration(milliseconds: 300));
  await _see(t, f.hitTestable());
  await t.tap(f.hitTestable());
  await t.pump(const Duration(milliseconds: 350));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('existing Quick Count progress follows the game into Corsi', (
    t,
  ) async {
    final server = await AssetServer.startOfflineTest();
    addTearDown(server.stop);
    const levelKey = 'psygames_quick_count_level_free';
    const starsKey = 'psygames_quick_count_stars_free';
    const savedStars = '{"29":2,"30":3}';
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'free',
      'psygames_sound_enabled': 'false',
      'psygames_theme_override': 'light',
      uiTemplateKey: UiTemplate.aurora.id,
      'psygames_first_run_done': '1',
      'psygames_onboarding_picked_free': '1',
      'psygames_embedded_build': await server.fingerprint(),
      'psygames_streak_goal_free': '{"days":14,"startedAt":"2025-01-01","askedAt":"2025-01-01","reachedAt":null}',
      'language': 'ru',
      levelKey: '31',
      starsKey: savedStars,
      'psygames_playlists_override': jsonEncode({
        'хабы': {
          '/games/counting-hub': [
            '/games/number-run',
            {
              'маршрут': '/games/quick-count',
              'имя': 'quickCount',
              'значок': 'eye',
            },
          ],
        },
      }),
    });
    final state = await SharedState.open();
    await L.load('ru');
    await GameRules.load();
    await LevelRules.load();
    await t.pumpWidget(
      MaterialApp(
        builder: (_, child) => AppStatusBarStyle(child: child!),
        theme: appShellTheme(
          state,
          brightness: Brightness.light,
          templateOverride: UiTemplate.aurora,
        ),
        home: HybridApp(state: state, server: server),
      ),
    );
    await _see(t, _key('home-screen'));
    await _tap(t, _key('native-tab-/games'));

    Future<void> openFromCatalog(String route) async {
      final search = _key('catalog-search');
      await _tap(t, search);
      await t.enterText(search, route);
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pump(const Duration(milliseconds: 350));
      await _tap(t, _key('catalog-row-$route'));
    }

    await openFromCatalog('/games/counting-hub');
    await _see(t, _key('hub-card-/games/number-run'));
    expect(_key('hub-card-/games/quick-count'), findsNothing);
    expect(find.text(L.t('quickCount')), findsNothing);
    await _tap(t, find.byTooltip(L.t('back')));

    await openFromCatalog('/games/span');
    await _tap(t, _key('hub-card-/games/memory-matrix'));
    await _tap(t, _key('hub-mode-settings-/games/corsi'));
    await _see(t, find.byType(CorsiScreen));
    final mode = _key('hub-mode-/games/quick-count');
    expect(
      find.descendant(
        of: mode,
        matching: find.text('${L.t('unitLevelShort')} 31'),
      ),
      findsOneWidget,
    );
    await _tap(t, mode);
    await _see(t, _key('quick-count-preview-31'));
    expect(t.widget<ListTile>(mode).selected, isTrue);
    expect(_key('quick-count-cell-80'), findsOneWidget);
    expect(_key('quick-count-cell-81'), findsNothing);
    expect(
      _key('поле'),
      findsNothing,
      reason: 'setup does not start the timer',
    );
    await _tap(t, _key('game-start'));
    await _see(t, find.byType(QuickCountScreen));
    final flash = _key('поле');
    await _see(t, flash);
    final grid = t.getRect(flash);
    Finder cell(int index) =>
        find.descendant(of: flash, matching: _key('quick-count-cell-$index'));
    expect(cell(80), findsOneWidget);
    expect(cell(81), findsNothing);
    await _see(t, _key('quick-count-empty-grid'));
    expect(t.getRect(_key('quick-count-empty-grid')), grid);
    expect(_key('точка0'), findsNothing);
    expect(state.get(levelKey), '31');
    expect(state.get(starsKey), savedStars);
    final reopened = await SharedState.open();
    expect(reopened.get(levelKey), '31');
    expect(reopened.get(starsKey), savedStars);
    await t.pumpWidget(const SizedBox());
  });
}
