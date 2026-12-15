import '../../shell/trail_checkpoint.dart';
import '../faces_names/model.dart' as faces;
import '../memory_palace/model.dart' as palace;
import '../rhythm_pitch/core.dart' as rhythm;

typedef SourceIdentity = ({
  String gameId,
  String modeId,
  int sourceLevelId,
  String sourceVersion,
  String seed,
});

typedef SectionTrailSource = ({
  String trailTaskId,
  String route,
  SourceIdentity identity,
  bool shared,
});

const facesBankSha =
    '9f4dbfa8c186bdbcd94c48e4d80e408f5bc510e6a4410d859fbb8bc0c18ab6db';
const palaceBankSha =
    '2654846ad2e3af85148f4c7c413d95e16c5fa282b2bc8afb939de6096c6aa21b';
const phonemeBankSha =
    '701de9ad7be7fd636dba5f067e8d04541c4a230d2b51081915617d99e18570ec';

/// Read an existing catalog entry. No profile projection or progress writes.
/// The bundled bank digests describe the audited snapshot. A future result
/// producer must identify the bank actually used when it opens the attempt.
SectionTrailSource? sectionTrailSource(String hub, Map<String, Object?> row) {
  final route = row['route'];
  final id = row['id'];
  final level = row['gameLevel'];
  if (route is! String || id is! String || level is! int || level < 1) {
    return null;
  }
  final pathname = Uri.tryParse(route)?.path;
  if (pathname == null || !pathname.startsWith('/games/')) return null;
  final game = pathname.substring('/games/'.length);
  if (id != '$game/regular/l$level') return null;
  final taskSeed = TrailCheckpoint.seedForTask(id);
  final (gameId, mode, version, seed, shared) = switch ((hub, route)) {
    ('mnemonics', '/games/faces-names') when level <= faces.facesNamesLevels =>
      (
        'faces_names',
        'level',
        '${faces.facesNamesGeneratorVersion}:$facesBankSha',
        'faces-names-$level',
        true,
      ),
    ('mnemonics', '/games/memory-palace')
        when level <= palace.memoryPalaceLevels =>
      (
        'memory_palace',
        'level',
        '${palace.memoryPalaceGeneratorVersion}:$palaceBankSha',
        'mnemonics-trail-$taskSeed',
        false,
      ),
    ('hearing', '/games/rhythm-pitch') when level <= rhythm.rhythmPitchLevels =>
      (
        'rhythm_pitch',
        rhythm.rhythmPitchModeForLevel(level),
        rhythm.rhythmPitchGeneratorVersion,
        'rhythm-pitch-$level',
        true,
      ),
    // The audited integration catalog covers the 15 levels capped by the model.
    ('hearing', '/games/phoneme-pairs?targetLang=en') when level <= 15 => (
      'phoneme_pairs',
      'en',
      'phoneme-pairs:$phonemeBankSha',
      '$taskSeed',
      false,
    ),
    _ => (null, null, null, null, false),
  };
  if (gameId == null || mode == null || version == null || seed == null) {
    return null;
  }
  return (
    trailTaskId: id,
    route: route,
    identity: (
      gameId: gameId,
      modeId: mode,
      sourceLevelId: level,
      sourceVersion: version,
      seed: seed,
    ),
    shared: shared,
  );
}

/// Structural record compatible with the shell's draft TrailTask contract.
/// Trail-only tasks keep their ID and can still earn trail stars in the ledger.
({
  String id,
  ({
    String gameId,
    String modeId,
    String sourceLevelId,
    String difficultyVersion,
    String variantKey,
  })?
  source,
})
sectionLedgerTask(SectionTrailSource entry) {
  final identity = entry.identity;
  return (
    id: entry.trailTaskId,
    source: entry.shared
        ? (
            gameId: identity.gameId,
            modeId: identity.modeId,
            sourceLevelId: '${identity.sourceLevelId}',
            difficultyVersion: identity.sourceVersion,
            variantKey: identity.seed,
          )
        : null,
  );
}

enum CreditLaunch { personal, trail, warmup, practice }

/// Matcher for the shell adapter. The caller supplies certified facts from
/// the finished attempt, never inferred from an unlocked level or old stars.
/// A returned star count is a candidate for the shell's idempotent credit write.
int? exactSectionCredit({
  required SectionTrailSource source,
  required SourceIdentity played,
  required CreditLaunch launch,
  required bool certifiedWin,
  required bool usedLesson,
  required int? earnedStars,
  String? playedTrailTaskId,
}) {
  if (!source.shared ||
      !certifiedWin ||
      usedLesson ||
      earnedStars == null ||
      earnedStars < 1 ||
      earnedStars > 3 ||
      source.identity != played) {
    return null;
  }
  return switch (launch) {
    CreditLaunch.personal when playedTrailTaskId == null => earnedStars,
    CreditLaunch.trail when playedTrailTaskId == source.trailTaskId =>
      earnedStars,
    _ => null,
  };
}
