import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/game_colors.dart';
import 'package:psygames_flutter/shell/game_rules.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/l10n.dart';

/// 🔴 РАМКА ИГРЫ В «АВРОРЕ» (этап 6а, задача 045be21d; листы 15 и 32, LAYOUT_CORRECTIONS).
///
/// Рамку переводит один раз каркас: шапка «‹ Название», счётчики, нижний ряд с жёлтой
/// круглой паузой слева и экран паузы — в «Авроре», даже когда поле игры ещё классическое.
/// Действия те же, что в Classic: выход, правила, пауза, «Заново», отзыв, оба ухода.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => L.load('ru'));

  UiTemplate? fieldTemplate;
  var left = 0;

  Future<void> mount(WidgetTester t, UiTemplate template,
      {Size size = const Size(780, 1688), double textScale = 1}) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    fieldTemplate = null;
    left = 0;
    await t.pumpWidget(MaterialApp(
      theme: applyUiTemplate(classicShellTheme(Brightness.dark), template),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      // Маршрута нет в auroraReadyRoutes — поле остаётся классическим.
      home: AuroraGameScope(
        route: '/games/probe',
        child: GameShell(
          title: 'Судоку',
          onBack: () => left++,
          hud: const [HudItem(label: 'Уровень', value: '24'), HudItem(label: 'Ошибки', value: '0/3')],
          field: (context, h) {
            fieldTemplate = Theme.of(context).extension<UiTemplateTheme>()?.template;
            return const SizedBox.expand(key: Key('probe-field'));
          },
          auxRow: const SizedBox(height: 48, child: Center(child: Text('ПРАВИЛА · ОТМЕНИТЬ'))),
          toolbar: const SizedBox(height: 56, child: Center(child: Text('1 2 3 4 5'))),
          pauseActions: [PauseAction(label: 'Заново', icon: Icons.refresh, onPressed: () {})],
        ),
      ),
    ));
    await t.pump();
  }

  Finder key(String k) => find.byKey(Key(k));

  testWidgets('«Аврора»: «‹» слева от названия, пауза — жёлтая круглая внизу слева, поле классическое', (t) async {
    await mount(t, UiTemplate.aurora);
    expect(key('game-header-aurora'), findsOneWidget);
    expect(t.getTopLeft(key('game-back')).dx, lessThan(t.getTopLeft(key('game-title')).dx));
    expect(find.byTooltip(L.t('teachPause')), findsNothing, reason: 'паузы в шапке «Авроры» нет');

    final pause = t.getRect(key('game-pause'));
    final field = t.getRect(key('game-field'));
    final toolbar = t.getRect(find.text('1 2 3 4 5'));
    expect(pause.top, greaterThanOrEqualTo(field.bottom), reason: 'пауза — под полем');
    expect(pause.top, greaterThanOrEqualTo(toolbar.bottom), reason: 'клавиатура игры — над нижним рядом');
    expect(pause.left, lessThan(t.getRect(find.text('ПРАВИЛА · ОТМЕНИТЬ')).left), reason: 'пауза слева от значков');
    // Пауза — камень пилота у ВСЕХ игр (стандарт 31.10: нижний тулбар один на все игры), не своя заливка.
    final pauseImage = t.widget<Image>(find.descendant(of: key('game-pause'), matching: find.byType(Image)));
    expect((pauseImage.image as AssetImage).assetName, 'assets/aurora_game_chrome/sudoku_buttons/dark_pause.webp');
    expect(t.widget<Container>(key('game-pause')).decoration, isNull, reason: 'вид паузы — только камень');

    final title = t.widget<Text>(key('game-title'));
    expect(title.style?.color, ChromePalette.dark.text, reason: 'рамка — по палитре рефа');
    // У классической темы метки шаблона нет вовсе (classicShellTheme) — это и есть Classic.
    expect(fieldTemplate, isNot(UiTemplate.aurora), reason: 'поле неготовой игры — классическое');

    await t.tap(key('game-back'));
    expect(left, 1);
  });

  testWidgets('«Аврора»: пауза по листу 15 — карточка, «Продолжить», «Заново», оба ухода', (t) async {
    GameExit.home = () {};
    addTearDown(() => GameExit.home = null);
    await mount(t, UiTemplate.aurora);
    await t.tap(key('game-pause'));
    await t.pumpAndSettle();
    expect(key('pause-card'), findsOneWidget);
    // Фон паузы — на весь экран, а не до последнего пункта (2.56.52: ниже пунктов шла ровная заливка).
    final screen = t.view.physicalSize / t.view.devicePixelRatio;
    expect(t.getSize(key('pause-aurora-bg')), screen, reason: 'подложка паузы растянута на весь экран');
    // Шапка паузы одной строкой «<игра> · Пауза» (реф pause-grouped-levels-v4).
    expect(find.descendant(of: key('pause-card'), matching: find.text('Судоку · ${L.t('teachPause')}', findRichText: true)), findsOneWidget);
    expect(find.descendant(of: key('pause-card'), matching: find.text('24')), findsOneWidget);
    expect(find.text('Заново'), findsOneWidget);
    expect(key('pause-home'), findsOneWidget);
    expect(t.getRect(key('pause-leave')).top, t.getRect(key('pause-home')).top, reason: 'два ухода — рядом');
    // Решение Дениса 29.10: главная кнопка паузы — оранжевая по листу 15, не акцент профиля.
    // Стандарт 30.10: «Продолжить» — жёлто-золотой градиент (реф pause-grouped-levels-v4).
    final resume = t.widget<Container>(key('pause-resume')).decoration! as BoxDecoration;
    expect((resume.gradient! as LinearGradient).colors, [ChromePalette.dark.primaryTop, ChromePalette.dark.primaryBottom]);

    await t.tap(key('pause-resume'));
    await t.pumpAndSettle();
    expect(key('pause-card'), findsNothing);

    await t.tap(key('game-pause'));
    await t.pumpAndSettle();
    await t.tap(key('pause-leave'));
    await t.pumpAndSettle();
    expect(left, 1, reason: '«Выйти» из паузы ведёт тем же выходом');
  });

  testWidgets('Classic: прежняя шапка с паузой, нижнего ряда «Авроры» нет', (t) async {
    await mount(t, UiTemplate.classic);
    expect(key('game-header-aurora'), findsNothing);
    expect(key('game-pause'), findsNothing);
    expect(find.byTooltip(L.t('teachPause')), findsOneWidget);
    expect(fieldTemplate, isNot(UiTemplate.aurora));
  });

  testWidgets('«Аврора»: 320 pt и шрифт ×2 — рамка и пауза без переполнения', (t) async {
    await mount(t, UiTemplate.aurora, size: const Size(640, 1136), textScale: 2);
    expect(t.takeException(), isNull);
    await t.tap(key('game-pause'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });

  testWidgets('Стандарт 30.10: «Обучение и справка» одной кнопкой, отзыв — жук, пауза «Заново | Продолжить», правила свёрнуты', (t) async {
    var lesson = 0, rules = 0, feedback = 0;
    GameExit.feedback = () => feedback++;
    addTearDown(() => GameExit.feedback = null);
    // Правило паузы каркас берёт по адресу игры (`GameRules`), как в приложении.
    await t.runAsync(GameRules.load);
    GameRules.currentRoute = '/games/schulte';
    addTearDown(() => GameRules.currentRoute = null);
    expect(GameRules.fullKeyFor('/games/schulte'), isNotNull, reason: 'у Шульте есть правило');
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: applyUiTemplate(classicShellTheme(Brightness.dark), UiTemplate.aurora),
      home: AuroraGameScope(
        route: '/games/probe',
        child: GameShell(
          title: 'Судоку',
          onLesson: () => lesson++,
          onRules: () => rules++,
          field: (_, _) => const SizedBox.expand(),
          pauseActions: [
            PauseAction(label: 'Заново', icon: Icons.refresh, onPressed: () {}),
            PauseAction(label: 'Уровни', icon: Icons.stairs_outlined, onPressed: () {}),
          ],
        ),
      ),
    ));
    await t.pump();
    // Шапка: одна кнопка вместо двух значков; пункты — только в раскрытом меню.
    expect(find.descendant(
      of: key('game-header-aurora'),
      matching: key('game-help-menu'),
    ), findsOneWidget);
    final cap = find.descendant(
      of: key('game-help-menu'),
      matching: find.byIcon(Icons.school_outlined),
    );
    expect(t.widget<Icon>(cap).size, greaterThanOrEqualTo(32));
    expect(key('game-lesson'), findsNothing);
    await t.tap(key('game-help-menu'));
    await t.pumpAndSettle();
    expect(key('game-lesson'), findsOneWidget);
    expect(key('game-rules'), findsOneWidget);
    expect(lesson, 0, reason: 'открытие меню учебной попытку не делает');
    await t.tap(key('game-lesson'));
    await t.pumpAndSettle();
    expect(lesson, 1);
    await t.tap(key('game-help-menu'));
    await t.pumpAndSettle();
    await t.tap(key('game-rules'));
    await t.pumpAndSettle();
    expect(rules, 1);
    // Отзыв — значком жука.
    // Отзыв — только крупный красный жук, без подписи и подложки в шапке.
    final bugIcon = find.descendant(of: key('game-feedback'), matching: find.byIcon(Icons.bug_report));
    expect(t.widget<Icon>(bugIcon).size, 42);
    expect(find.descendant(of: key('game-feedback'), matching: find.text('bugFX')), findsNothing);
    final bug = t.getSize(key('game-feedback'));
    expect(bug.width, greaterThanOrEqualTo(44));
    expect(bug.height, greaterThanOrEqualTo(44));
    // Пауза: «Заново» слева от «Продолжить» в одном ряду; прочие пункты — строками ниже.
    await t.tap(key('game-pause'));
    await t.pumpAndSettle();
    final restart = t.getRect(key('pause-restart'));
    final resume = t.getRect(key('pause-resume'));
    expect(restart.right, lessThan(resume.left), reason: '«Заново» слева');
    expect(restart.top, resume.top, reason: 'одним рядом');
    expect(t.getRect(find.text('Уровни')).top, greaterThan(resume.bottom));
    // «Правила» свёрнуты, раскрываются нажатием.
    expect(key('pause-rules'), findsNothing);
    await t.tap(key('pause-rules-toggle'));
    await t.pump();
    expect(key('pause-rules'), findsOneWidget);
  });

  testWidgets('Стандарт 30.10: одно из двух (только правила) — один значок без меню', (t) async {
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: applyUiTemplate(classicShellTheme(Brightness.dark), UiTemplate.aurora),
      home: AuroraGameScope(
        route: '/games/probe',
        child: GameShell(title: 'Судоку', onRules: () {}, field: (_, _) => const SizedBox.expand()),
      ),
    ));
    await t.pump();
    expect(key('game-help-menu'), findsNothing);
    expect(find.byIcon(Icons.school_outlined), findsOneWidget);
    expect(find.byTooltip(L.t('btn_rules')), findsOneWidget);
  });

  testWidgets('Стандарт 30.10: выбор «один из нескольких» в паузе — одним рядом сегментов, выбранный отмечен', (t) async {
    var picked = '';
    t.view.physicalSize = const Size(780, 1688);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: applyUiTemplate(classicShellTheme(Brightness.dark), UiTemplate.aurora),
      home: AuroraGameScope(
        route: '/games/probe',
        child: GameShell(
          title: 'Судоку',
          field: (_, _) => const SizedBox.expand(),
          pauseActions: [
            PauseAction(label: 'Полегче · 5', icon: Icons.radio_button_unchecked, onPressed: () => picked = 'easy'),
            PauseAction(label: 'Обычная · 5', icon: Icons.radio_button_checked, onPressed: () => picked = 'mid'),
            PauseAction(label: 'Пожёстче · 1', icon: Icons.radio_button_unchecked, onPressed: () => picked = 'hard'),
            PauseAction(label: 'Стиль цифр', icon: Icons.style_outlined, onPressed: () {}),
          ],
        ),
      ),
    ));
    await t.pump();
    await t.tap(key('game-pause'));
    await t.pumpAndSettle();
    // Подписи разной длины уменьшаются по-разному — сравниваются центры, а не верх.
    final ys = [for (final l in ['Полегче · 5', 'Обычная · 5', 'Пожёстче · 1']) t.getCenter(find.text(l)).dy];
    for (final y in ys) {
      expect(y, closeTo(ys.first, 1.5), reason: 'три сегмента — одним рядом');
    }
    expect(t.getRect(find.text('Стиль цифр')).top, greaterThan(ys.first), reason: 'прочие пункты — строками ниже');
    final handle = t.ensureSemantics();
    expect(t.getSemantics(find.text('Обычная · 5')), isSemantics(isSelected: true, isButton: true, hasTapAction: true));
    handle.dispose();
    await t.tap(find.text('Пожёстче · 1'));
    await t.pumpAndSettle();
    expect(picked, 'hard', reason: 'нажатие — обработчик игры');
  });
}
