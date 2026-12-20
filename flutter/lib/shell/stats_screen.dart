import 'dart:async';

import 'package:flutter/material.dart';
import 'main_tab_backdrop.dart';
import 'package:flutter/semantics.dart';

import 'feedback_fab.dart' show FabRules;
import 'ion_icon.dart';
import 'screen_ui.dart';
import 'section_header_surface.dart';
import 'tab_chrome.dart';
import 'chrome_art.dart';
import 'aurora_readability.dart';
import 'game_colors.dart';
import 'l10n.dart';
import 'shared_state.dart';
import 'stats_activity.dart';
import 'stats_model.dart';
import 'stats_overview_widgets.dart';
import 'streak_calendar_model.dart' show CalendarLocales;
import 'training_history.dart' show Wall, deviceWall;
import 'web_theme.dart';
import 'weekly_rhythm.dart';

/// «ПРОГРЕСС» `/statistics` НА FLUTTER — ПЕРЕНОС `frontend/app/statistics.tsx` (задача 6ff4a966, правило 4e679f41).
///
/// Рисунок — веба (числа — из `styles` и разметки экрана), данные — МОДЕЛЬ веба
/// (`statsModel` в `app/statistics.tsx` → [ScreenUi]): итоги, баланс по областям, история по дням и ИИ-дайджест
/// считает веб-экран, стоящий под оболочкой. Здесь нет ни одного расчёта. Вкладки «Сводка» и
/// «История» переключаются здесь (обе части — в модели, как у веба на одной загрузке); охват
/// «профиль / все игры» меняет расчёт — действие веба `scope`; «Обновить» — `refresh`; «Назад» — `back`.
///
/// 🔴 ВАРИАНТ Б (задача d6a60b02): есть [state] — модель считается на Dart (`stats_model.dart`) и
/// пересчитывается по каждой записи в общую память (партия, очки, дайджест недели от веба); охват и
/// «Обновить» — здесь же. Нет — модель и действия у веба, как раньше.
class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key, required this.onTab, this.state});

  static const route = '/statistics';

  final SharedState? state;

  /// Часы экрана (миг «сейчас» и перевод в местное время). Пробы подменяют.
  @visibleForTesting
  static int Function() now = () => DateTime.now().millisecondsSinceEpoch;
  @visibleForTesting
  static Wall wall = deviceWall;

  /// Переход на вкладку (пустая история зовёт сыграть — на Главную, как `router.replace('/')` веба).
  /// «Назад» шапки — действие веба `back` (`goBackOrHome`): куда возвращаться, знает история страницы.
  final ValueChanged<String> onTab;

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

typedef _M = Map<String, Object?>;
_M _map(Object? v) => v is Map ? Map<String, Object?>.from(v) : const {};
List<_M> _list(Object? v) =>
    v is List ? [for (final x in v) _map(x)] : const [];
String _s(Object? v) => v == null ? '' : '$v';
double _d(Object? v, [double f = 0]) => v is num ? v.toDouble() : f;

class _StatsScreenState extends State<StatsScreen> {
  String _tab = 'summary';

  // ── Своя модель (вариант Б) ──
  StatsInputs? _in;

  /// Свой расчёт не удался (нет данных сборки, битое) — экран берёт модель страницы, как раньше:
  /// веб-расчёт лучше пустого экрана.
  bool _failed = false;
  bool _scopeAll = false;
  int _gen = 0;
  ({StatsInputs inp, bool all, String grey})? _memoKey;
  _M? _memo;

