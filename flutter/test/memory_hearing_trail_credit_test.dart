import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/faces_names/model.dart' as faces;
import 'package:psygames_flutter/games/memory_hearing/trail_sources.dart';
import 'package:psygames_flutter/games/rhythm_pitch/core.dart' as rhythm;

List<SectionTrailSource> entries(String hub) {
  final catalog = jsonDecode(
    File('test/fixtures/memory_hearing/${hub}_catalog.json').readAsStringSync(),
  ) as Map;
  return [
    for (final row in (catalog['steps'] as List).cast<Map<String, Object?>>())
      sectionTrailSource(hub, row)!,
  ];
}

void main() {
  final library = faces.FacesNamesLibrary.fromJsonString(
    File('assets/faces-names.json').readAsStringSync(),
  );
  final mnemonics = entries('mnemonics');
  final hearing = entries('hearing');

  test('all 94 current tasks have stable identities and explicit policy', () {
    expect(mnemonics, hasLength(48));
    expect(hearing, hasLength(46));
    final all = [...mnemonics, ...hearing];
    expect(all.map((row) => row.trailTaskId).toSet(), hasLength(94));
    expect(mnemonics.where((entry) => entry.shared), hasLength(33));
    expect(hearing.where((entry) => entry.shared), hasLength(31));
    expect(
      all.map(sectionLedgerTask).where((task) => task.source == null),
      hasLength(30),
    );
    final rhythmTask = sectionLedgerTask(
      hearing.firstWhere((entry) => entry.shared),
    );
    expect(rhythmTask.source?.sourceLevelId, '1');
    expect(rhythmTask.source?.variantKey, 'rhythm-pitch-1');
    for (final entry in hearing.where((row) => !row.shared)) {
      expect(entry.identity.modeId, 'en');
      expect(Uri.parse(entry.route).queryParameters, {'targetLang': 'en'});
    }
    expect(
      sectionTrailSource('hearing', {
        'route': '/games/phoneme-pairs?targetLang=ru',
        'id': 'phoneme-pairs/regular/l1',
        'gameLevel': 1,
      }),
      isNull,
    );
  });

  test(
    'fixed Faces and Rhythm levels agree with both native model launches',
    () {
      for (final entry in [
        ...mnemonics,
        ...hearing,
      ].where((row) => row.shared)) {
        final source = entry.identity;
        final level = source.sourceLevelId;
        if (source.gameId == 'faces_names') {
          final ordinary = faces.FacesNamesSession.create(
            library,
            'faces-names-$level',
            level,
          );
          final trail = faces.FacesNamesSession.create(
            library,
            source.seed,
            level,
          );
          expect(trail.puzzle.id, ordinary.puzzle.id);
          expect(
            trail.puzzle.studiedPersonIds,
            ordinary.puzzle.studiedPersonIds,
          );
          expect(source.modeId, 'level');
        } else {
          final ordinary = rhythm.RpSession.create(
            seed: 'rhythm-pitch-$level',
            level: level,
          );
          final trail = rhythm.RpSession.create(
            seed: source.seed,
            level: level,
            mode: source.modeId,
          );
          expect(trail.round.id, ordinary.round.id);
          expect(trail.mode, ordinary.mode);
          expect(trail.round.difficulty, ordinary.round.difficulty);
        }
        for (final launch in [CreditLaunch.personal, CreditLaunch.trail]) {
          expect(
            exactSectionCredit(
              source: entry,
              played: source,
              launch: launch,
              certifiedWin: true,
              usedLesson: false,
              earnedStars: 2,
              playedTrailTaskId: launch == CreditLaunch.trail
                  ? entry.trailTaskId
                  : null,
            ),
            2,
          );
        }
      }
    },
  );

  test(
    'same level cannot substitute the wrong mode, seed, version or result',
    () {
      final entry = hearing.firstWhere((row) => row.shared);
      final id = entry.identity;
      SourceIdentity changed({String? mode, String? seed, String? version}) => (
        gameId: id.gameId,
        sourceLevelId: id.sourceLevelId,
        modeId: mode ?? id.modeId,
        seed: seed ?? id.seed,
        sourceVersion: version ?? id.sourceVersion,
      );
      int? credit({
        SourceIdentity? played,
        CreditLaunch launch = CreditLaunch.personal,
        bool won = true,
        bool lesson = false,
        int? stars = 3,
        String? task,
      }) => exactSectionCredit(
        source: entry,
        played: played ?? id,
        launch: launch,
        certifiedWin: won,
        usedLesson: lesson,
        earnedStars: stars,
        playedTrailTaskId: task,
      );
      expect(credit(played: changed(mode: 'other')), isNull);
      expect(credit(played: changed(seed: 'other')), isNull);
      expect(credit(played: changed(version: 'old-bank')), isNull);
      expect(credit(won: false), isNull);
      expect(credit(lesson: true), isNull);
      expect(credit(stars: null), isNull);
      expect(credit(stars: 4), isNull);
      expect(credit(launch: CreditLaunch.warmup), isNull);
      expect(credit(launch: CreditLaunch.practice), isNull);
      expect(credit(launch: CreditLaunch.trail, task: 'other'), isNull);
    },
  );

  test(
    'exact Palace or Phonemes trail result cannot become personal credit',
    () {
      for (final entry in [
        ...mnemonics,
        ...hearing,
      ].where((row) => !row.shared)) {
        expect(
          exactSectionCredit(
            source: entry,
            played: entry.identity,
            launch: CreditLaunch.trail,
            playedTrailTaskId: entry.trailTaskId,
            certifiedWin: true,
            usedLesson: false,
            earnedStars: 3,
          ),
          isNull,
        );
      }
    },
  );
}
