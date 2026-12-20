import 'dart:convert';

import 'package:flutter/services.dart';

import '../model.dart';
import '../ring.dart';
import 'model.dart';

class AnagramWordRepository {
  AnagramWordRepository._({
    required this.config,
    required this._acceptance,
    required this.targets,
    required this.packs,
    required this.rings,
  });

  final AnagramCourseConfig config;
  final Set<String> _acceptance;
  final List<CourseTarget> targets;
  final List<CoursePack> packs;
  final List<CourseRing> rings;

  static final _cache = <String, AnagramWordRepository>{};

  static Future<AnagramWordRepository> load(
    AnagramCourseConfig config, {
    AssetBundle? bundle,
  }) async {
    config.validate();
    if (config.contentVersion != anagramCourseContentVersion) {
      throw StateError(
        'Unknown anagram content version ${config.contentVersion}',
      );
    }
    if (bundle == null) {
      final cached = _cache[config.progressId];
      if (cached != null) return cached;
    }
    final bytes = await (bundle ?? rootBundle).load(
      'assets/anagram_course/${config.targetLanguage}.json',
    );
    final data = jsonDecode(
      utf8.decode(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      ),
    ) as Map<String, dynamic>;
    if (data['contentVersion'] != config.contentVersion) {
      throw StateError('Anagram content version does not match the course');
    }
    final allTargets = [
      for (final row in (data['targets'] as List).cast<Map<String, dynamic>>())
        CourseTarget(
          word: row['word'] as String,
          rank: row['rank'] as int,
          translations: Map<String, String>.from(row['translations'] as Map),
        ),
    ];
    final eligible = config.kind == AnagramCourseKind.native
        ? allTargets
        : allTargets
              .where(
                (target) =>
                    target.translations[config.baseLanguage]
                        ?.trim()
                        .isNotEmpty ==
                    true,
              )
              .toList();
    final eligibleWords = eligible.map((target) => target.word).toSet();
    final packs = <CoursePack>[];
    for (final row in (data['packs'] as List).cast<Map<String, dynamic>>()) {
      final pack = WordPack(
        base: row['base'] as String,
        words: (row['words'] as List).cast<String>(),
      );
      if (pack.words.every(eligibleWords.contains)) {
        packs.add(CoursePack(id: row['id'] as String, pack: pack));
      }
    }
    final rings = <CourseRing>[];
    for (final row in (data['rings'] as List).cast<Map<String, dynamic>>()) {
      final ring = Ring(
        top: row['top'] as String,
        right: row['right'] as String,
        bottom: row['bottom'] as String,
        left: row['left'] as String,
        bank: ringBankOf(
          row['top'] as String,
          row['right'] as String,
          row['bottom'] as String,
          row['left'] as String,
        ),
      );
      if (ring.words.every(eligibleWords.contains)) {
        rings.add(
          CourseRing(
            id: row['id'] as String,
            ring: ring,
            trapCount: row['trapCount'] as int,
          ),
        );
      }
    }
    final repository = AnagramWordRepository._(
      config: config,
      acceptance: {
        for (final word in (data['acceptance'] as List).cast<String>())
          word.toLowerCase(),
      },
      targets: List.unmodifiable(eligible),
      packs: List.unmodifiable(packs),
      rings: List.unmodifiable(rings),
    );
    if (bundle == null) _cache[config.progressId] = repository;
    return repository;
  }

  Set<String> get acceptance => Set.unmodifiable(_acceptance);

  bool accepts(String word) => _acceptance.contains(word.trim().toLowerCase());

  String? translationFor(String word, {required String language}) {
    if (config.kind == AnagramCourseKind.native) return null;
    for (final target in targets) {
      if (target.word.toLowerCase() == word.toLowerCase()) {
        final translated = target.translations[language]?.trim();
        if (translated == null || translated.isEmpty) {
          throw StateError('Missing translation for ${target.word}');
        }
        return translated;
      }
    }
    throw StateError('Unknown course word $word');
  }

  List<String> differenceBetweenAcceptanceAndTargets() {
    final targetWords = targets
        .map((target) => target.word.toLowerCase())
        .toSet();
    return [
      for (final word in _acceptance)
        if (!targetWords.contains(word)) word,
    ]..sort();
  }
}