  /// Партия пишет десятки ключей подряд — перечитываем пачкой, раз в 200 мс.
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    widget.state?.addListener(_reload);
    // 🔴 Каждая запись в память, а не только смена профиля: после партии «Прогресс» обязан показать
    // её (замер 08.10: слушатель стоял только на профиль и тему — вкладка показывала старое).
    widget.state?.writes.addListener(_onWrite);
    _reload();
  }

  @override
  void dispose() {
    widget.state?.removeListener(_reload);
    widget.state?.writes.removeListener(_onWrite);
    _debounce?.cancel();
    super.dispose();
  }

  void _onWrite() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 200), _reload);
  }

  /// Перечитать общую память: последнее чтение побеждает, устаревшее отбрасывается.
  Future<void> _reload() async {
    final state = widget.state;
    if (state == null) return;
    final gen = ++_gen;
    await statsInputsFor(
      state,
      now: StatsScreen.now(),
      wall: StatsScreen.wall,
    ).then(
      (v) {
        if (mounted && gen == _gen) setState(() => _in = v);
      },
      onError: (Object e) {
        debugPrint('StatsScreen: own model failed, using the page model ($e)');
        if (mounted && gen == _gen) setState(() => _failed = true);
      },
    );
  }

  _M? _own(WebColors web) {
    final inp = _in;
    if (inp == null) return null;
    final key = (inp: inp, all: _scopeAll, grey: cssUpper(web.textSecondary));
    if (_memoKey case final k?
        when identical(k.inp, inp) && k.all == key.all && k.grey == key.grey) {
      return _memo;
    }
    _memoKey = key;
    return _memo = statsModel(
      inp,
      scopeAll: _scopeAll,
      textSecondary: key.grey,
      includeAreaCounts: true,
    );
  }

  /// Охват и «Обновить» — свои (вариант Б); «Назад» и всё без своей модели — действия веба.
  bool get _own0 => widget.state != null && !_failed;

  Future<void> _refresh() =>
      _own0 ? _reload() : ScreenUi.act(StatsScreen.route, 'refresh');

  void _act(String a, [List<Object?> args = const []]) {
    if (_own0 && a == 'scope') {
      setState(() => _scopeAll = args.isNotEmpty && args.first == true);
      return;
    }
    if (_own0 && a == 'refresh') {
      _reload();
      return;
    }
    ScreenUi.act(StatsScreen.route, a, args);
  }

  @override
  Widget build(BuildContext context) {
    if (_own0) return _page(context, _own(WebTheme.of(context)));
    return ValueListenableBuilder<_M?>(
      valueListenable: ScreenUi.model(StatsScreen.route),
      builder: (context, m, _) => _page(context, m),
    );
  }

  Widget _page(BuildContext context, _M? m) {
    final web = WebTheme.of(context);
    final accent = Theme.of(context).colorScheme.primary;
    if (m == null) {
      return ColoredBox(
        color: MainTabBackdrop.surfaceOf(context),
        child: const Center(
          child: CircularProgressIndicator(key: ValueKey('stats-loading')),
        ),
      );
    }
    final labels = _map(m['labels']);
    final scope = _map(m['scope']);
    final primary = cssColor(m['primary'], accent);
    final modern = ChromeArt.aurora(context) && _own0 ? _in : null;
    final tab = _tab == 'games' && modern == null ? 'summary' : _tab;
    void openShop() => (TabChromeHost.open ?? widget.onTab)('/shop');
    final Widget content;
    if (tab == 'history') {
      content = _History(m: m, primary: primary, act: _act, onTab: widget.onTab);
    } else if (modern != null && tab == 'games') {
      final games = _list(m['games']);
      content = ProgressEntryList(
        key: const ValueKey('stats-games'),
        padding: _scrollPad(context),
        children: [
          if (games.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                _s(_map(m['hero'])['time']),
                textAlign: TextAlign.center,
                style: TextStyle(color: web.textSecondary),
              ),
            ),
          for (final g in games)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _GameCard(g: g, modern: true),
            ),
          if (games.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(children: [
                Text(_s(m['empty']), textAlign: TextAlign.center),
                TextButton(onPressed: () => widget.onTab('/games'), child: Text(L.t('tabGames'))),
              ]),
            ),
        ],
      );
    } else {
      content = _Summary(
        m: m,
        primary: primary,
        onChooseGame: ChromeArt.aurora(context) ? () => widget.onTab('/games') : null,
        rhythmState: scope['isAll'] == true ? null : widget.state,
        activity: modern == null ? null : _activity(modern),
        loc: modern?.loc,
        onShop: modern == null ? null : openShop,
      );
    }
    return Material(
      key: const ValueKey('stats-screen'),
      color: MainTabBackdrop.surfaceOf(context),
      child: WebTheme.textDefaults(
        context,
        SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (ChromeArt.aurora(context)) ...[
                AuroraTabHeader(route: '/statistics', title: L.t('progress')),
              ] else
                SectionHeaderSurface(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 16,
                    ),
                    child: Row(
                      children: [
                        _round(
                          context,
                          'stats-back',
                          _s(labels['back']),
                          Directionality.of(context) == TextDirection.rtl
                              ? 'arrow-forward'
                              : 'arrow-back',
                          () => _act('back'),
                        ),
                        Expanded(
                          child: Text(
                            _s(m['title']),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: web.text,
                            ),
                          ),
                        ),
                        _round(
                          context,
                          'stats-refresh',
                          _s(labels['refresh']),
                          'refresh',
                          () => _act('refresh'),
                        ),
                      ],
                    ),
                  ),
                ),
              if (modern == null) _ProgressShopEntry(onTap: openShop),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Row(
                  children: [
                    for (final (index, (id, label)) in [
                      ('summary', modern == null ? _s(labels['summary']) : ProgressCopy.overview),
                      if (modern != null) ('games', L.t('tabGames')),
                      ('history', _s(labels['history'])),
                    ].indexed) ...[
                      if (index > 0) const SizedBox(width: 8),
                      Expanded(
                        child: Semantics(
                          selected: tab == id,
                          button: true,
                          child: GestureDetector(
                            key: ValueKey('stats-tab-$id'),
                            behavior: HitTestBehavior.opaque,
                            onTap: () => setState(() => _tab = id),
                            child: Container(
                              key: ValueKey('stats-tab-surface-$id'),
                              constraints: const BoxConstraints(minHeight: 48),
                              alignment: Alignment.center,
                              decoration: ChromeArt.aurora(context)
                                  ? tab == id
                                        ? BoxDecoration(
                                            image: ChromeArt.actionOn(context),
                                          )
                                        : modern != null
                                        ? progressSurface(context)
                                        : ChromeArt.panel(context)
                                  : BoxDecoration(
                                      border: Border(
                                        bottom: BorderSide(
                                          color: tab == id
                                              ? primary
                                              : Colors.transparent,
                                          width: 3,
                                        ),
                                      ),
                                    ),
                              child: Text(
                                label,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: tab == id
                                      ? ChromeArt.aurora(context)
                                            ? ChromePilot.onGoldAction
                                            : primary
                                      : web.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: _scope(
                        context,
                        'stats-scope-profile',
                        _s(scope['profile']),
                        scope['isAll'] != true,
                        primary,
                        () => _act('scope', [false]),
                        quiet: modern != null,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _scope(
                        context,
                        'stats-scope-all',
                        modern == null ? _s(scope['all']) : ProgressCopy.allProfiles,
                        scope['isAll'] == true,
                        primary,
                        () => _act('scope', [true]),
                        quiet: modern != null,
                      ),
                    ),
                  ],
                ),
              ),
              if (m['totalPlayed'] != null && (modern == null || tab != 'summary'))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    _s(m['totalPlayed']),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: web.textSecondary),
                  ),
                ),
              Expanded(
                child: m['loading'] == true
                    ? Center(child: CircularProgressIndicator(color: primary))
                    : ChromeArt.aurora(context)
                    ? Semantics(
                        customSemanticsActions: {
                          CustomSemanticsAction(
                            label: _s(labels['refresh']),
                          ): () =>
                              unawaited(_refresh()),
                        },
                        child: RefreshIndicator(
                          key: const ValueKey('stats-pull-refresh'),
                          onRefresh: _refresh,
                          child: content,
                        ),
                      )
                    : content,
              ),
            ],
          ),
        ),
      ),
    );
  }

  ({StatsInputs input, bool all, List<StatsActivityDay> days})? _activityCache;

  List<StatsActivityDay> _activity(StatsInputs input) {
    if (_activityCache case final cached?
        when identical(cached.input, input) && cached.all == _scopeAll) {
      return cached.days;
    }
    final days = statsActivityDays(input.sessions, profile: input.profile.id,
      scopeAll: _scopeAll, now: input.now, wall: input.wall);
    _activityCache = (input: input, all: _scopeAll, days: days);
    return days;
  }

  Widget _round(
    BuildContext context,
    String key,
    String label,
    String ion,
    VoidCallback onTap,
  ) {
    final web = WebTheme.of(context);
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        key: ValueKey(key),
        onTap: onTap,
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(color: web.surface, shape: BoxShape.circle),
          child: Center(child: IonIcon(ion, size: 24, color: web.text)),
        ),
      ),
    );
  }

  Widget _scope(
    BuildContext context,
    String key,
    String text,
    bool on,
    Color primary,
    VoidCallback onTap, {
    bool quiet = false,
  }) {
    final web = WebTheme.of(context);
    return GestureDetector(
      key: ValueKey(key),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: quiet
            ? progressSurface(context).copyWith(
                color: on
                    ? Color.alphaBlend(primary.withValues(alpha: .09), web.surface)
                    : web.surface,
                border: Border.all(color: on ? primary : web.border),
              )
            : ChromeArt.aurora(context)
            ? on
                  ? BoxDecoration(image: ChromeArt.actionOn(context))
                  : ChromeArt.panel(context)
            : BoxDecoration(
                color: on ? primary : web.surface,
                border: Border.all(color: on ? primary : web.border),
                borderRadius: BorderRadius.circular(10),
              ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: quiet
                ? web.text
                : on
                ? ChromeArt.aurora(context)
                      ? ChromePilot.onGoldAction
                      : Colors.white
                : web.text,
          ),
        ),
      ),
    );
  }
}

