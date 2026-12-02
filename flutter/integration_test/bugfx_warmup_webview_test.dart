import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:practice_kit/practice_kit.dart' show StepNowPanel;
import 'package:psygames_flutter/games/corsi/screen.dart';
import 'package:psygames_flutter/games/memory_matrix/screen.dart';
import 'package:psygames_flutter/games/pause/screen.dart';
import 'package:psygames_flutter/games/puzzles/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/asset_server.dart';
import 'package:psygames_flutter/shell/compact_workout_art.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_rules.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/sessions.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _steps = [
  {
    'game_id': 'puzzles',
    'game_route': '/games/puzzles',
    'mode': 'Galaxies',
    'difficulty': 'easy',
    'est_duration_sec': 45,
  },
  {
    'game_id': 'corsi',
    'game_route': '/games/corsi',
    'mode': 'forward',
    'settings': {'startLen': 3},
    'est_duration_sec': 45,
  },
  {
    'game_id': 'breathing',
    'game_route': '/games/breathing',
    'settings': {'tech': 'calm478', 'dim': '1', 'level': 1},
    'est_duration_sec': 75,
  },
  {
    'game_id': 'puzzles',
    'game_route': '/games/puzzles',
    'mode': 'Palisade',
    'settings': {'level': 1},
    'est_duration_sec': 45,
  },
  {
    'game_id': 'corsi',
    'game_route': '/games/corsi',
    'mode': 'forward',
    // A deliberately fixed step uses mode and startLen, not the current
    // training ladder. The earlier Corsi step exercises the progressive path.
    'settings': {'startLen': 3, 'level': 1},
    'est_duration_sec': 45,
  },
];

const _capture = bool.fromEnvironment('PSY_BUGFX_CAPTURE_FRAMES');
const _captureOrigin = String.fromEnvironment('PSY_BUGFX_CAPTURE_ORIGIN');

