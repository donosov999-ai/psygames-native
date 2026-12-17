import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/profile_order.dart';
import 'package:psygames_flutter/shell/profile_order_data.dart';
import 'package:psygames_flutter/shell/profiles.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Flutter rules come from the shared JSON', () {
    final canonical = File('../frontend/src/constants/profileOrder.json');
    expect(profileOrderData, jsonDecode(canonical.readAsStringSync()));
    expect(
      ProfileOrder.first(
        ['a', 'b', 'c', 'd'],
        ['d', 'missing', 'b', 'd'],
        (s) => s,
      ),
      ['d', 'b', 'a', 'c'],
    );
  });

  test(
    '11 редакционных списков: по 20 игр и пять хабов, ничего не скрывают',
    () {
      final profiles = Profiles.parse(
        File('assets/profiles.json').readAsStringSync(),
      );
      final editorial = profiles.list.where((p) => p.id != 'preschool');
      expect(editorial, hasLength(11));
      expect(profiles.catalogPlaylists['preschool'], isA<Map>());
      expect(ProfileOrder.rankedGames('preschool'), isEmpty);
      for (final profile in editorial) {
        final ranked = ProfileOrder.rankedGames(profile.id);
        expect(ranked.toSet(), hasLength(20), reason: profile.id);
        expect(
          ProfileOrder.hubs(profile.id).toSet(),
          hasLength(5),
          reason: profile.id,
        );
      }
      expect(ProfileOrder.rankedGames('kids').take(3), [
        '/games/cats',
        '/games/sudoku?mode=junior',
        '/games/number-run',
      ]);
      expect(ProfileOrder.hubs('polyglot').first, '/games/languages-hub');
      expect(ProfileOrder.rankedGames('vasilyeva').take(2), [
        '/games/schulte',
        '/games/proofreading',
      ]);
    },
  );

  for (final id in ['odv999', 'whatsnew']) {
    test('$id: fallback and stale web writes do not wipe any saves', () async {
      final archived = {
        'psygames_sudoku_level_$id': '53',
        'psygames_resume_sudoku_$id': 'old-save',
        'psygames_sudoku_level_free': '11',
        'psygames_crystal_palette_v1_$id': 'old-colors',
      };
      SharedPreferences.setMockInitialValues({
        ...archived,
        Profiles.activeKey: id,
      });
      final state = await SharedState.open();
      expect(state.activeProfile, 'free');
      final profiles = Profiles.parse(
        File('assets/profiles.json').readAsStringSync(),
      );
      expect(profiles.list, hasLength(12));
      expect(profiles.byId('preschool'), isNotNull);
      expect(profiles.byId(id), isNull);
      expect(await profiles.switchTo(state, id), isFalse);
      await state.applyFromWeb(
        jsonEncode({'op': 'set', 'key': Profiles.activeKey, 'value': id}),
      );
      expect(state.snapshot(), {
        ...archived,
        Profiles.activeKey: 'free',
        'psygames_unified_game_preferences_v1': '1',
        'psygames_sudoku_level___shared__': '53',
        'psygames_unified_progress_v1': '1',
      });
    });
  }
}
