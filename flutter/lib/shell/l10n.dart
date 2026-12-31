import 'dart:convert';

import 'package:flutter/services.dart';

/// ЯЗЫК НАТИВНЫХ ЭКРАНОВ — ИЗ ОБЩЕГО СЛОВАРЯ, А НЕ ИЗ ЗАШИТЫХ СТРОК.
///
/// 🔴 ЧТО ЭТО ЧИНИТ. Веб-сторона говорит на двенадцати языках и держит это двумя
/// гейтами: `i18n-coverage` довёл десять локалей до нуля пропусков, а
/// `ci-i18n-hardcode-guard` в августе погасил долг из 14 экранов и 106 мест и с
/// тех пор требует ноль зашитых строк. Перенос на Flutter начал ровно с того, с
/// чего веб когда-то начинал: замер 23.09.2026 по `flutter/lib` нашёл 789 видимых
/// русских строк, зашитых прямо в экраны, на пяти ветках. Немец, открыв
/// перенесённую игру, увидит русский — и не поймёт, почему.
///
/// 🔴 СЛОВАРЬ ОДИН НА ДВА СТЕКА. Здесь не заводится второй источник правды:
/// `flutter/tools/embed-l10n.mjs` вырезает из веб-словаря ровно те ключи, которые
/// зовут отсюда, и раскладывает их в `assets/l10n/<язык>.json`. Ключа нет в
/// веб-словаре — скрипт краснеет и требует завести строку ТАМ, а не тут.
/// Поэтому перевод, сделанный для веба, приходит в нативный экран сам.
class L {
  L._();

  static const locales = ['ru', 'en', 'es', 'de', 'zh', 'hi', 'pt', 'fr', 'it', 'ja', 'ko', 'ar'];

  /// ЯЗЫКИ В БЕТЕ: переведён только интерфейс, остальное показывается по-английски.
  ///
  /// 🔴 БЕТА-ЯЗЫК — ЭТО ЯЗЫК ПОДПИСЕЙ, А НЕ ДАННЫХ. Слова, числа, рассказы и голос игры берут по
  /// [locale]; для беты там английский, и ни одна игра не ищет словарь, которого нет. Чем человек
  /// выбрал язык на самом деле, говорит [ui]: по нему меню языка, даты и загрузка подписей.
  /// Язык готов целиком — код переезжает отсюда в [locales], пометка «(Beta)» уходит сама.
  static const beta = {
    'tr': 'Türkçe',
    'zh-Hant': '繁體中文',
    'vi': 'Tiếng Việt',
    'id': 'Bahasa Indonesia',
    'pl': 'Polski',
    'th': 'ไทย',
  };

  /// Беты, у которых есть свои наборы букв и слов. У остальных слова английские, как и все данные.
  static const betaWords = {'tr'};

  static Map<String, String> _dict = const {};
  static Map<String, dynamic> _modules = const {};
  // До загрузки словаря — английский: основной язык приложения (правило Дениса 01.10.2026).
  // Было 'ru' — всё, что читало язык до `L.load`, получало русский на любом телефоне.
  static String _locale = 'en';

  static String _ui = 'en';

  /// Язык данных: слова, рассказы, голос. У беты — английский.
  static String get locale => _locale;

  /// Язык подписей: то, что человек выбрал в меню.
  static String get ui => _ui;

  /// Язык, который приложение реально поддерживает. Незнакомый — английский:
  /// так же поступает веб-сторона, и расхождения между половинами не возникает.
  static String resolve(String? code) {
    final short = _short(code);
    return locales.contains(short) ? short : 'en';
  }

  /// То же для подписей: язык в бете остаётся собой, а не превращается в английский.
  static String resolveUi(String? code) {
    final short = _short(code);
    return beta.containsKey(short) ? short : resolve(code);
  }

  /// Китайский — единственный, где первой части кода мало: традиционное письмо телефон называет и
  /// письмом (`zh-Hant-TW`), и только местом (`zh-TW`). Письмо главнее места: `zh-Hans-HK` — упрощённый.
  static String _short(String? code) {
    final parts = (code ?? 'en').toLowerCase().split(RegExp('[-_]'));
    if (parts.first == 'zh' && !parts.contains('hans') && parts.any(const {'hant', 'tw', 'hk', 'mo'}.contains)) {
      return 'zh-Hant';
    }
    return parts.first;
  }