EdgeInsets _scrollPad(BuildContext context) => EdgeInsets.fromLTRB(
  20,
  0,
  20,
  AuroraReadability.tab(context, StatsScreen.route)
      ? AuroraReadability.bottomGap
      : FabRules.clearance,
);

class _Summary extends StatelessWidget {
  const _Summary({required this.m, required this.primary, this.onChooseGame,
    this.rhythmState, this.activity, this.loc, this.onShop});
  final _M m;
  final Color primary;
  final VoidCallback? onChooseGame;
  final SharedState? rhythmState;
  final List<StatsActivityDay>? activity;
  final CalendarLocales? loc;
  final VoidCallback? onShop;

  @override
  Widget build(BuildContext context) {
    final modern = activity != null;
    final web = WebTheme.of(context);
    final hero = _map(m['hero']);
    final areas = _map(m['areas']);
    final ai = _map(m['ai']);
    const white85 = Color(0xD9FFFFFF);
    final onHero = ChromeArt.aurora(context) ? web.text : Colors.white;
    final heroSecondary = ChromeArt.aurora(context)
        ? web.textSecondary
        : white85;
    Widget metric(String emoji, String value, String label) => Column(
      children: [
        Text(emoji, style: const TextStyle(fontSize: 20)),
        Text(
          value,
          style: TextStyle(
            color: onHero,
            fontWeight: FontWeight.w900,
            fontSize: 18,
          ),
        ),
        Text(label, style: TextStyle(color: heroSecondary, fontSize: 11)),
      ],
    );
    return ProgressEntryList(
      key: const ValueKey('stats-summary'),
      padding: _scrollPad(context),
      children: [
        if (modern) const StatsMilestonesPending(),
        if (modern)
          StatsActivityPanel(
            days: activity!,
            loc: loc!,
            weeklyGoal: rhythmState == null
                ? null
                : WeeklyRhythmCard(state: rhythmState!, inProgress: true),
          ),
        if (modern && areas.isNotEmpty)
          StatsBalancePanel(
            title: _s(areas['title']),
            hint: _s(areas['hint']),
            rows: _list(areas['rows']),
          ),
        if (!modern && rhythmState != null)
          WeeklyRhythmCard(state: rhythmState!, inProgress: true),
        Container(
          key: const ValueKey('stats-hero'),
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(16),
          decoration: modern ? progressSurface(context) : ChromeArt.aurora(context)
              ? ChromeArt.panel(context)
              : BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: LinearGradient(
                    colors: [primary, primary.withAlpha(0xBB)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (ChromeArt.aurora(context))
                    Expanded(
                      child: metric(
                        '⭐',
                        '${hero['tokens']}',
                        _s(hero['tokensLabel']),
                      ),
                    )
                  else
                    metric('⭐', '${hero['tokens']}', _s(hero['tokensLabel'])),
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Column(
                        children: [
                          Text(
                            modern ? _s(hero['level']).replaceFirst('Lv ', '') : _s(hero['level']),
                            style: TextStyle(
                              color: onHero,
                              fontWeight: FontWeight.w900,
                              fontSize: 22,
                            ),
                          ),
                          if (modern)
                            Text(ProgressCopy.profileLevel,
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 12, color: heroSecondary)),
                          Text(
                            _s(hero['levelTitle']),
                            maxLines: 2,
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: heroSecondary,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (ChromeArt.aurora(context))
                    Expanded(
                      child: metric(
                        '🔥',
                        '${hero['streak']}',
                        _s(hero['streakLabel']),
                      ),
                    )
                  else
                    metric('🔥', '${hero['streak']}', _s(hero['streakLabel'])),
                ],
              ),
              if (hero['progress'] is num)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: SizedBox(
                      height: 6,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ColoredBox(color: onHero.withValues(alpha: .18)),
                          FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: _d(hero['progress']).clamp(0, 1),
                            child: ColoredBox(color: onHero),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              if (onShop != null)
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _s(hero['games']),
                        style: TextStyle(color: heroSecondary, fontSize: 12),
                      ),
                    ),
                    TextButton(
                      key: const ValueKey('progress-shop-entry'),
                      onPressed: onShop,
                      child: Text(L.t('shop')),
                    ),
                  ],
                ),
              // Две подписи в ряд, как у веба; длинная (крупный шрифт, немецкий) переносится, а не вылезает за карточку.
              if (!modern) ...[
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    for (final k in ['games', 'time'])
                      Flexible(
                        child: Text(
                          _s(hero[k]),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: onHero,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        if (!modern && areas.isNotEmpty)
          Container(
            key: const ValueKey('stats-areas'),
            margin: const EdgeInsets.only(bottom: 14),
            padding: EdgeInsets.all(ChromeArt.aurora(context) ? 20 : 0),
            decoration: ChromeArt.aurora(context)
                ? ChromeArt.panel(context)
                : null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _s(areas['title']),
                  style: TextStyle(
                    color: web.text,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _s(areas['hint']),
                  style: TextStyle(
                    color: web.textSecondary,
                    fontSize: 12.5,
                    height: 18 / 12.5,
                  ),
                ),
                const SizedBox(height: 10),
                for (final a in _list(areas['rows']))
                  // Строку читают одной фразой, как `accessibilityLabel` веба: подпись заменяет текст внутри.
                  Semantics(
                    label: _s(a['a11y']),
                    excludeSemantics: true,
                    container: true,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 9),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _s(a['label']),
                                  style: TextStyle(
                                    color: web.text,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Text(
                                _s(a['text']),
                                style: TextStyle(
                                  color: web.textSecondary,
                                  fontSize: 13,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: SizedBox(
                              height: 8,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  ColoredBox(color: web.border),
                                  FractionallySizedBox(
                                    alignment: Alignment.centerLeft,
                                    widthFactor: (_d(a['pct']) / 100).clamp(
                                      0,
                                      1,
                                    ),
                                    child: ColoredBox(color: primary),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (_map(a['trend']).isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                _s(_map(a['trend'])['text']),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: _map(a['trend'])['up'] == true
                                      ? const Color(0xFF1F6B4A)
                                      : const Color(0xFF9E2B2B),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                if (areas['weak'] != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      _s(areas['weak']),
                      style: TextStyle(
                        color: web.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        if (ai.isNotEmpty)
          Container(
            key: const ValueKey('stats-ai'),
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(14),
            decoration: modern ? progressSurface(context) : BoxDecoration(
              color: web.surface,
              border: Border.all(color: primary, width: 1.5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _s(ai['title']),
                  style: TextStyle(
                    color: primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _s(ai['text']),
                  style: TextStyle(
                    color: web.text,
                    fontSize: 14,
                    height: 21 / 14,
                  ),
                ),
              ],
            ),
          ),
        if (!modern)
          for (final g in _list(m['games'])) _GameCard(g: g),
        if (m['empty'] != null)
          Padding(
            key: const ValueKey('stats-empty'),
            padding: EdgeInsets.only(
              top: onChooseGame == null ? 60 : 12,
              bottom: 16,
            ),
            child: Column(
              children: [
                IonIcon(
                  'bar-chart-outline',
                  size: onChooseGame == null ? 64 : 30,
                  color: web.textSecondary,
                ),
                Text(
                  _s(m['empty']),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, color: web.textSecondary),
                ),
                if (onChooseGame != null) ...[
                  const SizedBox(height: 8),
                  OutlinedButton(
                    key: const ValueKey('stats-choose-game'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: onChooseGame,
                    child: Text(
                      L.t('auroraChooseGame'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

}

class _ProgressShopEntry extends StatelessWidget {
  const _ProgressShopEntry({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final web = WebTheme.of(context);
    final shape = BorderRadius.circular(16);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      child: Material(
        color: web.surface,
        shape: RoundedRectangleBorder(
          borderRadius: shape,
          side: BorderSide(color: web.border),
        ),
        child: InkWell(
          key: const ValueKey('progress-shop-entry'),
          borderRadius: shape,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
            child: Row(children: [
              const Image(
                image: AssetImage('assets/aurora_game_chrome/home_icons_approved/shop.png'),
                width: 34,
                height: 34,
                excludeFromSemantics: true,
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(
                L.t('shop'),
                style: TextStyle(color: web.text, fontSize: 16, fontWeight: FontWeight.w800),
              )),
              Icon(
                Directionality.of(context) == TextDirection.rtl ? Icons.chevron_left : Icons.chevron_right,
                color: web.text,
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard({required this.g, this.modern = false});
  final _M g;
  final bool modern;

  @override
  Widget build(BuildContext context) {
    final web = WebTheme.of(context);
    final grad = [
      for (final c in (g['gradient'] as List? ?? const [])) cssColor(c),
    ];
    final spark = _map(g['spark']);
    return ClipRRect(
      key: ValueKey('stats-game-${g['id']}'),
      borderRadius: BorderRadius.circular(16),
      child: DecoratedBox(
        decoration: modern ? progressSurface(context) : ChromeArt.aurora(context)
            ? ChromeArt.panel(context)
            : const BoxDecoration(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: !ChromeArt.aurora(context) && grad.length >= 2
                    ? LinearGradient(colors: grad)
                    : null,
              ),
              child: Row(
                children: [
                  IonIcon(
                    _s(g['icon']),
                    size: 24,
                    color: ChromeArt.aurora(context) ? web.text : Colors.white,
                  ),
                  Flexible(
                    child: Text(
                      _s(g['name']),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: ChromeArt.aurora(context)
                            ? web.text
                            : Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.all(16),
              color: ChromeArt.aurora(context)
                  ? Colors.transparent
                  : web.surface,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    // Колонки сверху, как у веба (`statRow` — ряд с растяжением): подпись в две строки не сдвигает соседей вниз.
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final r in _list(g['stats']))
                        Expanded(
                          child: Column(
                            children: [
                              Text(
                                _s(r['label']),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: web.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _s(r['value']),
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: web.text,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  if (spark.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      _s(spark['caption']),
                      style: TextStyle(fontSize: 12, color: web.textSecondary),
                    ),
                    const SizedBox(height: 6),
                    SizedBox(
                      height: 26,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (final (i, b) in _list(
                            spark['bars'],
                          ).indexed) ...[
                            if (i > 0) const SizedBox(width: 2),
                            Expanded(
                              child: Opacity(
                                opacity: _d(b['op'], 1).clamp(0, 1),
                                child: Container(
                                  height: _d(b['h'], 5),
                                  decoration: BoxDecoration(
                                    color: cssColor(spark['color']),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _s(spark['older']),
                          style: TextStyle(
                            fontSize: 10,
                            color: web.textSecondary,
                          ),
                        ),
                        Flexible(
                          child: Text(
                            _s(spark['numbers']),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 10,
                              color: web.textSecondary,
                            ),
                          ),
                        ),
                        Text(
                          _s(spark['newer']),
                          style: TextStyle(
                            fontSize: 10,
                            color: web.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _History extends StatelessWidget {
  const _History({
    required this.m,
    required this.primary,
    required this.act,
    required this.onTab,
  });
  final _M m;
  final Color primary;
  final void Function(String, [List<Object?>]) act;
  final ValueChanged<String> onTab;

  @override
  Widget build(BuildContext context) {
    final web = WebTheme.of(context);
    final h = _map(m['history']);
    if (h['kind'] != 'days') {
      return ProgressEntryList(
        key: const ValueKey('stats-history'),
        padding: _scrollPad(context),
        children: [
          Padding(
            key: ValueKey('stats-history-${h['kind']}'),
            padding: const EdgeInsets.only(top: 60, bottom: 16),
            child: Column(
              children: [
                IonIcon(_s(h['icon']), size: 64, color: web.textSecondary),
                const SizedBox(height: 12),
                Text(
                  _s(h['title']),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: web.text,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _s(h['hint']),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, color: web.textSecondary),
                ),
                const SizedBox(height: 18),
                GestureDetector(
                  key: const ValueKey('stats-history-cta'),
                  onTap: () => h['action'] == 'scopeAll'
                      ? act('scope', [true])
                      : onTab('/'),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    decoration: BoxDecoration(
                      color: primary,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _s(h['cta']),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }
    return ProgressEntryList(
      key: const ValueKey('stats-history'),
      padding: _scrollPad(context),
      children: [
        for (final day in _list(h['days']))
          Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _s(day['label']),
                  style: TextStyle(
                    color: web.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                for (final e in _list(day['entries']))
                  Semantics(
                    label: _s(e['label']),
                    excludeSemantics: true,
                    container: true,
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        border: Border(bottom: BorderSide(color: web.border)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: cssColor(e['color']),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Center(
                              child: IonIcon(
                                _s(e['icon']),
                                size: 18,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _s(e['name']),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: web.text,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 1),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 2,
                                  children: [
                                    Text(
                                      _s(e['verdict']),
                                      style: TextStyle(
                                        color: cssColor(
                                          e['verdictColor'],
                                          web.textSecondary,
                                        ),
                                        fontSize: 12,
                                      ),
                                    ),
                                    if (e['level'] != null) ...[
                                      Text(
                                        '· ${e['level']}',
                                        style: TextStyle(
                                          color: web.textSecondary,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                _s(e['value']),
                                style: TextStyle(
                                  color: web.text,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              Text(
                                _s(e['time']),
                                style: TextStyle(
                                  color: web.textSecondary,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        if (h['tail'] != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              _s(h['tail']),
              textAlign: TextAlign.center,
              style: TextStyle(color: web.textSecondary, fontSize: 12),
            ),
          ),
      ],
    );
  }
}
