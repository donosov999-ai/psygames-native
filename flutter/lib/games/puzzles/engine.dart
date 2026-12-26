/// ДВИЖОК ТЭТХЭМА ЧЕРЕЗ dart:ffi — тот же C, что возит веб-версия.
///
/// 🔴 ПОЧЕМУ НЕ ПЕРЕНОС. Замер 23.09.2026: канон Simon Tatham Portable Puzzle Collection —
/// 105 149 строк C на 42 движка (общая часть 16 543; наши семь сеток 20 578). Наш мост к
/// нему — 567 строк и 25 экспортов `psy_*`. Веб-версия зовёт его через emscripten
/// (`tatham.js`, 996 КБ); Flutter зовёт ТЕ ЖЕ исходники нативно, тем же API. Собирается
/// под хост за 13 секунд в 1,4 МБ (`tool/build_tatham.sh`).
///
/// Рисование приходит ПОТОКОМ ПРИМИТИВОВ (`psy_draw` — текстовые строки), поэтому на
/// стороне Flutter его берёт CustomPainter; ввод уходит в `psy_pointer` / `psy_key` /
/// `psy_cursor`. То есть перенос «Головоломок» — это оболочка, рисование и ввод, а не
/// движок.
///
/// ⚠️ ДВИЖОК ОДИН НА ПРОЦЕСС. У моста одна текущая партия (`ПАРТИЯ` в `psy_play.c`):
/// `open` закрывает предыдущую. Два экрана сразу играть нельзя — это свойство моста, а
/// не Dart.
library;

import 'dart:ffi';
import 'dart:convert';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

typedef _IntF = Int32 Function();
typedef _IntD = int Function();

/// Ступень из меню самого движка: подпись автора и параметры для [TathamEngine.start].
class PuzzlePreset {
  const PuzzlePreset(this.name, this.params);
  final String name;
  final String params;
}

class TathamEngine {
  TathamEngine._(this._lib) {
    _count = _lib.lookupFunction<_IntF, _IntD>('psy_count');
    _name = _lib.lookupFunction<Pointer<Utf8> Function(Int32), Pointer<Utf8> Function(int)>('psy_name');
    _open = _lib.lookupFunction<Int32 Function(Int32, Pointer<Utf8>, Int32),
        int Function(int, Pointer<Utf8>, int)>('psy_open');
    _canSolve = _lib.lookupFunction<Int32 Function(Int32), int Function(int)>('psy_can_solve');
    _presets = _lib.lookupFunction<Int32 Function(Int32), int Function(int)>('psy_presets');
    _presetParams = _lib.lookupFunction<Pointer<Utf8> Function(Int32, Int32),
        Pointer<Utf8> Function(int, int)>('psy_preset_params');
    _presetName = _lib.lookupFunction<Pointer<Utf8> Function(Int32, Int32),
        Pointer<Utf8> Function(int, int)>('psy_preset_name');
    _width = _lib.lookupFunction<_IntF, _IntD>('psy_width');
    _height = _lib.lookupFunction<_IntF, _IntD>('psy_height');
    _draw = _lib.lookupFunction<Pointer<Utf8> Function(), Pointer<Utf8> Function()>('psy_draw');
    _colours = _lib.lookupFunction<Pointer<Utf8> Function(), Pointer<Utf8> Function()>('psy_colours');
    _free = _lib.lookupFunction<Void Function(Pointer<Utf8>), void Function(Pointer<Utf8>)>('psy_free');
    _pointer = _lib.lookupFunction<Int32 Function(Int32, Int32, Int32),
        int Function(int, int, int)>('psy_pointer');
    _key = _lib.lookupFunction<Int32 Function(Int32), int Function(int)>('psy_key');
    _cursor = _lib.lookupFunction<Int32 Function(Int32), int Function(int)>('psy_cursor');
    _status = _lib.lookupFunction<_IntF, _IntD>('psy_status');
    _statepos = _lib.lookupFunction<_IntF, _IntD>('psy_statepos');
    _undo = _lib.lookupFunction<_IntF, _IntD>('psy_undo');
    _saveGame = _lib.providesSymbol('psy_save_game')
        ? _lib.lookupFunction<Pointer<Utf8> Function(), Pointer<Utf8> Function()>('psy_save_game')
        : null;
    _restoreGame = _lib.providesSymbol('psy_restore_game')
        ? _lib.lookupFunction<Int32 Function(Int32, Pointer<Utf8>, Int32),
            int Function(int, Pointer<Utf8>, int)>('psy_restore_game')
        : null;
    _solve = _lib.lookupFunction<_IntF, _IntD>('psy_solve');
    // Печать решателя для имени приёма (задача 23773004). Старые сборки библиотеки её не
    // знают — тогда разбор идёт без имён, как раньше, а не падает на поиске символа.
    _solveExplain = _lib.providesSymbol('psy_solve_explain')
        ? _lib.lookupFunction<Pointer<Utf8> Function(), Pointer<Utf8> Function()>('psy_solve_explain')
        : null;
    _statusText =
        _lib.lookupFunction<Pointer<Utf8> Function(), Pointer<Utf8> Function()>('psy_status_text');
  }

