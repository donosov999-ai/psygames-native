import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/games/faces_names/screen.dart';
import 'package:psygames_flutter/games/fillwords/core/strings.dart';
import 'package:psygames_flutter/games/languages/lang_names.dart';
import 'package:psygames_flutter/games/memory_palace/screen.dart';
import 'package:psygames_flutter/games/navigator/strings.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/module_strings.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ЯЗЫК В БЕТЕ (решение Дениса 26.12.2026): переведён интерфейс, остальное — по-английски.
///
/// Готовые языки сторожит `l10n_keys_are_bundled_test` — там пропусков ноль. Здесь пропуск разрешён,
/// но только названный: правила уровней, уроки и длинные тексты.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Map<String, String> dict(String code) =>
      (jsonDecode(File('assets/l10n/$code.json').readAsStringSync()) as Map).cast<String, String>();
  final en = dict('en');
  int words(String s) => s.trim().split(RegExp(r'\s+')).length;
  final allowed = RegExp(r'^(lr_|teach(?!Button$|Pause$|Play$|NewBoard$|StepOf$|Title$|DemoAnswer$)[A-Z])');
  // Согласия, здоровье и удаление данных обязаны быть переведены при любой длине.
  final must = RegExp(r'^(cloudPilot|coach|brWimWarn|sudokuSupport|friends|onb|upd|eyeDisclaimer|eyeStereoComfort|exitConfirm|msg_)|Error$');
  final braces = RegExp(r'\{[^}]*\}');

  for (final code in L.beta.keys) {
    group(code, () {
      final beta = dict(code);

      test('интерфейс переведён целиком: пропущены только правила, уроки и длинное', () {
        final missing = [
          for (final e in en.entries)
            if (!beta.containsKey(e.key) && !allowed.hasMatch(e.key) && (words(e.value) <= 12 || must.hasMatch(e.key))) e.key,
        ];
        expect(missing, isEmpty);
      });

      test('лишних ключей и пустых строк нет, вставки {…} на месте', () {
        expect(beta.keys.where((k) => !en.containsKey(k)), isEmpty);
        expect(beta.entries.where((e) => e.value.trim().isEmpty), isEmpty);
        Set<String> of(String s) => {for (final m in braces.allMatches(s)) m[0]!};
        final broken = [
          for (final e in beta.entries)
            if (of(e.value).difference(of(en[e.key]!)).isNotEmpty || of(en[e.key]!).difference(of(e.value)).isNotEmpty) e.key,
        ];
        expect(broken, isEmpty);
      });

      test('непереведённое видно по-английски, а данные игр берутся английские', () async {
        addTearDown(() => L.load('en'));
        await L.load(code);
        expect(L.ui, code);
        expect(L.locale, 'en');
        expect(L.t('settings'), beta['settings']);
        // У языка, чей словарь уже полон, пропусков нет — проверять нечего.
        for (final gap in en.keys.where((k) => !beta.containsKey(k)).take(1)) {
          expect(L.t(gap), en[gap]);
        }
      });

      test('собственные словари игр: короткое переведено, предупреждения о здоровье — все', () {
        Map json(String path) => jsonDecode(File(path).readAsStringSync()) as Map;
        final own = json('assets/l10n/beta/$code.json');
        final rhythm = json('assets/vocab/rhythm-pitch-i18n.json')['locales']['en'] as Map;
        final warnings = json('../packages/practice_kit/assets/practices.json')['warnings'] as Map;
        final sources = <String, Map>{
          for (final m in [
            'digit_span', 'dots-connect', 'fillwords', 'mental-rotation-trail', 'mental-rotation', 'n_back',
            'navigator', 'schulte-series', 'schulte_progression', 'stop-signal',
          ])
            m: json('assets/l10n/$m.json')['en'] as Map,
          'chess-blind-series': json('assets/chess_blind/strings.json')['en'] as Map,
          'proofreading-series': json('assets/proofreading/series.json')['strings']['en'] as Map,
          'rhythm-pitch': {for (final part in ['strings', 'modes', 'levels', 'directions']) ...rhythm[part] as Map},
          'pause-warnings': {for (final e in warnings.entries) e.key: (e.value as Map)['en']},
        };
        for (final m in ['faces-names', 'memory-palace']) {
          sources[m] = {
            for (final e in (json('assets/$m.json')['strings']['en'] as Map).entries)
              if (e.value is String && !{'portrait', 'glassesSuffix'}.contains(e.key)) e.key: e.value,
          };
        }
        sources['pet-lines'] = {for (final l in (json('assets/pet.json')['simpleLines']['en'] as List)) '$l': '$l'};
        final titles = <String, String>{};
        void collect(Object? node, bool title) {
          if (node is Map && node['en'] is String) {
            if (title) titles[node['en'] as String] = node['en'] as String;
          } else if (node is Map) {
            node.forEach((k, v) => collect(v, title || k == 'title'));
          } else if (node is List) {
            for (final v in node) {
              collect(v, title);
            }
          }
        }

        final practices = json('../packages/practice_kit/assets/practices.json');
        collect(practices['catalog'], false);
        collect(practices['resources'], true);
        sources['practices'] = titles;
        final pause = json('assets/pause/copy.json')['en'] as Map;
        expect(own.keys.toSet(), {...sources.keys, 'pause'}, reason: 'имя словаря без источника никто не прочтёт');

        final bad = <String>[];
        Set<String> of(Object? s) => {for (final m in braces.allMatches('$s')) m[0]!};
        void compare(String module, Map source, {required bool whole}) {
          final mine = own[module] as Map;
          for (final e in mine.entries) {
            final from = source[e.key];
            if (from == null || '${e.value}'.trim().isEmpty) bad.add('$module.${e.key}: лишний или пустой');
            if (from != null && (of(e.value).length != of(from).length || !of(e.value).containsAll(of(from)))) {
              bad.add('$module.${e.key}: вставки');
            }
          }
          if (!whole) return;
          for (final e in source.entries) {
            if (!mine.containsKey(e.key) && (module == 'pause-warnings' || words('${e.value}') <= 12)) {
              bad.add('$module.${e.key}: нет перевода');
            }
          }
        }

        sources.forEach((m, s) => compare(m, s, whole: true));
        compare('pause', pause, whole: false); // остальное там — от будильника, экран его не зовёт
        expect(bad, isEmpty);
      });

      test('игра со своим словарём говорит на языке беты и возвращается к английскому', () async {
        addTearDown(() => L.load('en'));
        await L.load(code);
        final own = jsonDecode(File('assets/l10n/beta/$code.json').readAsStringSync()) as Map;
        expect((await NavigatorStrings.load()).t('start'), own['navigator']['start']);
        expect((await ModuleStrings.load('dots-connect')).t('undo'), own['dots-connect']['undo']);
        expect((await loadFillwordsStrings(L.locale)).task, own['fillwords']['task']);
        await L.load('en');
        expect((await NavigatorStrings.load()).t('start'), 'Start round');
        expect((await ModuleStrings.load('dots-connect')).t('undo'), 'Undo');
      });

      testWidgets('«Лица и имена» и «Дворец памяти» показывают кнопку «Начать» на языке беты', (t) async {
        addTearDown(() => L.load('en'));
        // Файл, прочитанный предыдущей пробой, живёт в её времени и здесь бы не дождался.
        rootBundle.clear();
        await L.load(code);
        SharedPreferences.setMockInitialValues({'language': code});
        final state = await SharedState.open();
        final own = jsonDecode(File('assets/l10n/beta/$code.json').readAsStringSync()) as Map;
        for (final (name, screen) in [
          ('faces-names', FacesNamesScreen(state: state)),
          ('memory-palace', MemoryPalaceScreen(state: state)),
        ]) {
          await t.pumpWidget(MaterialApp(home: screen));
          await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
          await t.pump();
          expect(find.text(own[name]['start'] as String), findsWidgets, reason: name);
          await t.pumpWidget(const SizedBox());
        }
      });

      test('в меню языка стоит пометка (Beta)', () async {
        final names = await LangNames.load();
        expect(names.menu.sublist(names.menu.length - L.beta.length), L.beta.keys);
        expect(names.name(code), '${L.beta[code]} (Beta)');
        expect(names.menu.where((c) => names.name(c).contains('Beta')), L.beta.keys);
      });

      test('телефон на этом языке включает его сам; играм и веб-страницам уходит английский', () async {
        final was = SharedState.systemLanguage;
        addTearDown(() => SharedState.systemLanguage = was);
        SharedState.systemLanguage = () => code;
        SharedPreferences.setMockInitialValues({});
        final fresh = await SharedState.open();
        expect(fresh.uiLanguage, code);
        expect(fresh.language, 'en');

        SharedState.systemLanguage = () => 'ru';
        await fresh.set('language', code);
        expect(fresh.uiLanguage, code);
        expect(fresh.language, 'en');
        expect(fresh.bootstrapJs(), contains('"language":"en"'));
        expect(fresh.bootstrapJs(), contains('window.__psyCaptionLang = "$code";'));
        expect(fresh.get('language'), code, reason: 'сам выбор человека не переписан');
        await fresh.applyFromWeb('{"op":"set","key":"language","value":"en"}');
        expect(fresh.uiLanguage, code, reason: 'страница повторила свой английский — выбор остался');
        await fresh.applyFromWeb('{"op":"set","key":"language","value":"de"}');
        expect(fresh.uiLanguage, 'de', reason: 'другой язык со страницы — настоящий выбор');
      });
    });
  }

  test('китайский: письмо важнее места, место важнее ничего', () {
    for (final tag in ['zh-Hant', 'zh-Hant-TW', 'zh-TW', 'zh_HK', 'zh-MO', 'zh-Hant-CN']) {
      expect(L.resolveUi(tag), 'zh-Hant', reason: tag);
    }
    for (final tag in ['zh', 'zh-CN', 'zh-Hans-CN', 'zh-Hans-HK', 'zh_SG']) {
      expect(L.resolveUi(tag), 'zh', reason: tag);
    }
  });

  test('слова: свои наборы только у турецкого, остальные беты играют английскими', () async {
    for (final code in [...L.locales, ...L.beta.keys]) {
      SharedPreferences.setMockInitialValues({'language': code});
      final state = await SharedState.open();
      expect(state.wordLanguage, L.beta.containsKey(code) && code != 'tr' ? 'en' : code);
    }
  });

  test('телефон на традиционном китайском без выбора языка: странице уходит английский, а не упрощённый', () async {
    final was = SharedState.systemLanguage;
    addTearDown(() => SharedState.systemLanguage = was);
    SharedState.systemLanguage = () => 'zh-Hant-TW';
    SharedPreferences.setMockInitialValues({});
    final state = await SharedState.open();
    expect(state.uiLanguage, 'zh-Hant');
    expect(state.bootstrapJs(), contains('"language":"en"'));
    expect(state.bootstrapJs(), contains('window.__psyCaptionLang = "zh-Hant";'));
    expect(state.get('language'), isNull);
  });

  test('бета-язык не числится готовым', () {
    expect(L.beta.keys.toSet().intersection(L.locales.toSet()), isEmpty);
  });
}
