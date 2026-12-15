import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../tool/sync_language_trail.dart';
import '../tool/sync_trail_manifest.dart';

void main() {
  final text = File(languageTrailAsset).readAsStringSync();
  final published = (jsonDecode(text)['stages'] as List).cast<TrailRow>();
  final inventory = published.reversed.toList();

  test('course rank reproduces the existing bundle byte for byte', () {
    final stages = languageTrailRows(inventory, published: published);
    expect(stages, published);
    expect(
      '${const JsonEncoder.withIndent('  ').convert({'version': 1, 'stages': stages})}\n',
      text,
    );
  });

  test('a new curated stage fits between existing tasks without moving their relative order', () {
    const extra = {
      'key': 'anagrams/regular/market-extra-labels',
      'block': 1,
      'order': 25,
    };
    final expanded = [...inventory, extra];
    final next = languageTrailRows(expanded, published: published);
    expect(next[2], extra);
    expect(next.where((row) => row['key'] != extra['key']), published);
    expect(languageTrailRows(expanded, published: next), next);
  });

  test('rejects deletion, duplicates, rank substitution and noncanonical published order', () {
    expect(
      () => languageTrailRows(inventory.skip(1).toList(), published: published),
      throwsStateError,
    );
    expect(
      () => languageTrailRows([
        ...inventory,
        inventory.first,
      ], published: published),
      throwsStateError,
    );
    expect(
      () => languageTrailRows([
        {...inventory.first, 'order': 9999},
        ...inventory.skip(1),
      ], published: published),
      throwsStateError,
    );
    expect(
      () =>
          languageTrailRows(inventory, published: published.reversed.toList()),
      throwsStateError,
    );
  });
}
