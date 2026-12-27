import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 🔴 ТРОПЫ СТРОИТ ОДНА ПАРА: генератор плейлиста хаба → генератор тропы.
/// Устройство и порядок работы: `lib/shell/trail/README.md`.
///
/// 📍 ПОВОД, 24.12.2026. В «Сортировку» добавили «Расстановку» без заданий тропы, и настройки
/// всей тропы молча отключились: пять экранов сами решали, что делать с такой игрой.
void main() {
  final sources = {
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>())
      if (file.path.endsWith('.dart')) file.path: file.readAsStringSync(),
  };
  const readme = 'lib/shell/trail/README.md';

  // Зарядка читает только выбор игр в тропе. Уровни ей отдаёт сама тропа, поэтому плейлист
  // здесь не нужен, пока файл не строит расписание сам.
  const settingsReaders = {'lib/shell/workout_trail_guest.dart'};

  test('каждая тропа берёт недостающие игры из плейлиста хаба', () {
    final builders = {
      for (final MapEntry(key: path, value: code) in sources.entries)
        if (!path.startsWith('lib/shell/trail/') &&
            !(settingsReaders.contains(path) &&
                !code.contains('TrailProfileScheduleController(')) &&
            (code.contains('HubTrailRoster.forHub(') ||
                code.contains('TrailProfileScheduleController(')))
          path,
    };
    expect(builders, isNotEmpty);
    expect(
      builders.where((path) => !sources[path]!.contains('HubPlaylist.stepsFor(')),
      isEmpty,
      reason: 'тропа собрана мимо плейлиста — см. $readme',
    );
  });

  test('генераторы не знают ни одной игры по имени', () {
    for (final name in const [
      'generator',
      'hub_playlist',
      'profile_schedule',
      'profile_schedule_controller',
      'adaptive_trail_controller',
    ]) {
      final code = sources['lib/shell/trail/$name.dart']!
          .split('\n')
          .where((line) => !line.trimLeft().startsWith('//'))
          .join('\n');
      expect(
        RegExp(r"'/games/[a-z]").hasMatch(code),
        isFalse,
        reason: '$name.dart: адрес игры в общем генераторе — см. $readme',
      );
    }
  });

  test('описание устройства на месте', () {
    final text = File(readme).readAsStringSync();
    for (final part in const [
      'hub_playlist.dart',
      'generator.dart',
      'assets/hub_playlists.json',
      'WRITE=1 flutter test test/hub_playlist_test.dart',
    ]) {
      expect(text, contains(part));
    }
  });
}
