import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_colors.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/stats_activity.dart';
import 'package:psygames_flutter/shell/stats_overview_widgets.dart';
import 'package:psygames_flutter/shell/stats_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _json(String path) =>
    (jsonDecode(File(path).readAsStringSync()) as Map).cast<String, dynamic>();

void main() {
  final now = DateTime.utc(2026, 12, 20, 12);
  // The instant at 21:30 UTC belongs to the next day in this profile's locale.
  DateTime wall(int stamp) => DateTime.fromMillisecondsSinceEpoch(
    stamp,
    isUtc: true,
  ).add(const Duration(hours: 5));
  Map<String, Object?> session(
    String timestamp, {
    Object? seconds = 25,
    String profile = 'free',
    Map<String, Object?>? details,
    bool? passed,
  }) => {
    'game_type': 'schulte_table',
    'profile_id': profile,
    'timestamp': timestamp,
    'time_seconds': seconds,
    'details': ?details,
    'passed': ?passed,
  };

  test('calendar days, scope and green check use weekly qualification, not winning', () {
    final sessions = [
      session('2026-12-13T20:30:00Z', details: {'lesson': true}),
      session('2026-12-14T02:00:00Z', details: {'solver_used': true}),
      session('2026-12-15T02:00:00Z', details: {'user_skip': true}),
      session('2026-12-16T02:00:00Z', details: {'abandoned': true}),
      session('2026-12-17T02:00:00Z', seconds: null),
      session('2026-12-18T21:30:00Z', passed: false),
      session('2026-12-18T22:30:00Z', seconds: 10, passed: true),
      session('2026-12-20T02:00:00Z', profile: 'other', seconds: 60),
      session('2026-12-20T22:00:00Z', seconds: 1000),
    ];
    final own = statsActivityDays(
      sessions,
      profile: 'free',
      scopeAll: false,
      now: now.millisecondsSinceEpoch,
      wall: wall,
    );
    expect(own.map((d) => d.key), [
      for (var i = 14; i <= 20; i++) '2026-12-$i',
    ]);
    expect(own.where((d) => d.qualified).map((d) => d.key), ['2026-12-19']);
    expect(own[5].seconds, 35);
    expect(own[3].incomplete, isTrue);
    expect(own.last.seconds, 0);
    final all = statsActivityDays(
      sessions,
      profile: 'free',
      scopeAll: true,
      now: now.millisecondsSinceEpoch,
      wall: wall,
    );
    expect(all.last.seconds, 60);
    expect(all.last.qualified, isTrue);
  });

  for (final (width, scale, brightness) in [
    (390.0, 1.0, Brightness.light),
    (320.0, 2.0, Brightness.dark),
  ]) {
    testWidgets(
      'Aurora native $width x$scale: green check, tabs, legacy statistics',
      (t) async {
        t.view.physicalSize = Size(width, 844);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final wasNow = StatsScreen.now;
        final wasWall = StatsScreen.wall;
        StatsScreen.now = () => now.millisecondsSinceEpoch;
        StatsScreen.wall = wall;
        addTearDown(() {
          StatsScreen.now = wasNow;
          StatsScreen.wall = wasWall;
        });
        L.useForTest('ru', _json('assets/l10n/ru.json').cast<String, String>());
        addTearDown(() => L.useForTest('en', const {}));
        SharedPreferences.setMockInitialValues({
          'language': 'ru',
          'psygames_sessions': jsonEncode([
            session('2026-12-18T21:30:00Z', passed: false),
            session('2026-12-20T02:00:00Z', details: {'lesson': true}),
          ]),
        });
        final state = await SharedState.open();
        await t.pumpWidget(
          MaterialApp(
            theme: applyUiTemplate(
              classicShellTheme(brightness),
              UiTemplate.aurora,
            ),
            builder: (_, child) => MediaQuery(
              data: MediaQueryData(
                size: Size(width, 844),
                textScaler: TextScaler.linear(scale),
                disableAnimations: true,
              ),
              child: child!,
            ),
            home: Scaffold(
              body: StatsScreen(state: state, onTab: (_) {}),
            ),
          ),
        );
        for (var i = 0; i < 14; i++) {
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await t.pump();
        }
        final scroll = find
            .descendant(
              of: find.byKey(const ValueKey('stats-summary')),
              matching: find.byType(Scrollable),
            )
            .first;
        final activity = find.byKey(const ValueKey('stats-activity'));
        expect(
          find.byKey(const ValueKey('stats-milestones-pending')),
          findsOneWidget,
        );
        expect(find.text(ProgressCopy.noMilestones), findsOneWidget);
        await t.scrollUntilVisible(activity, 130, scrollable: scroll);
        final check = t.widget<Icon>(
          find.byKey(const ValueKey('stats-activity-day-2026-12-19-true')),
        );
        expect(check.icon, Icons.check_circle);
        expect(check.color, CandyPalette.success);
        expect(
          find.byKey(const ValueKey('stats-activity-day-2026-12-20-false')),
          findsOneWidget,
        );
        final rhythm = find.text('Ритм недели');
        await t.dragUntilVisible(
          rhythm.hitTestable(),
          scroll,
          const Offset(0, -150),
        );
        await t.tap(rhythm);
        await t.pumpAndSettle();
        await t.scrollUntilVisible(
          find.byKey(const ValueKey('weekly-rhythm-toggle')),
          110,
          scrollable: scroll,
        );
        expect(
          find.byKey(const ValueKey('weekly-rhythm-toggle')),
          findsOneWidget,
        );
        final details = find.byKey(const ValueKey('stats-balance-details'));
        await t.dragUntilVisible(
          details.hitTestable(),
          scroll,
          const Offset(0, -160),
        );
        await t.tap(details);
        await t.pumpAndSettle();
        const directions = [
          'logic',
          'memory',
          'action',
          'attention',
          'intuition',
          'recovery',
        ];
        var previousY = double.negativeInfinity;
        for (final id in directions) {
          final direction = find.byKey(ValueKey('stats-direction-$id'));
          expect(direction, findsOneWidget);
          final y = t.getTopLeft(direction).dy;
          expect(y, greaterThan(previousY));
          previousY = y;
          final count = t.widget<Text>(
            find.byKey(ValueKey('stats-direction-count-$id')),
          );
          expect(count.data, id == 'attention' ? '2' : '0');
        }
        expect(t.takeException(), isNull);
        await t.tap(find.byKey(const ValueKey('stats-tab-games')));
        await t.pumpAndSettle();
        expect(find.byKey(const ValueKey('stats-games')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('stats-game-schulte_table')),
          findsOneWidget,
        );
        await t.tap(find.byKey(const ValueKey('stats-tab-history')));
        await t.pumpAndSettle();
        expect(find.byKey(const ValueKey('stats-history')), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );
  }
}