  final DynamicLibrary _lib;

  late final int Function() _count;
  late final Pointer<Utf8> Function(int) _name;
  late final int Function(int, Pointer<Utf8>, int) _open;
  late final int Function(int) _canSolve;
  late final int Function(int) _presets;
  late final Pointer<Utf8> Function(int, int) _presetParams;
  late final Pointer<Utf8> Function(int, int) _presetName;
  late final int Function() _width;
  late final int Function() _height;
  late final Pointer<Utf8> Function() _draw;
  late final Pointer<Utf8> Function() _colours;
  late final void Function(Pointer<Utf8>) _free;
  late final int Function(int, int, int) _pointer;
  late final int Function(int) _key;
  late final int Function(int) _cursor;
  late final int Function() _status;
  late final int Function() _statepos;
  late final int Function() _undo;
  late final Pointer<Utf8> Function()? _saveGame;
  late final int Function(int, Pointer<Utf8>, int)? _restoreGame;

  static TathamEngine? _owner;

  bool get ownsBoard => identical(_owner, this);

  /// Run one synchronous operation without displacing the board of a paused
  /// puzzle route. The bridge has one global C midend, even when Dart holds
  /// two engine objects. Never open a second board if the first cannot be saved.
  T withBoardPreserved<T>(T Function() operation) {
    final previous = _owner;
    if (previous == null || identical(previous, this)) return operation();
    final game = previous._ownedGame;
    final snapshot = previous.saveGame();
    if (game == null || snapshot == null || snapshot.isEmpty) {
      throw StateError('The active puzzle cannot be preserved');
    }
    try {
      return operation();
    } finally {
      if (!previous.restoreGame(game, snapshot)) {
        throw StateError('The previous native puzzle could not be restored');
      }
    }
  }
  int? _ownedGame;
  late final int Function() _solve;
  late final Pointer<Utf8> Function()? _solveExplain;
  late final Pointer<Utf8> Function() _statusText;

  /// Имя файла библиотеки для этой машины.
  static String get libraryName => Platform.isMacOS
      ? 'libtatham.dylib'
      : Platform.isWindows
          ? 'tatham.dll'
          : 'libtatham.so';

  /// Открыть библиотеку по пути. Путь снаружи нарочно: в пробах она лежит в
  /// `build/tatham`, на настольных сборках — рядом с приложением.
  static TathamEngine open(String path) => TathamEngine._(DynamicLibrary.open(path));

  /// Widget tests run under flutter_tester, not the packaged app. They can
  /// use the real host library without changing the app bundle lookup.
  @visibleForTesting
  static String? debugLibraryPath;

