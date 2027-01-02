import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';

/// 🔴 НОВАЯ ИГРА ИЛИ РЕЖИМ БЕЗ СТАНДАРТНЫХ ФУНКЦИЙ НЕ ПРОХОДИТ.
///
/// 📍 ПОВОД, 27.12.2026. Пакет из 64 новых экранов пришёл с зелёным отчётом, а в нём не было
/// вибрации, у 29 экранов — общей победы и уровней, и новые игры были вычеркнуты из троп прямо
/// в коде. Денис: «надо, чтобы гейты это проверяли сразу, а то влил бы и сидели с кривыми играми».
///
/// Соседние гейты смотрят папку игры или карточку каталога, поэтому режим внутри старой игры
/// мимо них проходил. Здесь единица — КАЖДЫЙ экран с `GameShell`.
///
/// Это проверка подключения, а не работы: что победа и отклик настоящие, доказывает проба игры.
///
/// Старые экраны, где чего-то нет, записаны в `game_standards_baseline.json`. Список только
/// уменьшается: новую игру туда не дописывать, а исправленную — убрать.
/// Полный список стандартов: `GAME_STANDARDS.md` в корне репозитория.
const _baseline = 'test/design/game_standards_baseline.json';

/// Общие подключения: экран, который берёт функцию через такой файл, её получил.
/// Добавляет координатор, когда подключение вынесено из экранов.
const _hookups = <String>{};

/// Общая клавиатура цифр: рисовать цифровые кнопки можно только здесь.
const _digitKeys = 'lib/games/sudoku/keypad.dart';

/// Свой ряд цифр или системная клавиатура вместо общей `SudokuKeys`.
/// Имя `…-value-…` не ловим: так подписаны и клавиши самой `SudokuKeys`, и значки-пиктограммы.
final _ownDigits = RegExp(
  r"Key\(\s*'[\w-]*(?:digit|number|num)s?-?\$(?!_)|TextInputType\.number",
);

/// Detect the common UI labels even in file parts without a GameShell.
/// The runtime acceptance of the last move is tested separately per game.
final _manualCheckLabel = RegExp(
  r'''(?:\b(?:L|_?strings|_l10n)\??!?\.t\(\s*['"](?:check|btn_check|checkAnswer|checkSolution|verifySolution)['"]|\b(?:Text\(\s*|label:\s*)['"](?:Проверить|Проверить ответ|Проверить решение|Check|Check answer|Check solution)['"])''',
  caseSensitive: false,
);

Iterable<String> _manualChecks(String path, String code) sync* {
  var occurrence = 0;
  for (final _ in _manualCheckLabel.allMatches(code)) {
    yield '$path#${++occurrence}';
  }
}

// Game files must not reach into Material for their own palette. This also
// catches reads through a ThemeData variable, independent of the local name.
final _materialPalette = RegExp(
  r'\.\s*colorScheme\b|\bColorScheme\s*(?:\.|\()|\bcolorSchemeSeed\s*:',
);

Iterable<String> _materialUsages(String path, String code) sync* {
  var occurrence = 0;
  for (final _ in _materialPalette.allMatches(code)) {
    yield '$path#${++occurrence}';
  }
}

typedef _Rule = ({String why, bool Function(String code) broken});

bool Function(String) _lacks(String pattern) =>
    (code) => !RegExp(pattern).hasMatch(code);
bool Function(String) _has(String pattern) =>
    (code) => RegExp(pattern).hasMatch(code);

final _rules = <String, _Rule>{
  'уровни': (
    why: 'нет LevelLadder: победа не сохраняется, звёзд и карты уровней нет, тропа игру не примет',
    broken: _lacks(r'LevelLadder\('),
  ),
  'победа': (
    why: 'нет общего итога LevelResult: без него нет анимации победы и перехода дальше',
    broken: _lacks('LevelResult'),
  ),
  'вибрация': (
    why: 'нет отклика на ход: GameCues или AppHaptics (hit/miss/win) либо AnswerFeedback',
    broken: _lacks('GameCues|AppHaptics|AnswerFeedback'),
  ),
  'пауза': (
    why: 'стандартная пауза выключена (allowPause: false)',
    // Экран настроек паузу выключает законно; плохо, когда паузы нет ни в одном состоянии.
    broken: (code) =>
        RegExp(r'allowPause:\s*false').allMatches(code).length >=
        RegExp(r'GameShell\(').allMatches(code).length,
  ),
  'карта уровней': (
    why: 'карта уровней выключена (levelMap: false)',
    broken: _has(r'levelMap:\s*false'),
  ),
  'языки': (
    why: "текст выбирается в коде по языку (L.locale == 'ru'): остальные языки увидят английский",
    broken: _has(r"L\.locale\s*==\s*'ru'"),
  ),
};

