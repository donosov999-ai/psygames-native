import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/catalog_kit.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/home_screen.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/screen_ui.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 🔴 ГЛАВНАЯ В «АВРОРЕ» — новая раскладка (лист 01 Codex), но те же данные и те же действия,
/// что у классической шапки: ни одна функция не потерялась. Classic проверяет `home_screen_test.dart`.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SharedState state;
  late Map<String, Object?> model;
  final opened = <String>[];
  final tabs = <String>[];
  var switcher = 0;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    state = await SharedState.open();
    L.useForTest('ru', (jsonDecode(File('assets/l10n/ru.json').readAsStringSync()) as Map).cast<String, String>());
    model = (jsonDecode(File('test/fixtures/home_model_ru.json').readAsStringSync()) as Map).cast<String, Object?>();
    ScreenUi.reset();
    ScreenUi.run = (s) async {};
    opened.clear();
    tabs.clear();
    switcher = 0;
  });

  Future<void> mount(WidgetTester t, {required UiTemplate template, Size size = const Size(780, 1688), double textScale = 1}) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final m = Map<String, Object?>.from(model)..['goalSheet'] = null;
    late CatalogKit kit;
    await t.runAsync(() async => kit = await CatalogKit.load());
    ScreenUi.model(HomeScreen.route).value = m;
    await t.pumpWidget(MaterialApp(
      theme: applyUiTemplate(classicShellTheme(Brightness.dark), template),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: HomeScreen(
          state: state,
          origin: 'http://127.0.0.1:1',
          kit: kit,
          onOpen: opened.add,
          onTab: tabs.add,
          onSwitcher: () => switcher++,
          ownModel: false,
        ),
      ),
    ));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
  }

  Finder key(String k) => find.byKey(ValueKey(k));

  testWidgets('«Аврора»: шапка, строка «Режим», карточка зарядки и счётчики — все прежние действия на месте', (t) async {
    await mount(t, template: UiTemplate.aurora);
    expect(key('aurora-home-top'), findsOneWidget);
    expect(key('home-header'), findsNothing, reason: 'классическая шапка под «Авророй» не рисуется');
    expect(find.text('PsyGames'), findsOneWidget);
    expect(key('aurora-home-stats'), findsOneWidget);
    expect(find.descendant(of: key('home-tokens'), matching: find.text('235')), findsOneWidget);
    final tokenSemantics = t.widget<Semantics>(
      find.ancestor(of: key('home-tokens'), matching: find.byWidgetPredicate(
        (w) => w is Semantics && (w.properties.label?.contains('Lv 3') ?? false),
      )).first,
    );
    expect(tokenSemantics.properties.label, contains('235'));
    expect(find.descendant(of: key('home-streak'), matching: find.text('4')), findsOneWidget);
    expect(find.descendant(of: key('home-achievements'), matching: find.text('5')), findsOneWidget);
    expect(key('home-profile-chip'), findsNothing);
    // «Продолжить» — значок самой игры, тот же переход.
    final resume = (model['blocks'] as List).cast<Map>().firstWhere((b) => b['kind'] == 'resume', orElse: () => const {});
    if (resume.isNotEmpty) {
      await t.scrollUntilVisible(key('home-resume'), 200, scrollable: find.descendant(of: key('home-list'), matching: find.byType(Scrollable)).first);
      expect(find.descendant(of: key('home-resume'), matching: find.byType(Image)), findsWidgets);
      await t.tap(key('home-resume'));
      final destination = Uri.parse(opened.removeLast());
      expect(destination.path, Uri.parse(resume['href'] as String).path);
      expect(destination.queryParameters['resume'], '1');
      await t.scrollUntilVisible(key('home-settings'), -200, scrollable: find.descendant(of: key('home-list'), matching: find.byType(Scrollable)).first);
    }

    expect(switcher, 0, reason: 'profile is available through settings, not a header chip');
    for (final k in ['home-tokens', 'home-streak', 'home-achievements', 'home-pet', 'home-settings', 'home-friends']) {
      await t.tap(key(k));
    }
    expect(opened, ['/shop', '/streak-calendar', '/achievements', '/pet', '/settings', '/friends']);
  });

  for (final (width, slots, scale) in [(390.0, 4, 1.0), (320.0, 3, 2.0)]) {
    testWidgets('«Аврора»: $slots настоящие иконки в одном ряду на $width pt', (t) async {
      const recent = [
        ('n_back', 'n-back', 'N-back'),
        ('digit_span', 'digit-span', 'Цифры'),
        ('word_pairs', 'word-pairs', 'Пары слов'),
        ('mnemonics', 'mnemonics', 'Мнемоника'),
      ];
      await state.set('psygames_sessions', jsonEncode([
        {
          'profile_id': state.activeProfile,
          'game_type': 'word_pairs',
          'timestamp': '2026-11-30T10:00:00Z',
        },
        for (var i = recent.length - 1; i >= 0; i--)
          {
            'profile_id': state.activeProfile,
            'game_type': recent[i].$1,
            'timestamp': '2026-12-01T10:0${4 - i}:00Z',
          },
      ]));
      await mount(t, template: UiTemplate.aurora, size: Size(width * 2, 6000), textScale: scale);
      final strip = key('home-recently-played');
      expect(find.descendant(of: strip, matching: find.byType(Image)), findsNWidgets(slots));
      expect(find.text('Недавно сыгранные'), findsOneWidget);
      final positions = <Offset>[];
      for (final (id, slug, label) in recent.take(slots)) {
        final tile = key('recent-/games/$slug');
        final img = find.descendant(of: tile, matching: find.byType(Image));
        final caption = find.descendant(of: tile, matching: find.text(label));
        expect((t.widget<Image>(img).image as AssetImage).assetName, 'assets/game_icons/$id.webp');
        expect(t.getSize(img), const Size.square(48));
        expect(t.getRect(caption).top, greaterThan(t.getRect(img).bottom));
        expect(t.widget<Text>(caption).maxLines, 1);
        expect(t.widget<Text>(caption).overflow, TextOverflow.ellipsis);
        positions.add(t.getTopLeft(img));
      }
      expect(positions.map((p) => p.dy).toSet(), hasLength(1));
      expect(positions.map((p) => p.dx), orderedEquals(positions.map((p) => p.dx).toList()..sort()));
      final nback = key('recent-/games/n-back');
      final handle = t.ensureSemantics();
      try {
        await t.pump();
        expect(t.getSemantics(nback), isSemantics(
          isButton: true,
          hasTapAction: true,
          label: 'N-back: оперативная память',
        ));
      } finally {
        handle.dispose();
      }
      await t.tap(nback);
      expect(opened, ['/games/n-back']);
      final top = key('home-most-played');
      expect(find.text('Топ-4 игр'), findsOneWidget);
      expect(find.descendant(of: top, matching: find.byType(Image)), findsNWidgets(4));
      final topPositions = [
        for (final slug in ['word-pairs', 'n-back', 'digit-span', 'mnemonics'])
          t.getTopLeft(key('most-played-/games/$slug')),
      ];
      expect(topPositions.map((p) => p.dy).toSet(), hasLength(1));
      expect(topPositions.map((p) => p.dx), orderedEquals(topPositions.map((p) => p.dx).toList()..sort()));
      final fav = (model['blocks'] as List).cast<Map>().firstWhere((b) => b['kind'] == 'favourites');
      expect(find.text(fav['title'] as String), findsNothing);
      expect(key('home-favourites'), findsNothing);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('«Аврора»: компактная главная (реф 30.10) — порядок блоков и маленькие плитки с прежними переходами', (t) async {
    // Высокий экран — ленивый список строит все блоки сразу, порядок меряется без прокрутки.
    await mount(t, template: UiTemplate.aurora, size: const Size(780, 6000));
    // Порядок как на рефе: «Продолжить» → счётчики → «Зачем сегодня» → «Сегодня» → «Рекомендуем» → «Практики».
    double y(String k) => t.getTopLeft(key(k)).dy;
    final kinds = [for (final b in (model['blocks'] as List).cast<Map>()) b['kind'] as String];
    final shown = [for (final k in ['resume', 'goal', 'today', 'reco', 'practices']) if (kinds.contains(k)) k];
    expect(shown, ['resume', 'goal', 'today', 'reco', 'practices'], reason: 'проба модели должна содержать все пять блоков');
    expect(y('home-resume') < y('aurora-home-stats') && y('aurora-home-stats') < y('home-goal'), isTrue,
        reason: 'счётчики — между «Продолжить» и «Зачем сегодня»');
    for (var i = 1; i < shown.length; i++) {
      expect(y('home-${shown[i - 1]}') < y('home-${shown[i]}'), isTrue, reason: '${shown[i - 1]} выше ${shown[i]}');
    }
    // «Сегодня» компактно: игры одной строкой, нажатие — статистика, «+N ⭐» — магазин, как раньше.
    expect(key('home-today-line'), findsOneWidget);
    await t.tap(key('home-today'));
    expect(opened.removeLast(), '/statistics');
    // Плитки: до 4 в ряд, низкие — не прежние большие карточки.
    final reco = t.getSize(key('home-card-schulte_table'));
    expect(reco.width, lessThan(120));
    expect(reco.height, lessThan(150));
    // Значок игры — цветной из каталога (как на рефе), у практики без игры — глиф модели.
    final icon = t.widget<Image>(find.descendant(of: key('home-card-icon-schulte_table'), matching: find.byType(Image)));
    expect((icon.image as AssetImage).assetName, 'assets/game_icons/schulte_table.webp');
    // Решение Дениса 01.01.2027: зарядка на Главной одна — большая карточка (и вкладка внизу).
    expect(key('home-card-warmup'), findsNothing, reason: 'плитка повторяла карточку');
    expect(find.text('Зарядка'), findsOneWidget);
    // Причина рекомендации видна под названием, не только чтецу экрана.
    expect(find.descendant(of: key('home-card-hanoi'), matching: find.text('Сегодня сыграно')), findsOneWidget);
    // ▶ — только у прямого запуска, у релаксации › к выбору.
    expect(find.descendant(of: key('home-card-schulte_table'), matching: find.byIcon(Icons.play_arrow_rounded)), findsOneWidget);
    expect(find.descendant(of: key('home-card-relaxation'), matching: find.byIcon(Icons.chevron_right)), findsOneWidget);
    expect(find.descendant(of: key('home-card-relaxation'), matching: find.byIcon(Icons.play_arrow_rounded)), findsNothing);
    for (final id in ['schulte_table', 'relaxation']) {
      await t.tap(key('home-card-$id'));
    }
    expect(opened, ['/games/schulte?calm=1', '/games/relaxation-hub']);
  });

  testWidgets('«Аврора»: цель «Как прошло?» — два ответа в одну строку, нажатие уходит в модель', (t) async {
    final js = <String>[];
    final blocks = [for (final b in (model['blocks'] as List).cast<Map>()) b['kind'] == 'goal' ? ({...b, 'state': 'review'}) : b];
    model = {...model, 'blocks': blocks};
    await mount(t, template: UiTemplate.aurora, size: const Size(780, 6000));
    ScreenUi.run = (s) async => js.add(s);
    expect(t.getTopLeft(key('goal-yes')).dy, t.getTopLeft(key('goal-no')).dy, reason: '«Да» и «Не сегодня» — в одной строке');
    await t.tap(key('goal-yes'));
    await t.pump();
    expect(js.join(), contains('goalOutcome'));
  });

  testWidgets('«Аврора»: планшет 768 pt — плитки остаются маленькими (колонок больше, а не шире)', (t) async {
    await mount(t, template: UiTemplate.aurora, size: const Size(1536, 6000));
    expect(t.getSize(key('home-card-schulte_table')).width, lessThan(130));
    expect(t.takeException(), isNull);
  });

  testWidgets('«Аврора»: плитки нажимаются и из чтеца экрана (действие нажатия в подписи)', (t) async {
    final handle = t.ensureSemantics();
    await mount(t, template: UiTemplate.aurora, size: const Size(780, 6000));
    for (final id in ['schulte_table', 'relaxation', 'challenge']) {
      expect(t.getSemantics(key('home-card-$id')), isSemantics(isButton: true, hasTapAction: true), reason: id);
    }
    handle.dispose();
  });

  testWidgets('«Аврора»: шапка и «Быстрый доступ» как на рефе — профиль в шапке, друзья и лига в ряду плиток', (t) async {
    await mount(t, template: UiTemplate.aurora, size: const Size(780, 6000));
    final top = key('aurora-home-top');
    final quick = key('aurora-home-stats');
    expect(find.descendant(of: top, matching: key('home-profile-chip')), findsNothing);
    expect(find.descendant(of: top, matching: key('home-pet')), findsOneWidget);
    expect(find.descendant(of: top, matching: key('home-settings')), findsOneWidget);
    for (final k in ['home-friends', 'home-league']) {
      expect(find.descendant(of: top, matching: key(k)), findsNothing, reason: '$k — не в шапке');
      expect(find.descendant(of: quick, matching: key(k)), findsOneWidget, reason: '$k — в «Быстром доступе»');
    }
    // Один ряд на телефоне: пять плиток на одной высоте.
    final ys = {for (final k in ['home-streak', 'home-tokens', 'home-achievements', 'home-friends', 'home-league']) t.getTopLeft(key(k)).dy};
    expect(ys.length, 1);
    await t.tap(key('home-league'));
    expect(opened.removeLast(), '/leagues');
    // Подпись «Достижения» не режется многоточием (FittedBox уменьшает).
    final label = find.descendant(of: key('home-achievements'), matching: find.text('Достижения'));
    expect(t.widget<Text>(label).overflow, isNot(TextOverflow.ellipsis));
    final handle = t.ensureSemantics();
    expect(t.getSemantics(key('home-friends')), isSemantics(isButton: true, hasTapAction: true, label: 'Друзья'));
    handle.dispose();
    // «Все игры ›» у «Рекомендуем» — вкладка «Игры».
    await t.tap(key('home-reco-all'));
    expect(tabs.removeLast(), '/games');
    // Заголовок ряда «Быстрый доступ» над плитками (реф 30.10) — словом из словаря, не макетом.
    final title = find.descendant(of: quick, matching: key('home-quick-title'));
    expect(t.widget<Text>(title).data, 'Быстрый доступ');
    expect(t.getRect(title).bottom, lessThan(t.getTopLeft(key('home-streak')).dy), reason: 'заголовок над плитками');
    // «Все игры ›» и у «Практик дня» — та же вкладка «Игры».
    await t.tap(key('home-practices-all'));
    expect(tabs.removeLast(), '/games');
  });

  testWidgets('Classic: новой шапки нет, классическая на месте', (t) async {
    await mount(t, template: UiTemplate.classic);
    expect(key('aurora-home-top'), findsNothing);
    expect(key('aurora-home-stats'), findsNothing);
    expect(key('home-header'), findsOneWidget);
  });

  testWidgets('Classic: большой карточки нет, плитка зарядки остаётся', (t) async {
    await mount(t, template: UiTemplate.classic, size: const Size(780, 6000));
    expect(key('home-card-warmup'), findsOneWidget);
  });

  testWidgets('«Аврора»: 320 pt и шрифт ×2 — ничего не вылезает за края', (t) async {
    await mount(t, template: UiTemplate.aurora, size: const Size(640, 1400), textScale: 2);
    expect(t.takeException(), isNull);
    final list = find.descendant(of: key('home-list'), matching: find.byType(Scrollable)).first;
    await t.scrollUntilVisible(key('aurora-home-stats'), 200, scrollable: list);
    // Компактные плитки при шрифте ×2: колонок меньше, подписи не вылезают.
    await t.scrollUntilVisible(key('home-practices'), 200, scrollable: list);
    await t.pump();
    expect(t.takeException(), isNull);
  });
}
