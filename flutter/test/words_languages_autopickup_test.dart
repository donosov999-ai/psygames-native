import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/authored_trails/registry.dart';
import 'package:psygames_flutter/games/languages/trail/course.dart';
import 'package:psygames_flutter/games/languages/trail/words_steps.dart';
import 'package:psygames_flutter/games/search_trail/plan.dart' as search_plan;
import 'package:psygames_flutter/shell/authored_hub_trail.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/trail/generator.dart';

import '../tool/sync_language_trail.dart';
import '../tool/sync_trail_manifest.dart';

// G02: one new valid level added only to the source catalog joins every
// connected trail exactly once through the shared build, while the
// disconnected Search hub and all published IDs stay untouched.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => L.load('ru'));

  Map<String, dynamic> readJson(String path) =>
      jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
  Map<String, dynamic> clone(Map<String, dynamic> json) =>
      jsonDecode(jsonEncode(json)) as Map<String, dynamic>;

  final bank = readJson('assets/vocab/language-trail-levels.json');
  final map = readJson('assets/levels/language-trail.json');
  final vocabulary =
      jsonDecode(File('assets/vocab/translation-vocab.json').readAsStringSync())
          as List<dynamic>;
  final published = (map['stages'] as List).cast<TrailRow>();

  const newKey = 'anagrams/regular/market-extra-labels';
  const newId = 'language-course/$newKey';

  // The new level lives only in the cloned source catalog; the shared build
  // (the same call sync_language_trail.dart makes) places it by rank.
  final source = clone(bank);
  (source['modes']['anagrams'] as List).add({
    'id': 'market-extra-labels',
    'block': 1,
    'order': 25,
    'words': ['apple', 'juice', 'cheese'],
  });
  const extra = <String, Object?>{
    'key': newKey,
    'block': 1,
    'order': 25,
    'fingerprint':
        'f02f02f02f02f02f02f02f02f02f02f02f02f02f02f02f02f02f02f02f02f02',
  };
  final stages = languageTrailRows([...published, extra],
      published: published);
  final course = LanguageTrailCourse.fromJson(
    source,
    {'version': 1, 'stages': stages},
    vocabulary,
  );
  final baseline = LanguageTrailCourse.fromJson(clone(bank), map, vocabulary);

  // Words hub: lib/games/languages/trail/screen.dart builds one step per
  // course stage with the real wordCourseStep.
  List<AuthoredTrailStep> wordsSteps(LanguageTrailCourse course) => [
        for (final stage in course.stages)
          wordCourseStep(stage, base: 'ru', target: 'en'),
      ];

  // Languages hub: mirrors _languages() in
  // lib/games/authored_trails/registry.dart with its real public builders.
  Future<List<AuthoredTrailStep>> languagesSteps(
    LanguageTrailCourse course,
  ) async {
    final wordBoards = course.stages.map(wordCourseStep).toList();
    final hearing = await HubTrailKind.hearing.load();
    final generator = TrailGenerator<AuthoredTrailStep>(
      idOf: (step) => step.id,
      identityOf: (step) => step.id,
      blockSize: 1,
      allocation: TrailAllocation.roundRobin,
    );
    final prior = generator.generate([wordBoards, hearing]);
    return generator.generate(
      [wordBoards, hearing, await additionalWordGames()],
      published: prior,
    );
  }

  test('shared build inserts the new level once without moving old ranks', () {
    expect(stages.where((row) => row['key'] == newKey), hasLength(1));
    expect(
      stages.where((row) => row['key'] != newKey).toList(),
      published,
    );
  });

  test('Words picks the new level once and keeps the old IDs in order', () {
    final ids = wordsSteps(course).map((step) => step.id).toList();
    expect(ids.where((id) => id == newId), hasLength(1));
    expect(
      ids.where((id) => id != newId).toList(),
      wordsSteps(baseline).map((step) => step.id).toList(),
    );
  });

  test('Languages picks the new level once and keeps the old IDs in order',
      () async {
    final ids = (await languagesSteps(course)).map((step) => step.id).toList();
    final baselineIds =
        (await languagesSteps(baseline)).map((step) => step.id).toList();
    expect(ids.where((id) => id == newId), hasLength(1));
    expect(ids.toSet(), hasLength(ids.length));
    // The interleave with the hearing queue shifts the merged order, but
    // every old ID survives exactly once and each source queue keeps its
    // relative order.
    expect(ids.where((id) => id != newId).toSet(), baselineIds.toSet());
    bool courseId(String id) => id.startsWith('language-course/');
    expect(ids.where(courseId).where((id) => id != newId).toList(),
        baselineIds.where(courseId).toList());
    expect(ids.where((id) => !courseId(id)).toList(),
        baselineIds.where((id) => !courseId(id)).toList());
  });

  test('the disconnected Search hub has no language course tasks', () {
    final steps = search_plan.readTrail(
      File('assets/levels/search-trail.json').readAsStringSync(),
    );
    expect(
      steps.map((step) => step.taskId).where(
            (id) => id.startsWith('language-course/'),
          ),
      isEmpty,
    );
  });

  test('rebuilding with the new map published adds no duplicate', () {
    final rebuilt = languageTrailRows([...published, extra],
        published: stages);
    expect(rebuilt, stages);
    expect(
      rebuilt.map((row) => row['key']).toSet(),
      hasLength(rebuilt.length),
    );
    // The Words builder is a pure projection of the course: same input,
    // same steps, no duplication on a repeated load.
    final again = wordsSteps(
      LanguageTrailCourse.fromJson(
        source,
        {'version': 1, 'stages': rebuilt},
        vocabulary,
      ),
    ).map((step) => step.id);
    expect(again, wordsSteps(course).map((step) => step.id));
  });
}
