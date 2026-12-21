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

  test('published stages carry a content fingerprint protecting their identity', () {
    final hex = RegExp('^[0-9a-f]{64}\$');
    for (final row in published) {
      expect(row['fingerprint'], isA<String>().having(
        (value) => hex.hasMatch(value),
        'sha256 hex',
        true,
      ));
    }
  });

  test('tampered fingerprint or swapped content under a published key fails', () {
    const key = 'anagrams/regular/market-labels';
    // bread → house under the same ID: key/block/order survive, the
    // fingerprint follows the real content and the pin check fails.
    final swapped = [
      for (final row in inventory)
        row['key'] == key ? {...row, 'fingerprint': '1' * 64} : row,
    ];
    expect(
      () => languageTrailRows(swapped, published: published),
      throwsStateError,
    );
    final tampered = [
      for (final row in published)
        row['key'] == key ? {...row, 'fingerprint': '0' * 64} : row,
    ];
    expect(
      () => languageTrailRows(inventory, published: tampered),
      throwsStateError,
    );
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
