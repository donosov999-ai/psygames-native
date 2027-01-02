import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/championship_count/model.dart' as count;
import 'package:psygames_flutter/games/championship_search/model.dart'
    as search;
import 'package:psygames_flutter/games/conflict_new/screen.dart';
import 'package:psygames_flutter/games/digit_span/screen.dart';
import 'package:psygames_flutter/games/find_differences/model.dart'
    as differences;
import 'package:psygames_flutter/games/find_differences/screen.dart';
import 'package:psygames_flutter/games/language_championship/screen.dart'
    as language;
import 'package:psygames_flutter/games/language_championship/dictation_rounds.dart';
import 'package:psygames_flutter/games/language_championship/dictation_series.dart';
import 'package:psygames_flutter/games/language_championship/progress.dart';
import 'package:psygames_flutter/games/language_championship/rounds.dart';
import 'package:psygames_flutter/games/math_sprint/model.dart' as sprint;
import 'package:psygames_flutter/games/navigator/route_challenges/model.dart';
import 'package:psygames_flutter/games/navigator/route_networks/model.dart';
import 'package:psygames_flutter/games/navigator/route_programs/model.dart';
import 'package:psygames_flutter/games/navigator/spatial_workshop/model.dart'
    as spatial;
import 'package:psygames_flutter/games/scholars_mate/deck.dart';
import 'package:psygames_flutter/games/scholars_mate/screen.dart';
import 'package:psygames_flutter/games/sorting_pilot/boards.dart';
import 'package:psygames_flutter/games/sorting_workshop/registry.dart'
    as sorting;
import 'package:psygames_flutter/games/words_hub/championship/model.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/hub_screen.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/voice.dart';

import '../support/spatial_frame_capture.dart';

const _output = String.fromEnvironment('ROLLUP_CAPTURE_DIR');
const _layout = String.fromEnvironment(
  'ROLLUP_CAPTURE_LAYOUT',
  defaultValue: 'all',
);

class _Screen {
  const _Screen(
    this.group,
    this.route, {
    this.start,
    this.tag,
    this.progress,
    this.prefs = const {},
  });
  final String group;
  final String route;
  final String? start, tag;
  final (String, int)? progress;
  final Map<String, Object> prefs;

  String get name =>
      [route.substring(7), ?tag].join('-').replaceAll('?mode=', '--');
}

final _screens = [
  for (final mode in WordChampionshipMode.values) _Screen('words', mode.route),
  for (final mode in count.ChampionshipCountMode.values)
    _Screen('counting', mode.route),
  for (final mode in search.ChampionshipSearchMode.values)
    _Screen('search', mode.route),
  const _Screen(
    'search',
    '/games/find-differences',
    progress: ('find_differences', 10),
  ),
  for (final route in [
    beforeQueueRoute,
    traitChainRoute,
    flipTubesRoute,
    ...sorting.WorkshopMode.values.map((m) => m.route),
  ])
    _Screen('sorting', route, start: 'sorting-ranked-start'),
  for (final route in [
    ...RouteChallenge.values.map((m) => m.route),
    ...ProgramMode.values.map((m) => m.route),
    ...NetworkMode.values.map((m) => m.route),
    ...spatial.WorkshopMode.values.map((m) => m.route),
  ])
    _Screen('spatial', route),
  for (final mode in language.ChampionshipGame.values)
    _Screen('languages-hearing', mode.route, start: 'language-champ-start'),
  for (final kind in DictationSeriesKind.values)
    _Screen('languages-hearing', kind.route, start: 'dictation-series-start'),
  for (final route in ['/games/picture-order', '/games/card-order'])
    _Screen('span', route),
  _Screen(
    'span',
    '/games/digit-span',
    prefs: {dsDeliveryKey('default'): 'chunked'},
  ),
  const _Screen('chess', '/games/scholars-mate?mode=mate-bank'),
  const _Screen('chess', '/games/find-move?mode=mate-bank'),
  for (final route in conflictGameRoutes.values)
    _Screen('attention', route, start: 'conflict-start'),
  for (final mode in ['stroop', 'flanker', 'simon', 'switching'])
    _Screen('attention', '/games/$mode-extended'),
  const _Screen(
    'counting-banks',
    '/games/mobile-balance',
    progress: ('mobile_balance', 3),
    start: 'mobile-balance-start',
  ),
  const _Screen(
    'counting-banks',
    '/games/math-slider?mode=bracket-extrema',
    progress: ('bracket_extrema', 4),
  ),
  const _Screen(
    'counting-banks',
    '/games/math-slider?mode=equal-expression-strips',
    progress: ('equal_expression_strips', 3),
  ),
  for (final (tag, level) in [
    ('addition', 1),
    ('multiplication', 5),
    ('division', 9),
    ('chain', 13),
    ('equation', 25),
  ])
    _Screen(
      'counting-banks',
      '/games/math-sprint',
      start: 'начать',
      progress: ('math_sprint', level),
      tag: tag,
    ),
  const _Screen('counting-banks', '/games/pattern'),
];