  /// ОТКРЫТЬ ТАК, КАК ТРЕБУЕТ ПЛОЩАДКА. Телефоны упаковывают C по-разному, и это
  /// не деталь сборки, а разное место, откуда берутся символы.
  ///
  /// 🔴 iOS — символы В САМОМ ПРИЛОЖЕНИИ, файла нет. Открыть чужой `.dylib` из
  /// файловой системы там нельзя: годится только подписанный `.framework`, и
  /// App Store отклоняет сборки, которые грузят код со стороны. Поэтому C
  /// линкуется статически (`tool/build_tatham_ios.sh`, 1,09 МБ кода и данных на
  /// arm64), и `DynamicLibrary.process()` находит `psy_*` прямо в процессе.
  ///
  /// 🔴 Android — обычный `.so` в APK, по одному на архитектуру, открывается по
  /// ИМЕНИ, а не по пути: система сама ищет его в `lib/<abi>/`.
  ///
  /// ⚠️ Путь нужен только настольным сборкам и пробам — там библиотека лежит
  /// файлом рядом. Передавать его с телефона бессмысленно, и молчать об этом
  /// нельзя: `DynamicLibrary.open('/несуществующий/путь')` на Android падает
  /// невнятной ошибкой загрузчика, а не «файла нет».
  static TathamEngine openPlatform({String? path}) {
    if (Platform.isIOS) return TathamEngine._(DynamicLibrary.process());
    if (Platform.isAndroid) return TathamEngine._(DynamicLibrary.open('libtatham.so'));
    String? testPath;
    assert(() {
      testPath = debugLibraryPath;
      return true;
    }());
    final resolved = path ?? testPath;
    // 🔴 macOS — `.dylib` в самом приложении: Contents/Frameworks/ рядом с Contents/MacOS/<бинарник>.
    // Кладёт её туда tool/build_macos_app.sh. Без этой строки экран головоломок на маке падал
    // «нужен путь» — путь передают только пробы (01.10.2026).
    if (Platform.isMacOS && resolved == null) {
      final macos = File(Platform.resolvedExecutable).parent;
      return open('${macos.parent.path}/Frameworks/$libraryName');
    }
    if (resolved == null) {
      throw ArgumentError('на настольной сборке нужен путь к $libraryName');
    }
    return open(resolved);
  }

  /// Сколько игр в сборке. Веб-сборка возит те же 42.
  int get games => _count();

  /// Имя игры по номеру — как её называет автор.
  String nameOf(int i) => _name(i).toDartString();

  /// Номер игры по имени автора, −1 если такой нет.
  int indexOf(String name) {
    for (var i = 0; i < games; i++) {
      if (nameOf(i) == name) return i;
    }
    return -1;
  }

  /// Начать партию: игра, параметры («9x9» и т.п.) и зерно. 0 — не открылась.
  bool start(int game, String params, int seed) {
    final p = params.toNativeUtf8();
    try {
      final opened = _open(game, p, seed) != 0;
      if (opened) {
        _owner = this;
        _ownedGame = game;
      }
      return opened;
    } finally {
      calloc.free(p);
    }
  }

  /// Complete native position, including Undo and Redo, for local saves only.
  /// A covered route cannot accidentally save another screen's singleton.
  String? saveGame() {
    if (!identical(_owner, this)) return null;
    final snapshot = _saveGame?.call();
    if (snapshot == null || snapshot == nullptr) return null;
    try {
      return snapshot.toDartString();
    } finally {
      _free(snapshot);
    }
  }

  /// Failed restores leave the currently running native board untouched.
  bool restoreGame(int game, String snapshot) {
    final restore = _restoreGame;
    if (restore == null || snapshot.isEmpty || snapshot.length > 1024 * 1024) return false;
    final length = utf8.encode(snapshot).length;
    if (length > 1024 * 1024) return false;
    final data = snapshot.toNativeUtf8();
    try {
      final restored = restore(game, data, length) != 0;
      if (restored) {
        _owner = this;
        _ownedGame = game;
      }
      return restored;
    } finally {
      calloc.free(data);
    }
  }

  /// Roll back an internal solve-for-preview without replacing the player's
  /// existing redo branch with the solver's move.
  bool restoreAfterPreview(int position, String? snapshot) {
    final game = _ownedGame;
    if (snapshot != null && game != null && identical(_owner, this) &&
        restoreGame(game, snapshot)) {
      return statePos == position;
    }
    // Older native libraries don't have the lossless snapshot API.
    for (var i = 0; statePos != position && i < 64; i++) {
      if (!undo()) break;
    }
    return statePos == position;
  }

  /// Размер поля В ЕГО координатах — по нему считается масштаб на экране.
  ({int w, int h}) get size => (w: _width(), h: _height());

  /// Палитра автора: тройки RGB.
  List<List<int>> get colours {
    final p = _colours();
    if (p == nullptr) return const [];
    try {
      return [
        for (final t in p.toDartString().split(' '))
          if (t.isNotEmpty) t.split(',').map(int.parse).toList(),
      ];
    } finally {
      _free(p);
    }
  }

  /// Умеет ли движок РЕШАТЬ эту игру.
  ///
  /// ⚠️ Флаг берётся у самого автора (`game.can_solve`), а не из нашего списка:
  /// список устаревает молча, флаг — нет. У части коллекции решателя нет по
  /// устройству игры: у аркад единственного решения не существует, у Mines и Guess
  /// ответ прячется от игрока намеренно.
  bool canSolve(int game) => _canSolve(game) != 0;

