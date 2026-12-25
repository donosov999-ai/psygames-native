import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:psygames_flutter/shell/app_theme.dart';
import 'package:psygames_flutter/shell/aurora_scope.dart';
import 'package:psygames_flutter/shell/design_template.dart';
import 'package:psygames_flutter/shell/favorites.dart';
import 'package:psygames_flutter/shell/game_pet.dart';
import 'package:psygames_flutter/shell/game_preset.dart';
import 'package:psygames_flutter/shell/game_rules.dart';
import 'package:psygames_flutter/shell/game_shell.dart';
import 'package:psygames_flutter/shell/l10n.dart';
import 'package:psygames_flutter/shell/shared_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 🔴 ОТЗЫВ 21.12.2026 (SDK-01): «В избранное» — прямо из уже запущенной игры,
/// в том числе из гостевого шага тропы. Звезда сохраняет ТОЧНЫЙ ОБЫЧНЫЙ ВХОД
/// текущей игры (путь + режим + ступень), без служебных параметров шага:
/// автостарт, транзит тропы, номер прогона, задача — не попадают в закладку,
/// и карточка ведёт в обычный режим, а не в чужую тропу.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => L.load('ru'));

  late SharedState state;
  late Object owner;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'psygames_rules_seen_/games/cats': '1'});
    state = await SharedState.open();
    owner = Object();
    PetHost.bind(owner, state, 'http://127.0.0.1:1', const AlwaysStoppedAnimation<int>(0));
  });

  tearDown(() {
    PetHost.unbind(owner);
    GameRules.currentRoute = null;
    GamePreset.clear();
  });

  Future<void> mount(
    WidgetTester tester,
    UiTemplate template, {
    required String route,
    required Map<String, String> preset,
    GameStartAction? startAction,
  }) async {
    GameRules.currentRoute = route;
    GamePreset.set(preset);
    await tester.pumpWidget(
      MaterialApp(
        theme: applyUiTemplate(classicShellTheme(Brightness.light), template),
        home: AuroraGameScope(
          route: route,
          child: GameShell(
            title: 'Гость',
            startAction: startAction,
            field: (_, _) => const SizedBox.expand(key: Key('guest-field')),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> openPause(WidgetTester tester, UiTemplate template) async {
    final entry = template == UiTemplate.aurora
        ? find.byKey(const Key('game-pause'))
        : find.byTooltip(L.t('teachPause'));
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('pause-resume')), findsOneWidget,
        reason: 'пауза открылась');
  }

  for (final template in [UiTemplate.classic, UiTemplate.aurora]) {
    testWidgets('гостевые «Кошки» тропы: звезда в паузе держит обычный вход без транзита (${template.name})',
        (tester) async {
      await mount(
        tester,
        template,
        route: '/games/cats',
        preset: const {
          'lvl': '2',
          'auto': '1',
          'ladderGame': 'sudoku',
          'ladderLevel': '94',
          'ladderRun': '7',
          'trailTask': 'task-93',
        },
      );
      expect(find.byKey(const Key('game-favorite')), findsNothing,
          reason: 'в запущенной партии нижнего ряда настройки нет — звезда живёт в паузе');
      await openPause(tester, template);
      final star = find.byKey(const Key('pause-favorite'));
      expect(star, findsOneWidget, reason: 'в паузе гостевого шага есть «В избранное»');
      await tester.tap(star);
      await tester.pumpAndSettle();

      final saved = FavoritesStore(state).load().single;
      expect(saved.route, '/games/cats');
      expect(saved.params, {'lvl': '2'},
          reason: 'только точная обычная ступень — без auto/ladderGame/ladderLevel/ladderRun/trailTask');
      expect(find.byKey(const Key('guest-field')), findsOneWidget,
          reason: 'доска той же партии на месте — звезда её не трогает');

      // Повторное действие снимает звезду, доска не меняется.
      await openPause(tester, template);
      await tester.tap(find.byKey(const Key('pause-favorite')));
      await tester.pumpAndSettle();
      expect(FavoritesStore(state).load(), isEmpty);
      expect(find.byKey(const Key('guest-field')), findsOneWidget);
    });

    testWidgets('гостевые «Небоскрёбы»: сохраняется режим, а не родительская тропа (${template.name})',
        (tester) async {
      await mount(
        tester,
        template,
        route: '/games/puzzles?mode=Towers',
        preset: const {
          'mode': 'Towers',
          'lvl': '3',
          'auto': '1',
          'ladderGame': 'sudoku',
          'ladderLevel': '169',
          'ladderRun': '8',
        },
      );
      await openPause(tester, template);
      await tester.tap(find.byKey(const Key('pause-favorite')));
      await tester.pumpAndSettle();

      final saved = FavoritesStore(state).load().single;
      expect(saved.route, '/games/puzzles');
      expect(saved.params, {'mode': 'Towers', 'lvl': '3'},
          reason: 'карточка ведёт в обычный режим «Небоскрёбы · 3», не в тропу');
    });
  }

  testWidgets('на предстартовом каркасе дубля нет: звезда внизу, в паузе её нет', (tester) async {
    await mount(
      tester,
      UiTemplate.classic,
      route: '/games/vocab-srs?targetLang=en',
      preset: const {'targetLang': 'en'},
      startAction: GameStartAction(onTap: () {}),
    );
    expect(find.byKey(const Key('game-favorite')), findsOneWidget,
        reason: 'прежнее место на настройке остаётся');
    await openPause(tester, UiTemplate.classic);
    expect(find.byKey(const Key('pause-favorite')), findsNothing,
        reason: 'два одинаковых пункта на одном экране не нужны');
  });

  testWidgets('шаг зарядки: звезды нет ни внизу, ни в паузе', (tester) async {
    await mount(
      tester,
      UiTemplate.classic,
      route: '/games/math-sprint',
      preset: const {'wu': '1'},
      startAction: GameStartAction(onTap: () {}),
    );
    expect(find.byKey(const Key('game-favorite')), findsNothing);
    await openPause(tester, UiTemplate.classic);
    expect(find.byKey(const Key('pause-favorite')), findsNothing,
        reason: 'текущий запрет для warmup остаётся намеренно');
  });

  test('фильтр избранного: путь и режим остаются, служебные параметры шага уходят', () {
    final entry = favoriteEntry(
      '/games/puzzles?mode=Towers&lvl=3',
      const {
        'mode': 'Towers',
        'lvl': '3',
        'wu': '1',
        'progress': '1',
        'auto': '1',
        'quiet': '1',
        'calm': '1',
        'ladderGame': 'sudoku',
        'ladderLevel': '169',
        'ladderRun': '8',
        'trailTask': 'task-1',
        'sudokuTrailIntro': '1',
        'sudokuCountingTrail': '1',
        'hubLevelSetup': '1',
      },
    );
    expect(entry, isNotNull);
    expect(entry!.route, '/games/puzzles');
    expect(entry.params, {'mode': 'Towers', 'lvl': '3'});
    expect(favoriteEntry(null, const {}), isNull);
  });
}