String _code(File file) => file
    .readAsStringSync()
    .split('\n')
    .where((line) => !line.trimLeft().startsWith('//'))
    .join('\n');

/// Экран игры и всё, что он берёт из файлов своей игры, кроме других экранов.
String _withParts(String path, Map<String, String> sources) {
  final seen = <String>{};
  final text = StringBuffer();
  void add(String current, {required bool root}) {
    final code = sources[current];
    if (code == null || !seen.add(current)) return;
    if (!root && _isScreen(code)) return;
    text.writeln(code);
    for (final match in RegExp(
      r"(?:import|export|part)\s+'([^':]+\.dart)'",
    ).allMatches(code)) {
      final next = Uri.parse(current).resolve(match[1]!).path;
      if (next.startsWith('lib/games/') || _hookups.contains(next)) {
        add(next, root: false);
      }
    }
  }

  add(path, root: true);
  return text.toString();
}

bool _isScreen(String code) =>
    code.contains('GameShell(') && code.contains('extends State<');

void main() {
  final sources = {
    for (final file in Directory('lib').listSync(recursive: true).whereType<File>())
      if (file.path.endsWith('.dart'))
        file.path.replaceAll(r'\', '/'): _code(file),
  };
  final screens = [
    for (final MapEntry(key: path, value: code) in sources.entries)
      if (path.startsWith('lib/games/') && _isScreen(code)) path,
  ]..sort();
  final saved = File(_baseline).existsSync()
      ? (jsonDecode(File(_baseline).readAsStringSync()) as Map).map(
          (key, value) =>
              MapEntry(key as String, (value as List).cast<String>().toSet()),
        )
      : <String, Set<String>>{};

  // Весь список сразу: чинить по одной игре за прогон — это десятки прогонов.
  final broken = {
    for (final MapEntry(key: name, value: rule) in _rules.entries)
      name: {
        for (final path in screens)
          if (rule.broken(_withParts(path, sources))) path,
      },
  };
  // Дорожку уровней рисует каркас (LevelSetupTrail, HubTrailSetup, HubModeHome). Своё окно или
  // ряд плиток с номерами игра не заводит: 26.12.2026 так вышли раннеры, и Денис увидел кривую
  // тропу. Смотрим все файлы игр, а не только экраны с GameShell: раннеры шли мимо него.
  const ownLevels = 'своя тропа уровней';
  broken[ownLevels] = {
    for (final MapEntry(key: path, value: code) in sources.entries)
      if (path.startsWith('lib/games/') &&
          RegExp(r"Key\('[a-z0-9-]*(?:level|stage|board|puzzle|round)s?-\$").hasMatch(code))
        path,
  };
  // Числа вводят одинаково во всех играх: два ряда под полем, «стереть» последней, без «Проверить».
  // 27.12.2026 пакет головоломок пришёл с девятью своими рядами цифр, списком готовых чисел и
  // кнопкой «Проверить», и ни один гейт этого не увидел. Смотрим файлы, а не только экраны.
  const ownDigits = 'свой ввод чисел';
  const checkButton = 'кнопка «Проверить» у чисел';
  const manualCheck = 'ручная проверка готового ответа';
  const materialPalette = 'прямая палитра Material';
  broken[ownDigits] = {
    for (final MapEntry(key: path, value: code) in sources.entries)
      if (path.startsWith('lib/games/') && path != _digitKeys && _ownDigits.hasMatch(code)) path,
  };
  broken[checkButton] = {
    for (final MapEntry(key: path, value: code) in sources.entries)
      if (path.startsWith('lib/games/') &&
          (_ownDigits.hasMatch(code) || code.contains('SudokuKeys(')) &&
          _manualCheckLabel.hasMatch(code))
        path,
  };
  // A legacy file may lose its button but must not gain a second one.
  // Some legacy entries are actual response submission, not board validation.
  // Their purpose needs review before moving or removing the action.
  broken[manualCheck] = {
    for (final MapEntry(key: path, value: code) in sources.entries)
      if (path.startsWith('lib/games/')) ..._manualChecks(path, code),
  };
  broken[materialPalette] = {
    for (final MapEntry(key: path, value: code) in sources.entries)
      if (path.startsWith('lib/games/')) ..._materialUsages(path, code),
  };
  // Режим открывают по адресу, а не кнопкой из чужих настроек. Без адреса у него нет входа с
  // дорожкой уровней, урока, поиска и тропы, и гейты адресов его не видят: 27.12.2026 так пришли
  // 21 экран с головоломками.
  const hidden = 'режим без адреса';
  broken[hidden] = {
    for (final path in screens)
      if (RegExp(r'class (\w+) extends StatefulWidget').allMatches(sources[path]!).any(
        (match) => sources.entries.any(
          (e) =>
              e.key.startsWith('lib/games/') &&
              RegExp('(?:MaterialPageRoute|PageRouteBuilder)[^;]{0,160}?\\b${match[1]}\\(')
                  .hasMatch(e.value),
        ),
      ))
        path,
  };
  final playlist = ((jsonDecode(
            File('assets/hub_playlists.json').readAsStringSync(),
          ) as Map)['games'] as Map)
      .keys
      .cast<String>()
      .toSet();
  const trails = 'в тропах';
  broken[trails] = {
    for (final route in HybridApp.native.keys)
      if (route.startsWith('/games/') &&
          !route.contains('-hub') &&
          !route.contains('-trail') &&
          !playlist.contains(route))
        route,
  };

  if (Platform.environment['WRITE_BASELINE'] == '1') {
    File(_baseline).writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert({
        for (final MapEntry(:key, :value) in broken.entries) key: value.toList()..sort(),
      })}\n',
    );
    return;
  }

  test('экраны найдены', () => expect(screens.length, greaterThan(90)));
  test('ручная проверка находится без клавиатуры и в старом файле', () {
    const path = 'lib/games/fixture/board.dart';
    const board = '''
FilledButton(onPressed: checkBoard, child: Text(L.t('check')));
AuxAction(onPressed: checkBoard, label: L.t("checkSolution"));
Text('Check answer');
Key('проверить');
Text(L.t('restart'));
''';
    expect(_manualChecks(path, board), ['$path#1', '$path#2', '$path#3']);
  });
  test('прямая палитра Material ловится и через алиас темы', () {
    const path = 'lib/games/fixture/board.dart';
    expect(_materialUsages(path, '''
final a = Theme.of(context).colorScheme;
final b = theme.colorScheme;
final c = ColorScheme.fromSeed(seedColor: color);
final d = ThemeData(colorSchemeSeed: color);
final legal = GamePlaySurface.boardOf(context);
final alsoLegal = GameColors.of(context);
'''), ['$path#1', '$path#2', '$path#3', '$path#4']);
  });

  for (final MapEntry(key: name, value: now) in broken.entries) {
    final why = name == trails
        ? 'игра или режим открывается, но в плейлисте хабов её нет — тропы и плейлисты её не видят '
              '(lib/shell/trail/README.md)'
        : name == hidden
        ? 'экран открыт кнопкой из другой игры: дать адрес (?mode=), общий вход и урок'
        : name == ownDigits
        ? 'цифры вводятся своими кнопками или системной клавиатурой: взять SudokuKeys ($_digitKeys)'
        : name == checkButton
        ? 'ход проверяется сразу, верный последний ход сам даёт победу: кнопка «Проверить» не нужна'
        : name == manualCheck
        ? 'готовый ответ проверяется автоматически, без кнопки «Проверить»; '
          'для реальной отправки или завершения попытки используй отдельное действие по смыслу'
        : name == materialPalette
        ? 'игра берёт цвета напрямую из Material: поле — GamePlaySurface, состояния — GameColors, '
          'кнопки оболочки — общие компоненты; Classic выбирается в адаптерах'
        : name == ownLevels
        ? 'выбор уровня нарисован в игре: взять дорожку каркаса (LevelSetupTrail / HubModeHome)'
        : _rules[name]!.why;
    test('🔴 новая игра · $name', () {
      expect(now.difference(saved[name] ?? const {}).toList()..sort(), isEmpty, reason: why);
    });
    test('список старых долгов · $name — без исправленного', () {
      expect(
        (saved[name] ?? const {}).difference(now),
        isEmpty,
        reason: 'исправлено — убрать из $_baseline',
      );
    });
  }

  test('🔴 генераторы троп и плейлистов не вычёркивают игры поимённо', () {
    // Служебные адреса, которые были в этих файлах до гейта. Новый — только по решению Дениса.
    const known = {
      'lib/shell/trail/hub_roster.dart': {
        '/games/number-run', '/games/search-runner',
      },
      'lib/games/unified_trail/playlist.dart': {
        '/games/relaxation-hub', '/games/relaxation-trail', '/games/pause',
        '/games/breathing', '/games/eye-gym',
      },
    };
    for (final MapEntry(key: path, value: allowed) in known.entries) {
      final code = sources[path]!;
      final routes = {
        for (final match in RegExp("'(/games/[a-z][^']*)'").allMatches(code)) match[1]!,
      };
      expect(routes.difference(allowed), isEmpty, reason: '$path: игра вычеркнута из генератора');
      final imports = [
        for (final match in RegExp(r"import '([^']+)'").allMatches(code))
          if (Uri.parse(path).resolve(match[1]!).path.startsWith('lib/games/')) match[1]!,
      ];
      expect(imports, isEmpty, reason: '$path: генератор не должен знать отдельные игры');
    }
  });
}
