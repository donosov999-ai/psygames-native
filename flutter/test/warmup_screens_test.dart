import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_colors.dart';
import 'package:psygames_flutter/shell/hybrid_app.dart';
import 'package:psygames_flutter/shell/ui_kit/aurora_button.dart';
import 'package:psygames_flutter/shell/warmup_screens.dart';

/// 🔴 ВЫБОР ЗАРЯДКИ И ИТОГ — НАТИВНЫЕ (задача 748c3f5f).
///
/// Решение Дениса 01.10.2026: «всё, что не на Flutter, — переводить», «зачем вебом
/// скреплять переходы — это лишний глюк». Считает за экранами страница
/// (`frontend/src/services/warmupUi.ts`), рисует оболочка (`warmup_screens.dart`).
/// Здесь: оболочка перехватывает оба адреса, рисует присланную модель, нажатия
/// уходят в действия страницы, и серия «выбор → две нативные игры → итог» не
/// показывает страницу ни разу.
void main() {
  final calls = <String>[];

  setUp(() {
    calls.clear();
    WarmupUi.picker.value = null;
    WarmupUi.complete.value = null;
    WarmupUi.bridge.value = null;
    WarmupUi.run = (js) async => calls.add(js);
  });
  tearDown(() => WarmupUi.run = null);

  Map<String, Object?> card(String key, {bool on = false, bool off = false}) => {
        'key': key,
        'title': 'title-$key',
        'desc': 'desc-$key',
        'meta': 'unitGames: 5 · ~5 unitMin',
        'note': key == 'night' ? 'slotNightNote' : null,
        'icon': 'sunny-outline',
        'tint': ['#f7b733', '#fc4a1a'],
        'on': on,
        'off': off,
        'durs': on
            ? [
                {'value': 5, 'label': '5 мин', 'selected': true},
                {'value': 10, 'label': '10 мин', 'selected': false},
              ]
            : null,
        'ownLens': null,
        'steps': on ? ['1. Шульте · ~1 мин', '2. Объём цифр · ~1 мин'] : <String>[],
      };

  Map<String, Object?> picker({bool startDisabled = false}) => {
        'title': 'warmupPickerTitle',
        'hint': 'warmupPickerHint',
        'back': 'a11yBack',
        'slots': [card('morning', on: true), card('day'), card('evening'), card('night', off: true)],
        'seriesHead': null,
        'series': <Object>[],
        'ownHead': null,
        'own': <Object>[],
        'start': {'label': 'Начать', 'disabled': startDisabled, 'tint': '#f7b733'},
        'help': {
          'label': 'Справка',
          'title': 'warmupPickerTitle',
          'gotIt': 'Понятно',
          'hint': 'hint',
          'rows': [
            {'icon': 'moon-outline', 'tint': '#7b4397', 'name': 'Вечер', 'desc': 'Спокойные игры'},
          ],
        },
      };

  Future<void> pump(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: screen));
    await tester.pump();
  }

  bool called(String screen, String action, [String args = '']) =>
      calls.any((c) => c.contains('window.__psyWarmupUi.$screen.$action($args)'));

  group('перехват адресов', () {
    test('🔴 оба адреса — экраны оболочки, и в карте игр их нет (переписи игр их не считают)', () {
      expect(HybridApp.routeOf('http://127.0.0.1:8123/warmup-picker'), '/warmup-picker');
      expect(HybridApp.routeOf('http://127.0.0.1:8123/warmup-complete'), '/warmup-complete');
      expect(HybridApp.routeOf('http://127.0.0.1:8123/warmup-bridge'), '/warmup-bridge');
      expect(HybridApp.shell.keys, containsAll(['/warmup-picker', '/warmup-complete', '/warmup-bridge']));
      expect(HybridApp.native.keys, isNot(contains('/warmup-bridge')));
      expect(HybridApp.native.keys, isNot(contains('/warmup-picker')));
      expect(HybridApp.native.keys, isNot(contains('/warmup-complete')));
    });

    test('🔴 «выбор → две нативные игры → итог» — страница не показывается ни разу', () {
      final chain = <String>[
        'http://127.0.0.1:8123/warmup-picker',
        'http://127.0.0.1:8123/games/digit-span?wu=1',
        'http://127.0.0.1:8123/games/schulte?wu=1',
        'http://127.0.0.1:8123/warmup-complete',
      ];
      String? opened;
      for (final url in chain) {
        final next = HybridApp.routeOf(url);
        final a = routeAction(opened, next);
        expect(a, isNot(RouteAction.close), reason: 'на $url нативный экран сняли — человек увидел страницу');
        expect(a, isNot(RouteAction.keep), reason: 'на $url ничего не открылось — человек увидел страницу');
        opened = next;
      }
      // Итог → главная: страница и должна показаться.
      expect(routeAction(opened, HybridApp.routeOf('http://127.0.0.1:8123/')), RouteAction.close);
    });

    test('модель страницы принимается, чужое сообщение — нет', () {
      expect(WarmupUi.accept({'op': 'route', 'url': '/'}), isFalse);
      expect(WarmupUi.accept({'op': 'warmupUi', 'screen': 'picker', 'model': picker()}), isTrue);
      expect(WarmupUi.picker.value?['title'], 'warmupPickerTitle');
      expect(WarmupUi.accept({'op': 'warmupUi', 'screen': 'complete', 'model': {'empty': true}}), isTrue);
      expect(WarmupUi.complete.value?['empty'], true);
    });
  });

  group('выбор зарядки', () {
    testWidgets('редактор зарядки сохраняет порядок только выбранного слота', (t) async {
      WarmupUi.picker.value = {
        ...picker(),
        'editor': {
          'label': 'Настроить тропу зарядки', 'picked': 'morning',
          'ordered': 'Порядок игр', 'available': 'Добавить игру',
          'save': 'Применить', 'cancel': 'Отмена', 'defaults': 'По умолчанию',
          'earlier': 'Раньше', 'later': 'Позже', 'remove': 'Убрать',
          'easyStart': 'С первого уровня', 'empty': 'Нужна хотя бы одна игра',
          'slots': [
            {'key': 'morning', 'title': 'Утро', 'ids': ['a'], 'entries': [
              {'id': 'a', 'title': 'Шульте'}, {'id': 'b', 'title': 'Объём цифр'},
            ]},
            {'key': 'night', 'title': 'Ночь', 'ids': ['c'], 'custom': true, 'entries': [
              {'id': 'c', 'title': 'Трубы'},
            ]},
          ],
        },
      };
      await pump(t, const WarmupPickerScreen());
      await t.tap(find.byKey(const Key('workout-trail-editor')));
      await t.pumpAndSettle();
      expect(find.text('С первого уровня'), findsOneWidget);
      await t.tap(find.byKey(const Key('workout-add-b')));
      await t.pumpAndSettle();
      await t.tap(find.descendant(
        of: find.byKey(const Key('workout-order-b')),
        matching: find.byTooltip('Раньше'),
      ));
      await t.pumpAndSettle();
      expect(find.text('1. Объём цифр'), findsOneWidget);
      await t.tap(find.text('Применить'));
      await t.pumpAndSettle();
      expect(called('picker', 'saveTrail', '"morning",["b","a"]'), isTrue);
      expect(called('picker', 'launch'), isFalse);

      await t.tap(find.byKey(const Key('workout-trail-editor')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('workout-trail-slot')));
      await t.pumpAndSettle();
      await t.tap(find.text('Ночь').last);
      await t.pumpAndSettle();
      expect(find.text('С первого уровня'), findsNothing);
      await t.tap(find.text('По умолчанию'));
      await t.pumpAndSettle();
      expect(called('picker', 'saveTrail', '"night",null'), isTrue);
    });

    testWidgets('общая панель 320 dp: при x2 подписи целиком, состояние меняется без сдвига', (t) async {
      const helpKey = Key('warmup-picker-help-btn');
      const playKey = Key('warmup-picker-start');
      final model = picker();
      (model['start'] as Map)['label'] = 'Играть';
      (model['help'] as Map)['label'] = 'Как играть';
      model['slots'] = [card('morning'), card('day'), card('evening'), card('night')];
      WarmupUi.picker.value = model;
      t.view.physicalSize = const Size(320, 720);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(MaterialApp(
        theme: applyUiTemplate(classicShellTheme(Brightness.dark), UiTemplate.aurora),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(2)),
          child: child!,
        ),
        home: const WarmupPickerScreen(),
      ));
      final help = find.byKey(helpKey);
      final play = find.byKey(playKey);
      final before = t.getRect(play);
      expect(t.widget<FilledButton>(play).onPressed, isNull);
      expect(t.getRect(help).height, before.height);
      expect(t.getRect(help).width, lessThan(before.width));
      for (final label in ['Как играть', 'Играть']) {
        expect(t.renderObject<RenderParagraph>(find.text(label)).didExceedMaxLines, isFalse);
      }
      WarmupUi.picker.value = {
        ...model,
        'slots': [card('morning'), card('day'), card('evening'), card('night', on: true)],
      };
      await t.pumpAndSettle();
      expect(t.getRect(play), before);
      await t.tap(help);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('warmup-picker-help')), findsOneWidget);
      expect(called('picker', 'launch'), isFalse);
      await t.tap(find.text('Понятно'));
      await t.pumpAndSettle();
      expect(t.getRect(play), before);
      await t.tap(play);
      expect(called('picker', 'launch'), isTrue);
      expect(t.takeException(), isNull);
    });

    testWidgets('пока модели нет — ждём и просим страницу прислать её ещё раз', (tester) async {
      await pump(tester, const WarmupPickerScreen());
      expect(find.byKey(const Key('warmup-ui-waiting')), findsOneWidget);
      expect(called('picker', 'post'), isTrue);
    });

    testWidgets('🔴 карточки, длины и состав — из модели; нажатия уходят в действия страницы', (tester) async {
      WarmupUi.picker.value = picker();
      await pump(tester, const WarmupPickerScreen());
      expect(find.text('title-morning'), findsOneWidget);
      expect(find.text('title-night'), findsOneWidget);
      expect(find.text('slotNightNote'), findsOneWidget);
      expect(find.text('1. Шульте · ~1 мин'), findsOneWidget);
      await tester.tap(find.byKey(const Key('warmup-card-day')));
      expect(called('picker', 'pick', '"day"'), isTrue);
      await tester.tap(find.byKey(const Key('warmup-durs-morning-10')));
      expect(called('picker', 'dur', '"morning",10'), isTrue);
      await tester.tap(find.byKey(const Key('warmup-picker-start')));
      expect(called('picker', 'launch'), isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('🔴 «Настроить тропу зарядки» ниже состава, а не над выбором', (tester) async {
      // Решение Дениса 01.01.2027: сначала начать зарядку, настройка — потом.
      for (final aurora in [true, false]) {
        WarmupUi.picker.value = {
          ...picker(),
          'editor': {'label': 'Настроить тропу зарядки', 'busy': false},
        };
        tester.view.physicalSize = const Size(390, 2400);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(MaterialApp(
          key: ValueKey(aurora),
          theme: applyUiTemplate(
            classicShellTheme(Brightness.dark),
            aurora ? UiTemplate.aurora : UiTemplate.classic,
          ),
          home: const WarmupPickerScreen(),
        ));
        await tester.pump();
        final editor = tester.getTopLeft(find.byKey(const Key('workout-trail-editor'))).dy;
        final last = aurora
            ? find.byKey(const ValueKey('workout-step-grid'))
            : find.byKey(const Key('warmup-card-night'));
        expect(editor, greaterThan(tester.getBottomLeft(last).dy), reason: 'aurora=$aurora');
      }
    });

    testWidgets('погашенный слот не выбирается', (tester) async {
      WarmupUi.picker.value = picker();
      await pump(tester, const WarmupPickerScreen());
      calls.clear();
      await tester.tap(find.byKey(const Key('warmup-card-night')), warnIfMissed: false);
      expect(called('picker', 'pick', '"night"'), isFalse);
    });

    testWidgets('пустой набор — «Начать» серая и не зовёт запуск', (tester) async {
      WarmupUi.picker.value = picker(startDisabled: true);
      await pump(tester, const WarmupPickerScreen());
      await tester.tap(find.byKey(const Key('warmup-picker-start')), warnIfMissed: false);
      expect(called('picker', 'launch'), isFalse);
    });

    testWidgets('«назад» — как у страницы: страница уходит, экран снимет оболочка', (tester) async {
      WarmupUi.picker.value = picker();
      await pump(tester, const WarmupPickerScreen());
      await tester.tap(find.byIcon(Icons.arrow_back));
      expect(called('picker', 'back'), isTrue);
      calls.clear();
      final nav = tester.state<NavigatorState>(find.byType(Navigator));
      await nav.maybePop();
      await tester.pump();
      expect(called('picker', 'back'), isTrue, reason: 'системное «назад» тоже уводит страницу');
      expect(find.byKey(const Key('warmup-picker')), findsOneWidget, reason: 'экран не снимается сам — его снимет перехват');
    });

    testWidgets('справка открывается окном из модели', (tester) async {
      WarmupUi.picker.value = picker();
      await pump(tester, const WarmupPickerScreen());
      await tester.tap(find.byKey(const Key('warmup-picker-help-btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('warmup-picker-help')), findsOneWidget);
      expect(find.text('Спокойные игры'), findsOneWidget);
      await tester.tap(find.text('Понятно'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('warmup-picker-help')), findsNothing);
    });

    testWidgets('модель сменилась — экран перерисовался без переоткрытия', (tester) async {
      WarmupUi.picker.value = picker();
      await pump(tester, const WarmupPickerScreen());
      final m = picker();
      m['slots'] = [card('morning'), card('day', on: true), card('evening'), card('night', off: true)];
      WarmupUi.picker.value = m;
      await tester.pump();
      expect(find.text('1. Шульте · ~1 мин'), findsOneWidget, reason: 'состав теперь у выбранной «Дневной»');
      expect(find.byKey(const Key('warmup-durs-day-5')), findsOneWidget);
    });
  });

  group('итог зарядки', () {
    Map<String, Object?> complete({bool again = true}) => {
          'empty': false,
          'completed': true,
          'hero': {'emoji': '🎉', 'title': 'warmupDoneTitle', 'sub': 'пн · Утро · 1:35', 'personalBest': 'personalBest'},
          'resultsTitle': 'resultsTitle',
          'rows': [
            {'name': 'Объём цифр', 'color': '#22c55e', 'score': '+7', 'negative': false, 'time': '31.2с', 'errors': 1, 'goalMet': false},
            {'name': 'Шульте', 'color': '#0ea5e9', 'score': '+12', 'negative': false, 'time': '40.5с', 'errors': null, 'goalMet': true},
          ],
          'skipped': null,
          'breakdown': {
            'title': 'warmupBreakdownTitle',
            'lead': 'Внимание выросло на 12%',
            'rows': [
              {'skill': 'Внимание', 'delta': '+12%', 'up': true},
            ],
            'hints': ['Подтяните память'],
          },
          'total': {'label': 'totalScoreLabel', 'value': '19', 'compare': 'Лучший: 100', 'combo': null, 'walletCredit': 14},
          'streak': {'value': '3 дня подряд', 'label': 'dontBreakStreak'},
          'verdict': {'title': 'brainTodayTitle', 'msg': 'Сегодня лучше обычного', 'tone': 'up'},
          'reminder': {'kind': 'ask', 'title': 'Напомнить завтра?', 'body': 'body', 'enable': 'Включить', 'later': 'Не сейчас'},
          'again': again ? 'Ещё раз' : null,
          'home': 'На главную',
        };

    testWidgets('🔴 итог из модели: партии, счёт, серия, вердикт; разбор раскрывается касанием', (tester) async {
      WarmupUi.complete.value = complete();
      await pump(tester, const WarmupCompleteScreen());
      expect(called('complete', 'post'), isTrue);
      expect(find.text('warmupDoneTitle'), findsOneWidget);
      expect(find.text('Объём цифр'), findsOneWidget);
      expect(find.byIcon(Icons.close), findsOneWidget, reason: 'ошибки — значком, не знаком «✗»');
      expect(find.byIcon(Icons.radio_button_unchecked), findsOneWidget);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      expect(find.byKey(const Key('warmup-complete-wallet')), findsOneWidget);
      final total = find.byKey(const Key('warmup-complete-total'));
      expect(total, findsOneWidget);
      expect(tester.getTopLeft(total).dy,
          greaterThan(tester.getBottomLeft(find.byKey(const Key('warmup-complete-hero'))).dy));
      expect(tester.getBottomLeft(find.text('Лучший: 100')).dy,
          lessThan(tester.getTopLeft(find.text('resultsTitle')).dy));
      expect(find.text('Подтяните память'), findsNothing, reason: 'разбор свёрнут по умолчанию');
      final breakdown = find.byKey(const Key('warmup-complete-breakdown'));
      await tester.scrollUntilVisible(breakdown, 160);
      await tester.tap(breakdown);
      await tester.pump();
      expect(find.text('Подтяните память'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Сегодня лучше обычного'), 160);
      expect(find.text('3 дня подряд'), findsOneWidget);
      expect(find.byKey(const Key('warmup-complete-actions')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    for (final brightness in Brightness.values) {
      testWidgets('итог сохраняет кристальную шапку: ${brightness.name}', (tester) async {
        WarmupUi.complete.value = complete();
        await tester.pumpWidget(MaterialApp(
          theme: applyUiTemplate(classicShellTheme(brightness), UiTemplate.aurora),
          home: const WarmupCompleteScreen(),
        ));
        await tester.pump();
        final hero = tester.widget<Container>(
          find.byKey(const Key('warmup-complete-hero')),
        );
        final art = (hero.decoration! as BoxDecoration).image;
        expect(art, isNotNull);
        expect(art!.image.toString(), contains('-panel-selected.png'));
        expect(find.byKey(const Key('warmup-complete-wallet')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('узкий итог с большим шрифтом: обе подписи целиком и обе кнопки доступны', (tester) async {
      WarmupUi.complete.value = complete();
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: applyUiTemplate(classicShellTheme(Brightness.light), UiTemplate.aurora),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(2)),
          child: child!,
        ),
        home: const WarmupCompleteScreen(),
      ));
      final again = find.byKey(const Key('warmup-complete-again'));
      final home = find.byKey(const Key('warmup-complete-home'));
      expect(tester.getRect(again).bottom, lessThan(tester.getRect(home).top));
      for (final (button, label) in [(again, 'Ещё раз'), (home, 'На главную')]) {
        final text = find.descendant(of: button, matching: find.text(label));
        expect(tester.renderObject<RenderParagraph>(text).didExceedMaxLines, isFalse);
        expect(tester.getRect(button).contains(tester.getRect(text).bottomRight - const Offset(1, 1)), isTrue);
        expect(button.hitTestable(), findsOneWidget);
      }
      await tester.tap(again);
      await tester.tap(home);
      expect(called('complete', 'again'), isTrue);
      expect(called('complete', 'home'), isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('«Ещё раз», «На главную», напоминание — действия страницы', (tester) async {
      WarmupUi.complete.value = complete();
      await pump(tester, const WarmupCompleteScreen());
      await tester.tap(find.byKey(const Key('warmup-complete-again')));
      expect(called('complete', 'again'), isTrue);
      await tester.tap(find.byKey(const Key('warmup-complete-home')));
      expect(called('complete', 'home'), isTrue);
      // Список итога ленивый: напоминание ниже края экрана — докручиваем.
      await tester.scrollUntilVisible(find.text('Не сейчас'), 200,
          scrollable: find.byType(Scrollable).first);
      final remind = find.byKey(const Key('warmup-complete-remind'));
      await tester.ensureVisible(remind);
      await tester.pumpAndSettle();
      await tester.tap(remind);
      expect(called('complete', 'remindEnable'), isTrue);
    });

    testWidgets('нет повтора у серии с остыванием — нет и кнопки', (tester) async {
      WarmupUi.complete.value = complete(again: false);
      await pump(tester, const WarmupCompleteScreen());
      expect(find.byKey(const Key('warmup-complete-again')), findsNothing);
      expect(find.byKey(const Key('warmup-complete-home')), findsOneWidget);
    });

    testWidgets('системное «назад» с итога — на главную, не в сыгранную игру', (tester) async {
      WarmupUi.complete.value = complete();
      await pump(tester, const WarmupCompleteScreen());
      final nav = tester.state<NavigatorState>(find.byType(Navigator));
      await nav.maybePop();
      await tester.pump();
      expect(called('complete', 'home'), isTrue);
    });
  });

  group('веб-мост (перед веб-игрой и «время вышло»)', () {
    Map<String, Object?> bridge({Map<String, Object?>? ask, bool overtime = false}) => {
          'evening': false,
          'hud': 'complexWarmup · 2/5',
          'progress': 0.4,
          'done': {'label': 'bridgeJustPlayed · 2/5', 'skipped': false, 'title': 'Объём цифр', 'score': '+7', 'negative': false, 'time': '31.2с', 'errors': 2},
          'next': {'label': 'onbNext:', 'title': 'N-back', 'skill': 'Рабочая память', 'gradient': ['#6366f1', '#8b5cf6'], 'nameKey': 'nBack', 'route': '/games/n-back'},
          'overtime': overtime,
          'countdown': overtime ? 'Время вышло: 5 мин. Осталось 3' : 'Начинаем через 4',
          'primary': overtime ? 'Доиграть' : 'Старт сейчас',
          'skip': 'Пропустить: N-back',
          'stop': 'Остановить',
          'ask': ask,
        };

    testWidgets('🔴 мост из модели: что сыграно, что дальше, отсчёт; кнопки — действия страницы', (tester) async {
      WarmupUi.bridge.value = bridge();
      await pump(tester, const WarmupBridgeScreen());
      expect(called('bridge', 'post'), isTrue);
      expect(find.text('Объём цифр'), findsOneWidget);
      expect(find.text('N-back'), findsOneWidget);
      expect(find.text('Начинаем через 4'), findsOneWidget);
      expect(find.byIcon(Icons.close), findsOneWidget, reason: 'ошибки — значком, не знаком «✗»');
      await tester.tap(find.byKey(const Key('warmup-bridge-web-start')));
      expect(called('bridge', 'start'), isTrue);
      await tester.tap(find.byKey(const Key('warmup-bridge-web-skip')));
      expect(called('bridge', 'skip'), isTrue);
      await tester.tap(find.byKey(const Key('warmup-bridge-web-stop')));
      expect(called('bridge', 'stopAsk'), isTrue);
      expect(tester.takeException(), isNull);
    });

    testWidgets('отсчёт идёт — экран обновляется по новой модели', (tester) async {
      WarmupUi.bridge.value = bridge();
      await pump(tester, const WarmupBridgeScreen());
      final m = bridge();
      m['countdown'] = 'Начинаем через 3';
      WarmupUi.bridge.value = m;
      await tester.pump();
      expect(find.text('Начинаем через 3'), findsOneWidget);
    });

    testWidgets('🔴 «Остановить?» — продолжить первым; подтверждение — действие страницы', (tester) async {
      WarmupUi.bridge.value = bridge(ask: {'text': 'Сыграно 2 из 5. Остановить?', 'keep': 'Продолжить', 'stop': 'Остановить'});
      await pump(tester, const WarmupBridgeScreen());
      expect(find.text('Сыграно 2 из 5. Остановить?'), findsOneWidget);
      expect(find.byKey(const Key('warmup-bridge-web-start')), findsNothing);
      await tester.tap(find.byKey(const Key('warmup-bridge-web-keep')));
      expect(called('bridge', 'keep'), isTrue);
      await tester.tap(find.byKey(const Key('warmup-bridge-web-stop-yes')));
      expect(called('bridge', 'stopConfirm'), isTrue);
    });

    testWidgets('время вышло — главная кнопка «доиграть»', (tester) async {
      WarmupUi.bridge.value = bridge(overtime: true);
      await pump(tester, const WarmupBridgeScreen());
      expect(find.text('Время вышло: 5 мин. Осталось 3'), findsOneWidget);
      expect(find.text('Доиграть'), findsOneWidget);
    });

    testWidgets('системное «назад» не уводит молча — тот же вопрос, что «Остановить»', (tester) async {
      WarmupUi.bridge.value = bridge();
      await pump(tester, const WarmupBridgeScreen());
      final nav = tester.state<NavigatorState>(find.byType(Navigator));
      await nav.maybePop();
      await tester.pump();
      expect(called('bridge', 'stopAsk'), isTrue);
      expect(find.byKey(const Key('warmup-bridge-web')), findsOneWidget);
    });

    test('🔴 натив → веб-мост → веб-игра: мост нативный, страница — только у веб-игры', () {
      String? opened = HybridApp.routeOf('http://127.0.0.1:8123/games/digit-span?wu=1');
      final toBridge = HybridApp.routeOf('http://127.0.0.1:8123/warmup-bridge');
      expect(routeAction(opened, toBridge), RouteAction.closeThenOpen, reason: 'мост перед веб-игрой — экраном оболочки');
      opened = toBridge;
      expect(routeAction(opened, HybridApp.routeOf('http://127.0.0.1:8123/games/web-only-game')), RouteAction.close);
    });
  });

  group('«Аврора»: итог, мост и выбор — в теме, без жёсткого янтаря (ef2fcde7, 1748565f)', () {
    Future<void> aurora(WidgetTester tester, Widget screen, {bool dark = true}) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        theme: applyUiTemplate(classicShellTheme(dark ? Brightness.dark : Brightness.light), UiTemplate.aurora),
        home: screen,
      ));
      await tester.pump();
    }

    for (final dark in [true, false]) {
      testWidgets('итог: кнопки «Авроры», счёт — цветом награды темы (${dark ? 'тёмная' : 'светлая'})', (tester) async {
        WarmupUi.complete.value = {
          'completed': true,
          'hero': {'title': 'warmupDoneTitle', 'sub': '5/5'},
          'resultsTitle': 'Результаты',
          'rows': <Object>[],
          'total': {'label': 'Очки', 'value': '120'},
          'again': 'Ещё раз',
          'home': 'На главную',
        };
        await aurora(tester, const WarmupCompleteScreen(), dark: dark);
        expect(find.descendant(of: find.byType(AuroraButton), matching: find.text('Ещё раз')), findsOneWidget);
        expect(find.descendant(of: find.byType(AuroraButton), matching: find.text('На главную')), findsOneWidget);
        final total = tester.widget<Text>(find.byKey(const Key('warmup-complete-total')));
        expect(total.style?.color, GameColors.aurora(dark ? Brightness.dark : Brightness.light).reward);
        expect(total.style?.color, isNot(const Color(0xFFFBBF24)));
      });
    }

    testWidgets('мост: «Старт сейчас» — главная кнопка «Авроры»', (tester) async {
      WarmupUi.bridge.value = {
        'evening': false,
        'hud': 'complexWarmup · 2/5',
        'progress': 0.4,
        'countdown': 'Начинаем через 4',
        'primary': 'Старт сейчас',
        'skip': 'Пропустить',
        'stop': 'Остановить',
      };
      await aurora(tester, const WarmupBridgeScreen());
      expect(find.descendant(of: find.byType(AuroraButton), matching: find.text('Старт сейчас')), findsOneWidget);
      await tester.tap(find.byKey(const Key('warmup-bridge-web-start')));
      expect(called('bridge', 'start'), isTrue);
    });

    testWidgets('выбор: у серии в «Авроре» виден состав по шагам', (tester) async {
      final m = picker();
      m['series'] = [
        {
          ...card('series-mix'),
          'steps': ['1. Шульте · ~1 мин', '2. Объём цифр · ~1 мин'],
        },
      ];
      WarmupUi.picker.value = m;
      await aurora(tester, const WarmupPickerScreen());
      await tester.scrollUntilVisible(find.byKey(const Key('warmup-steps-series-mix')), 200,
          scrollable: find.byType(Scrollable).first);
      expect(
        find.descendant(of: find.byKey(const Key('warmup-steps-series-mix')), matching: find.text('2. Объём цифр · ~1 мин')),
        findsOneWidget,
      );
    });
  });
}
