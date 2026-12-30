import 'pet_model.dart';
import 'profiles.dart';
import 'sessions.dart';
import 'shared_state.dart';
import 'stats_model.dart' show ProfileAccess, activeProfileOf;

/// «ПОИГРАТЬ» НА ЭКРАНЕ ПИТОМЦА — НАСТОЯЩАЯ КОРОТКАЯ ИГРА (решение Дениса 30.12.2026).
///
/// Раньше кнопка давала игрушку на сцене, и кот оставался грустным: грусть снимает только сыгранная
/// партия. Теперь кнопка ведёт в игру, а кот радуется, когда человек вернулся.
abstract final class PetQuickGame {
  /// Игры, у которых любая длительность в заводских зарядках не больше полутора минут
  /// (`defaultPlaylists.json`, `est_duration_sec`); сверяет `pet_quick_game_test.dart`.
  static const ids = [
    'corsi', 'quick_count', 'digit_span', 'semantic_sort', //
    'schulte_table', 'visual_search', 'object_tracker', 'posner',
    'goods_sort', 'water_sort', 'ball_sort', 'nut_sort',
    'stroop', 'choice_rt', 'go_no_go', 'math_sprint', 'flanker', 'counter',
  ];

  /// Каталог целиком — когда профилю не разрешена ни одна короткая.
  static const catalog = '/games';

  /// Слабейшая шкала, внутри неё по кругу; только что сыгранную подряд не предлагаем.
  static String route(SharedState state, PetData d, Profiles profiles) {
    final p = activeProfileOf(profiles, state);
    final access = ProfileAccess.of(p, state, d.profilesJson);
    final toSkill = (d.j['categoryToSkill']! as Map).cast<String, Object?>();
    final open = [
      for (final g in d.games)
        if (ids.contains(g['id']) && access.allows(g['id'])) g,
    ];
    if (open.isEmpty) {
      // Дошкольникам короткие взрослые игры закрыты, а «Пары картинок» у них своя, лёгкая.
      for (final g in d.games) {
        if (g['id'] == 'picture_pairs' && access.allows(g['id'])) return '${g['route']}';
      }
      return catalog;
    }
    final sessions = readSessions(state, d.legacy);
    final stats = petStats(sessions, d);
    final last = sessions.isEmpty ? null : sessions.last['game_type'];
    final order = stats.skills.keys.toList()..sort((a, b) => stats.skills[a]!.compareTo(stats.skills[b]!));
    for (final skill in order) {
      final pool = [
        for (final g in open)
          if (toSkill[g['category']] == skill && (g['id'] != last || open.length == 1)) g,
      ];
      if (pool.isNotEmpty) return '${pool[stats.total % pool.length]['route']}';
    }
    return '${open.first['route']}';
  }
}
