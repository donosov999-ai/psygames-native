import 'catalog.dart';
import 'profile_catalog_playlist.dart';
import 'profile_order.dart';
import 'profiles.dart';
import 'shared_state.dart';

enum ProfileAudience { all, kids, men, women }

enum ProfileAge { any, child, teen, adult, older }

const firstProfileKey = 'psygames_first_run_done';
const legacyOnboardingKey = 'psygames_onboarded';
const _pickerOrder = [
  'free',
  'preschool',
  'kids',
  'women',
  'polyglot',
  'vasilyeva',
  'chess',
  'seniors',
  'students',
  'drivers',
  'execs',
  'nzt48',
];
const _generalAdult = {
  'free',
  'polyglot',
  'vasilyeva',
  'chess',
  'drivers',
  'execs',
  'nzt48',
};

/// Absence of the new screen's flag is not evidence of a clean install.
bool needsFirstProfile(Map<String, String> snapshot) {
  if (snapshot.containsKey(firstProfileKey) ||
      snapshot.containsKey(Profiles.activeKey) ||
      snapshot.containsKey(legacyOnboardingKey)) {
    return false;
  }
  // A manually saved theme also identifies an existing installation.
  // The default theme is computed by the shell and does not write this key.
  if (const {
    'light',
    'dark',
    'system',
  }.contains(snapshot['psygames_theme_override'])) {
    return false;
  }
  return !snapshot.entries.any(
    (e) =>
        e.key.startsWith('psygames_onboarding_picked_') ||
        e.key.startsWith('psygames_resume_') ||
        (e.key.startsWith('psygames_streak_goal_') &&
            !e.key.startsWith('psygames_streak_goal_asked_') &&
            _hasSavedValue(e.value)) ||
        (e.key.startsWith('psygames_') && e.key.contains('_level_')) ||
        (const {
              'psygames_sessions',
              'psygames_earn_v1',
              'psygames_tokens_v1',
            }.contains(e.key) &&
            _hasSavedValue(e.value)),
  );
}

bool _hasSavedValue(String raw) {
  final value = raw.trim();
  return value.isNotEmpty && value != '{}' && value != '[]' && value != 'null';
}

/// Reuse the established active-profile key and never touch saves/appearance.
Future<void> finishFirstProfile(SharedState state, String profile) async {
  await state.set(Profiles.activeKey, profile);
  await state.set('psygames_onboarding_picked_$profile', '1');
  await state.set(legacyOnboardingKey, 'true');
  await state.set(firstProfileKey, '1');
}

List<Profile> matchingProfiles(
  Profiles catalog,
  ProfileAudience audience,
  ProfileAge age,
) {
  final group = switch (audience) {
    ProfileAudience.all => null,
    ProfileAudience.kids => const {'preschool', 'kids'},
    ProfileAudience.men => const {..._generalAdult, 'students', 'seniors'},
    ProfileAudience.women => const {'women'},
  };
  final band = switch (age) {
    ProfileAge.any => null,
    ProfileAge.child => const {'preschool', 'kids', 'free'},
    ProfileAge.teen => const {
      'kids',
      'students',
      'free',
      'polyglot',
      'vasilyeva',
      'chess',
      'drivers',
    },
    ProfileAge.adult => const {..._generalAdult, 'women', 'students'},
    ProfileAge.older => const {..._generalAdult, 'women', 'seniors'},
  };
  return ProfileOrder.first(catalog.list, _pickerOrder, (p) => p.id)
      .where(
        (p) =>
            (group?.contains(p.id) ?? true) && (band?.contains(p.id) ?? true),
      )
      .toList();
}

/// A recommendation must still exist and enter a real game, not a catalogue hub.
String? firstProfileGame(
  String profile,
  Catalog catalog,
  bool Function(String) native, {
  SharedState? state,
}) {
  const fallback = '/games/picture-pairs';
  final playable = {
    for (final game in catalog.entries)
      if (!game.hub && !game.hidden) game.route,
  };
  final playlist = state?.activeProfile == profile
      ? ProfileCatalogPlaylist.read(state!, catalog)
      : ProfileCatalogPlaylist.factory(profile, catalog);
  for (final route in playlist?.start ?? const <String>[]) {
    if (ProfileCatalogPlaylist.entryFor(catalog, route) != null &&
        native(Uri.parse(route).path)) {
      return route;
    }
  }
  for (final route in [...ProfileOrder.rankedGames(profile), fallback]) {
    if (playable.contains(route) && native(Uri.parse(route).path)) return route;
  }
  return null;
}
