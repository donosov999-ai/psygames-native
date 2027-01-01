import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';

import 'games/dots_connect/screen.dart';
import 'games/digit_span/screen.dart';
import 'games/one_line/screen.dart';
import 'shell/coach_bridge.dart';
import 'shell/default_look.dart';
import 'shell/app_look.dart';
import 'shell/asset_server.dart';
import 'shell/feedback_screen.dart';
import 'shell/app_theme.dart';
import 'shell/arcade_announcer.dart';
import 'shell/game_clock.dart';
import 'shell/game_rules.dart';
import 'shell/l10n.dart';
import 'shell/legacy_import.dart';
import 'shell/level_rules.dart';
import 'shell/hybrid_app.dart';
import 'shell/reminders.dart';
import 'shell/shared_state.dart';
import 'shell/web_game_screen.dart';
import 'shell/cloud_runtime.dart';
import 'shell/sudoku_support_recovery.dart';
import 'shell/crystal_palette.dart';
import 'shell/gem_palette_material.dart';

/// Пилот переезда PsyGames на Flutter (задачи 6ec9bd56 и 4a24281a).
///
/// Здесь уже не только перенесённые игры: список показывает ОБЕ половины будущего
/// приложения — перенесённые экраны рисует Flutter, непереносённые открываются
/// нынешней сборкой в WebView. Прогресс у половин общий (lib/shell/shared_state.dart).
///
/// Адрес непереносённой части задаётся при сборке:
///   flutter run -d macos --dart-define=PSY_WEB=http://localhost:8471
/// Раздача берётся из нынешнего проекта:
///   cd ~/dev/psygames/frontend && node scripts/serve-dist.mjs dist 8471
const webBase = String.fromEnvironment(
  'PSY_WEB',
  defaultValue: 'http://localhost:8471',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final links = PsyGamesCloudRuntime.enabled || PsyGamesCoach.enabled ? AppLinks() : null;
  final state = await SharedState.open();
  try {
    await PsyGamesCloudRuntime.applyPending(state);
    await recoverSudokuSupportWrites(state);
  } catch (_) {
    // Do not construct gameplay/WebView after failed/partial restore.
    await L.load(state.uiLanguage);
    runApp(
      MaterialApp(
        home: Scaffold(
          body: SafeArea(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(L.t('cloudPilotError')),
                  FilledButton(
                    onPressed: () => unawaited(main()),
                    child: Text(L.t('retry')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return;
  }
  /*
   * 🔴 ПЕРВЫМ ДЕЛОМ — ЗАБРАТЬ ПРОГРЕСС ПРЕЖНЕЙ ВЕРСИИ, И ИМЕННО ЗДЕСЬ.
   *
   * Гибрид ставится поверх прежнего приложения (один идентификатор
   * `com.psygames.app`), а его WebView открывает страницу с другого origin —
   * значит прежний `localStorage` ему не виден, и человек получает нули:
   * уровень 1, тренировок 0, «заброшен». Так и вышло 23.09.2026.
   *
   * Перенос обязан отработать ДО того, как поднимется WebView: мост вливает
   * снимок общей памяти в страницу ещё до её кода, и опоздай мы на один шаг —
   * страница успела бы записать поверх свои пустые значения.
   */
  await LegacyImport.seedIfEmpty(state);
  // Вид по умолчанию — «Аврора» (тема по профилю); один раз и только если человек сам не выбирал (default_look.dart).
  await seedDefaultLook(state);
  // Язык берётся у общей памяти, а не задаётся числом в коде: его пишет веб-половина
  // (ключ `language`), и мост возит его через границу — см. SharedState.extraKeys.
  await L.load(state.uiLanguage);
  // Вид — тем же правилом, что у веба: профиль, ручной выбор, надетый акцент (app_look.dart).
  await AppLook.load(state);
  if(CrystalPalette.read(state).enabled) await GemPaletteEngine.initialize();
  await GameRules.load(); // правила игр — из того же реестра, что карточки развилок
  await LevelRules.load(); // правила УРОВНЕЙ — до первого экрана, иначе шапка не узнает о правиле
  final server = await AssetServer.start();
  // iOS отбирает слушающий сокет у приложения в фоне — при возврате сервер встаёт заново (TN2277).
  server.reviveOnResume();
  // Приложение ушло в фон — часы партии стоят (как скрытая вкладка в вебе), задача 430d1299.
  installGameClockLifecycle();
  // Напоминания: раздел в настройках есть только на телефоне, до включения ничего не спрашивает.
  if (SystemReminderPhone.supported) {
    PsyGamesReminders.instance = PsyGamesReminders.open(state);
    unawaited(PsyGamesReminders.instance!.start());
  }
  final cloud = PsyGamesCloudRuntime.fromEnvironment(
    state,
    links?.uriLinkStream,
  );
  // Кабинет преподавателя (флаг PSY_COACH): при облачном пилоте — его аккаунт, иначе свой вход.
  PsyGamesCoach.instance = PsyGamesCoach.fromEnvironment(state, account: cloud?.account);
  runApp(PsyGamesPilotApp(state: state, server: server, cloud: cloud,
      coachLinks: cloud == null ? links?.uriLinkStream : null));
}

class PsyGamesPilotApp extends StatelessWidget {
  const PsyGamesPilotApp({
    super.key,
    required this.state,
    required this.server,
    this.cloud,
    this.coachLinks,
  });

  final SharedState state;
  final AssetServer server;
  final PsyGamesCloudRuntime? cloud;
  final Stream<Uri>? coachLinks;
  static final _navigatorKey = GlobalKey<NavigatorState>();

  @override
  // 🔴 `title` видно на Android в списке недавних приложений — имя продукта, а не рабочая
  // пометка: было «PsyGames — пилот Flutter». Тема — выбор человека из общей памяти
  // (`app_theme.dart`, ключ psygames_theme_override, как у веба).
  Widget build(BuildContext context) => CloudLinkHost(
    runtime: cloud,
    navigatorKey: _navigatorKey,
    child: _withCoachLinks(ListenableBuilder(
      listenable: state,
      builder: (context, _) => MaterialApp(
        title: 'PsyGames',
        navigatorKey: _navigatorKey,
        debugShowCheckedModeBanner: false,
        themeMode: appThemeMode(state),
        theme: appShellTheme(state),
        darkTheme: appShellTheme(state, brightness: Brightness.dark),
        // Кадр всего приложения — для снимка в отзыв с нативного экрана (`feedback_screen.dart`).
        builder: (context, child) => AppStatusBarStyle(
          child: ArcadeAnnouncerHost(
            state: state,
            child: RepaintBoundary(key: FeedbackHost.shotKey, child: child),
          ),
        ),
        home: HybridApp(state: state, server: server, cloudPilot: cloud?.pilot),
      ),
    )),
  );

  Widget _withCoachLinks(Widget child) {
    final coach = PsyGamesCoach.instance;
    final links = coachLinks;
    if (coach == null || links == null) return child;
    return CoachLinkHost(coach: coach, links: links, navigatorKey: _navigatorKey, child: child);
  }
}

/// Список того, что есть. Настоящей главной у пилота нет.
class PilotHome extends StatelessWidget {
  const PilotHome({super.key, required this.state});

  final SharedState state;

  void _openWeb(BuildContext context, String title, String path) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            WebGameScreen(title: title, url: '$webBase/$path', state: state),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('PsyGames')),
    body: ListView(
      children: [
        const _Divider('Перенесено на Flutter'),
        ListTile(
          leading: const Icon(Icons.grid_4x4),
          title: const Text('Соедини точки'),
          subtitle: const Text('40 уровней и тренировка'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => DotsConnectScreen(state: state)),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.timeline),
          title: const Text('Одна линия'),
          subtitle: const Text('30 уровней'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => OneLineScreen(state: state)),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.pin_outlined),
          title: const Text('Цифровой ряд'),
          subtitle: const Text('показ по таймеру, ввод цифрами'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => DigitSpanScreen(state: state)),
          ),
        ),
        const _Divider('Ещё не перенесено — открывается нынешней сборкой'),
        ListTile(
          leading: const Icon(Icons.public),
          title: const Text('Таблицы Шульте'),
          subtitle: const Text('WebView · прогресс общий с Flutter-частью'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _openWeb(context, 'Таблицы Шульте', 'games/schulte'),
        ),
        ListTile(
          leading: const Icon(Icons.public),
          title: const Text('Соедини точки (веб-версия)'),
          subtitle: const Text(
            'та же игра старой сборкой — для сверки прогресса',
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () =>
              _openWeb(context, 'Соедини точки — веб', 'games/dots-connect'),
        ),
      ],
    ),
  );
}

class _Divider extends StatelessWidget {
  const _Divider(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
    child: Text(
      text,
      style: Theme.of(context).textTheme.labelMedium
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    ),
  );
}
