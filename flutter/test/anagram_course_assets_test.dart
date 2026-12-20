import 'dart:convert';

import 'package:flutter/material.dart' show StringCharacters;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/anagrams/model.dart';
import 'package:psygames_flutter/games/anagrams/ring.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('versioned anagram course assets are complete and constructible', () async {
    final manifest = jsonDecode(
      await rootBundle.loadString('assets/anagram_course/manifest.json'),
    ) as Map<String, dynamic>;
    expect(manifest['format'], 1);
    expect(manifest['contentVersion'], isNotEmpty);
    final languages = (manifest['languages'] as List).cast<String>();
    expect(languages, isNotEmpty);
    expect(languages.toSet().length, languages.length);

    for (final language in languages) {
      final data = jsonDecode(
        await rootBundle.loadString('assets/anagram_course/$language.json'),
      ) as Map<String, dynamic>;
      expect(data['language'], language);
      expect(data['contentVersion'], manifest['contentVersion']);
      final sources = (data['sources'] as List).cast<Map<String, dynamic>>();
      expect(sources, isNotEmpty, reason: language);
      for (final source in sources) {
        for (final field in ['id', 'revision', 'license', 'transformation']) {
          expect(source[field], isNotEmpty, reason: '$language $field');
        }
      }

      final acceptance = (data['acceptance'] as List).cast<String>();
      expect(acceptance.toSet().length, acceptance.length, reason: language);
      expect(acceptance, isNotEmpty, reason: language);
      final targets = (data['targets'] as List).cast<Map<String, dynamic>>();
      expect(targets, isNotEmpty, reason: language);
      expect(
        targets.map((target) => target['word']).toSet().length,
        targets.length,
        reason: language,
      );
      final targetWords = <String>{};
      for (final target in targets) {
        final word = target['word'] as String;
        targetWords.add(word);
        expect(target['rank'], isA<int>(), reason: '$language $word');
        final translations = (target['translations'] as Map).cast<String, String>();
        for (final translated in translations.values) {
          expect(translated.trim(), isNotEmpty, reason: '$language $word');
        }
      }

      final packs = (data['packs'] as List).cast<Map<String, dynamic>>();
      expect(packs, isNotEmpty, reason: language);
      expect(
        packs.map((pack) => pack['id']).toSet().length,
        packs.length,
        reason: language,
      );
      var smallPackFound = false;
      for (final pack in packs) {
        final base = pack['base'] as String;
        final words = (pack['words'] as List).cast<String>();
        expect(words.toSet().length, words.length, reason: pack['id']);
        expect(words, isNot(contains(base)), reason: pack['id']);
        for (final word in words) {
          expect(targetWords, contains(word), reason: '$language $word');
          expect(madeOfTiles(word, base.characters.toList()), isTrue,
              reason: '${pack['id']} $word');
        }
        if (base.characters.length <= 5 && words.length >= 3) {
          smallPackFound = true;
        }
      }
      expect(smallPackFound, isTrue, reason: '$language: no soft-entry pack');

      final rings = (data['rings'] as List).cast<Map<String, dynamic>>();
      expect(
        rings.map((ring) => ring['id']).toSet().length,
        rings.length,
        reason: language,
      );
      for (final ring in rings) {
        expect(ring['trapCount'], isA<int>(), reason: ring['id']);
        expect(
          ringCornersMeet(
            ring['top'] as String,
            ring['right'] as String,
            ring['bottom'] as String,
            ring['left'] as String,
          ),
          isTrue,
          reason: ring['id'],
        );
      }
    }
  });
}