void main() {
  test('every distinct review entry is registered as a native route', () {
    expect(_screens.map((s) => s.name).toSet(), hasLength(_screens.length));
    final missing = _screens.where(
      (s) => !HybridApp.native.containsKey(s.route),
    );
    expect(missing.map((s) => s.route), isEmpty);
  });

  for (final (width, height) in [(312.0, 680.0), (402.0, 874.0)]) {
    for (final brightness in Brightness.values) {
      final layout = '${width.toInt()}x${height.toInt()}-${brightness.name}';
      if (_layout != 'all' && _layout != layout) continue;
      testWidgets(
        'championship covers in hearing hub $layout',
        skip: _output.isEmpty,
        (t) async {
          final capture = SpatialFrameCapture(t, '$_output/$layout/hub-art');
          await capture.prepare();
          t.view.physicalSize = Size(width, height);
          t.view.padding = const FakeViewPadding(top: 30, bottom: 17);
          const hub = '/games/hearing-hub';
          final state = await capture.open(hub, brightness, autoStart: false);
          final cards =
              (HybridApp.native[hub]!(state) as HubScreen).additionalCards;
          final card = cards.firstWhere(
            (card) => card.route == language.ChampionshipGame.scene.route,
          );
          final search = find.byKey(const ValueKey('hub-search'));
          await t.ensureVisible(search);
          await t.enterText(search, card.name);
          t.testTextInput.hide();
          await t.pumpAndSettle();
          final cover = find.byKey(ValueKey('hub-icon-${card.route}'));
          expect(cover, findsOneWidget);
          await t.ensureVisible(cover);
          await capture.save('hearing-hub-entry', pixelRatio: 1);
        },
      );
      for (final screen in _screens) {
        testWidgets(
          '${screen.group} ${screen.name} $layout',
          skip: _output.isEmpty,
          (t) async {
            final capture = SpatialFrameCapture(
              t,
              '$_output/$layout/${screen.group}',
            );
            await capture.prepare();
            t.view.physicalSize = Size(width, height);
            t.view.padding = const FakeViewPadding(top: 30, bottom: 17);
            LevelLadder.newScreen();
            addTearDown(LevelLadder.newScreen);
            final progress = screen.progress;
            final series = DictationSeriesKind.values
                .where((kind) => kind.route == screen.route)
                .firstOrNull;
            final scholars = screen.route != '/games/scholars-mate'
                ? null
                : ScholarsCorpus.fromJson(
                    jsonDecode(
                      File('assets/scholars_mate/puzzles.json')
                          .readAsStringSync(),
                    ) as Map<String, dynamic>,
                  );
            final state = await capture.open(
              screen.route,
              brightness,
              autoStart: false,
              settle: false,
              create: scholars != null
                  ? (state) =>
                        ScholarsMateScreen(state: state, corpus: scholars)
                  : screen.route == '/games/find-differences'
                  ? (state) => FindDifferencesScreen(
                      state: state,
                      rnd: differences.createRng('rollup-map'),
                    )
                  : series == null
                  ? null
                  : (state) => DictationSeriesScreen(
                      state: state,
                      kind: series,
                      voice: VoiceLayer(
                        backend: _CaptureVoice(),
                        soundOn: () => true,
                      ),
                    ),
              initialPrefs: {
                ...screen.prefs,
                if (progress != null) ...{
                  'psygames_${progress.$1}_level___shared__': '${progress.$2}',
                  'psygames_${progress.$1}_best___shared__': '${progress.$2}',
                },
              },
            );
            final shell = find.byType(GameShell);
            for (var i = 0; i < 15 && shell.evaluate().isEmpty; i++) {
              await t.pump(const Duration(milliseconds: 100));
            }
            expect(shell, findsOneWidget);
            await t.pump(const Duration(milliseconds: 250));
            await capture.save('${screen.name}-entry', pixelRatio: 1);
            final confirmRule = find
                .byKey(const Key('level-rule-ok'))
                .hitTestable();
            if (confirmRule.evaluate().length == 1) {
              await t.tap(confirmRule);
              await t.pumpAndSettle();
            }
            final start = screen.start == null
                ? find.byKey(const Key('game-start')).hitTestable()
                : find.byKey(ValueKey(screen.start)).hitTestable();
            final text = find.text(L.t('start')).hitTestable();
            final face = find.byKey(const Key('game-start-face')).hitTestable();
            final target = [start, face, text].firstWhere(
              (candidate) => candidate.evaluate().length == 1,
              orElse: () => start,
            );
            if (screen.route == '/games/math-sprint') {
              expect(
                target,
                findsOneWidget,
                reason: 'Open the actual practice band.',
              );
            }
            if (target.evaluate().length == 1) {
              await t.tap(target);
              await t.pump();
              // Covers the longest foreperiod without timing out a reaction trial.
              final extended = screen.route.endsWith('-extended');
              await t.pump(Duration(milliseconds: extended ? 1130 : 320));
              if (screen.group == 'words') {
                final undo = find.byKey(const Key('championship-undo'));
                final footer = find.byKey(const Key('game-bar-aurora'));
                // Aurora takes the AuxBar's children into its own footer.
                expect(
                  find.descendant(of: footer, matching: undo),
                  findsOneWidget,
                  reason:
                      'Undo must live in the shared footer: ${screen.route}',
                );
              }
              await capture.save(
                '${screen.name}-started',
                settleArt: false,
                pixelRatio: 1,
              );
              if (screen.route == '/games/math-sprint') {
                await _sprintBank(capture, screen, progress!.$2);
              }
              if (screen.route == '/games/find-differences') {
                await _mapBank(capture, screen);
              }
              if (screen.route == count.ChampionshipCountMode.roots.route) {
                await _rootAnswerStates(
                  capture,
                  screen,
                  SharedLevelStore(state),
                );
              }
              if (screen.route == language.ChampionshipGame.rule.route) {
                await _languageRuleStates(capture, screen, state);
              }
              if (series != null) {
                await _dictationStates(capture, screen, series, state);
              }
              final searchMode = search.ChampionshipSearchMode.values
                  .where((mode) => mode.route == screen.route)
                  .firstOrNull;
              if (searchMode != null) {
                await _searchStates(
                  capture,
                  screen,
                  searchMode,
                  SharedLevelStore(state),
                );
              }
            }
            expect(t.takeException(), isNull);
            await t.pumpWidget(const SizedBox());
            await t.pump();
          },
        );
      }
    }
  }
}

