import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 🔴 У ВСЕХ ИГР — ОБЩИЕ ФУНКЦИИ УРОВНЕЙ: карта уровней, «Уровень проще / сложнее» в паузе, звёзды.
///
/// Денис 12.11.2026: «все функции должны быть у всех 131 игр»; «либо всем 131, либо не делай».
/// Эти функции рисует каркас (`GameShell`, `shell/level_map.dart`) и пишет общая лестница
/// (`LevelLadder`) — у игры, которая её не держит, их нет вовсе.
///
/// 📍 Замер 12.11 (задача c345a8f1): по манифесту 131 через лестницу шли 127 игр; без неё — «Фрактал:
/// Бездна», «Дыхание», «Глаза и дыхание», «Гимнастика для глаз». Подключены тем же PR. Сторож держит
/// это состояние: новая папка игры с экраном на каркасе, но без лестницы — красный CI.
void main() {
  // Хабы — меню раздела, не игра.
  bool isHub(String dir) => dir.endsWith('_hub');

  test('каждая игра с экраном на каркасе держит общую лестницу уровней', () {
    // This shared setup has no attempt of its own. It receives the owning
    // game's ladder and forwards it to the common setup map.
    final modeSetup = File('lib/games/counting_common/mode_setup.dart').readAsStringSync();
    expect(modeSetup, contains('required this.ladder'));
    expect(modeSetup, matches(RegExp(r'GameSetupLead\.ranked\([\s\S]*?ladder: ladder,')));
    // The SRS course is embedded in an existing game, not a second personal
    // ladder. Its per-language stable-key progress owns the course map;
    // the SRS host retains the personal LevelLadder.
    final srs = File('lib/games/vocab_srs/screen.dart').readAsStringSync();
    expect(srs, contains('LanguageTrailScreen('));
    expect(srs, contains('LevelLadder('));
    final languageCourse = File('lib/games/languages/trail/screen.dart').readAsStringSync();
    expect(languageCourse, contains('LanguageTrailProgress'));
    expect(languageCourse, contains('LevelResult.adapt('));
    expect(languageCourse, contains('RecordedLevelJourney'));
    final missing = <String>[];
    for (final dir in Directory('lib/games').listSync().whereType<Directory>()) {
      final name = dir.path.replaceAll(r'\', '/').split('/').last;
      if (isHub(name)) continue;
      final texts = [
        for (final f in dir.listSync(recursive: true).whereType<File>())
          if (f.path.endsWith('.dart') &&
              // «Мой словарь» просматривает прогресс и не запускает партии.
              // Исключаем только этот экран, не весь раздел «Языки».
              f.path.replaceAll(Platform.pathSeparator, '/') !=
                  'lib/games/languages/learning_progress.dart' &&
              f.path.replaceAll(Platform.pathSeparator, '/') !=
                  'lib/games/languages/trail/screen.dart' &&
              f.path.replaceAll(Platform.pathSeparator, '/') !=
                  'lib/games/counting_common/mode_setup.dart')
            f.readAsStringSync(),
      ];
      if (!texts.any((t) => t.contains('GameShell(') || t.contains('CountingModeSetup('))) continue;
      if (!texts.any((t) => t.contains('LevelLadder('))) missing.add(name);
    }
    expect(
      missing,
      isEmpty,
      reason:
          'игра без LevelLadder — у неё нет карты уровней, «проще / сложнее» и звёзд; '
          'подключи общую лестницу (правило Дениса 12.11: все функции — у всех 131 игр)',
    );
  });
}
