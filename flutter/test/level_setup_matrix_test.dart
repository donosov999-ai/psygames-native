import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/setup_scroll.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() => L.load('ru'));
  tearDown(GamePreset.clear);

  const routes = [
    ('mental-rotation', 'mental_rotation'),
    ('math-sprint', 'math_sprint'),
    ('find-move', 'find_move'),
    ('flanker', 'flanker'),
    ('cpt', 'cpt'),
    ('digit-span', 'digit_span_all'),
    ('memory-matrix', 'memory_matrix'),
    ('corsi', 'corsi'),
    ('corsi', 'corsi_grid'),
    ('n-back', 'n_back'),
    ('reading-span', 'reading_span'),
    ('listening-span', 'listening_span'),
    ('ospan', 'ospan'),
    ('mnemonics', 'mnemonics'),
    ('spatial-span', 'spatial_span'),
    ('rhythm-pitch', 'rhythm_pitch'),
    ('story-recall', 'story_recall'),
    ('phoneme-pairs', 'phoneme_pairs'),
    ('schulte', 'schulte_table'),
    ('proofreading', 'proofreading'),
    ('navigator', 'navigator'),
    ('trail-making', 'trail_making'),
    ('picture-pairs', 'picture_pairs'),
    ('word-pairs', 'word_pairs'),
    ('lexical-decision', 'lexical_decision'),
    ('memory-palace', 'memory_palace'),
    ('faces-names', 'faces_names'),
    ('chess-blind', 'chess_blind'),
    ('scholars-mate', 'scholars_mate'),
    ('solitaire-chess', 'solitaire_chess'),
    ('knights-queens', 'knights_queens_queens'),
    ('stroop', 'stroop'),
    ('stroop-emotional', 'stroop_emotional'),
    ('simon', 'simon'),
    ('choice-rt', 'choice_rt'),
    ('ant', 'ant'),
    ('inhibition', 'inhibition'),
    ('go-no-go', 'go_no_go'),
    ('stop-signal', 'stop_signal'),
    ('posner', 'posner'),
    ('switching-task', 'switching_task'),
    ('wcst', 'wcst'),
    ('iowa', 'iowa'),
    ('prl', 'prl'),
    ('bart', 'bart'),
    ('roll-and-bank', 'roll_and_bank'),
    ('targets', 'targets'),
    ('semantic-sort', 'semantic_sort'),
    ('cloze', 'cloze'),
  ];

  for (final (slug, gameId) in routes) {
    testWidgets(
      '$slug ($gameId): real pre-start trail, stars and read-only replay',
      (t) async {
        t.view.physicalSize = const Size(360, 640);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final level = 'psygames_${gameId}_level_nzt48';
        final stars = 'psygames_${gameId}_stars_nzt48';
        SharedPreferences.setMockInitialValues({
          uiTemplateKey: 'aurora_v1',
          'psygames_active_profile': 'nzt48',
          if (gameId == 'corsi')
            SharedState.gamePreferenceKey('corsi_layout_v2'): 'classic',
          level: '3',
          stars: '{"1":3}',
        });
        final state = await SharedState.open();
        final route = '/games/$slug';
        GamePreset.set({'hubLevelSetup': '1'});
        LevelLadder.newScreen();
        final trail = find.byKey(const Key('setup-level-trail'));
        await t.runAsync(() async {
          await t.pumpWidget(
            MaterialApp(
              theme: appShellTheme(state, brightness: Brightness.light),
              home: AuroraGameScope(
                route: route,
                child: HybridApp.native[route]!(state),
              ),
            ),
          );
          for (var i = 0; i < 45 && trail.evaluate().isEmpty; i++) {
            await Future<void>.delayed(const Duration(milliseconds: 12));
            await t.pump(const Duration(milliseconds: 20));
          }
        });
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        final rule = find.byKey(const Key('level-rule-ok'));
        if (rule.evaluate().isNotEmpty) {
          await t.tap(rule);
          await t.pumpAndSettle();
        }
        expect(trail, findsOneWidget);
        if (slug == 'corsi') expect(LevelLadder.current?.gameId, gameId);
        expect(find.byKey(const Key('setup-level-stars-1')), findsOneWidget);
        expect(t.widget<ListView>(trail).scrollDirection, Axis.horizontal);
        final mode = switch (slug) {
          'mental-rotation' => 'hub-mode-mixed',
          'schulte' => 'hub-mode-levels',
          'proofreading' => 'proof-script',
          'navigator' => 'nav-setup-mode-route-recall',
          'trail-making' => 'trail-setup-mode-a',
          'memory-matrix' => 'mm-mode',
          'n-back' => 'nb-trials',
          'reading-span' => 'rspan-level-params',
          'mnemonics' => 'mnemonics-level-line',
          'picture-pairs' => 'pp-mode-levels',
          'digit-span' => 'ds-level-what',
          'chess-blind' => 'cb-assist-board',
          'scholars-mate' => 'sm-mode',
          'knights-queens' => 'kq-mode-tour',
          'word-pairs' => 'wp-mode-random',
          'stroop' => 'stroop-mode-word',
          'inhibition' => 'inhibition-mode-stop_signal',
          'switching-task' => 'switching-mode-letters',
          'prl' => 'prl-mode-free',
          'roll-and-bank' => 'rb-setup-goal',
          'targets' => 'targets-mode-joker',
          'semantic-sort' => 'semantic-mode',
          'cloze' => 'cloze-lang',
          'lexical-decision' => 'ld-lang',
          _ => null,
        };
        final startKey = switch (slug) {
          'memory-palace' => 'mp-start',
          'faces-names' => 'fn-start',
          'word-pairs' => 'wp-start',
          'find-move' => 'fm-start',
          'chess-blind' => 'cb-start',
          'scholars-mate' => 'sm-start',
          'solitaire-chess' => 'sol-start',
          'knights-queens' => 'kq-start',
          'semantic-sort' => 'semantic-start',
          'cloze' => 'cloze-start',
          'lexical-decision' => 'ld-start',
          'story-recall' => 'story-start',
          _ => null,
        };
        final start = startKey == null
            ? find.text(L.t('start'))
            : find.byKey(Key(startKey));
        if (const {
              'digit-span',
              'memory-matrix',
              'corsi',
              'n-back',
              'reading-span',
              'listening-span',
              'ospan',
              'mnemonics',
              'spatial-span',
              'picture-pairs',
              'stroop',
              'stroop-emotional',
              'flanker',
              'simon',
              'choice-rt',
              'ant',
              'inhibition',
              'go-no-go',
              'stop-signal',
              'posner',
              'switching-task',
              'cpt',
              'wcst',
              'iowa',
              'prl',
              'bart',
              'roll-and-bank',
              'targets',
            }.contains(slug) ||
            startKey != null) {
          final preview = find.byType(GameSetupPreview);
          expect(preview, findsOneWidget);
          expect(t.getRect(preview).bottom, lessThan(t.getRect(trail).top));
          expect(start.hitTestable(), findsOneWidget);
        }
        if (mode != null) {
          final preview = find.byType(GameSetupPreview);
          final setting = find.byKey(Key(mode));
          expect(t.getRect(preview).bottom, lessThan(t.getRect(trail).top));
          expect(t.getRect(trail).bottom, lessThan(t.getRect(setting).top));
          expect(start.hitTestable(), findsOneWidget);
          final rect = t.getRect(start);
          await t.ensureVisible(setting);
          await t.pumpAndSettle();
          expect(setting.hitTestable(), findsOneWidget);
          expect(
            t.getRect(start),
            rect,
            reason: 'Start stays pinned while settings scroll',
          );
          await t.ensureVisible(trail);
          await t.pumpAndSettle();
        }
        await t.tap(find.byKey(const Key('level-node-1')));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        expect(state.get(level), '3');
        expect(state.get(stars), '{"1":3}');
        final first = t.widget<GestureDetector>(
          find.byKey(const Key('level-node-1')),
        );
        expect(
          first.onTap,
          isNull,
          reason: 'the selected level is now the active gem',
        );
        if (slug == 'knights-queens') {
          expect(LevelLadder.current?.gameId, 'knights_queens_queens');
          final tour = find.byKey(const Key('kq-mode-tour'));
          await t.ensureVisible(tour);
          await t.pumpAndSettle();
          await t.tap(tour);
          await t.pumpAndSettle();
          expect(LevelLadder.current?.gameId, 'knights_queens_tour');
          expect(find.byKey(const Key('setup-level-stars-1')), findsNothing);
          expect(state.get(level), '3');
          expect(state.get(stars), '{"1":3}');
        }
        if (slug == 'schulte') {
          final free = find.byKey(const Key('hub-mode-free'));
          await t.ensureVisible(free);
          await t.pumpAndSettle();
          await t.tap(free);
          await t.pumpAndSettle();
          expect(find.byType(GameSetupPreview), findsOneWidget);
          expect(
            trail,
            findsNothing,
            reason: 'Free mode has no fictitious level ladder',
          );
          expect(state.get(level), '3');
          expect(state.get(stars), '{"1":3}');
        }
      },
    );
  }
}