const _alternateEvening = [
  // Memory Matrix and Corsi share the visual-memory skill and memory
  // category. Their measured durations also fit the replacement window.
  {
    'game_id': 'memory_matrix',
    'game_route': '/games/memory-matrix',
    'mode': '3x3',
    'est_duration_sec': 45,
  },
];

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'real workout: skip, replace, play Corsi in both directions and scope night dimming',
    (t) async {
      final server = await AssetServer.startOfflineTest();
      addTearDown(server.stop);
      expect(
        await server.has('warmup-picker.html'),
        isTrue,
        reason:
            'embed the web build before running the native integration test',
      );
      final embeddedVersion = await server.fingerprint();
      final today = DateTime.now().weekday % 7;
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
        'psygames_theme_override': 'light',
        'psygames_first_run_done': '1',
        'psygames_onboarding_picked_free': '1',
        'psygames_onboarding_picked_nzt48': '1',
        'psygames_embedded_build': embeddedVersion,
        'psygames_corsi_level_nzt48': '12',
        'language': 'ru',
        'psygames_playlists_override': jsonEncode({
          'профили': {
            'nzt48': {
              'сетка': {
                for (var day = 0; day < 7; day++)
                  '$day': {
                    'вечер': {'5': day == today ? _steps : _alternateEvening},
                  },
              },
            },
          },
        }),
      });
      final state = await SharedState.open();
      await L.load('ru');
      await GameRules.load();
      await LevelRules.load();
      final captureKey = GlobalKey();
      Future<void> capture(String name) async {
        if (!_capture) return;
        final directory = await getApplicationDocumentsDirectory();
        final output = await Directory('${directory.path}/bugfx-night-frames')
            .create();
        final frame =
            captureKey.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final image = await frame.toImage(pixelRatio: 2);
        try {
          final png = (await image.toByteData(format: ui.ImageByteFormat.png))!;
          final bytes = png.buffer.asUint8List(
            png.offsetInBytes,
            png.lengthInBytes,
          );
          if (_captureOrigin.isEmpty) {
            await File('${output.path}/$name.png')
                .writeAsBytes(bytes, flush: true);
          } else {
            // `flutter test` may remove the simulator app during teardown.
            // For retained test artifacts, write only to an explicit local sink.
            final uri = Uri.parse('$_captureOrigin/$name.png');
            expect(uri.scheme, 'http');
            expect(uri.host, '127.0.0.1');
            final http = HttpClient();
            try {
              final request = await http.postUrl(uri);
              request.headers.contentType = ContentType('image', 'png');
              request.add(bytes);
              final response = await request.close();
              await response.drain<void>();
              expect(response.statusCode, HttpStatus.created);
            } finally {
              http.close(force: true);
            }
          }
        } finally {
          image.dispose();
        }
      }

      await t.pumpWidget(
        RepaintBoundary(
          key: captureKey,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            builder: (_, child) => AppStatusBarStyle(child: child!),
            themeMode: appThemeMode(state),
            theme: appShellTheme(
              state,
              brightness: Brightness.light,
              templateOverride: UiTemplate.aurora,
            ),
            darkTheme: appShellTheme(
              state,
              brightness: Brightness.dark,
              templateOverride: UiTemplate.aurora,
            ),
            home: HybridApp(state: state, server: server),
          ),
        ),
      );

      Future<void> waitFor(Finder finder, {String? reason}) async {
        final end = DateTime.now().add(const Duration(seconds: 20));
        while (finder.evaluate().isEmpty && DateTime.now().isBefore(end)) {
          await t.pump(const Duration(milliseconds: 125));
        }
        if (finder.evaluate().isEmpty) {
          final web = await HybridApp.runJs
              ?.call(
                'JSON.stringify({path:location.pathname,scheme:location.protocol,'
                'warmup:typeof window.__psyWarmupHost, ready:document.readyState})',
              )
              .timeout(const Duration(seconds: 3));
          fail('${reason ?? finder.toString()}; WebView: $web');
        }
        expect(finder, findsOneWidget, reason: reason);
      }

      final readyBy = DateTime.now().add(const Duration(seconds: 45));
      var hydrated = false;
      while (!hydrated && DateTime.now().isBefore(readyBy)) {
        await t.pump(const Duration(milliseconds: 125));
        try {
          final result = await HybridApp.runJs?.call(
            'Boolean(location.pathname==="/" && window.__psyReplace && '
            'window.__psyWarmupHost)',
          );
          hydrated = result == true || result == 'true';
        } on Exception {
          // WKWebView can reject an evaluation as it swaps in the first page.
        }
      }
      expect(
        hydrated,
        isTrue,
        reason: 'load the real shell before touching a tab',
      );
      const picker = ValueKey('native-tab-/warmup-picker');
      await waitFor(find.byKey(picker));
      await t.tap(find.byKey(picker));
      final evening = find.byKey(const Key('warmup-card-evening'));
      await waitFor(evening);
      await t.ensureVisible(evening);
      await t.tap(evening);
      final start = find.byWidgetPredicate(
        (w) =>
            w is FilledButton &&
            w.key == const Key('warmup-picker-start') &&
            w.onPressed != null,
      );
      await waitFor(
        find.byWidgetPredicate(
          (w) => w is WorkoutTimeGem && w.id == 'evening' && w.selected,
        ),
      );
      await waitFor(start);
      await t.tap(start);
      await waitFor(
        find.byType(PuzzlesScreen),
        reason: 'the first step is the actual native game',
      );
      await waitFor(
        find.byKey(const Key('board')),
        reason: 'the native Tatham board loads',
      );
      // iOS slides the route in from the right. Verify final geometry,
      // not the position in an arbitrary frame of the route animation.
      await t.pump(const Duration(milliseconds: 600));
      expect(GamePreset.str('mode'), 'Galaxies');
      expect(GamePreset.str('wuStep'), '0');
      final runId = GamePreset.str('wuRun');
      final attemptId = GamePreset.str('wuAttempt');
      expect(runId, isNotEmpty);
      expect(attemptId, isNotEmpty);
      final skip = find.byKey(const Key('warmup-skip-step'));
      final position = t.getCenter(skip);
      final pause = find.byKey(const Key('game-pause'));
      final pausePosition = t.getCenter(pause);
      void expectSameSlot() {
        expect(
          (t.getCenter(skip) - position).distance,
          lessThan(.1),
          reason: 'Skip: $position → ${t.getRect(skip)}',
        );
        expect(
          (t.getCenter(pause) - pausePosition).distance,
          lessThan(.1),
          reason: 'Pause: $pausePosition → ${t.getRect(pause)}',
        );
      }

      final confirm = find.byKey(const Key('skip-step-confirm'));
      final bridgeStart = find.byKey(const Key('warmup-bridge-web-start'));

      Future<void> skipTo(Finder next, {bool dimmed = false}) async {
        await t.tap(skip);
        await waitFor(confirm);
        final dialog = t.element(find.byType(AlertDialog));
        expect(
          Theme.of(dialog).brightness,
          dimmed ? Brightness.dark : Brightness.light,
        );
        await t.tap(confirm);

        // Press Start on the intermission, not "skip next"; that action
        // intentionally advances a second step.
        final bridgeDeadline = DateTime.now().add(const Duration(seconds: 20));
        while (bridgeStart.hitTestable().evaluate().isEmpty &&
            next.evaluate().isEmpty) {
          expect(
            find.byKey(const Key('skip-step-failed')),
            findsNothing,
            reason: 'the real workout accepted the owner',
          );
          await t.pump(const Duration(milliseconds: 100));
          if (DateTime.now().isAfter(bridgeDeadline)) {
            fail('neither the bridge nor the next game opened');
          }
        }
        if (bridgeStart.hitTestable().evaluate().isNotEmpty) {
          await t.tap(bridgeStart.hitTestable());
        }
        await waitFor(next);
        await waitFor(skip);
        await t.pump(const Duration(milliseconds: 600));
        expectSameSlot();
      }

      Future<void> playCorsiRound({
        required bool reverse,
        required int length,
        required String instruction,
        String? frameName,
      }) async {
        final prompt = find.byKey(const Key('corsi-direction-prompt'));
        final board = find.byType(CorsiBoardView);
        await waitFor(prompt);
        expect(t.widget<Text>(prompt).data, instruction);
        final geometry = t.getRect(board);
        Finder block(int n) => find.byKey(Key('corsi-block-$n'));
        bool glowing(int n) {
          final context = t.element(block(n));
          return context.findAncestorWidgetOfExactType<Material>()?.color ==
              Theme.of(context).colorScheme.primary;
        }

        final observed = <int>[];
        int? previous;
        for (
          var i = 0;
          i < 170 && t.widget<InkWell>(block(0)).onTap == null;
          i++
        ) {
          final glow = [
            for (var n = 0; n < 9; n++)
              if (glowing(n)) n,
          ];
          expect(glow.length, lessThanOrEqualTo(1));
          if (glow.isNotEmpty && glow.single != previous) {
            observed.add(glow.single);
          }
          previous = glow.firstOrNull;
          await t.pump(const Duration(milliseconds: 60));
        }
        expect(observed, hasLength(length));
        expect(t.getRect(board), geometry);
        expect(t.widget<Text>(prompt).data, instruction);
        expect(t.widget<InkWell>(block(0)).onTap, isNotNull);
        if (frameName != null) await capture(frameName);
        final sequence = reverse ? observed.reversed : observed;
        for (final n in sequence) {
          await t.tap(block(n));
          await t.pump();
        }
        expect(
          glowing(sequence.last),
          isTrue,
          reason: 'the observed sequence must be accepted in the advertised direction',
        );
      }

      Brightness? gameBrightness() =>
          GameShell.auroraFrameOf(t.element(find.byType(GameShell)))
              ?.brightness;
      Color? stepSurface() => t
          .widget<Material>(find.byKey(const Key('warmup-step-surface')))
          .color;
      final lightSurface = appShellTheme(
        state,
        brightness: Brightness.light,
        templateOverride: UiTemplate.aurora,
      ).colorScheme.surface;
      final dimSurface = appShellTheme(
        state,
        brightness: Brightness.dark,
        templateOverride: UiTemplate.aurora,
      ).colorScheme.surface;

      await skipTo(find.byType(CorsiScreen));
      expect(GamePreset.str('wuRun'), runId);
      expect(GamePreset.str('wuStep'), '1');
      expect(GamePreset.str('wuAttempt'), isNot(attemptId));
      expect(find.byType(PuzzlesScreen), findsNothing);
      expect(GamePreset.str('mode'), 'forward');
      expect(GamePreset.progressive, isTrue);
      await playCorsiRound(
        reverse: true,
        length: 8,
        instruction: 'Повторите в обратном порядке',
        frameName: 'corsi-progressive-backward',
      );

      final replacedAttempt = GamePreset.str('wuAttempt');
      await t.tap(skip);
      final replace = find.byKey(const Key('skip-step-replace'));
      await waitFor(replace);
      await t.tap(replace);
      await waitFor(find.byType(MemoryMatrixScreen));
      final outgoing = find.byType(CorsiScreen);
      final routeDeadline = DateTime.now().add(const Duration(seconds: 6));
      while (outgoing.evaluate().isNotEmpty &&
          DateTime.now().isBefore(routeDeadline)) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(
        outgoing,
        findsNothing,
        reason: 'replacement settles before measuring shared buttons',
      );
      await t.pump(const Duration(milliseconds: 100));
      expect(GamePreset.str('wuRun'), runId);
      expect(GamePreset.str('wuStep'), '1');
      expect(GamePreset.str('wuAttempt'), isNot(replacedAttempt));
      final oldOwner = jsonEncode({
        'run_id': runId,
        'step_idx': 1,
        'attempt_id': replacedAttempt,
      });
      final stale = await HybridApp.runJs?.call(
        'Boolean(window.__psyWarmupHost.skip($oldOwner))',
      );
      expect(stale == false || stale == 'false', isTrue);
      await waitFor(skip);
      expectSameSlot();
      expect(readSessions(state, const {}), isEmpty);
      expect(gameBrightness(), Brightness.light);
      expect(stepSurface(), lightSurface);
      expect(state.get('psygames_theme_override'), 'light');
      await capture('01-before-breathing');

      await skipTo(find.byType(PauseScreen));
      expect(GamePreset.str('wuRun'), runId);
      expect(GamePreset.str('wuStep'), '2');
      expect(GamePreset.flag('dim'), isTrue);
      expect(gameBrightness(), Brightness.dark);
      expect(stepSurface(), dimSurface);
      expect(appThemeMode(state), ThemeMode.light);
      final phase = find.byKey(const Key('pause-skip'));
      await waitFor(phase);
      await waitFor(find.byKey(const Key('pause-playing')));
      Object? currentCue() => t
          .widget<StepNowPanel>(find.byType(StepNowPanel))
          .cues
          .single['stepId'];
      final beforeCue = currentCue();
      expect(beforeCue, isNotNull);
      await capture('02-night-breathing');
      final breathAttempt = GamePreset.str('wuAttempt');
      await t.tap(phase);
      await t.pump(const Duration(milliseconds: 600));
      expect(confirm, findsNothing);
      expect(find.byType(PauseScreen), findsOneWidget);
      expect(GamePreset.str('wuRun'), runId);
      expect(GamePreset.str('wuStep'), '2');
      expect(GamePreset.str('wuAttempt'), breathAttempt);
      expect(currentCue(), isNot(beforeCue));
      expect(readSessions(state, const {}), isEmpty);
      await skipTo(find.byType(PuzzlesScreen), dimmed: true);
      expect(GamePreset.str('wuStep'), '3');
      expect(GamePreset.str('wuRun'), runId);
      expect(GamePreset.flag('dim'), isFalse);
      expect(gameBrightness(), Brightness.light);
      expect(stepSurface(), lightSurface);
      expect(appThemeMode(state), ThemeMode.light);
      expect(state.get('psygames_theme_override'), 'light');

      expect(GamePreset.str('mode'), 'Palisade');
      final semantics = t.ensureSemantics();
      final board = find.byKey(const Key('board'));
      await waitFor(board);
      final palisadeAttempt = GamePreset.str('wuAttempt');
      final stars = state.get('psygames_puzzles_palisade_stars_nzt48');
      expect(find.text('1/4'), findsOneWidget);
      await t.tap(find.bySemanticsLabel(L.t('puzzleShowSolution')));
      final retry = find.byKey(const Key('puzzle-solution-retry'));
      await waitFor(retry);
      expect(PuzzlesScreen.debugEngine!.status, 1);
      expect(find.byKey(const Key('next')), findsNothing);
      expect(GamePreset.str('wuAttempt'), palisadeAttempt);
      expect(GamePreset.str('wuStep'), '3');
      expect(readSessions(state, const {}), isEmpty);
      expect(state.get('psygames_puzzles_palisade_stars_nzt48'), stars);
      await t.tap(retry);
      await t.pump(const Duration(milliseconds: 600));
      expect(retry, findsNothing);
      expect(PuzzlesScreen.debugEngine!.status, 0);
      expect(find.text('1/4'), findsOneWidget);
      expect(GamePreset.str('wuAttempt'), palisadeAttempt);
      expect(GamePreset.str('wuStep'), '3');
      expectSameSlot();

      // Check real touch input before skipping the retried board, not only
      // a changed label. Palisade accepts taps near internal borders.
      final engine = PuzzlesScreen.debugEngine!;
      final basePos = engine.statePos;
      final area = t.getRect(board);
      for (final (x, y) in [(.22, .13), (.32, .13), (.41, .13), (.50, .30)]) {
        if (engine.statePos > basePos) break;
        await t.tapAt(area.topLeft + Offset(area.width * x, area.height * y));
        await t.pump();
      }
      expect(engine.statePos, greaterThan(basePos));
      semantics.dispose();
      await skipTo(find.byType(CorsiScreen));
      expect(GamePreset.str('wuStep'), '4');
      expect(GamePreset.str('wuRun'), runId);
      expect(GamePreset.str('wuAttempt'), isNot(palisadeAttempt));
      expect(readSessions(state, const {}), isEmpty);
      expect(state.get('psygames_puzzles_palisade_stars_nzt48'), stars);
      expect(GamePreset.str('mode'), 'forward');
      expect(GamePreset.isPreset, isTrue);
      await playCorsiRound(
        reverse: false,
        length: 3,
        instruction: 'Повторите в том же порядке',
        frameName: '03-after-breathing-corsi-forward',
      );
      expect(readSessions(state, const {}), isEmpty);
      await t.pumpWidget(const SizedBox());
    },
  );
}
