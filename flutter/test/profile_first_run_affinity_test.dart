import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:psygames_flutter/shell/catalog.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/playing_affinity.dart';
import 'package:psygames_flutter/shell/profile_picker.dart';
import 'package:psygames_flutter/shell/profile_picker_model.dart';
import 'package:psygames_flutter/shell/profiles.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/weekly_rhythm.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Profiles profiles;
  setUpAll(() async {
    profiles = Profiles.parse(
      await rootBundle.loadString('assets/profiles.json'),
    );
    await L.load('ru');
  });

  test(
    'fresh install opens once; older installs and restores do not repeat',
    () async {
      expect(needsFirstProfile({'language': 'ru'}), isTrue);
      expect(
        needsFirstProfile({
          'psygames_streak_goal_asked_free': '2026-11-20',
          'psygames_sessions': ' [] ',
          'psygames_tokens_v1': '{}',
        }),
        isTrue,
      );
      for (final evidence in [
        {'psygames_active_profile': 'kids'},
        {'psygames_onboarding_picked_free': '1'},
        {'psygames_onboarded': 'true'},
        {'psygames_first_run_done': '1'},
        {'psygames_theme_override': 'light'},
        {'psygames_theme_override': 'dark'},
        {'psygames_theme_override': 'system'},
        {'psygames_sudoku_level_kids': '5'},
        {'psygames_resume_mahjong_free': '{}'},
        {'psygames_sessions': '[{}]'},
        {'psygames_tokens_v1': '{"free":3}'},
        {'psygames_streak_goal_free': '{"days":14,"startedAt":"2026-11-20"}'},
      ]) {
        expect(
          needsFirstProfile(evidence),
          isFalse,
          reason: evidence.keys.single,
        );
      }
      SharedPreferences.setMockInitialValues({
        'psygames_sudoku_level_free': '5',
        'psygames_streak_goal_free': '{"days":14,"startedAt":"2026-11-20"}',
      });
      final state = await SharedState.open();
      await finishFirstProfile(state, 'women');
      expect(needsFirstProfile(state.snapshot()), isFalse);
      expect(state.activeProfile, 'women');
      expect(state.get('psygames_sudoku_level_free'), '5');
      expect(state.get('psygames_streak_goal_free'), contains('"days":14'));
    },
  );

  test(
    'audience and age intersect without hiding other profiles permanently',
    () {
      final all = matchingProfiles(
        profiles,
        ProfileAudience.all,
        ProfileAge.any,
      );
      expect(all.map((e) => e.id).toSet(), hasLength(12));
      final men = matchingProfiles(
        profiles,
        ProfileAudience.men,
        ProfileAge.adult,
      );
      expect(men, hasLength(8));
      expect(men.first.id, 'free');
      expect(
        matchingProfiles(
          profiles,
          ProfileAudience.kids,
          ProfileAge.child,
        ).map((p) => p.id),
        ['preschool', 'kids'],
      );
      expect(
        matchingProfiles(
          profiles,
          ProfileAudience.women,
          ProfileAge.adult,
        ).single.id,
        'women',
      );
      expect(
        matchingProfiles(profiles, ProfileAudience.kids, ProfileAge.older),
        isEmpty,
      );
      expect(all.every((p) => p.games == null), isTrue);
    },
  );

  testWidgets('one screen: filter, read profile details, select and confirm', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 940));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final picked = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: ProfilePicker(
          profiles: profiles,
          initial: 'free',
          onConfirm: (id) async => picked.add(id),
          onSkip: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Профили: 12'), findsOneWidget);
    final ages = [
      for (final age in ProfileAge.values)
        find.byKey(ValueKey('profile-age-${age.name}')),
    ];
    expect(ages.map((age) => tester.getTopLeft(age).dy).toSet(), hasLength(1));
    expect(tester.getBottomRight(ages.last).dx, lessThan(390));
    final first = find.byKey(const ValueKey('picker-profile-free'));
    final second = find.byKey(const ValueKey('picker-profile-preschool'));
    expect(tester.getTopLeft(first).dy, tester.getTopLeft(second).dy);
    expect(tester.getTopLeft(first).dx, lessThan(tester.getTopLeft(second).dx));
    await tester.tap(find.byKey(const ValueKey('profile-audience-women')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('profile-age-adult')));
    await tester.pumpAndSettle();
    expect(find.text('Профили: 1 из 12'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('picker-info-women')));
    await tester.pumpAndSettle();
    expect(find.text(L.t('profileDesc_women')), findsOneWidget);
    final confirm = find.byKey(const ValueKey('profile-confirm'));
    expect(tester.widget<TextButton>(confirm).onPressed, isNull);
    await tester.tap(find.byKey(const ValueKey('picker-profile-women')));
    await tester.pumpAndSettle();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(picked, ['women']);
    expect(tester.takeException(), isNull);
  });

  test(
    'native first-game handoff validates the entry in the current catalogue',
    () async {
      final catalog = await Catalog.load();
      expect(
        firstProfileGame(
          'free',
          catalog,
          (path) => path == '/games/picture-pairs',
        ),
        '/games/picture-pairs',
      );
      expect(firstProfileGame('free', catalog, (_) => false), isNull);
    },
  );

  test(
    'frequent visits raise the game and its hub; do not use another profile',
    () async {
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'free',
      });
      final state = await SharedState.open();
      final t = DateTime(2026, 11, 24, 12);
      const sudoku = '/games/sudoku';
      const mahjong = '/games/mahjong';
      await rememberGameLaunch(state, Uri.parse(mahjong), now: t);
      await rememberGameLaunch(
        state,
        Uri.parse('$mahjong?diff=easy'),
        now: t.add(const Duration(seconds: 2)),
      );
      await rememberGameLaunch(
        state,
        Uri.parse('$mahjong?wu=1'),
        now: t.add(const Duration(hours: 1)),
      );
      var a = PlayingAffinity.from(state, now: t.add(const Duration(days: 1)));
      expect(PlayingAffinity.promote([sudoku, mahjong], a.score), [
        sudoku,
        mahjong,
      ]);
      await rememberGameLaunch(
        state,
        Uri.parse(mahjong),
        now: t.add(const Duration(days: 1)),
      );
      a = PlayingAffinity.from(state, now: t.add(const Duration(days: 2)));
      expect(PlayingAffinity.promote([sudoku, mahjong], a.score), [
        mahjong,
        sudoku,
      ]);
      expect(a.hubs(await Catalog.load())['/games/search-hub'], 2);
      await state.set(Profiles.activeKey, 'kids');
      expect(
        PlayingAffinity.from(
          state,
          now: t.add(const Duration(days: 2)),
        ).score(mahjong),
        0,
      );
    },
  );

  test(
    'weekly rhythm counts days, not launches, walkthroughs or other profiles',
    () async {
      final monday = DateTime(2026, 11, 30, 15);
      final day = DateTime(2026, 11, 29, 12);
      Map<String, Object?> round(
        DateTime time, {
        String profile = 'free',
        bool lesson = false,
        bool skip = false,
      }) => {
        'profile_id': profile,
        'timestamp': time.toIso8601String(),
        'time_seconds': 30,
        'game_type': 'mahjong',
        'details': {'solver_used': lesson, 'skipped': skip},
      };
      final sessions = [
        round(day),
        round(day.add(const Duration(hours: 2))),
        round(monday),
        round(day.subtract(const Duration(days: 1)), lesson: true),
        round(day.subtract(const Duration(days: 2)), skip: true),
        round(day.subtract(const Duration(days: 3)), profile: 'kids'),
      ];
      final p = RhythmProgress.fromSessions(sessions, 'free', monday);
      expect((p.week, p.days), (1, 2));
      SharedPreferences.setMockInitialValues({
        'psygames_active_profile': 'free',
        'psygames_sessions': jsonEncode(sessions),
      });
      final state = await SharedState.open();
      expect(
        PlayingAffinity.from(state, now: monday).score('/games/mahjong'),
        3,
      );
    },
  );
}
