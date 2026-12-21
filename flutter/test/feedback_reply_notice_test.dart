import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/feedback_personal.dart';
import 'package:psygames_flutter/shell/feedback_reply_notice.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

const reply = PersonalFeedback(
  dialog: [
    {
      'id': 'report-a',
      'unread': true,
      'dev_reply': 'Exact reply',
      'dev_replied_at': '2026-12-21T11:00:00Z',
      'last_reply_at': '2026-12-21T11:00:00Z',
    },
  ],
  fixed: [],
);
const banner = ValueKey('feedback-reply-banner');
const badge = ValueKey('feedback-unread');

void main() {
  testWidgets(
    'defers a reply that arrives during a game until the player returns',
    (t) async {
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
      });
      final state = SharedState(await SharedPreferences.getInstance());
      addTearDown(state.dispose);
      final nav = GlobalKey<NavigatorState>();
      final pending = Completer<PersonalFeedback>();
      var reads = 0;
      await t.pumpWidget(
        MaterialApp(
          navigatorKey: nav,
          home: Scaffold(
            body: FeedbackReplyNotice(
              state: state,
              onOpen: (_) {},
              enabled: true,
              pollEvery: const Duration(seconds: 1),
              load: () => ++reads == 1 ? pending.future : Future.value(reply),
            ),
          ),
        ),
      );
      nav.currentState!.push<void>(
        MaterialPageRoute(
          builder: (_) => const Scaffold(body: Text('Active game')),
        ),
      );
      await t.pumpAndSettle();
      pending.complete(reply);
      await t.pump(const Duration(seconds: 4));
      expect(reads, 1);
      expect(find.text('Active game'), findsOneWidget);
      expect(find.byKey(banner, skipOffstage: false), findsNothing);
      nav.currentState!.pop();
      await t.pumpAndSettle();
      expect(find.byKey(banner), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'shows one banner, then an unread badge that opens the exact reply',
    (t) async {
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
      });
      final state = SharedState(await SharedPreferences.getInstance());
      addTearDown(state.dispose);
      await L.load('en');
      final opened = <String>[];
      Widget host() => MaterialApp(
        home: Scaffold(
          body: FeedbackReplyNotice(
            state: state,
            onOpen: opened.add,
            enabled: true,
            load: () async => reply,
          ),
        ),
      );
      await t.pumpWidget(host());
      await t.pump();
      expect(find.text('New reply from the team'), findsOneWidget);
      await t.tap(find.byKey(banner));
      expect(opened, ['report-a-reply']);
      await t.pump(const Duration(seconds: 9));
      expect(find.byKey(banner), findsNothing);
      expect(find.byKey(badge), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpWidget(host());
      await t.pump();
      expect(find.byKey(banner), findsNothing);
      expect(find.byKey(badge), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'retains a pending response across UI profiles and never polls disabled builds',
    (t) async {
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'nzt48',
      });
      final state = SharedState(await SharedPreferences.getInstance());
      addTearDown(state.dispose);
      final pending = Completer<PersonalFeedback>();
      var reads = 0;
      Widget host(bool enabled) => MaterialApp(
        home: Scaffold(
          body: FeedbackReplyNotice(
            key: ValueKey(enabled),
            state: state,
            onOpen: (_) {},
            enabled: enabled,
            load: () {
              ++reads;
              return pending.future;
            },
          ),
        ),
      );
      await t.pumpWidget(host(false));
      await t.pump(const Duration(minutes: 2));
      expect(reads, 0);
      await t.pumpWidget(host(true));
      expect(reads, 1);
      await state.set('psygames_active_profile', 'free');
      pending.complete(reply);
      await t.pumpAndSettle();
      expect(reads, 1);
      expect(find.byKey(banner), findsOneWidget);
      await state.set('psygames_active_profile', 'nzt48');
      await t.pump(const Duration(seconds: 9));
      expect(find.byKey(badge), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
}