  /// СОБСТВЕННЫЕ СТУПЕНИ ДВИЖКА — меню пресетов автора для игры [game].
  ///
  /// 🔴 Зачем они здесь. У 28 режимов из 42 своей лестницы в `modes.json` нет, и это
  /// не пробел: трудность там уже размечена самим автором. Брать его разметку дешевле
  /// и честнее, чем назначать свою по названию.
  ///
  /// ⚠️ У части игр меню устроено иначе и список ПУСТ (замер веб-моста: `psy_presets`
  /// у Mines и Loopy возвращает 0). Пустой список — не ошибка, а «ступеней нет»:
  /// зовущий обязан уметь партию без параметров.
  List<PuzzlePreset> presetsOf(int game) {
    final n = _presets(game);
    final out = <PuzzlePreset>[];
    for (var k = 0; k < n; k++) {
      out.add(PuzzlePreset(_take(_presetName(game, k)), _take(_presetParams(game, k))));
    }
    return out;
  }

  String _take(Pointer<Utf8> p) {
    if (p == nullptr) return '';
    try {
      return p.toDartString();
    } finally {
      _free(p);
    }
  }

  /// Кадр: список примитивов строками, как их отдаёт мост.
  List<String> draw() {
    final p = _draw();
    if (p == nullptr) return const [];
    try {
      return p.toDartString().split('\n').where((s) => s.isNotEmpty).toList();
    } finally {
      _free(p);
    }
  }

  /// Жест целиком: 0 нажал левой · 1 ведёт · 2 отпустил · 3–5 то же правой.
  int pointer(int x, int y, int kind) => _pointer(x, y, kind);

  /// Одно касание = нажал и отпустил. Пятерым играм коллекции одного нажатия мало,
  /// поэтому полный жест здесь по умолчанию.
  int tap(int x, int y, {bool right = false}) {
    final base = right ? 3 : 0;
    _pointer(x, y, base);
    return _pointer(x, y, base + 2);
  }

  int key(int code) => _key(code);

  /// Стрелка курсора: 0 вверх · 1 вниз · 2 влево · 3 вправо. Коды CURSOR_* берёт сам мост
  /// (`psy_cursor` в psy_play.c), а не Dart: переставит автор enum — поедет одно место.
  /// 🔴 У «Куба» и «Инерции» автор читает ТОЛЬКО стрелки — без этой привязки они на
  /// Flutter не играли вовсе (замер 01.10.2026).
  int cursor(int side) => _cursor(side);

  /// Выбор под курсором — CURSOR_SELECT / CURSOR_SELECT2 (525 / 526, как в веб-мосте play.ts).
  int select({bool second = false}) => _key(second ? 526 : 525);

  /// Диагональ для «Инерции»: автор читает её цифровым блоком (MOD_NUM_KEYPAD 0x4000 | цифра).
  /// [digit] — '7' вверх-влево, '9' вверх-вправо, '1' вниз-влево, '3' вниз-вправо.
  int diagonal(String digit) => _key(0x4000 | digit.codeUnitAt(0));

  /// 0 — партия идёт, 1 — победа, −1 — проигрыш.
  int get status => _status();

  /// Позиция в истории ходов. Ход там, где она выросла: `PKR_SOME_EFFECT` приходит и
  /// на выделение клетки, и на шаг курсора — по нему ход считать нельзя.
  int get statePos => _statepos();

  bool undo() => _undo() != 0;

  /// Показать решение. Возвращает false там, где движок решать отказывается.
  bool solve() => _solve() != 0;

  /// Решить и вернуть рассуждения решателя автора строками (`psy_solve_explain`).
  /// null — решать отказался; пустой список — решил молча (движок без печати, веб-сборка
  /// или библиотека старше 01.10.2026). Строки на английском автора: в имя приёма их
  /// переводит словарь приёмов, человеку они не показываются.
  List<String>? solveExplain() {
    final explain = _solveExplain;
    if (explain == null) return solve() ? const [] : null;
    final p = explain();
    if (p == nullptr) return null;
    try {
      return p.toDartString().split('\n').where((s) => s.trim().isNotEmpty).toList();
    } finally {
      _free(p);
    }
  }

  String get statusText => _statusText().toDartString();
}