class _CaptureVoice implements VoiceBackend {
  @override
  Future<bool> hasSystemVoice(String locale) async => true;
  @override
  Future<bool> speakSystem(String text, String locale, double rate) async =>
      true;
  @override
  Future<bool> playUrl(String url, double rate) async => false;
  @override
  Future<void> cancel() async {}
}

Future<void> _languageRuleStates(
  SpatialFrameCapture capture,
  _Screen screen,
  SharedState state,
) async {
  final t = capture.tester;
  final round = (await LanguageChampionshipContent.load()).rules.first;
  final wrong = round.tokens.firstWhere((token) => token != round.answer.first);
  Finder tile(String token) => find.byKey(ValueKey('language-rule-$token'));
  final before = t.getRect(tile(wrong));
  expect(before.height, greaterThanOrEqualTo(48));
  expect(
    t.widget<OutlinedButton>(tile(wrong)).style?.backgroundBuilder,
    isNotNull,
  );
  await t.tap(tile(wrong).hitTestable());
  await t.pump();
  expect(find.text(L.t('incorrect')), findsOneWidget);
  expect(t.getRect(tile(wrong)), before);
  await capture.save('${screen.name}-error', settleArt: false, pixelRatio: 1);
  for (final token in round.answer) {
    expect(tile(token).hitTestable(), findsOneWidget);
    await t.tap(tile(token));
    await t.pump();
  }
  expect(LanguageSeriesProgress(state, 'rule').read(32), 1);
  await capture.save(
    '${screen.name}-accepted',
    settleArt: false,
    pixelRatio: 1,
  );
}

