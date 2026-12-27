import 'package:flutter/material.dart';

import 'main_tab_backdrop.dart';

import 'catalog.dart';
import 'design_template.dart';
import 'catalog_kit.dart';
import 'catalog_options.dart';
import 'playlist_fields.dart';
import 'profile_catalog_playlist.dart';
import 'game_tile.dart';
import 'hub_art.dart';
import 'hub_mode_home.dart';
import 'hub_mode_picker.dart';
import 'hub_screen.dart';
import 'profile_order.dart';
import 'playing_affinity.dart';
import 'l10n.dart';
import 'profiles.dart';
import 'recent_plays.dart';
import 'shared_state.dart';
import 'standalone_game_homes.dart';
import 'tab_chrome.dart';
import 'web_theme.dart';

/// ВКЛАДКА «ИГРЫ» НА FLUTTER — ПЛИТКИ ВЕБА, ПОИСК НАД НИМИ, ФИЛЬТР ПОД ПОИСКОМ (задачи 99628ecf, de8ac1eb).
///
/// 📍 Решение Дениса 04.10.2026 (99628ecf) и правило 4e679f41: по умолчанию — цветные двухколоночные
/// плитки старого веба (`app/games.tsx` → `CategorySections` → `GameCard`, перенос — [GameTile]);
/// поиск прямо НАД развилками, фильтр ПОД ним; строки найденных игр — только при непустом запросе или
/// фильтре, в том же окне; очистка и «Все игры» возвращают плитки. Первая редакция (#207, 02.10) рисовала
/// постоянные строки на отдельном экране — это и было названо несогласованным упрощением.
///
/// Экран живёт ВКЛАДКОЙ нативной оболочки ([embedded]): своей верхней панели нет, нижние вкладки на
/// месте, игру открывает оболочка ([onOpen]). Отдельным экраном (без [embedded]) — только в пробах.
///
/// Разделы по умолчанию — ровно список профиля: его считает веб той же функцией, что рисует свою
/// вкладку (`hubVisibility().catalog`, ключ [HubScreen.visibleKey]). Поиск и фильтр — по ВСЕМ играм,
/// включая карточки за развилками ([Catalog.entries]) — решение Дениса 01.10.
class CatalogScreen extends StatefulWidget {
  const CatalogScreen({
    super.key,
    required this.state,
    this.catalog,
    this.initialQuery = '',
    this.initialFilter,
    this.embedded = false,
    this.onOpen,
    this.standaloneGameHomes = false,
  });

  final SharedState state;
  final String initialQuery;

  /// Фильтр при открытии — `?filter=hubs` от «Все развилки ›» Главной.
  final CatalogFilter? initialFilter;

  /// Готовый каталог — для проб; в приложении грузится из ассетов.
  final Catalog? catalog;

  /// Вкладка оболочки: с закреплённым поиском под верхней панелью.
  final bool embedded;

  /// Кто открывает игру. Нет — экран снимается и отдаёт маршрут наверх ([HubCardTap]).
  final void Function(String route)? onOpen;
  final bool standaloneGameHomes;

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  CatalogKit? _kit;
  Catalog? get _catalog => _kit?.catalog;
  String _query = '';
  CatalogFilter? _filter;
  bool _deepLinkFilter = false;
  final _search = TextEditingController();
  final _list = ScrollController();
  bool _openingSetup = false;
  ({String profile, String? sessions, String? launches, String? playlist})? _usage;

  void _onHistory() {
    final s = widget.state;
    final next = (
      profile: s.activeProfile,
      sessions: s.get('psygames_sessions'),
      launches: s.get('psygames_play_affinity_v1_${s.activeProfile}'),
      playlist: s.get(PlaylistFields.storageKey),
    );
    if (next == _usage) return;
    _usage = next;
    if (mounted) setState(() {});
  }

  // Заголовки групп в списке фильтра — неактивные строки со своими значениями: у
  // выпадающего списка значение каждой строки обязано быть единственным.
  static const _sectionsHeader = CatalogFilter.section('#sections');
  static const _skillsHeader = CatalogFilter.skill('#skills');

