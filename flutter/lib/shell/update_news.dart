/// «ЧТО НОВОГО» САМО ПОСЛЕ ОБНОВЛЕНИЯ — один раз, окном BugFix (канон OUR_APPS_CANON.md, Денис 24.12.2026).
///
/// 🔴 ПОВОД. Денис 02.01.2027: «когда обновление приходит, не открывается окно BugFix с «Что нового»,
/// давно причём уже». В 2.74.17 всплывающее окно веб-половины в приложении выключили: оно рисовалось под
/// нативным экраном. Своего взамен не сделали, и месяц о новых версиях никто не узнавал.
///
/// Открывается только на вкладке, поверх игры и зарядки — никогда. Новичку после установки не показываем:
/// для него ничего «нового» нет.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import 'app_update.dart';
import 'feedback_screen.dart' show FeedbackHost;
import 'screen_ui.dart';
import 'shared_state.dart';
import 'whats_new_model.dart';
import 'whats_new_screen.dart';

abstract final class UpdateNews {
  /// Ключ тот же, что у веб-окна (`appUpdates.ts`, SEEN_KEY): человек из старой версии своё «видел» сохранил.
  static const seenKey = '${SharedState.prefix}last_seen_version';

  /// Первая установка: всё, что есть в этой версии, для человека уже не новость.
  static Future<void> skipFor(SharedState state) async {
    if ((state.get(seenKey) ?? '').isNotEmpty) return;
    try {
      await seen(state, await WhatsNewScreen.appVersion());
    } catch (_) {
      // Версию узнать не удалось — запуску это не мешает.
    }
  }

  static Future<void> seen(SharedState state, String version) => state.set(seenKey, version);

  /// Версия, о которой пора рассказать; `null` — рассказывать нечего.
  static String? due(SharedState state, String version, Map<String, Object?> archive) {
    final last = state.get(seenKey) ?? '';
    if (version.trim().isEmpty || last == version) return null;
    if (last.isNotEmpty && !AppUpdate.isNewer(version, last)) return null;
    final told = (archive['entries'] as List? ?? const []).any((e) => e is Map && e['version'] == version);
    return told ? version : null;
  }
}

/// Стоит в оболочке рядом с плашкой ответов: есть на экране — значит, человек на вкладке, а не в игре.
class UpdateNewsGate extends StatefulWidget {
  const UpdateNewsGate({super.key, required this.state, required this.onOpen});
  final SharedState state;
  final ValueChanged<String> onOpen;

  @override
  State<UpdateNewsGate> createState() => _UpdateNewsGateState();
}

class _UpdateNewsGateState extends State<UpdateNewsGate> {
  final _window = ScreenUi.model(FeedbackHost.route);
  bool _asked = false;

  @override
  void initState() {
    super.initState();
    _window.addListener(_look);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    ModalRoute.isCurrentOf(context); // вернулся с другого экрана — посмотреть ещё раз
    _look();
  }

  /// Окно BugFix думает страницей: пока она не доложила свою модель, открывать нечего.
  bool get _ready => mounted && !_asked && _window.value != null && (ModalRoute.isCurrentOf(context) ?? true);

  void _look() {
    if (!_ready) return;
    _asked = true;
    unawaited(_tell());
  }

  Future<void> _tell() async {
    try {
      final version = await WhatsNewScreen.appVersion();
      final news = UpdateNews.due(widget.state, version, await WhatsNewData.load());
      if (!mounted || news == null) return;
      if (ModalRoute.of(context)?.isCurrent == false) {
        _asked = false; // успел открыть игру — расскажем, когда вернётся
        return;
      }
      widget.onOpen(news);
      await UpdateNews.seen(widget.state, news);
    } catch (_) {
      // «Что нового» — не повод мешать запуску; следующий запуск попробует ещё раз.
    }
  }

  @override
  void dispose() {
    _window.removeListener(_look);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
