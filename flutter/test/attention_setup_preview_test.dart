import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/cpt/model.dart';
import 'package:psygames_flutter/games/object_tracker/model.dart';
import 'package:psygames_flutter/games/roll_and_bank/model.dart';
import 'package:psygames_flutter/games/sdmt/model.dart' as sdmt;
import 'package:psygames_flutter/games/targets/screen.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_rules.dart';
import 'package:psygames_flutter/shell/session_report.dart';
import 'package:psygames_flutter/shell/setup_scroll.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _attentionPreviews = [
  'ant',
  'choice-rt',
  'cpt',
  'flanker',
  'go-no-go',
  'inhibition',
  'posner',
  'simon',
  'stop-signal',
  'stroop',
  'stroop-emotional',
  'switching-task',
  'targets',
  'bart',
  'iowa',
  'prl',
  'roll-and-bank',
  'wcst',
  'sdmt',
  'object-tracker',
];

void main() {
  setUpAll(() async {
    await L.load('ru');
    LevelRules.debugSetTable({});
  });
  tearDownAll(() => LevelRules.debugSetTable(null));
  tearDown(() {
    GamePreset.clear();
    SessionReport.sink = null;
  });

  for (final (index, slug) in _attentionPreviews.indexed) {
    testWidgets('$slug: passive level preview on a 312 px screen', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(312, 650);
      addTearDown(t.view.reset);
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
        if (slug == 'cpt') 'psygames_cpt_level_nzt48': '13',
        if (slug == 'object-tracker')
          'psygames_object_tracker_level_nzt48': '9',
        if (slug == 'roll-and-bank') 'psygames_roll_and_bank_level_nzt48': '10',
        if (slug == 'sdmt') 'psygames_sdmt_level_nzt48': '8',
      });
      LevelLadder.newScreen();
      GamePreset.set({if (index.isEven) 'hubModePicked': '1'});
      final reports = <String>[];
      SessionReport.sink = (report) async => reports.add(report);
      final state = await SharedState.open();
      final entry = HybridApp.native['/games/$slug']!;
      final preview = find.byKey(
        Key(switch (slug) {
          'sdmt' => 'sdmt-setup-field',
          'object-tracker' => 'tracker-setup-field',
          _ => 'attention-preview-$slug',
        }),
      );
      final play = find.byKey(Key(slug == 'sdmt' ? 'начать' : 'game-start'));
      await t.runAsync(() async {
        await t.pumpWidget(MaterialApp(home: entry(state)));
        for (var i = 0; i < 80 && preview.evaluate().isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 8));
          await t.pump(const Duration(milliseconds: 30));
        }
      });
      await t.pump();
      final frame = find.byType(GameSetupPreview);
      expect(t.widget<GameSetupPreview>(frame).art, isNull);
      expect(preview, findsOneWidget);
      expect(t.getSize(preview).shortestSide, greaterThan(20));
      if (slug == 'cpt') {
        expect(
          find.descendant(
            of: preview,
            matching: find.text(CptLevel.of(13).target),
          ),
          findsOneWidget,
        );
      }
      if (slug == 'iowa' || slug == 'prl') {
        final cards = find.descendant(
          of: preview,
          matching: find.byType(FilledButton),
        );
        expect(cards, findsNWidgets(slug == 'iowa' ? 4 : 2));
        expect(
          t
              .widgetList<FilledButton>(cards)
              .every((card) => card.onPressed == null),
          isTrue,
        );
      }
      if (slug == 'wcst') {
        expect(find.byKey(const Key('wcst-setup-target')), findsOneWidget);
        for (var i = 0; i < 4; i++) {
          expect(find.byKey(Key('wcst-setup-ref-$i')), findsOneWidget);
        }
      }
      if (slug == 'object-tracker') {
        for (var i = 0; i < objectCountForLevel(9); i++) {
          expect(find.byKey(Key('setup-шарик$i')), findsOneWidget);
        }
        expect(find.byKey(const Key('поле')), findsNothing);
      }
      if (slug == 'sdmt') {
        for (var i = 0; i < sdmt.levelParams(8).symbolCount; i++) {
          expect(find.byKey(Key('setup-легенда$i')), findsOneWidget);
        }
        expect(find.byKey(const Key('легенда')), findsNothing);
      }
      if (slug == 'roll-and-bank') {
        final step = rollAndBankStep(10);
        expect(
          find.descendant(
            of: preview,
            matching: find.text('${step.headStart} / ${step.goal}'),
          ),
          findsOneWidget,
        );
      }
      expect(
        find.ancestor(
          of: preview,
          matching: find.byWidgetPredicate(
            (w) => w is IgnorePointer && w.ignoring,
          ),
        ),
        findsWidgets,
      );
      expect(
        t.getRect(frame).bottom,
        lessThan(t.getRect(find.byKey(const Key('setup-level-trail'))).top),
      );
      expect(play.hitTestable(), findsOneWidget);
      // The drawing is not a response surface, even after waiting longer
      // than several stimuli would have been shown in a live round.
      final stateBefore = state.snapshot();
      await t.tapAt(t.getCenter(preview));
      await t.pump(const Duration(seconds: 20));
      expect(preview, findsOneWidget);
      expect(state.snapshot(), stateBefore);
      expect(reports, isEmpty);
      if (slug == 'switching-task') {
        final stimulus = find.byKey(const Key('switching-setup-stimulus'));
        for (final (mode, shape) in [
          ('num2', RegExp(r'^\d{2}$')),
          ('num3', RegExp(r'^\d{3}$')),
          ('letters', RegExp(r'^[A-Z]$')),
        ]) {
          final chip = find.byKey(Key('switching-mode-$mode'));
          await t.ensureVisible(chip);
          await t.pump();
          expect(chip.hitTestable(), findsOneWidget);
          await t.tap(chip);
          await t.pump();
          expect(t.widget<Text>(stimulus).data, matches(shape));
        }
        expect(state.snapshot(), stateBefore);
      }
      if (slug == 'targets') {
        final joker = find.byKey(const Key('targets-mode-joker'));
        await t.ensureVisible(joker);
        await t.pump();
        await t.tap(joker);
        await t.pump();
        expect(
          find.descendant(of: preview, matching: find.byType(TargetsRow)),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('targets-setup-prev-circle')),
          findsOneWidget,
        );
        expect(state.snapshot(), stateBefore);
      }
      await t.tap(play);
      await t.pump();
      await t.pump(const Duration(milliseconds: 20));
      expect(preview, findsNothing);
      expect(play, findsNothing);
      if (slug == 'wcst') {
        for (var i = 0; i < 4; i++) {
          expect(find.byKey(Key('wcst-ref-$i')).hitTestable(), findsOneWidget);
        }
      }
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }
}
