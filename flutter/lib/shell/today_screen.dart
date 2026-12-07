import 'package:flutter/material.dart';

import 'ion_icon.dart';
import 'l10n.dart';
import 'sessions.dart';
import 'shared_state.dart';
import 'today_model.dart';
import 'web_theme.dart';

/// ЭКРАН «СЕГОДНЯ» `/today` — отдельный экран, на него ведёт карточка с Главной (просьба Дениса
/// 07.12.2026: «отдельный экран, с главной ссылка»). Состав и отметки — `today_model.dart`, своего
/// хранилища нет: задача сделана, когда в журнале партий есть партия этой игры за сегодня.
///
/// Порядок на экране: три задачи → итог (появляется, когда сделаны все три) → «что завтра».
class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key, required this.state, required this.onOpen, this.now});

  static const route = '/today';

  final SharedState state;
  final void Function(String route) onOpen;

  /// Часы для проб; в приложении — время устройства.
  final DateTime Function()? now;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    // Партии пишутся в хранилище мимо `notifyListeners` — о них сообщает счётчик `writes`.
    listenable: Listenable.merge([state, state.writes]),
    builder: (context, _) {
      final now = (this.now ?? DateTime.now)();
      // Старые имена партий (`legacyGameTypes`) касаются только мнемоники — в круге «Сегодня» её нет.
      final tasks = todayTasks(readSessions(state, const {}), now);
      return _view(context, tasks, todayGames(dayIndex(now) + 1));
    },
  );

  Widget _view(BuildContext context, List<TodayTask> tasks, List<TodayGame> tomorrow) {
    final web = WebTheme.of(context);
    final accent = Theme.of(context).colorScheme.primary;
    final done = tasks.where((t) => t.done).length;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Material(
      key: const ValueKey('today-screen'),
      color: web.background,
      child: WebTheme.textDefaults(
        context,
        SafeArea(
          bottom: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
                children: [
                  Row(
                    children: [
                      Semantics(
                        button: true,
                        label: L.t('back'),
                        child: GestureDetector(
                          key: const ValueKey('today-back'),
                          onTap: () => Navigator.of(context).maybePop(),
                          child: Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(color: web.surface, shape: BoxShape.circle),
                            child: Center(child: IonIcon(rtl ? 'arrow-forward' : 'arrow-back', size: 24, color: web.text)),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          L.t('todayPlanTitle'),
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: web.text),
                        ),
                      ),
                      const SizedBox(width: 48),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    L.f('todayPlanProgress', {'n': '$done', 'total': '${tasks.length}'}),
                    key: const ValueKey('today-progress'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: web.textSecondary),
                  ),
                  const SizedBox(height: 16),
                  for (final (i, t) in tasks.indexed) ...[
                    if (i > 0) const SizedBox(height: 10),
                    _task(context, i + 1, t, accent),
                  ],
                  if (done == tasks.length) ...[
                    const SizedBox(height: 22),
                    _summary(context, tasks, accent),
                  ],
                  const SizedBox(height: 22),
                  Text(
                    L.t('todayPlanTomorrow'),
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: web.text),
                  ),
                  const SizedBox(height: 8),
                  for (final g in tomorrow)
                    Padding(
                      key: ValueKey('today-tomorrow-${g.id}'),
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        '${L.t(g.nameKey)} · ${L.t(g.skillKey)}',
                        style: TextStyle(fontSize: 14, color: web.textSecondary),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _task(BuildContext context, int n, TodayTask t, Color accent) {
    final web = WebTheme.of(context);
    return Semantics(
      button: true,
      label: '${L.t(t.game.nameKey)}${t.done ? ', ${L.t('todayPlanDone')}' : ''}',
      child: GestureDetector(
        key: ValueKey('today-task-${t.game.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: () => onOpen(t.game.route),
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: web.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: t.done ? accent : web.border, width: t.done ? 2 : 1),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: t.done ? accent : web.background, shape: BoxShape.circle),
                child: Center(
                  child: t.done
                      ? IonIcon('checkmark', size: 20, color: Theme.of(context).colorScheme.onPrimary)
                      : Text('$n', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: web.text)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(L.t(t.game.nameKey), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: web.text)),
                    const SizedBox(height: 2),
                    Text(L.t(t.game.skillKey), style: TextStyle(fontSize: 12, color: web.textSecondary)),
                  ],
                ),
              ),
              IonIcon('play', size: 20, color: accent),
            ],
          ),
        ),
      ),
    );
  }

  Widget _summary(BuildContext context, List<TodayTask> tasks, Color accent) {
    final web = WebTheme.of(context);
    String fmt(double v) => v == v.roundToDouble() ? '${v.toInt()}' : v.toStringAsFixed(1);
    return Container(
      key: const ValueKey('today-summary'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: web.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(L.t('todayPlanSummary'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: web.text)),
          const SizedBox(height: 8),
          for (final t in tasks)
            Padding(
              key: ValueKey('today-result-${t.game.id}'),
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text(
                t.today == null
                    ? L.t(t.game.nameKey)
                    : t.before == null
                    ? L.f('todayPlanFirst', {'game': L.t(t.game.nameKey), 'v': fmt(t.today!)})
                    : L.f('todayPlanDelta', {'game': L.t(t.game.nameKey), 'a': fmt(t.before!), 'b': fmt(t.today!)}),
                style: TextStyle(fontSize: 14, color: web.text),
              ),
            ),
        ],
      ),
    );
  }
}

/// Карточка «Сегодня» на Главной — ссылка на экран [TodayScreen] с прогрессом дня.
class TodayHomeCard extends StatelessWidget {
  const TodayHomeCard({super.key, required this.state, required this.onOpen, this.now});

  final SharedState state;
  final void Function(String route) onOpen;
  final DateTime Function()? now;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    // Партии пишутся в хранилище мимо `notifyListeners` — о них сообщает счётчик `writes`.
    listenable: Listenable.merge([state, state.writes]),
    builder: (context, _) {
      final web = WebTheme.of(context);
      final accent = Theme.of(context).colorScheme.primary;
      final tasks = todayTasks(readSessions(state, const {}), (now ?? DateTime.now)());
      final done = tasks.where((t) => t.done).length;
      final names = tasks.map((t) => L.t(t.game.nameKey)).join(' · ');
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Semantics(
          button: true,
          child: GestureDetector(
            key: const ValueKey('home-today-card'),
            behavior: HitTestBehavior.opaque,
            onTap: () => onOpen(TodayScreen.route),
            child: Container(
              constraints: const BoxConstraints(minHeight: 64),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: web.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: web.border),
              ),
              child: Row(
                children: [
                  IonIcon('today-outline', size: 26, color: accent),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          L.f('todayPlanCard', {'n': '$done', 'total': '${tasks.length}'}),
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: web.text),
                        ),
                        const SizedBox(height: 2),
                        Text(names, style: TextStyle(fontSize: 12, color: web.textSecondary)),
                      ],
                    ),
                  ),
                  IonIcon(Directionality.of(context) == TextDirection.rtl ? 'chevron-back' : 'chevron-forward', size: 20, color: web.textSecondary),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
