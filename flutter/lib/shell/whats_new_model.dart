import 'package:flutter/services.dart' show AssetBundle;

import 'app_update.dart';
import 'asset_json.dart';
import 'feedback_personal.dart';
import 'l10n.dart';

/// Raw archive only: generated from the complete WHATS_NEW TS literal.
/// Never cache localized models or futures born in another widget's lifecycle.
class WhatsNewData {
  WhatsNewData._();

  static Future<Map<String, Object?>> load({AssetBundle? bundle}) async {
    final data = await loadJsonAsset('assets/whats_new.json', bundle: bundle);
    final entries = data['entries'];
    if (entries is! List || entries.isEmpty) {
      throw const FormatException('Missing release archive');
    }
    for (final e in entries) {
      if (e is! Map ||
          e['version'] is! String ||
          e['date'] is! String ||
          (e.containsKey('archiveOnly') && e['archiveOnly'] != true) ||
          e['ru'] is! List ||
          e['en'] is! List ||
          !(e['ru'] as List).every((it) => it is String) ||
          !(e['en'] as List).every((it) => it is String)) {
        throw const FormatException('Invalid release archive');
      }
    }
    return data;
  }
}

List<String> recentReleaseVersions(List<Map> entries, String version) {
  final seen = <String>{};
  return [
    for (final entry in entries)
      if (entry['version'] case final String candidate)
        if (entry['archiveOnly'] != true &&
            (candidate == version || AppUpdate.isNewer(version, candidate)) &&
            seen.add(candidate))
          'v$candidate',
  ].take(3).toList(growable: false);
}

/// Exact schema of frontend/app/whats-new.tsx; all non-RU notes remain EN.
/// UI strings are resolved now, not before asynchronous asset/package loading.
Map<String, Object?> whatsNewModel(
  Map<String, Object?> data, {
  required String version,
  required String primary,
}) => {
  'v': 1,
  'title': L.t('whatsNewTitle'),
  'archiveLabel': L.t('versionHistory'),
  'done': L.t('setGotIt'),
  'back': L.t('a11yBack'),
  'backIcon': L.locale == 'ar' ? 'arrow-forward' : 'arrow-back',
  'primary': primary,
  'check': L.t('updCheckBtn'),
  'recentVersions': recentReleaseVersions(
    (data['entries'] as List).cast<Map>(),
    version,
  ),
  'entries': [
    for (final e in (data['entries'] as List).cast<Map>())
      {
        'version': 'v${e['version']}',
        'date': e['date'],
        'items': e[L.locale == 'ru' ? 'ru' : 'en'],
      },
  ],
};

Map<String, Object?>? personalFeedbackModel(PersonalFeedback data) {
  if (data.isEmpty) return null;
  final dialog = data.dialog.length > 3
      ? data.dialog.sublist(data.dialog.length - 3)
      : data.dialog;
  final fixed = [
    for (final row in data.fixed.take(5))
      {
        'id': row['id'],
        'message': '${row['message'] ?? ''}'.trim(),
        'version': '${row['fixed_in_version'] ?? ''}',
        'note': '${row['fix_note'] ?? ''}'.trim(),
      },
  ];
  // Ключи словаря — отдельными литеральными вызовами: embed-l10n берёт только
  // L.t('литерал'), тернарник внутри вызова оставил бы ключи вне сборки.
  final dialogTitle = L.t('feedbackTabDialog');
  final fixedTitle = L.t('fixedByYourReport');
  return {
    'title': fixed.isEmpty ? dialogTitle : fixedTitle,
    'thanks': L.t('thanksForReports'),
    'fixedLabel': L.t('fixedInThisUpdate'),
    'dialog': [
      for (final row in dialog)
        {
          'id': row['id'],
          'message': '${row['message'] ?? ''}'.trim(),
          'reply': row['dev_reply'] is String
              ? (row['dev_reply'] as String).trim().isEmpty
                    ? null
                    : (row['dev_reply'] as String).trim()
              : null,
        },
    ],
    'fixed': fixed,
  };
}