Future<void> _dictationStates(
  SpatialFrameCapture capture,
  _Screen screen,
  DictationSeriesKind kind,
  SharedState state,
) async {
  final t = capture.tester;
  final field = find.byKey(const Key('dictation-series-input'));
  final listen = find.byKey(const Key('dictation-series-play'));
  final footer = find.byKey(const Key('game-bar-aurora'));
  expect(find.descendant(of: footer, matching: listen), findsOneWidget);
  expect(t.widget<TextField>(field).enabled, isFalse);
  await t.tap(listen.hitTestable());
  await t.pumpAndSettle();
  expect(t.widget<TextField>(field).enabled, isTrue);
  expect(t.widget<TextField>(field).decoration?.filled, isTrue);
  await t.tap(field.hitTestable());
  t.view.viewInsets = const FakeViewPadding(bottom: 250);
  await t.pumpAndSettle();
  final available = t.view.physicalSize.height - t.view.viewInsets.bottom;
  expect(t.getRect(field).bottom, lessThan(available));
  expect(field.hitTestable(), findsOneWidget);
  await t.enterText(field, 'xxx');
  final before = t.getRect(field);
  await t.testTextInput.receiveAction(TextInputAction.done);
  await t.pumpAndSettle();
  expect(find.text(L.t('incorrect')), findsOneWidget);
  expect(t.testTextInput.isVisible, isTrue);
  expect(t.getRect(field), before);
  await capture.save(
    '${screen.name}-error-ime-inset',
    settleArt: false,
    pixelRatio: 1,
  );
  final answer = kind == DictationSeriesKind.facts
      ? factDictation['en']!.first.answers.first
      : wordDictation['en']!.first;
  await t.enterText(field, answer);
  await t.pumpAndSettle();
  expect(t.testTextInput.isVisible, isFalse);
  expect(
    LanguageSeriesProgress(state, 'dictation_${kind.name}_en').read(20),
    1,
  );
  t.view.resetViewInsets();
  await t.pump();
  await capture.save(
    '${screen.name}-accepted',
    settleArt: false,
    pixelRatio: 1,
  );
}

Future<void> _searchStates(
  SpatialFrameCapture capture,
  _Screen screen,
  search.ChampionshipSearchMode mode,
  SharedLevelStore store,
) async {
  final t = capture.tester;
  final board = search.championshipSearchBoard(mode, 1);
  final field = find.byKey(const Key('champ-search-board'));
  final footer = find.byKey(const Key('game-pause'));
  final before = (t.getRect(field), t.getRect(footer));
  Future<void> pick(int index) async {
    final tile = find.byKey(ValueKey('champ-search-cell-$index')).hitTestable();
    expect(tile, findsOneWidget);
    await t.tap(tile);
    await t.pump();
  }

  final wrong = board.marks.indexed
      .firstWhere((entry) => !board.matches(entry.$1))
      .$1;
  await pick(wrong);
  expect((t.getRect(field), t.getRect(footer)), before);
  await capture.save('${screen.name}-error', settleArt: false, pixelRatio: 1);
  await pick(board.targets.first);
  expect((t.getRect(field), t.getRect(footer)), before);
  await capture.save(
    '${screen.name}-selected',
    settleArt: false,
    pixelRatio: 1,
  );
  for (final id in board.targets.skip(1)) {
    await pick(id);
  }
  for (var i = 0; i < 15 && (await store.readStars(mode.gameId)).isEmpty; i++) {
    await t.pump(const Duration(milliseconds: 50));
  }
  expect(await store.readStars(mode.gameId), {1: 2});
  await capture.save(
    '${screen.name}-accepted',
    settleArt: false,
    pixelRatio: 1,
  );
}

