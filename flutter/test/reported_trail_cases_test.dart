import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/board.dart';
import 'package:psygames_flutter/games/anagrams/screen.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/authored_hub_trail.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_hud.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_rules.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/level_transition.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/trail_step_preview.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final course in ['native', 'foreign']) {
    testWidgets(
      'exact course route $course: solve the first word on a clean profile',
      (t) async {
        final state = await _setup(t);
        final route = '/games/anagrams?course=$course';
        GamePreset.set({'course': course, 'hubLevelSetup': '1'});
        GameRules.currentRoute = route;
        final start = find.byKey(const Key('game-start')).hitTestable();
        await t.pumpWidget(
          _app(HybridApp.native[HybridApp.routeOf(route)]!(state)),
        );
        await _ready(t, start);
        await t.tap(start);
        await t.pump();
        await _ready(t, find.byType(AnagramsScreen));
        final board = find.descendant(
          of: find.byType(AnagramsScreen),
          matching: find.byType(AnagramBoard),
        );
        await _ready(t, board);
        expect(start, findsNothing, reason: 'One tap from the course preview');
        final first = t.widget<AnagramBoard>(board).target;
        await _spell(t, board);
        await t.pumpAndSettle();
        final second = t.widget<AnagramBoard>(board).target;
        expect(second, isNot(first));
        expect(_hud(t, 'round'), '2/3');
        expect(t.takeException(), isNull);
        debugPrint('ANSWER $course: $first -> $second, round 2/3');
      },
    );
  }

  testWidgets('Words guest shows the trail step without changing personal progress', (
    t,
  ) async {
    final state = await _setup(t);
    final store = SharedLevelStore(state);
    await store.writeInt('anagrams.level', 5);
    const route = '/games/anagrams?sourceLang=ru&targetLang=en';
    const task = 'language-course/anagrams/regular/market-labels';
    GamePreset.set({
      'auto': '1',
      'ladderGame': 'words_hub_trail_ru_en',
      'ladderLevel': '3',
      'ladderRun': '42',
      'trailTask': task,
      'sourceLang': 'ru',
      'targetLang': 'en',
    });
    GameRules.currentRoute = route;
    await t.pumpWidget(
      _app(HybridApp.native[HybridApp.routeOf(route)]!(state)),
    );
    final board = find.byType(AnagramBoard);
    await _ready(t, board);
    expect(_hud(t, 'trailStep'), '3');
    final first = t.widget<AnagramBoard>(board).target;
    await _spell(t, board);
    await t.pumpAndSettle();
    expect(t.widget<AnagramBoard>(board).target, isNot(first));
    expect(_hud(t, 'round'), '2/3');
    expect(await store.readInt('anagrams.level'), 5);
    // Пауза транзитного гостя показывает тот же HUD, что поле: шаг тропы,
    // а не неоднозначный «Уровень».
    final semantics = t.ensureSemantics();
    final pause = find.byKey(const Key('game-pause')).hitTestable();
    await _ready(t, pause);
    await t.tap(pause);
    await t.pumpAndSettle();
    expect(
      find.bySemanticsLabel(RegExp('^${RegExp.escape(L.t('trailStep'))}: 3(\n|\$)')),
      findsOneWidget,
      reason: 'pause HUD must show the trail step like the field does',
    );
    expect(
      find.bySemanticsLabel(RegExp('^${RegExp.escape(L.t('level'))}: ')),
      findsNothing,
      reason: 'a transit guest has no ambiguous "level" chip in pause',
    );
    await t.tap(find.byKey(const Key('pause-resume')));
    await t.pumpAndSettle();
    expect(t.widget<AnagramBoard>(board).target, isNot(first));
    semantics.dispose();
    expect(t.takeException(), isNull);
  });

  for (final (host, route) in [
    ('sorting_hub_trail', '/games/cake-sort'),
    ('spatial_hub_trail', '/games/one-line'),
  ]) {
    testWidgets('$host guest shows its actual trail step in the shared HUD', (
      t,
    ) async {
      final state = await _setup(t);
      GamePreset.set({
        'auto': '1',
        'ladderGame': host,
        'ladderLevel': '7',
        'ladderRun': '43',
        'trailTask': 'diagnostic/known-first-board',
        'lvl': '1',
        'level': '1',
      });
      GameRules.currentRoute = route;
      await t.pumpWidget(
        _app(HybridApp.native[HybridApp.routeOf(route)]!(state)),
      );
      for (var i = 0; i < 80; i++) {
        final hud = find.byType(GameHud).evaluate().singleOrNull?.widget as GameHud?;
        if (hud?.items.any((field) => field.label == L.t('trailStep')) == true) {
          break;
        }
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 15)),
        );
        await t.pump(const Duration(milliseconds: 30));
      }
      expect(_hud(t, 'trailStep'), '7');
      expect(GamePreset.str('ladderLevel'), '7');
    });
  }

  testWidgets(
    'shared queue after a Skip: victory, real launch and cold reopen choose C1',
    (t) async {
      final state = await _setup(t);
      final played = <String>[];
      int? journeyTarget;
      AuthoredTrailStep step(String id, String route) => AuthoredTrailStep(
        id,
        id,
        (context, state, host, {skipAction}) async {
          played.add(id);
          if (id == 'A1' && played.length == 1) return TransitOutcome.skipped;
          if (id == 'B1') {
            expect(
              await host.win(report: false, emitOutcome: false, stars: 3),
              isTrue,
            );
            journeyTarget = host.lastUnlock?.to;
            return TransitOutcome.passed;
          }
          return TransitOutcome.left;
        },
        preview: TrailStepPreview(taskId: id, route: route, example: Text(id)),
      );
      Widget app(SharedState shared) => _app(
          AuthoredHubTrail(
            state: shared,
            host: 'trail_audit_queue',
            title: 'Тропа',
            adaptive: true,
            composition: const AuthoredTrailComposition(
              hubRoute: '/games/test-hub',
              trailRoute: '/games/test-trail',
              rosterFromPlayable: true,
            ),
            load: () async => [
              step('A1', '/games/a'),
              step('B1', '/games/b'),
              step('C1', '/games/c'),
              step('A2', '/games/a'),
              step('B2', '/games/b'),
              step('C2', '/games/c'),
            ],
          ),
      );
      await t.pumpWidget(app(state));
      final start = find.byKey(const Key('authored-trail-start')).hitTestable();
      await _ready(t, start);
      await t.tap(start);
      for (var i = 0; i < 80 && played.length < 3; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 12)),
        );
        await t.pump(const Duration(milliseconds: 35));
      }
      expect(played, ['A1', 'B1', 'C1']);
      expect(AuthoredTrailProgress.read(state, 'aurora', 'trail_audit_queue'), {
        'B1': 3,
      });
      expect(journeyTarget, 3);
      await t.pumpAndSettle();
      await t.pumpWidget(const SizedBox());
      final reopened = await SharedState.open();
      await t.pumpWidget(app(reopened));
      await _ready(t, start);
      await t.tap(start);
      for (var i = 0; i < 80 && played.length < 4; i++) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 12)),
        );
        await t.pump(const Duration(milliseconds: 35));
      }
      expect(played, ['A1', 'B1', 'C1', 'C1']);
      expect(AuthoredTrailProgress.read(reopened, 'aurora', 'trail_audit_queue'), {
        'B1': 3,
      });
    },
  );

  test('adaptive next-step decision is cached for animation and continuation', () async {
    final state = await SharedState.open();
    var calls = 0;
    final progress = AuthoredTrailProgress(
      state,
      'aurora',
      'trail_audit_queue',
      ['A1', 'B1'],
      1,
      adaptiveNext: (stars, next) {
        calls++;
        return 1;
      },
    );
    expect(progress.nextJourneyPosition(1), 2);
    expect(progress.nextJourneyPosition(1), 2);
    expect(progress.adaptiveNextIndex, 1);
    expect(calls, 1);
  });

  test('adaptive next-step is not asked when the map is complete', () async {
    final state = await SharedState.open();
    await state.set(
      AuthoredTrailProgress.key('aurora', 'trail_audit_queue'),
      jsonEncode({'A1': 3, 'B1': 3}),
    );
    var calls = 0;
    final progress = AuthoredTrailProgress(
      state,
      'aurora',
      'trail_audit_queue',
      ['A1', 'B1'],
      1,
      adaptiveNext: (stars, next) {
        calls++;
        return 0;
      },
    );
    expect(progress.nextJourneyPosition(1), isNull);
    expect(progress.adaptiveNextIndex, isNull);
    expect(calls, 0);
  });
}

