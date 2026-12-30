import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/pet_model.dart';
import 'package:psygames_flutter/shell/pet_quick_game.dart';
import 'package:psygames_flutter/shell/profiles.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:psygames_flutter/shell/stats_model.dart';
import 'package:psygames_flutter/shell/training_history.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// «Поиграть» у питомца: короткая настоящая игра, разрешённая профилю.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Map<String, Object?> obj(String f) => (jsonDecode(File(f).readAsStringSync()) as Map).cast<String, Object?>();
  final games = [for (final g in (obj('assets/catalog.json')['games']! as List)) (g as Map).cast<String, Object?>()];
  final data = PetData(
    j: obj('assets/pet.json'),
    ladder: const [],
    games: games,
    profilesJson: obj('assets/profiles.json'),
    legacy: StatsRules.fromJson(obj('assets/stats_rules.json')).legacyGameTypes,
  );
  final profiles = Profiles.parse(File('assets/profiles.json').readAsStringSync());
  Future<SharedState> open(Map<String, Object> v) {
    SharedPreferences.setMockInitialValues(v);
    return SharedState.open();
  }

  String? idOf(String route) => games.where((g) => g['route'] == route).firstOrNull?['id'] as String?;

  test('🔴 каждая игра из списка есть в каталоге и по зарядкам идёт не дольше полутора минут', () {
    final seconds = <String, List<int>>{};
    void walk(Object? o) {
      if (o is Map) {
        if (o['game_id'] is String && o['est_duration_sec'] is int) {
          (seconds['${o['game_id']}'] ??= []).add(o['est_duration_sec'] as int);
        }
        o.values.forEach(walk);
      } else if (o is List) {
        o.forEach(walk);
      }
    }

    walk(jsonDecode(File('../frontend/src/constants/defaultPlaylists.json').readAsStringSync()));
    for (final id in PetQuickGame.ids) {
      expect(games.map((g) => g['id']), contains(id));
      expect(seconds[id], isNotNull, reason: id);
      expect(seconds[id]!.every((s) => s <= 90), isTrue, reason: '$id ${seconds[id]}');
    }
  });

  test('🔴 у каждого профиля кнопка открывает разрешённую ему игру', () async {
    final toCatalog = <String>[];
    for (final p in profiles.list) {
      final s = await open({'psygames_active_profile': p.id});
      final route = PetQuickGame.route(s, data, profiles);
      if (route == PetQuickGame.catalog) {
        toCatalog.add(p.id);
      } else {
        expect(ProfileAccess.of(p, s, data.profilesJson).allows(idOf(route)), isTrue, reason: '${p.id} $route');
      }
    }
    printOnFailure('$toCatalog');
    expect(toCatalog, everyElement('whatsnew'));
  });

  test('подряд одна и та же игра не идёт, а слабая шкала — первой', () async {
    final skill = {for (final g in games) g['id']: (data.j['categoryToSkill']! as Map)[g['category']]};
    final log = <Map<String, Object>>[
      for (final id in ['corsi', 'schulte_table', 'stroop'])
        for (var i = 0; i < 5; i++) {'game_type': id, 'timestamp': '2026-12-01T10:0$i:00.000Z', 'score': 100, 'errors': 0},
    ];
    String? was;
    final seen = <String>{};
    for (var i = 0; i < 12; i++) {
      final s = await open({'psygames_active_profile': 'free', 'psygames_sessions': jsonEncode(log)});
      final id = idOf(PetQuickGame.route(s, data, profiles))!;
      if (i == 0) expect(skill[id], 'logic', reason: 'логику ещё не тренировали');
      expect(id, isNot(was));
      was = id;
      seen.add(id);
      log.add({'game_type': id, 'timestamp': '2026-12-02T10:${10 + i}:00.000Z', 'score': 100, 'errors': 0});
    }
    expect(seen.length, greaterThanOrEqualTo(4), reason: '$seen');
  });
}
