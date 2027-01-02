import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/order_recall/model.dart';
import 'package:psygames_flutter/shell/aux_action.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/level_ladder.dart';
import 'package:psygames_flutter/shell/level_result.dart';
import 'package:psygames_flutter/shell/resume_store.dart';
import 'package:psygames_flutter/shell/shared_level_store.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/game_clock_fake.dart';
import '../support/spatial_frame_capture.dart';

const _output = String.fromEnvironment('ORDER_RECALL_CAPTURE_DIR');
const _start = Key('game-start');
const _field = Key('order-recall-field');
const _footer = Key('game-bar-aurora');
const _erase = Key('recall-erase');

void main() {
  for (final kind in RecallKind.values) {
    for (final size in [const Size(312, 680), const Size(402, 874)]) {
      for (final brightness in Brightness.values) {
        final layout =
            '${size.width.toInt()}x${size.height.toInt()}-${brightness.name}';
        testWidgets('${kind.slug} five items and return, $layout', (t) async {
          useFakeGameClock(t);
          LevelLadder.newScreen();
          addTearDown(LevelLadder.newScreen);
          final capture = SpatialFrameCapture(t, '$_output/$layout');
          await capture.prepare();
          t.view.physicalSize = size;
          final route = '/games/${kind.slug}';
          const level = 7;
          final sequence = kind.boards[level - 1];
          final prefs = <String, Object>{
            'psygames_${kind.id}_level___shared__': '$level',
            'psygames_${kind.id}_best___shared__': '$level',
          };
          Future<SharedState> open(Map<String, Object> values) async {
            final state = await capture.open(
              route,
              brightness,
              autoStart: false,
              initialPrefs: values,
            );
            final control = find.byKey(_start).hitTestable();
            expect(control, findsOneWidget);
            await t.tap(control);
            await t.pump();
            return state;
          }

          Future<void> screenshot(String stage) async {
            if (_output.isNotEmpty) {
              await capture.save(
                '${kind.slug}-$stage',
                settleArt: false,
                pixelRatio: 1,
              );
            }
          }

          Future<void> select(int id) async {
            if (kind == RecallKind.cards) {
              final suit = find.byKey(ValueKey('recall-suit-${id ~/ 13}'));
              await t.ensureVisible(suit);
              await t.pumpAndSettle();
              expect(suit.hitTestable(), findsOneWidget);
              await t.tap(suit);
              await t.pump();
            }
            final choice = find.byKey(ValueKey('recall-pick-$id'));
            await t.ensureVisible(choice);
            await t.pumpAndSettle();
            expect(choice.hitTestable(), findsOneWidget);
            expect(t.getSize(choice).shortestSide, greaterThanOrEqualTo(48));
            await t.tap(choice);
            await t.pump();
          }

          final start = await open(prefs);
          final stagePos = (
            t.getRect(find.byKey(_field)),
            t.getRect(find.byKey(_footer)),
          );
          final firstSlot = find.byKey(const Key('recall-slot-0'));
          final lastSlot = find.byKey(const Key('recall-slot-4'));
          expect(t.getRect(firstSlot).top, t.getRect(lastSlot).top);
          expect(t.getRect(lastSlot).right, lessThan(size.width));
          await screenshot('study');
          await t.pump(Duration(seconds: sequence.length));
          expect(find.byKey(const Key('order-retention')), findsOneWidget);
          await t.pump(const Duration(milliseconds: 900));
          expect((
            t.getRect(find.byKey(_field)),
            t.getRect(find.byKey(_footer)),
          ), stagePos);
          expect(t.getRect(firstSlot).top, t.getRect(lastSlot).top);
          await select(sequence[0]);
          await select(sequence[1]);
          final restore = ResumeStore(start, kind.id, 1);
          final saved = RecallDraft.read(kind, restore.peek())!;
          expect(saved.stage, RecallStage.recall);
          expect(saved.round.selected, sequence.take(2).toList());
          final erase = find.byKey(_erase);
          expect(
            find.descendant(of: find.byKey(_footer), matching: erase),
            findsOneWidget,
          );
          expect(t.widget<AuxAction>(erase).onPressed, isNotNull);
          await screenshot('selected');

          await t.pumpWidget(const SizedBox.shrink());
          await t.pump();
          final storage = await SharedPreferences.getInstance();
          final reopened = await open({
            for (final key in storage.getKeys()) key: storage.get(key)!,
          });
          final resumedStore = ResumeStore(reopened, kind.id, 1);
          final returned = RecallDraft.read(kind, resumedStore.peek())!;
          expect(returned.round.selected, saved.round.selected);
          expect(returned.round.pictureChoices, saved.round.pictureChoices);
          expect(returned.suit, saved.suit);
          expect(returned.stage, RecallStage.recall);
          expect(find.byKey(const Key('order-retention')), findsNothing);
          expect(find.text(L.t('memorize')), findsNothing);
          expect(t.widget<AuxAction>(erase).onPressed, isNotNull);
          expect((
            t.getRect(find.byKey(_field)),
            t.getRect(find.byKey(_footer)),
          ), stagePos);
          await screenshot('resumed');
          await t.tap(erase.hitTestable());
          await t.pump();
          expect(RecallDraft.read(kind, resumedStore.peek())!.round.selected, [
            sequence.first,
          ]);
          for (final id in sequence.skip(1)) {
            await select(id);
          }
          await t.pumpAndSettle();
          final store = SharedLevelStore(reopened);
          expect(await store.readStars(kind.id), {7: 3});
          expect(await store.readInt('${kind.id}.level'), 8);
          expect(resumedStore.peek(), isNull);
          expect(
            t.widget<LevelResult>(find.byType(LevelResult)).passed,
            isTrue,
          );
          await screenshot('accepted');
          await t.pumpWidget(const SizedBox.shrink());
          await t.pump();
        });
      }
    }
  }
}