Future<void> _rootAnswerStates(
  SpatialFrameCapture capture,
  _Screen screen,
  SharedLevelStore store,
) async {
  final t = capture.tester;
  Future<void> digit(String id) async {
    final control = find.byKey(ValueKey(id)).hitTestable();
    expect(control, findsOneWidget);
    await t.tap(control);
    await t.pump();
  }

  for (final key in ['champ-digit-1', 'champ-point', 'champ-digit-4']) {
    await digit(key);
  }
  expect(find.text(L.t('diogenTryAgain')), findsNothing);
  expect(await store.readStars('decimal_roots'), isEmpty);
  final zero = find.byKey(const Key('champ-digit-0'));
  final before = t.getRect(zero);
  final field = t.getRect(find.byKey(const Key('game-field')));
  expect(field.bottom - before.bottom, inInclusiveRange(0, 56));
  expect(
    Theme.of(t.element(zero)).extension<UiTemplateTheme>()?.template,
    UiTemplate.aurora,
    reason: 'numeric keys use the real chrome theme, not the Classic fallback',
  );
  await digit('champ-digit-0');
  expect(find.text(L.t('diogenTryAgain')), findsOneWidget);
  expect(find.byKey(const Key('champ-feedback-rail')), findsOneWidget);
  expect(find.byKey(const Key('answer-feedback-center-bad')), findsNothing);
  expect(find.byKey(const Key('champ-erase')).hitTestable(), findsOneWidget);
  expect(t.getRect(zero), before);
  await capture.save('${screen.name}-error', settleArt: false, pixelRatio: 1);
  await digit('champ-erase');
  await digit('champ-digit-1');
  for (
    var i = 0;
    i < 15 && (await store.readStars('decimal_roots')).isEmpty;
    i++
  ) {
    await t.pump(const Duration(milliseconds: 60));
  }
  expect(await store.readStars('decimal_roots'), {1: 2});
  expect(find.byKey(const Key('champ-submit')), findsNothing);
  await capture.save(
    '${screen.name}-accepted',
    settleArt: false,
    pixelRatio: 1,
  );
}

Future<void> _sprintBank(
  SpatialFrameCapture capture,
  _Screen screen,
  int level,
) async {
  final t = capture.tester;
  final answer = find.byKey(const Key('клавиша0')).hitTestable();
  for (var i = 0; i < 2; i++) {
    var marked = false;
    for (var digit = 0; digit < 6 && !marked; digit++) {
      await t.tap(answer);
      await t.pump();
      marked =
          find
              .byKey(const Key('answer-feedback-center-bad'))
              .evaluate()
              .isNotEmpty ||
          find
              .byKey(const Key('answer-feedback-center-good'))
              .evaluate()
              .isNotEmpty;
    }
    expect(
      marked,
      isTrue,
      reason: 'Numeric input must complete through the keypad.',
    );
    await t.pump(const Duration(milliseconds: 650));
  }
  final authored = sprint.sprintPracticeProblem(level, 2)!;
  expect(find.text(authored.display), findsOneWidget);
  await capture.save('${screen.name}-bank', settleArt: false, pixelRatio: 1);
}

Future<void> _mapBank(SpatialFrameCapture capture, _Screen screen) async {
  final t = capture.tester;
  final scene = find.byKey(const Key('сцена-право'));
  final rect = t.getRect(scene);
  final params = differences.levelParams(10);
  final rng = differences.createRng('rollup-map');
  final classic = differences.generateScene(
    rect.width,
    rect.height,
    params.objectCount,
    params.spriteAlphabet,
    rng,
  );
  final altered = differences.withDifference(
    classic,
    params.diffCount,
    params.spriteAlphabet,
    rng,
  );
  for (final i in altered.diffIdx) {
    final shape = altered.shapes[i];
    await t.tapAt(rect.topLeft + Offset(shape.x, shape.y));
    await t.pump();
  }
  await t.pump(const Duration(milliseconds: 800));
  expect(find.text('2/3'), findsOneWidget);
  await capture.save('${screen.name}-bank', settleArt: false, pixelRatio: 1);
}
