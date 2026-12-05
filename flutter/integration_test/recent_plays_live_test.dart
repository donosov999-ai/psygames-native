import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:psygames_flutter/games/corsi/screen.dart';
import 'package:psygames_flutter/games/word_pairs/model.dart';
import 'package:psygames_flutter/games/word_pairs/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/asset_server.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_rules.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/sessions.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('daily credit is real and recent games come from played rounds', (
    t,
  ) async {
    final server = await AssetServer.startOfflineTest();
    addTearDown(server.stop);
    final embeddedVersion = await server.fingerprint();
    SharedPreferences.setMockInitialValues({
      'psygames_active_profile': 'free',
      'psygames_theme_override': 'light',
      uiTemplateKey: UiTemplate.aurora.id,
      'psygames_first_run_done': '1',
      'psygames_onboarding_picked_free': '1',
      'psygames_embedded_build': embeddedVersion,
      'psygames_tokens_v1': '{"free":100}',
      'psygames_streak_goal_free': '{"days":14,"startedAt":"2025-01-01","askedAt":"2025-01-01","reachedAt":null}',
      'language': 'ru',
    });
    final state = await SharedState.open();
    await L.load('ru');
    await GameRules.load();
    await LevelRules.load();

    Finder key(String key) => find.byKey(ValueKey(key));
    Future<void> waitFor(bool Function() ready, String description) async {
      final end = DateTime.now().add(const Duration(seconds: 20));
      while (!ready() && DateTime.now().isBefore(end)) {
        await t.pump(const Duration(milliseconds: 125));
      }
      expect(ready(), isTrue, reason: description);
    }

    Future<void> visible(Finder finder) =>
        waitFor(() => finder.evaluate().length == 1, '$finder');
    Future<void> tap(Finder finder) async {
      await visible(finder.hitTestable());
      await t.tap(finder.hitTestable());
      await t.pump(const Duration(milliseconds: 400));
    }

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
    await visible(key('home-screen'));
    bool bridgeReady = false;
    final bootDeadline = DateTime.now().add(const Duration(seconds: 30));
    while (!bridgeReady && DateTime.now().isBefore(bootDeadline)) {
      await t.pump(const Duration(milliseconds: 125));
      try {
        final ready = await HybridApp.runJs?.call(
          'location.pathname === "/" && typeof window.__psySaveSession === "function"',
        );
        bridgeReady = ready == true || ready == 'true';
      } on Exception {
        // The WebView may still be swapping in the bundled page.
      }
    }
    expect(bridgeReady, isTrue, reason: 'bundled save bridge ready');
    await t.pump(const Duration(milliseconds: 450));
    Map<String, dynamic> saved(String name) =>
        jsonDecode(state.get(name) ?? '{}') as Map<String, dynamic>;
    await visible(key('home-login-bonus'));
    expect(saved('psygames_tokens_v1')[state.activeProfile], 115);
    expect(
      saved('psygames_streak_v1')[state.activeProfile]['awardedToday'],
      15,
    );
    expect(key('goal-sheet'), findsNothing);
    final wordPairs = find.byType(WordPairsScreen);
    final recent = key('recent-/games/word-pairs');
    final corsiRecent = key('recent-/games/corsi');
    expect(recent, findsNothing);
    await tap(key('native-tab-/games'));
    final search = key('catalog-search');
    await visible(search.hitTestable());
    await tap(key('native-tab-/'));
    await visible(key('home-login-bonus'));
    expect(saved('psygames_tokens_v1')[state.activeProfile], 115);
    expect(key('goal-sheet'), findsNothing);
    await tap(key('native-tab-/games'));
    await visible(search.hitTestable());

    Future<void> enterQuery(String text) async {
      await tap(search);
      final editable = find.descendant(
        of: search,
        matching: find.byType(EditableText),
      );
      await visible(editable);
      await waitFor(
        () => t.widget<EditableText>(editable).focusNode.hasFocus,
        'catalog search gained keyboard focus',
      );
      await t.enterText(search, text);
      await t.pump(const Duration(milliseconds: 350));
      expect(t.widget<TextField>(search).controller!.text, text);
    }

    await enterQuery('/games/corsi');
    await tap(key('catalog-row-/games/corsi'));
    await visible(find.byType(CorsiScreen));
    await tap(key('game-back'));
    await visible(search.hitTestable());
    await tap(key('catalog-search-clear'));
    expect(corsiRecent, findsNothing);
    expect(readSessions(state, const {}), isEmpty);

    FocusManager.instance.primaryFocus?.unfocus();
    await t.pump(const Duration(milliseconds: 300));
    await enterQuery('Пары слов');
    expect(key('catalog-nothing'), findsNothing);
    final wordPairsRow = key('catalog-row-/games/word-pairs');
    await visible(wordPairsRow);
    await t.ensureVisible(wordPairsRow);
    await tap(wordPairsRow);
    await visible(wordPairs);
    await tap(key('wp-start'));
    await tap(key('wp-check'));
    final round = (t.state(wordPairs) as dynamic).session as WordPairsSession;
    for (final pair in round.pairs) {
      await tap(key('wp-left-${pair.id}'));
      await tap(key('wp-right-${pair.right}'));
    }
    await visible(key('level-result'));
    expect(round.passed, isTrue);
    // The local native report predates GameSession.passed; verify the
    // UI result above and that the same exercise reached the actual journal.
    await waitFor(
      () => readSessions(state, const {}).any(
        (s) =>
            s['game_type'] == 'word_pairs' &&
            s['profile_id'] == state.activeProfile,
      ),
      'round crosses the real WebView save bridge',
    );
    await tap(key('game-back'));
    await tap(key('catalog-search-clear'));
    await tap(key('native-tab-/'));
    await visible(
      find.descendant(of: key('home-recently-played'), matching: recent),
    );
    expect(corsiRecent, findsNothing);
    await tap(key('home-login-favourite'));
    await visible(wordPairs);
    await tap(key('game-back'));
    await visible(key('home-login-bonus'));
    await tap(key('native-tab-/games'));
    await visible(
      find.descendant(of: key('catalog-recently-played'), matching: recent),
    );
    expect(t.getBottomLeft(search).dy, lessThan(t.getTopLeft(recent).dy));
    expect(corsiRecent, findsNothing);
    await tap(recent);
    await visible(wordPairs);
    await t.pumpWidget(const SizedBox());
  });
}