  @override
  void initState() {
    super.initState();
    _query = widget.initialQuery.trim();
    _filter = widget.initialFilter;
    _deepLinkFilter = _filter != null;
    _search.text = _query;
    widget.state.writes.addListener(_onHistory);
    _boot();
  }

  @override
  void dispose() {
    widget.state.writes.removeListener(_onHistory);
    _search.dispose();
    _list.dispose();
    super.dispose();
  }

  Future<void> _boot() async {
    final kit = await CatalogKit.load(catalog: widget.catalog);
    if (Profiles.current.publicGameCount == 0) await Profiles.load();
    if (!mounted) return;
    setState(() => _kit = kit);
  }

  /// Одно число на всё приложение: настройки, магазины и сайт называют `PUBLIC_GAME_COUNT`
  /// (04.11: шапка считала записи каталога — 146 при 131 везде). Без profiles.json — по каталогу.
  int _gamesAndModes(Catalog c) {
    final n = Profiles.current.publicGameCount;
    return n > 0 ? n : c.entries.where((e) => !e.hub).length;
  }

  ({Set<String>? games, Map<String, int> hubCount}) _visible() =>
      _kit!.visible(widget.state);

  bool get _profileOnly =>
      widget.embedded && CatalogOptions.profileOnly(widget.state);
  ProfileCatalogPlaylist? get _playlist => _profileOnly
      ? ProfileCatalogPlaylist.read(widget.state, _catalog)
      : null;
  CatalogOrder get _order => widget.embedded
      ? CatalogOptions.order(widget.state)
      : CatalogOrder.recommended;
  bool get _listView {
    if (!widget.embedded) return false;
    final chosen = widget.state.get(CatalogOptions.key(widget.state, 'view'));
    return chosen == 'list';
  }

  Future<void> _saveOption(String key, String value) async {
    await widget.state.set(CatalogOptions.key(widget.state, key), value);
    if (mounted) setState(() {});
  }

  String? _iconFile(CatalogEntry e) => _kit!.iconFile(e);

  Future<void> _open(CatalogEntry e, {String? selectedRoute}) async {
    if (widget.embedded && e.hub) {
      final uri = Uri.parse(e.route);
      _openRoute(
        uri
            .replace(
              queryParameters: {
                ...uri.queryParameters,
                CatalogOptions.orderParam: _order.name,
                if (_profileOnly) CatalogOptions.profileParam: '1',
              },
            )
            .toString(),
      );
      return;
    }
    final launch = selectedRoute ?? _playlist?.launchFor(e.route) ?? e.route;
    if (!widget.standaloneGameHomes ||
        e.hub ||
        !(StandaloneGameHomes.all.contains(e.route) ||
            StandaloneGameHomes.isTathamCard(e.route))) {
      _openRoute(launch);
      return;
    }
    if (_openingSetup) return;
    _openingSetup = true;
    try {
      Map<String, dynamic> art = const {};
      try {
        art = await HubArt.load();
      } catch (_) {
        // A missing art index must not remove an entry point.
      }
      if (!mounted) return;
      final result = await Navigator.of(context).push<HubModeHomeChoice>(
        MaterialPageRoute(
          builder: (context) => HubModeHome(
            state: widget.state,
            mode: (
              route: e.route,
              name: e.name,
              description: e.desc,
              art: HubArt.resolve(
                art,
                e.route == StandaloneGameHomes.puzzleAlias
                    ? '${StandaloneGameHomes.puzzleAlias}?mode=${StandaloneGameHomes.puzzleAliasMode}'
                    : e.route,
                Theme.of(context).brightness,
              ),
              icon: hubIcon(e.icon),
              level: null,
              levelKey: StandaloneGameHomes.levelKey(e.route),
            ),
          ),
        ),
      );
      if (!mounted || result == null) return;
      if (result.tab case final tab?) {
        _openRoute(tab);
      } else {
        final uri = Uri.parse(launch);
        _openRoute(
          uri
              .replace(
                queryParameters: {...uri.queryParameters, ...result.params},
              )
              .toString(),
        );
      }
    } finally {
      _openingSetup = false;
    }
  }