Future<SharedState> _setup(WidgetTester t) async {
  SharedPreferences.setMockInitialValues({
    'language': 'ru',
    'psygames_active_profile': 'aurora',
  });
  await L.load('ru');
  final audio =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final channel = const MethodChannel('xyz.luan/audioplayers.global/events');
  audio.setMockMethodCallHandler(channel, (_) async => null);
  final effects = LevelResult.effects;
  LevelResult.effects = false;
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  addTearDown(() {
    audio.setMockMethodCallHandler(channel, null);
    t.view.reset();
    GamePreset.clear();
    GameRules.currentRoute = null;
    LevelResult.effects = effects;
  });
  return SharedState.open();
}

Widget _app(Widget body) => MaterialApp(
  theme: applyUiTemplate(
    classicShellTheme(Brightness.light),
    UiTemplate.aurora,
  ),
  home: body,
);

Future<void> _ready(WidgetTester t, Finder find) async {
  for (var i = 0; i < 100 && find.evaluate().isEmpty; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 15)),
    );
    await t.pump(const Duration(milliseconds: 30));
  }
  expect(find, findsOneWidget);
}

Future<void> _spell(WidgetTester t, Finder finder) async {
  final board = t.widget<AnagramBoard>(finder);
  final used = <int>{};
  for (final letter in board.target.toUpperCase().characters) {
    final index = board.letters.indexed
        .firstWhere(
          (entry) =>
              !used.contains(entry.$1) && entry.$2.toUpperCase() == letter,
        )
        .$1;
    used.add(index);
    await t.tap(find.byKey(ValueKey('letter-$index')).hitTestable());
    await t.pump();
  }
}

String _hud(WidgetTester t, String labelKey) => t
    .widget<GameHud>(find.byType(GameHud))
    .items
    .singleWhere((field) => field.label == L.t(labelKey))
    .value;
