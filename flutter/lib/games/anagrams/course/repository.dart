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
    if (config.kind == AnagramCourseKind.foreign &&
        config.baseLanguage == 'ru' &&
        config.targetLanguage == 'ja') {
      await _appendJapaneseBoards(
        bundle ?? rootBundle,
        eligibleWords,
        packs,
        rings,
      );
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

  /// New layouts over existing translated words, only for this language pair.
  /// Existing bank order, course version and already saved IDs stay intact.
  static Future<void> _appendJapaneseBoards(
    AssetBundle bundle,
    Set<String> words,
    List<CoursePack> packs,
    List<CourseRing> rings,
  ) async {
    final data = await bundle.load('assets/anagram_course/ja-ru-deals.json');
    final map = jsonDecode(
      utf8.decode(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      ),
    ) as Map<String, dynamic>;
    if (map['contentVersion'] != anagramCourseContentVersion) {
      throw const FormatException(
        'Japanese course boards use a different word bank',
      );
    }
    for (final section in ['packs', 'rings']) {
      final ids = <String>{};
      for (final row in (map[section] as List).cast<Map>()) {
        final id = 'ja-ru:$section:${row['id']}';
        final targets = (row['words'] as List).cast<String>();
        final isPack = section == 'packs';
        if (!ids.add(id) ||
            targets.length != (isPack ? 3 : 4) ||
            targets.toSet().length != targets.length ||
            !targets.every(words.contains)) {
          throw FormatException('Invalid Japanese course board: $id');
        }
        final bank = ringBankOf(
          targets[0],
          targets[1],
          targets[2],
          targets.last,
        );
        if (isPack) {
          if (bank.length < 4 || bank.length > 5) throw FormatException(id);
          packs.add(
            CoursePack(
              id: id,
              pack: WordPack(base: bank.join(), words: targets),
            ),
          );
        } else {
          final [top, right, bottom, left] = targets;
          if (bank.length > 12 || !ringCornersMeet(top, right, bottom, left)) {
            throw FormatException(id);
          }
          final ring = Ring(
            top: top,
            right: right,
            bottom: bottom,
            left: left,
            bank: bank,
          );
          rings.add(
            CourseRing(
              id: id,
              ring: ring,
              trapCount: ringFalseCandidates(ring, words.toList()),
            ),
          );
        }
      }
    }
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