  void _openRoute(String route) {
    final open = widget.onOpen;
    if (open != null) {
      open(route);
    } else {
      Navigator.of(context).pop(HubCardTap(route));
    }
  }

  bool get _searching => _query.trim().isNotEmpty || _filter != null;

  @override
  Widget build(BuildContext context) {
    final c = _catalog;
    final playlist = _playlist;
    final web = WebTheme.of(context);
    final body = c == null
        ? const Center(child: CircularProgressIndicator())
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.embedded && !_aurora)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                  child: Text(
                    L.t('tabGames'),
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: web.text,
                    ),
                  ),
                ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  widget.embedded && !_aurora ? 0 : 8,
                  16,
                  8,
                ),
                child: _searchBox(context),
              ),
              Expanded(
                child: ListView(
                  key: const ValueKey('catalog-list'),
                  controller: _list,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [
                    if (playlist == null && _query.trim().isEmpty &&
                        (widget.embedded || _filter == null))
                      RecentPlaysStrip(
                        key: const ValueKey('catalog-recently-played'),
                        games: RecentPlays.read(widget.state, c).latest,
                        kit: _kit!,
                        onOpen: _openRoute,
                      ),
                    if (widget.embedded)
                      _catalogToolbar(c)
                    else
                      _filterField(c),
                    const SizedBox(height: 12),
                    KeyedSubtree(
                      key: ValueKey((
                        widget.state.activeProfile,
                        _order,
                        _listView,
                        _profileOnly,
                        _filter,
                        _query,
                      )),
                      child:
                          (widget.embedded
                              ? _query.trim().isNotEmpty || _deepLinkFilter
                              : _searching)
                          ? _flat(c)
                          : playlist != null && _filter == null
                          ? _playlistSections(c, playlist)
                          : _sections(c),
                    ),
                  ],
                ),
              ),
            ],
          );
    // Вкладка без своего Scaffold — поле ввода всё равно обязано стоять на Material.
    if (widget.embedded) {
      return Material(
        color: MainTabBackdrop.surfaceOf(context),
        child: WebTheme.textDefaults(
          context,
          _aurora && c != null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AuroraTabHeader(
                      key: const ValueKey('catalog-aurora-header'),
                      route: '/games',
                      title: L.t('tabGames'),
                      subtitle: L
                          .t('catalogGamesModes')
                          .replaceAll('{n}', '${_gamesAndModes(c)}'),
                      subtitleKey: const ValueKey('catalog-count'),
                      settingsKey: const ValueKey('catalog-settings'),
                      onOpen: widget.onOpen,
                    ),
                    Expanded(child: body),
                  ],
                )
              : body,
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(L.t('tabGames'))),
      body: body,
    );
  }

  Widget _searchBox(BuildContext context) => TextField(
    key: const ValueKey('catalog-search'),
    controller: _search,
    style: WebTheme.fieldText(context),
    textInputAction: TextInputAction.search,
    decoration: WebTheme.field(
      context,
      hint: L.t('catalogSearch'),
      suffix: _query.isEmpty
          ? null
          : IconButton(
              key: const ValueKey('catalog-search-clear'),
              tooltip: L.t('clear'),
              icon: Icon(
                Icons.close,
                color: WebTheme.of(context).textSecondary,
              ),
              onPressed: () {
                _search.clear();
                _changeQuery('');
              },
            ),
    ),
    onChanged: _changeQuery,
  );

  void _changeQuery(String value) {
    if (_query == value) return;
    // The pinned field can be changed even deep down the catalogue. Show
    // the first match instead of keeping the scroll offset of the old list.
    if (_list.hasClients) _list.jumpTo(0);
    setState(() => _query = value);
  }

  bool get _aurora =>
      Theme.of(context).extension<UiTemplateTheme>()?.template ==
      UiTemplate.aurora;

  Widget _menuFace({String? label, IconData? icon}) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: WebTheme.of(context).surface,
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(11),
      ),
      child: SizedBox(
        height: 44,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 4,
            children: [
              if (icon != null) Icon(icon, size: 16),
              if (label != null)
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium,
                  ),
                ),
              const Icon(Icons.expand_more, size: 14),
            ],
          ),
        ),
      ),
    );
  }

  PopupMenuItem<T> _choice<T>(T value, String title, bool selected) =>
      PopupMenuItem<T>(
        value: value,
        child: Row(
          children: [
            SizedBox(
              width: 24,
              child: selected ? const Icon(Icons.check, size: 18) : null,
            ),
            const SizedBox(width: 8),
            Flexible(child: Text(title)),
          ],
        ),
      );

  Widget _catalogToolbar(Catalog c) {
    final scope = _profileOnly;
    final filter = _filter;
    final scopeLabel = filter == null
        ? (scope ? L.t('catalogProfileScope') : L.t('allGames'))
        : filter.value == CatalogFilter.hubsValue
        ? L.t('allForks')
        : filter.skill
        ? skillTitle(filter.value)
        : _kit!.category(filter.value)?.title ?? L.t('allGames');
    final sortLabels = {
      CatalogOrder.recent: (
        L.t('catalogSortRecent'),
        L.t('catalogSortRecentShort'),
      ),
      CatalogOrder.alphabet: (
        L.t('catalogSortAlphabet'),
        L.t('catalogSortAlphabetShort'),
      ),
      CatalogOrder.frequent: (
        L.t('catalogSortFrequent'),
        L.t('catalogSortFrequentShort'),
      ),
      CatalogOrder.recommended: (
        L.t('catalogSortRecommended'),
        L.t('catalogSortRecommendedShort'),
      ),
    };
    final sortLabel = sortLabels[_order]!;
    final viewLabel = _listView
        ? L.t('catalogListView')
        : L.t('catalogGridView');
    return Row(
      key: const ValueKey('catalog-toolbar'),
      spacing: 6,
      children: [
        Expanded(
          flex: 10,
          child: PopupMenuButton<(bool, CatalogFilter?)>(
            key: const ValueKey('catalog-filter'),
            tooltip: L.t('catalogFilter'),
            position: PopupMenuPosition.under,
            popUpAnimationStyle: AnimationStyle.noAnimation,
            onSelected: (choice) async {
              setState(() {
                _filter = choice.$2;
                _deepLinkFilter = false;
              });
              await _saveOption('scope', choice.$1 ? 'profile' : 'all');
            },
            itemBuilder: (_) => [
              _choice<(bool, CatalogFilter?)>(
                (false, null),
                L.t('allGames'),
                !scope && filter == null,
              ),
              _choice<(bool, CatalogFilter?)>(
                (true, null),
                L.t('catalogProfileScope'),
                scope && filter == null,
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: (scope, const CatalogFilter.hubs()),
                child: Text(L.t('allForks')),
              ),
              for (final category in c.categories)
                PopupMenuItem(
                  value: (scope, CatalogFilter.section(category.id)),
                  child: Text(category.title),
                ),
              const PopupMenuDivider(),
              for (final skill in c.skills)
                PopupMenuItem(
                  value: (scope, CatalogFilter.skill(skill)),
                  child: Text(skillTitle(skill)),
                ),
            ],
            child: _menuFace(label: scopeLabel),
          ),
        ),
        Expanded(
          flex: 12,
          child: PopupMenuButton<CatalogOrder>(
            key: const ValueKey('catalog-sort'),
            tooltip: "${L.t('catalogSort')}: ${sortLabel.$1}",
            position: PopupMenuPosition.under,
            popUpAnimationStyle: AnimationStyle.noAnimation,
            onSelected: (order) => _saveOption('order', order.name),
            itemBuilder: (_) => [
              for (final order in CatalogOrder.values)
                _choice(order, sortLabels[order]!.$1, order == _order),
            ],
            child: _menuFace(label: sortLabel.$2, icon: Icons.swap_vert),
          ),
        ),
        SizedBox(
          width: 52,
          child: PopupMenuButton<bool>(
            key: const ValueKey('catalog-view'),
            tooltip: "${L.t('catalogView')}: $viewLabel",
            position: PopupMenuPosition.under,
            popUpAnimationStyle: AnimationStyle.noAnimation,
            onSelected: (list) => _saveOption('view', list ? 'list' : 'grid'),
            itemBuilder: (_) => [
              _choice(false, L.t('catalogGridView'), !_listView),
              _choice(true, L.t('catalogListView'), _listView),
            ],
            child: _menuFace(
              icon: _listView ? Icons.view_list_outlined : Icons.grid_view,
            ),
          ),
        ),
      ],
    );
  }

  /// «Аврора» (лист 01/02 Codex): фильтр — строка чипов вместо выпадающего списка. Те же
  /// варианты: все игры, все развилки, разделы; навыки — последним чипом, открывает список.
  Widget _auroraChips(Catalog c) {
    Widget chip(String key, String label, CatalogFilter? value) => Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        key: ValueKey(key),
        label: Text(label),
        selected: _filter == value,
        showCheckmark: false,
        onSelected: (_) => setState(() => _filter = value),
      ),
    );
    final skillOn = _filter?.skill == true;
    return Semantics(
      label: L.t('catalogFilter'),
      child: SizedBox(
        key: const ValueKey('catalog-filter'),
        height: 48,
        // Навыки — справа и всегда на виду: в конце длинной строки чипов их бы не нашли.
        child: Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    chip('catalog-chip-all', L.t('allGames'), null),
                    chip(
                      'catalog-chip-hubs',
                      L.t('allForks'),
                      const CatalogFilter.hubs(),
                    ),
                    for (final cat in c.categories)
                      chip(
                        'catalog-chip-${cat.id}',
                        cat.title,
                        CatalogFilter.section(cat.id),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 4),
            ChoiceChip(
              key: const ValueKey('catalog-chip-skills'),
              label: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 120),
                child: Text(
                  skillOn ? skillTitle(_filter!.value) : L.t('catalogBySkill'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              selected: skillOn,
              showCheckmark: false,
              avatar: const Icon(Icons.tune, size: 18),
              onSelected: (_) async {
                final picked = await showModalBottomSheet<CatalogFilter>(
                  context: context,
                  showDragHandle: true,
                  builder: (context) => SafeArea(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final sk in c.skills)
                          ListTile(
                            key: ValueKey('catalog-skill-$sk'),
                            title: Text(skillTitle(sk)),
                            onTap: () =>
                                Navigator.of(context)
                                    .pop(CatalogFilter.skill(sk)),
                          ),
                      ],
                    ),
                  ),
                );
                if (picked != null && mounted) setState(() => _filter = picked);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterField(Catalog c) {
    if (Theme.of(context).extension<UiTemplateTheme>()?.template ==
        UiTemplate.aurora) {
      return _auroraChips(c);
    }
    Widget header(String text) => Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.6,
        color: Theme.of(context).colorScheme.primary,
      ),
    );
    // Подписи над полем нет (рисунок поля веба); что это фильтр, экранный чтец слышит меткой.
    return Semantics(
      label: L.t('catalogFilter'),
      child: DropdownButtonFormField<CatalogFilter?>(
        key: const ValueKey('catalog-filter'),
        initialValue: _filter,
        isExpanded: true,
        decoration: WebTheme.field(context),
        dropdownColor: WebTheme.of(context).surface,
        style: WebTheme.fieldText(context),
        iconEnabledColor: WebTheme.of(context).textSecondary,
        items: [
          DropdownMenuItem<CatalogFilter?>(
            value: null,
            child: Text(L.t('allGames')),
          ),
          DropdownMenuItem<CatalogFilter?>(
            value: const CatalogFilter.hubs(),
            child: Text(L.t('allForks')),
          ),
          DropdownMenuItem<CatalogFilter?>(
            value: _sectionsHeader,
            enabled: false,
            child: header(L.t('catalogBySection')),
          ),
          for (final cat in c.categories)
            DropdownMenuItem<CatalogFilter?>(
              value: CatalogFilter.section(cat.id),
              child: Row(
                children: [
                  Container(width: 4, height: 16, color: Color(cat.color)),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(cat.title, overflow: TextOverflow.ellipsis),
                  ),
                ],
              ),
            ),
          DropdownMenuItem<CatalogFilter?>(
            value: _skillsHeader,
            enabled: false,
            child: header(L.t('catalogBySkill')),
          ),
          for (final s in c.skills)
            DropdownMenuItem<CatalogFilter?>(
              value: CatalogFilter.skill(s),
              child: Text(skillTitle(s), overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (v) => setState(() => _filter = v),
      ),
    );
  }

  Widget _playlistSections(Catalog c, ProfileCatalogPlaylist playlist) {
    final kit = _kit!;
    final ranking = CatalogRanking(widget.state, c);
    final hubMembers = [
      for (final hub in c.games.where((e) => e.hub))
        (hub: hub, members: kit.members(hub.route)),
    ];
    Widget stage(String title, List<String> routes) {
      final groups = <String, List<({String route, CatalogEntry card})>>{};
      for (final route in routes) {
        final card = ProfileCatalogPlaylist.entryFor(c, route);
        if (card == null) continue;
        final hub = card.hubRoute ??
            hubMembers.where((h) => h.members.contains(card.route)).firstOrNull?.hub.route;
        final label = hub == null
            ? kit.category(card.category ?? '')?.title ?? L.t('tabGames')
            : kit.byRoute(hub)?.name ?? L.t('tabGames');
        (groups[label] ??= []).add((route: route, card: card));
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          for (final group in ranking.sort(
            groups.entries.toList(),
            _order,
            title: (g) => g.key,
            routes: (g) => g.value.map((x) => x.card.route),
          ))
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(group.key, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 6),
                  ..._playlistCards(kit, ranking, group.value),
                ],
              ),
            ),
        ],
      );
    }

    return Column(
      key: const ValueKey('catalog-profile-playlist'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KeyedSubtree(
          key: const ValueKey('catalog-playlist-start'),
          child: stage(L.t('catalogPlaylistStart'), playlist.start),
        ),
        if (playlist.next.isNotEmpty) ...[
          const SizedBox(height: 20),
          KeyedSubtree(
            key: const ValueKey('catalog-playlist-next'),
            child: stage(L.t('catalogPlaylistNext'), playlist.next),
          ),
        ],
      ],
    );
  }

  List<Widget> _playlistCards(
    CatalogKit kit,
    CatalogRanking ranking,
    List<({String route, CatalogEntry card})> entries,
  ) {
    final sorted = ranking.sort(
      entries, _order, title: (x) => x.card.name, routes: (x) => [x.card.route],
    );
    if (_listView) {
      return [
        for (final item in sorted)
          _row(item.card, selectedRoute: item.route),
      ];
    }
    return [
      CatalogKit.grid(
        context,
        [
          for (final item in sorted)
            (_) => kit.tile(
              widget.state, item.card, hubCount: const {},
              title: _playlistName(item.card, item.route),
              onTap: () => _open(item.card, selectedRoute: item.route),
            ),
        ],
        keys: [for (final item in sorted) ValueKey('catalog-playlist-item-${item.route}')],
      ),
    ];
  }

  String _playlistName(CatalogEntry card, String? route) =>
      route == '/games/picture-pairs?pairsMode=kids'
          ? '${card.name} · ${L.t('pairsModeKids')}'
          : card.name;

  /// Без поиска — разделы веба плитками: развилки первыми, потом одиночные, в порядке `GAMES`.
  Widget _sections(Catalog c) {
    final v = _visible();
    final profile = ProfileSelection(widget.state, c);
    final profileOnly = _profileOnly;
    final members = {
      for (final hub in c.games.where((g) => g.hub))
        hub.route: {
          for (final route in _kit!.members(hub.route))
            if (!profileOnly ||
                profile.includes(route, _kit!.byRoute(route)?.id))
              route,
        },
    };
    final shown = [
      for (final entry in c.sectionGames(v.games))
        if ((!profileOnly ||
                (entry.hub
                    ? (members[entry.route]?.isNotEmpty ?? false)
                    : profile.includes(entry.route, entry.id))) &&
            (_filter == null ||
                _filter!.accepts(entry) ||
                entry.hub &&
                    _filter!.skill &&
                    (members[entry.route]?.any(
                          (route) =>
                              _kit!.byRoute(route)?.skillKey == _filter!.value,
                        ) ??
                        false)))
          entry,
    ];
    if (shown.isEmpty) return _empty();
    final hubCount = profileOnly
        ? {for (final item in members.entries) item.key: item.value.length}
        : v.hubCount;
    final preferredHubs = ProfileOrder.hubs(widget.state.activeProfile);
    final preferredGames = ProfileOrder.rankedGames(widget.state.activeProfile);
    final affinity = PlayingAffinity.from(widget.state);
    final hubScores = affinity.hubs(c);
    int activity(CatalogEntry e) =>
        e.hub ? (hubScores[e.route] ?? 0) : affinity.score(e.route, e.id);
    final preferredCategories = [
      for (final route in preferredHubs)
        for (final g in shown)
          if (g.hub && g.route == route) ?g.category,
    ];
    final baselineCategories = PlayingAffinity.promote(
      ProfileOrder.first(c.categories, preferredCategories, (cat) => cat.id),
      (cat) => shown
          .where((e) => e.category == cat.id)
          .fold(0, (int top, e) => activity(e) > top ? activity(e) : top),
    );
    List<CatalogEntry> baselineGames(String id) => PlayingAffinity.promote([
      ...ProfileOrder.first(
        shown.where((g) => g.category == id && g.hub).toList(),
        preferredHubs,
        (card) => card.route,
      ),
      ...ProfileOrder.first(
        shown.where((g) => g.category == id && !g.hub).toList(),
        preferredGames,
        (card) => card.route,
      ),
    ], activity);
    final order = _order;
    final ranking = CatalogRanking(widget.state, c);
    Iterable<String> routes(CatalogEntry entry) =>
        entry.hub ? (members[entry.route] ?? const <String>{}) : [entry.route];
    final categories = ranking.sort(
      baselineCategories,
      order,
      title: (cat) => cat.title,
      routes: (cat) => shown.where((e) => e.category == cat.id).expand(routes),
    );
    final byCategory = {
      for (final cat in categories)
        cat.id: ranking.sort(
          baselineGames(cat.id),
          order,
          title: (g) => g.name,
          routes: routes,
        ),
    };
    var entryIndex = 0;
    final entryOrder = <CatalogEntry, int>{
      for (final cat in categories)
        for (final g in byCategory[cat.id]!) g: entryIndex++,
    };
    return Column(
      key: const ValueKey('catalog-sections'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final cat in categories)
          if (byCategory[cat.id]!.isNotEmpty)
            Padding(
              key: ValueKey('catalog-group-${cat.id}'),
              // Раздел — отступ 24 снизу (`CategorySections`, styles.section).
              padding: const EdgeInsets.only(bottom: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _sectionHeader(cat, byCategory[cat.id]!.length),
                  if (_listView)
                    for (final entry in byCategory[cat.id]!)
                      _row(entry, hubCount: hubCount[entry.route])
                  else
                    _grid(byCategory[cat.id]!, hubCount, entryOrder),
                ],
              ),
            ),
      ],
    );
  }

  /// Сетка веба — общая с Главной ([CatalogKit.grid]).
  Widget _grid(
    List<CatalogEntry> games,
    Map<String, int> hubCount,
    Map<CatalogEntry, int> entryOrder,
  ) => CatalogKit.grid(
    context,
    [
      for (final g in games)
        (_) => CatalogTileEntry(
          index: entryOrder[g] ?? 6,
          child: _kit!.tile(
            widget.state,
            g,
            hubCount: hubCount,
            onTap: () => _open(g),
          ),
        ),
    ],
    keys: [for (final g in games) ValueKey('catalog-tile-${g.route}')],
  );

  Widget _sectionHeader(CatalogCategory cat, int count) =>
      CatalogKit.sectionHeader(
        context,
        cat,
        count,
        key: ValueKey('catalog-section-${cat.id}'),
      );

  /// Поиск или фильтр — строки найденного по алфавиту, по ВСЕМ играм, в том же окне.
  Widget _flat(Catalog c) {
    final profile = ProfileSelection(widget.state, c);
    final sorted =
        c
            .find(_query, _filter)
            .where(
              (entry) =>
                  !_profileOnly ||
                  (entry.hub
                      ? _kit!
                            .members(entry.route)
                            .any(
                              (route) => profile.includes(
                                route,
                                _kit!.byRoute(route)?.id,
                              ),
                            )
                      : profile.includes(entry.route, entry.id)),
            )
            .toList()
          ..sort((a, b) {
            final rank = c.searchRank(a, _query)!.compareTo(c.searchRank(b, _query)!);
            return rank == 0 ? a.name.toLowerCase().compareTo(b.name.toLowerCase()) : rank;
          });
    var found = sorted;
    if (_query.trim().isEmpty && _filter?.value == CatalogFilter.hubsValue) {
      final scores = PlayingAffinity.from(widget.state).hubs(c);
      found = PlayingAffinity.promote(
        ProfileOrder.first(
          sorted,
          ProfileOrder.hubs(widget.state.activeProfile),
          (card) => card.route,
        ),
        (card) => scores[card.route] ?? 0,
      );
    }
    if (found.isEmpty) return _empty();
    final counts = _visible().hubCount;
    return Column(
      key: const ValueKey('catalog-flat'),
      children: [
        for (final e in found)
          _row(e, hubCount: e.hub ? counts[e.route] : null),
      ],
    );
  }

  Widget _empty() => Padding(
    key: const ValueKey('catalog-nothing'),
    padding: const EdgeInsets.all(24),
    child: Text(L.t('catalogNothing'), textAlign: TextAlign.center),
  );

  Widget _row(CatalogEntry e, {int? hubCount, String? selectedRoute}) {
    final scheme = Theme.of(context).colorScheme;
    final file = _iconFile(e);
    final skill = e.skillKey == null ? '' : L.t(e.skillKey!);
    return Card(
      key: ValueKey('catalog-list-item-${selectedRoute ?? e.route}'),
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        key: ValueKey('catalog-row-${e.route}'),
        leading: file != null
            ? ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.asset(
                  'assets/game_icons/$file',
                  width: 40,
                  height: 40,
                  fit: BoxFit.cover,
                  excludeFromSemantics: true,
                ),
              )
            : CircleAvatar(
                backgroundColor: scheme.secondaryContainer,
                child: Icon(
                  hubIcon(e.icon),
                  color: scheme.onSecondaryContainer,
                ),
              ),
        title: Text(
          _playlistName(e, selectedRoute ?? _playlist?.launchFor(e.route)),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          [
            if (skill.isNotEmpty && !e.hub) skill,
            if (e.desc.isNotEmpty) e.desc,
          ].join(' · '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: hubCount == null
            ? const Icon(Icons.chevron_right)
            : Chip(
                key: ValueKey('catalog-hubcount-${e.route}'),
                label: Text('$hubCount'),
                visualDensity: VisualDensity.compact,
              ),
        onTap: () => _open(e, selectedRoute: selectedRoute),
      ),
    );
  }
}