  static Future<Map<String, dynamic>> _json(AssetBundle b, String path) async {
    final data = await b.load(path);
    return jsonDecode(utf8.decode(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes)))
        as Map<String, dynamic>;
  }

  static Future<Map<String, String>> _read(AssetBundle b, String code) async =>
      (await _json(b, 'assets/l10n/$code.json')).cast<String, String>();

  /// Собственный словарь игры [module] с наложенной бетой: `assets/l10n/beta/<язык>.json`.
  ///
  /// Часть игр держит подписи не в общем словаре, а в своём файле на двенадцать языков. Перевод
  /// беты лежит отдельно: файлы игр пишут выгрузчики, и строку оттуда стёрла бы следующая выгрузка.
  /// Чего в бете нет, остаётся как пришло — по-английски.
  static Map<String, String> module(String module, Map<String, String> base) =>
      {...base, for (final e in ((_modules[module] as Map?) ?? const {}).entries) '${e.key}': '${e.value}'};

  /// Загрузить словарь языка. Зовётся один раз при старте оболочки и ещё раз,
  /// когда веб-половина сменила язык (мост привозит ключ `language`).
  static Future<void> load(String? code, {AssetBundle? bundle}) async {
    final loc = resolve(code);
    final ui = resolveUi(code);
    final b = bundle ?? rootBundle;
    try {
      // 🔴 БАЙТЫ ДЕКОДИРУЕМ САМИ, А НЕ `loadString`. У `AssetBundle.loadString` порог:
      // строку от 50 КБ он отдаёт в `compute()` — в отдельный изолят
      // (`asset_bundle.dart`, `lengthInBytes < 50 * 1024`). В пробах `testWidgets`
      // время поддельное, изолят не дожидается, и загрузка словаря висит до
      // таймаута в 10 минут — молча, с виду как зависание экрана.
      // 📍 Замер 30.09.2026: `ru.json` вырос с 50 619 до 52 431 байта (девять ключей
      // разбора анаграмм) — и `goods_set_picker_test` повис и на CI, и локально,
      // хотя его код не менялся; на main с 50 619 байтами он зелёный. `hi.json` уже
      // 61 019 — за порогом. Мина росла с каждым ключом, взорвалась на том, кто
      // пересёк 51 200 первым.
      // Цена в приложении — синхронный разбор до ~64 КБ один раз при старте и при
      // смене языка: по оценке самого Flutter 50 КБ — 2–3 мс на Moto G4.
      final base = await _read(b, loc);
      // Бета ложится поверх английского: чего в ней нет, видно по-английски, а не ключом.
      _dict = ui == loc ? base : {...base, ...await _read(b, ui)};
      _modules = ui == loc ? const {} : await _json(b, 'assets/l10n/beta/$ui.json');
      _locale = loc;
      _ui = ui;
    } catch (_) {
      // ⚠️ Молчать нельзя, но и падать из-за словаря — тоже: игра важнее подписи.
      // Пустой словарь означает «показываем ключи», и это видно сразу, в отличие
      // от тихого отката на русский, который выглядит как нормальная работа.
      _dict = const {};
      _modules = const {};
      _locale = loc;
      _ui = ui;
    }
  }

  /// Строка по ключу. Нет ключа — возвращается сам ключ: на экране видно
  /// `digitSpanTitle` вместо подписи, и пропуск чинится в тот же день.
  static String t(String key) => _dict[key] ?? key;

  /// Есть ли такой ключ в словаре.
  ///
  /// ⚠️ Нужен там, где ключ ВЫВОДИТСЯ правилом, а не написан в коде: `t` при
  /// промахе возвращает САМ ключ, и проверить существование им нельзя — на экране
  /// оказалось бы `goNoGoDesc` вместо правила.
  static bool has(String key) => _dict.containsKey(key);

  /// Подстановка: `L.f('levelOf', {'n': '7'})` для строк с `{n}`.
  static String f(String key, Map<String, String> args) {
    var s = t(key);
    args.forEach((k, v) => s = s.replaceAll('{$k}', v));
    return s;
  }

  /// Только для проб: задать словарь без обращения к ассетам.
  static void useForTest(String locale, Map<String, String> dict) {
    _locale = resolve(locale);
    _ui = resolveUi(locale);
    _dict = dict;
    _modules = const {};
  }
}
