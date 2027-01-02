import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../games/sorting_workshop/registry.dart' show workshopByRoute;
import '../games/cats/one_map.dart';
import '../games/diogen/modal_catalog.dart';
import '../games/puzzles/ladder.dart' show PuzzleModes;
import '../games/puzzles/one_map.dart';
import '../games/runner/catalogue.dart'
    show runnerCardLevel, runnerCardTotal, runnerCardsOf;
import '../games/sudoku/modes.dart';
import '../games/sudoku/one_map.dart';
import 'aurora_glass.dart';
import 'catalog.dart';
import 'catalog_options.dart';
import 'chrome_art.dart';
import 'game_preset.dart';
import 'hub_art.dart';
import 'hub_family.dart';
import 'hub_start.dart';
import 'game_search_aliases.dart';
import 'hub_mode_home.dart';
import 'hub_mode_picker.dart';
import 'hub_setup_fields.dart';
import 'puzzle_cover_art.dart';
import 'native_tabs.dart';
import 'tab_chrome.dart';
import 'level_ladder.dart' show LevelStore;
import 'shared_level_store.dart';
import 'l10n.dart';
import 'profiles.dart';
import 'profile_order.dart';
import 'playing_affinity.dart';
import 'shared_state.dart';
import 'standalone_game_homes.dart';
import 'suite_switch.dart';
import 'web_theme.dart';

/// РАЗВИЛКА (хаб) — ОБЩИЙ ЭКРАН НА ВСЕ РАЗДЕЛЫ.
///
/// 🔴 ПОЧЕМУ ОБЩИЙ, А НЕ У КАЖДОГО СВОЙ. В доске переезда ЧЕТЫРНАДЦАТЬ строк с
/// хабами у шести разделов, и все они показывают одно и то же: заголовок
/// развилки и список карточек. Шесть своих копий разъехались бы за неделю —
/// ровно поэтому в вебе тоже один `HubScreen` на все развилки.
///
/// 🔴 СОДЕРЖИМОЕ — ДАННЫМИ. Карточки лежат в `assets/hubs.json` (выгружены из
/// `src/constants/hubContents.ts` вместе с русскими подписями). Свой список в
/// коде значил бы второй реестр, который начнёт отставать от первого молча.
///
/// ⚠️ ЧЕГО ЗДЕСЬ НЕТ: отбора по профилю. В нативной половине профилей пока нет;
/// когда появятся — считать отбор ТАМ ЖЕ, где он считается в вебе.
class HubScreen extends StatefulWidget {
  /// Ключ общей памяти, куда веб кладёт состав развилок активного профиля
  /// (`frontend/src/services/hubVisibility.ts`, задача c86ddae6).
  static const visibleKey = 'psygames_hub_visible';

  const HubScreen({
    super.key,
    required this.state,
    required this.hubRoute,
    required this.icon,
    required this.gradient,
    this.header,
    this.heroAction,
    this.isNative,
    this.onCardTap,
    this.modeGroups = const [],
    this.families = const [],
    this.modeHomes = false,
    this.nativeModeSuites = const {},
    this.nativeModeSetupLevels = const {},
    this.nativeModeSetupExamples = const {},
    this.standaloneHomes = const {},
    this.pinnedTrail,
    this.additionalCards = const [],
    this.absorbedRoutes = const {},
    this.cardOrder = const [],
    this.moreTrails = const {},
  });

  final SharedState state;

  /// Маршрут развилки — ключ в `assets/hubs.json`, например `/games/sorting-hub`.
  final String hubRoute;
  final IconData icon;
  final List<Color> gradient;

  /// ЧТО ПОКАЗАТЬ НАД СПИСКОМ КАРТОЧЕК. Просьба раздела «Шахматы» 23.09.2026, и
  /// она не единичная: в вебе над выбором стоит ЗАРЯДКА раздела — карточка,
  /// которая ставит несколько упражнений подряд по их собственным лестницам.
  /// Такие есть у «Шахмат» (`ChessWarmup`) и у «Слов» (`WordsWarmup`).
  ///
  /// ⚠️ Без этого слота раздел вынужден либо писать свой экран развилки вместо
  /// общего — и тогда счёт «правок каркаса ноль» кончается, — либо включить
  /// перехват и молча отнять у человека рабочую зарядку. «Шахматы» выбрали
  /// третье: не включать маршрут и сказать об этом, что и правильно.
  final Widget? header;
  final Widget? heroAction;

  /// Перенесена ли игра на Flutter. Нужно только для подписи на карточке:
  /// открывает её в любом случае оболочка (см. [HubCardTap]).
  final bool Function(String route)? isNative;

  /// Optional legacy spatial-host receiver; normal hubs return [HubCardTap].
  final ValueChanged<String>? onCardTap;

  /// Optional groups for display only; launch and save identifiers stay on
  /// each original card. The same hub search also sees the nested modes.
  final List<HubModeGroup> modeGroups;

  /// Витрина из нескольких карточек-семей поверх прежних групп ([HubFamily]). Порядок карточек —
  /// порядок семей; семья из одной игры остаётся обычной карточкой. Игра, которой нет ни в одной
  /// семье, видна своей карточкой: забытая не пропадает.
  final List<HubFamily> families;
  final bool modeHomes;

  /// Families from the canonical suite registry whose members render their
  /// actual setup themselves. Used only when entering through this hub.
  final Set<String> nativeModeSuites;
  /// Opt-in for authored, ranked native suites; the suite registry still owns
  /// membership and profile visibility.
  final Map<String, int> nativeModeSetupLevels;
  final Map<String, Widget> nativeModeSetupExamples;

  /// Only the hub button uses these homes. The game routes still open
  /// directly from workouts, history, deep links and ladder crossovers.
  final Set<String> standaloneHomes;
  final HubCard? pinnedTrail;
  final List<HubCard> additionalCards;

  /// Игры, чьи уровни вошли в карту другой карточки раздела. Скрыты только
  /// здесь: состав тропы, зарядка и прямой адрес берут их как прежде.
  final Set<String> absorbedRoutes;

  /// Постоянный порядок карточек (адрес первой игры семьи): когда их мало,
  /// человек помнит место, и перестановка по игре только мешает.
  final List<String> cardOrder;

  /// Остальные тропы раздела: в шапке они стоят рядом с главной.
  final Set<String> moreTrails;

  @override
  State<HubScreen> createState() => _HubScreenState();
}

class HubModeGroup {
  const HubModeGroup(
    this.titleKey,
    this.routes, {
    this.extras = const [],
    this.modeLabels = const {},
    this.modePrefixes = const {},
    this.pickerProgression = const [],
    this.modeDescriptions = const {},
    this.modeDetails = const {},
    this.modeExamples = const {},
    this.previewAboveModes = false,
    this.previewRoutes,
    this.setupOnPlay = false,
    this.setupOnPlayRoutes = const {},
    this.showSetupShortcut = false,
    this.setupLevelLimits = const {},
    this.unrankedRoutes = const {},
    this.nativeHomes = false,
    this.nativeHomeRoutes = const {},
    this.art = const {},
    this.sections = const [],
  });
  final String titleKey;
  final List<String> routes;

  /// Разделы длинного списка режимов: по ним список отбирают и читают.
  final List<HubModeSection> sections;
  final List<HubCard> extras;
  final Map<String, String> modeLabels;
  final Map<String, String> modePrefixes;
  /// Optional pedagogical order, independent of the parent/card route.
  /// The first visible step is selected on a normal entry from the hub.
  final List<String> pickerProgression;
  final Map<String, String> modeDescriptions;

  /// Ключ словаря с 1–2 строками «чем вариант отличается» внутри семьи:
  /// наборы досок, размер, лесенка, управление (SDK-03). Правила внутри семьи
  /// одни — отличия правил здесь не выдумываются.
  final Map<String, String> modeDetails;

  /// Наглядный пример правила варианта (SDK-03, у «Небоскрёбов» — ряд 1→3→2).
  final Map<String, Widget> modeExamples;
  final bool previewAboveModes;
  /// Null keeps previews for every mode; a mixed family can opt in per mode.
  final Set<String>? previewRoutes;
  final bool setupOnPlay;
  final Set<String> setupOnPlayRoutes;
  final bool showSetupShortcut;
  /// Routes using the shared setup screen, with their authored level caps.
  final Map<String, int> setupLevelLimits;
  bool opensSetupOnPlay(String route) =>
      setupOnPlay || setupOnPlayRoutes.contains(route);
  final Set<String> unrankedRoutes;
  final bool nativeHomes;
  final Set<String> nativeHomeRoutes;
  final Map<String, String> art;
}

/// Раздел внутри карточки семьи: подпись и игры в нём.
class HubModeSection {
  const HubModeSection(this.titleKey, this.routes);

  final String titleKey;
  final List<String> routes;
}

/// Карточка развилки: куда ведёт, как называется, чем отличается.
class HubCard {
  const HubCard({
    required this.route,
    required this.icon,
    required this.nameKey,
    required this.descKey,
    required this.type,
    this.levelKey,
    this.coverAsset,
    this.standaloneOnly = false,
    this.prefixKey,
  });

  factory HubCard.fromJson(Map<String, dynamic> j) => HubCard(
    route: j['route'] as String,
    icon: j['icon'] as String? ?? 'apps',
    nameKey: j['nameKey'] as String? ?? '',
    descKey: j['descKey'] as String? ?? '',
    type: j['type'] as String?,
    levelKey: j['levelKey'] as String?,
    coverAsset: j['coverAsset'] as String?,
    standaloneOnly: j['standaloneOnly'] == true,
  );

  final String route;
  final String icon;

  /// 🔴 КЛЮЧИ СЛОВАРЯ, А НЕ ГОТОВЫЙ ТЕКСТ. До 23.09.2026 здесь лежали русские
  /// строки, и ВСЕ 13 развилок показывали один язык из двенадцати. Нашёл раздел
  /// «Судоку», и нашёл не гейтом: храповик зашитого текста смотрит КОД, а текст
  /// лежал в ДАННЫХ и проходил мимо него.
  final String nameKey;
  final String descKey;

  final String? type;

  /// Чем игра подписывает свой уровень, если это НЕ адрес карточки.
  /// Пусто — ключ берётся из адреса; расходятся три карточки из 113
  /// (замер 23.09.2026, см. `_boot`).
  final String? levelKey;
  final String? coverAsset;
  final bool standaloneOnly;

  /// Имя игры перед именем режима: «Цепочки чисел · Легко» в семье разных игр.
  final String? prefixKey;

  String get name => nameKey.isEmpty
      ? route
      : [if (prefixKey case final key?) L.t(key), L.t(nameKey)].join(' · ');
  String get desc => descKey.isEmpty ? '' : L.t(descKey);
}

const _trailCoverAssets = <String, String>{
  '/games/span-trail': '01-span-final.webp',
  '/games/mnemonics-trail': '02-mnemonics-final.webp',
  '/games/chess-trail': '03-chess-final.webp',
  '/games/attention-trail': '04-conflict-final.webp',
  '/games/search-trail': '05-search-final.webp',
  '/games/sudoku': '06-sudoku-final.webp',
  '/games/spatial-trail': '07-spatial-final.webp',
  '/games/sorting-trail': '08-sorting-final.webp',
  '/games/relaxation-trail': '09-relaxation-final.webp',
  '/games/counting-trail': '10-counting-final.webp',
  '/games/words-trail': '11-words-final.webp',
  '/games/hearing-trail': '12-hearing-final.webp',
  '/games/languages-trail': '13-languages-final.webp',
  '/games/unified-trail': '14-multis-final.webp',
  '/games/puzzle-trail': '15-puzzles-final.webp',
};

HubCard _withTrailCover(HubCard card) {
  if (card.coverAsset != null) return card;
  final file = _trailCoverAssets[card.route];
  if (file == null) return card;
  return HubCard(
    route: card.route,
    icon: card.icon,
    nameKey: card.nameKey,
    descKey: card.descKey,
    type: card.type,
    levelKey: card.levelKey,
    coverAsset: 'assets/trail_covers/$file',
  );
}

/// Значки карточек: имя из веб-реестра (Ionicons) → ближайший значок Material.
///
/// 🔴 ТАБЛИЦА ПОЛНАЯ — ПО ВСЕМ ИМЕНАМ ИЗ `assets/hubs.json`. До 30.09.2026 в ней
/// было 12 имён из 75, и 98 карточек из 113 показывали общий значок-пазл: в
/// «Объёме памяти» пять из шести, в «Головоломках» почти все сорок. Полноту держит
/// проба `hub_icons_are_mapped_test.dart`: новое имя в веб-реестре без строки
/// здесь — красный CI с этим именем, а не тихий пазл на экране.
const Map<String, IconData> hubIcons = {
  'wind': Icons.air_rounded,
  'maze': Icons.route_outlined,
  'arrow-loop': Icons.loop_rounded,
  'add-circle': Icons.add_circle_outline,
  'albums': Icons.collections_outlined,
  'analytics': Icons.analytics_outlined,
  'apps': Icons.apps,
  'apps-outline': Icons.apps,
  'arrow-forward': Icons.arrow_forward,
  'basket': Icons.shopping_basket_outlined,
  'calendar': Icons.today_outlined,
  'filter': Icons.filter_alt_outlined,
  'bed-outline': Icons.bed_outlined,
  'boat': Icons.directions_boat_outlined,
  'body': Icons.accessibility_new,
  'book': Icons.menu_book_outlined,
  'browsers': Icons.web_outlined,
  'bulb': Icons.lightbulb_outline,
  'business': Icons.business_outlined,
  'cafe': Icons.cake_outlined,
  'calculator': Icons.calculate_outlined,
  'car': Icons.directions_car_outlined,
  'chatbubbles': Icons.forum_outlined,
  'checkmark-done': Icons.done_all,
  'chevron-forward': Icons.chevron_right,
  'cloud': Icons.cloud_outlined,
  'color-fill': Icons.format_color_fill,
  'color-palette': Icons.palette_outlined,
  'contrast': Icons.contrast,
  'copy': Icons.content_copy,
  'create': Icons.edit_outlined,
  'create-outline': Icons.edit_outlined,
  'cube': Icons.view_in_ar_outlined,
  'cube-outline': Icons.view_in_ar_outlined,
  'diamond': Icons.diamond_outlined,
  'dice': Icons.casino_outlined,
  'disc': Icons.album_outlined,
  'ear': Icons.hearing,
  'ellipse': Icons.circle_outlined,
  'ellipse-outline': Icons.circle_outlined,
  'extension-puzzle': Icons.extension_outlined,
  'eye': Icons.visibility_outlined,
  'eye-off': Icons.visibility_off_outlined,
  'eye-outline': Icons.visibility_outlined,
  'flash': Icons.flash_on_outlined,
  'flag': Icons.flag_outlined,
  'flask': Icons.science_outlined,
  'flower-outline': Icons.local_florist_outlined,
  'funnel': Icons.filter_alt_outlined,
  'git-branch': Icons.account_tree_outlined,
  'git-branch-outline': Icons.account_tree_outlined,
  'git-compare': Icons.compare_arrows,
  'git-merge': Icons.merge,
  'git-network': Icons.hub_outlined,
  'git-network-outline': Icons.hub_outlined,
  'grid': Icons.grid_view_outlined,
  'grid-outline': Icons.grid_view_outlined,
  'reorder-four': Icons.reorder,
  'hand-left': Icons.back_hand_outlined,
  'happy': Icons.sentiment_satisfied_alt_outlined,
  'headset': Icons.headset_outlined,
  'hexagon': Icons.hexagon_outlined,
  'home': Icons.home_outlined,
  'infinite': Icons.all_inclusive,
  'keypad': Icons.dialpad,
  'layers': Icons.layers_outlined,
  'leaf': Icons.eco_outlined,
  'link': Icons.link,
  'list-outline': Icons.list_alt_outlined,
  'locate': Icons.my_location,
  // Магнитов в Material нет — «Магниты» Тэтхэма про полюса «+» и «−».
  'magnet': Icons.exposure_outlined,
  'map': Icons.map_outlined,
  'mic': Icons.mic_none_outlined,
  'musical-note': Icons.music_note_outlined,
  'musical-notes': Icons.queue_music_outlined,
  'navigate': Icons.navigation_outlined,
  'numeric': Icons.pin_outlined,
  'options': Icons.tune,
  'paw': Icons.pets_outlined,
  'radio': Icons.sensors_outlined,
  'route': Icons.route_outlined,
  // «Косынка» — веер карт.
  'copy-outline': Icons.style_outlined,
  'person': Icons.person_outline,
  'pizza': Icons.local_pizza_outlined,
  'planet': Icons.public,
  'polygon': Icons.polyline_outlined,
  'pulse': Icons.show_chart,
  'remove-circle': Icons.remove_circle_outline,
  'repeat': Icons.repeat,
  'robot': Icons.smart_toy_outlined,
  'scan': Icons.crop_free,
  'search': Icons.search,
  'settings': Icons.settings_outlined,
  'share-social': Icons.share_outlined,
  'shield': Icons.shield_outlined,
  'shuffle': Icons.shuffle,
  // Черепа в Material нет — «Нежить» Тэтхэма про опасные клетки.
  'skull': Icons.dangerous_outlined,
  'square-outline': Icons.crop_square,
  'star': Icons.star_outline,
  'swap-horizontal': Icons.swap_horiz,
  'swap-vertical': Icons.swap_vert,
  'sync': Icons.sync,
  'sync-circle': Icons.sync,
  'text': Icons.text_fields,
  'timer': Icons.timer_outlined,
  'train': Icons.train_outlined,
  'trending-up': Icons.trending_up,
  'triangle': Icons.change_history,
  'warning': Icons.warning_amber_outlined,
  'water': Icons.water_drop_outlined,
};

/// Значок карточки по имени из веб-реестра. Незнакомое имя — общий значок:
/// забытое поле не имеет права оставлять пустое место на экране.
IconData hubIcon(String name) => hubIcons[name] ?? Icons.extension_outlined;

/// 🖼 ИКОНКА ИГРЫ В СТРОКЕ РАЗВИЛКИ — «поле игры в миниатюре» (решение Дениса 13.09.2026:
/// «иконка должна быть мини-экраном приложения»; 01.10.2026 — показывать В ПРИЛОЖЕНИИ).
/// Картинки и карта — выгрузка веб-реестра `flutter/tools/embed-game-icons.mjs`
/// (`assets/game_icons/`). Ищем по ключу названия, как веб (`gameIconByNameKey`), затем
/// по адресу целиком: семь строк подписаны своим ключом (`suiteStroop` → `/games/stroop`).
/// С 01.10.2026 иконка есть у всех 114 строк (режимы — `MODE_ICONS`, по адресу целиком);
/// нет иконки (новая строка, битая выгрузка) — прежний значок: пустого места быть не может.
String? hubIconFile(Map<String, dynamic> index, HubCard c) =>
    ((index['byNameKey'] as Map?)?[c.nameKey] ??
            (index['byRoute'] as Map?)?[c.route])
        as String?;

/// One resolver for hub cards and trail-settings membership. Visual sorting,
/// filtering by search text and presentation groups remain in [HubScreen].
class HubCardRoster {
  const HubCardRoster(this.state, this.hubRoute);

  final SharedState state;
  final String hubRoute;

  static Future<Map<String, dynamic>> loadCatalog() async {
    // Decode bytes directly: large AssetBundle.loadString values use an
    // isolate and can never return inside time-controlled widget tests.
    final data = await rootBundle.load('assets/hubs.json');
    final raw = utf8.decode(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  ({List<HubCard> cards, bool adaptiveOrder}) resolve(
    Map<String, dynamic> bundle, {
    HubCard? pinned,
    List<HubCard> additional = const [],
  }) {
    final base = _cardsFor(bundle);
    final overrides = {for (final card in additional) card.route: card};
    return (
      cards: [
        if (pinned != null) _withTrailCover(pinned),
        ...overrides.values.where((card) => card.route != pinned?.route),
        for (final card in _visibleFor(base.cards, bundle))
          if (card.route != pinned?.route && !overrides.containsKey(card.route))
            card,
      ],
      adaptiveOrder: base.adaptiveOrder,
    );
  }

  /*
   * 🔴 СОСТАВ РАЗВИЛКИ БЕРЁТСЯ ТОЙ ЖЕ ЦЕПОЧКОЙ, ЧТО И В ВЕБЕ.
   *
   * ПОЙМАНО 24.09.2026 отчётом Дениса: «в хабах лагает — то старый хаб без
   * Тэтхэма, то новый с Тэтхэмом». Причина не в мигании, а в том, что составов
   * было ДВА. Замер по файлу состава против нативного набора:
   *   Головоломки 4 против 40 · Судоку 12 против 5 · Пространство 17 против 9
   *   Сортировка 17 против 8 · Счёт 14 против 7 · Поиск 13 против 8.
   * Сорок режимов Тэтхэма давно разнесены по тематическим развилкам решениями
   * Дениса, а натив показывал ЗАВОДСКОЙ список.
   *
   * Веб берёт так (`ProfileContext.tsx:218`):
   *   сохранённый состав профиля → общий раздел состава → заводской список.
   * Повторяем цепочку звено в звено. Сохранённый состав живёт в хранилище под
   * `psygames_playlists_override`, и мост его уже возит — то есть правда у нас
   * УЖЕ есть, её просто не читали.
   *
   * ⚠️ Карточку нельзя ПРИДУМАТЬ составом: строка ищется в заводском реестре, а
   * объект несёт свои ключи. Так же устроен `visibleHubCards` в вебе.
   */
  /// 🔴 ПРАВИЛО ПРОФИЛЯ: В РАЗВИЛКЕ ТОЛЬКО ТО, ЧТО ПРОФИЛЬ ОТКРЫВАЕТ (задача c86ddae6).
  ///
  /// Замер 01.10.2026: значок «Мнемоники» в каталоге — «1», а здесь было 5 строк; дети
  /// видели за развилкой игры, закрытые их профилем. Само правило (всегда разрешённое,
  /// подъём к родителям, отсев сырых, файл состава) не переписано на Dart: веб считает
  /// видимое ТОЙ ЖЕ функцией, что и значок (`frontend/src/services/hubVisibility.ts`),
  /// и кладёт в [HubScreen.visibleKey]. Нет ключа или он посчитан для другого профиля — показываем
  /// как прежде: пустая развилка хуже лишней строки.
  ///
  /// 🔴 СПИСОК ВЕБА — ЦЕЛИКОМ И В ЕГО ПОРЯДКЕ, А НЕ ПЕРЕСЕЧЕНИЕ СО СВОЕЙ РАСКЛАДКОЙ (задача 4a5bb886).
  /// Было: карточки своей раскладки (файл состава → заводской список) ∩ список веба. Веб дописывает
  /// новые карточки, которых файл не знает («новое — во все профили», решение Дениса 02.10), а
  /// раскладка их не содержит — пересечение выкидывало их, и «Кошки», шахматные задачи и режимы
  /// Тэтхэма не показывались нигде. Карточку ищем по всему реестру (`hubs`, `extra`, описанные файлом).
  List<HubCard> _visibleFor(List<HubCard> cards, Map<String, dynamic> bundle) {
    if (Profiles.allProfilesAllGames) return cards;
    final raw = state.get(HubScreen.visibleKey);
    if (raw == null || raw.isEmpty) return cards;
    try {
      final o = jsonDecode(raw) as Map<String, dynamic>;
      if (o['profile'] != state.activeProfile) return cards;
      final list = (o['hubs'] as Map<String, dynamic>?)?[hubRoute] as List?;
      if (list == null) return cards;
      final byRoute = <String, HubCard>{
        for (final l
            in ((bundle['hubs'] as Map<String, dynamic>?) ?? const {}).values)
          for (final e in l as List)
            HubCard.fromJson(e as Map<String, dynamic>).route: HubCard.fromJson(
              e,
            ),
        for (final e
            in ((bundle['extra'] as Map<String, dynamic>?) ?? const {}).values)
          HubCard.fromJson(e as Map<String, dynamic>).route: HubCard.fromJson(
            e,
          ),
        for (final c in cards) c.route: c,
      };
      final movedOwners = bundle['movedOwners'] as Map<String, dynamic>?;
      return [
        for (final r in list.cast<String>())
          if (movedOwners?[r] == null || movedOwners?[r] == hubRoute)
            ?byRoute[r],
      ];
    } catch (_) {
      return cards;
    }
  }

  String? _layoutRoute(dynamic entry) {
    if (entry is String) return entry;
    if (entry is Map) {
      final route = entry['маршрут'] ?? entry['route'];
      if (route is String) return route;
    }
    return null;
  }

  List<dynamic>? _savedCardsFor(
    Map<String, dynamic> config,
    Map<String, dynamic> movedOwners,
  ) {
    final profiles = config['профили'] as Map<String, dynamic>?;
    final savedProfile =
        profiles?[state.activeProfile] as Map<String, dynamic>?;
    final layout = <String, dynamic>{
      ...?config['хабы'] as Map<String, dynamic>?,
      ...?savedProfile?['хабы'] as Map<String, dynamic>?,
    };
    final items = layout[hubRoute];
    if (items is! List) return null;
    final result = <dynamic>[];
    final seen = <String>{};
    for (final item in items) {
      final route = _layoutRoute(item);
      final owner = movedOwners[route];
      if (route != null && (owner == null || owner == hubRoute)) {
        if (seen.add(route)) result.add(item);
      }
    }
    // Older playlists can still keep the card under the former hub.
    for (final entry in layout.entries) {
      final from = entry.value;
      if (entry.key == hubRoute || from is! List) continue;
      for (final item in from) {
        final route = _layoutRoute(item);
        if (route != null &&
            movedOwners[route] == hubRoute &&
            seen.add(route)) {
          result.add(item);
        }
      }
    }
    return result;
  }

  ({List<HubCard> cards, bool adaptiveOrder}) _cardsFor(
    Map<String, dynamic> bundle,
  ) {
    final factory_ =
        ((bundle['hubs'] as Map<String, dynamic>)[hubRoute] as List? ?? [])
            .map((e) => HubCard.fromJson(e as Map<String, dynamic>))
            .toList();

    List<dynamic>? items;
    // 1. Состав, сохранённый на устройстве, — он и есть живая правда.
    final saved = state.get('psygames_playlists_override');
    if (saved != null && saved.isNotEmpty) {
      try {
        final o = jsonDecode(saved) as Map<String, dynamic>;
        items = _savedCardsFor(
          o,
          bundle['movedOwners'] as Map<String, dynamic>? ?? const {},
        );
      } catch (_) {
        // Испорченный состав — не повод показать пустую развилку: идём дальше.
      }
    }
    final useRecommendations = items == null;
    // 2. Раскладки, выгруженные из заводского файла состава (`layouts`).
    final layouts = bundle['layouts'] as Map<String, dynamic>?;
    if (items == null) {
      final mine = layouts?[state.activeProfile] as Map<String, dynamic>?;
      items = mine?[hubRoute] as List?;
    }
    if (Profiles.allProfilesAllGames) {
      items = <dynamic>[
        ...?items,
        for (final entry in (layouts ?? const <String, dynamic>{}).entries)
          if (entry.value is Map && (entry.value as Map)[hubRoute] is List)
            ...((entry.value as Map)[hubRoute] as List),
        for (final card in factory_) card.route,
      ];
    }
    if (items == null) {
      return (cards: factory_, adaptiveOrder: useRecommendations);
    }

    /*
     * 🔴 КАРТОЧКУ ИЩЕМ ВО ВСЁМ РЕЕСТРЕ, А НЕ В СВОЕЙ РАЗВИЛКЕ.
     *
     * Раскладка переносит карточки МЕЖДУ развилками: сорок режимов Тэтхэма
     * разнесены из «Головоломок» по тематическим. Значит адрес из раскладки
     * «Сортировки» описан в карточках «Головоломок», и поиск только среди своих
     * не нашёл бы ни одного — развилка молча осталась бы заводской.
     */
    final byRoute = <String, HubCard>{};
    for (final list in (bundle['hubs'] as Map<String, dynamic>).values) {
      for (final e in list as List) {
        final c = HubCard.fromJson(e as Map<String, dynamic>);
        byRoute[c.route] = c;
      }
    }
    for (final e in (bundle['extra'] as Map<String, dynamic>? ?? {}).values) {
      final c = HubCard.fromJson(e as Map<String, dynamic>);
      byRoute[c.route] = c;
    }

    final out = <HubCard>[];
    final seen = <String>{};
    final nestedGames = bundle['nestedGameOwners'] as Map<String, dynamic>?;
    for (final e in items) {
      if (nestedGames?.containsKey(_layoutRoute(e)) ?? false) continue;
      if (e is String) {
        final c = byRoute[e];
        if (c != null && seen.add(c.route)) out.add(c);
        continue;
      }
      if (e is! Map) continue;
      // Состав, сохранённый на устройстве, описывает карточку своими полями —
      // теми же, что в веб-файле. Забытый значок не имеет права оставлять на
      // экране пустое место, поэтому у него есть общий запасной.
      final m = e.cast<String, dynamic>();
      final route = _layoutRoute(m);
      final nameKey = m['имя'] ?? m['nameKey'];
      if (route is! String || nameKey is! String || !seen.add(route)) continue;
      out.add(
        HubCard(
          route: route,
          icon: (m['значок'] ?? m['icon'] ?? 'extension-puzzle') as String,
          nameKey: nameKey,
          descKey: (m['описание'] ?? m['descKey'] ?? nameKey) as String,
          type: null,
          standaloneOnly: byRoute[route]?.standaloneOnly ?? false,
        ),
      );
    }
    final resolved = out.isEmpty ? factory_ : out;
    return (
      cards: useRecommendations
          ? ProfileOrder.first(
              resolved,
              ProfileOrder.rankedGames(state.activeProfile),
              (card) => card.route,
            )
          : resolved,
      adaptiveOrder: useRecommendations,
    );
  }
}

/// Где человек остановился в разделе. Раздел закрывается на время игры и открывается заново
/// (`hybrid_app.dart`), поэтому место, поиск, фильтр и порядок плиток живут здесь до возврата.
/// Вышел из раздела сам или ушёл во вкладку — места нет, раздел откроется сверху.
class HubPlace {
  const HubPlace._({
    required this.state,
    required this.profile,
    required this.offset,
    required this.query,
    required this.skill,
    required this.affinity,
    required this.ranking,
  });

  final SharedState state;
  final String profile;
  final double offset;
  final String query;
  final String? skill;

  /// Порядок плиток прежний: сыгранная игра иначе переезжала бы вверх прямо под пальцем.
  final PlayingAffinity affinity;
  final CatalogRanking? ranking;

  static final _places = <String, HubPlace>{};

  /// Место этого раздела — один раз и только тому, кто его оставил.
  static HubPlace? _take(SharedState state, String hub) {
    final place = _places.remove(hub);
    return identical(place?.state, state) && place?.profile == state.activeProfile
        ? place
        : null;
  }

  /// Из игры в раздел уже не вернутся.
  static void forget() => _places.clear();
}

class _HubScreenState extends State<HubScreen> {
  late final HubPlace? _place = HubPlace._take(widget.state, widget.hubRoute);
  late final _scroll = ScrollController(
    initialScrollOffset: _place?.offset ?? 0,
  );
  late final _queryText = TextEditingController(text: _place?.query);
  late final PlayingAffinity _affinity =
      _place?.affinity ?? PlayingAffinity.from(widget.state);
  late CatalogRanking? _ranking = _place?.ranking;
  List<HubCard>? _cards;
  bool _adaptiveOrder = true;
  final _groupMembers = <String, List<HubCard>>{};
  final _pickerProgressions = <String, List<String>>{};
  final _groupRepresentatives = <String, HubCard>{};
  final _groups = <String, HubModeGroup>{};
  late List<String> _cardOrder = widget.cardOrder;
  bool get _modeHomes => widget.modeHomes || widget.families.isNotEmpty;
  final _nativeModeRoutes = <String>{};
  final _modeArtwork = <String, String>{};
  final _modeDetails = <String, String>{};
  final _modeExamples = <String, Widget>{};
  final _unrankedModes = <String>{};
  Map<String, dynamic> _icons = const {};
  Map<String, dynamic> _hubArt = const {};
  List<GameSuite> _suites = const [];
  String _title = '';
  String _desc = '';
  String _footnote = '';
  String _pick = 'Выбери упражнение';
  final Map<String, int> _levels = {};

  /// Поиск и фильтр внутри развилки (задача f5025027): строки ищутся тем же [Catalog], что
  /// и во вкладке «Игры», — на языке экрана, по-английски и по-русски.
  Catalog? _catalog;
  late String _query = _place?.query ?? '';
  late String? _skill = _place?.skill;
  late final CatalogOrder? _catalogOrder;
  late final ProfileSelection? _catalogProfile;

  @override
  void initState() {
    super.initState();
    _catalogOrder = CatalogOptions.parseOrder(
      GamePreset.params[CatalogOptions.orderParam],
    );
    _catalogProfile = GamePreset.params[CatalogOptions.profileParam] == '1'
        ? ProfileSelection(widget.state)
        : null;
    _boot();
  }

  @override
  void dispose() {
    _scroll.dispose();
    _queryText.dispose();
    super.dispose();
  }

  void _left(Object? result) {
    if (result is! HubCardTap || result.tab) return;
    HubPlace._places[widget.hubRoute] = HubPlace._(
      state: widget.state,
      profile: widget.state.activeProfile,
      offset: _scroll.hasClients ? _scroll.offset : 0,
      query: _query,
      skill: _skill,
      affinity: _affinity,
      ranking: _ranking,
    );
  }

  Future<void> _boot() async {
    final j = await HubCardRoster.loadCatalog();
    final pinned = widget.pinnedTrail;
    final roster = HubCardRoster(
      widget.state,
      widget.hubRoute,
    ).resolve(
      j,
      pinned: pinned,
      additional: [...widget.additionalCards, ...runnerCardsOf(widget.hubRoute)],
    );
    _adaptiveOrder = roster.adaptiveOrder;
    final cards = [
      for (final card in roster.cards)
        if (!widget.absorbedRoutes.contains(card.route)) card,
    ];
    final suites = await GameSuites.load();
    Catalog? catalog;
    try {
      catalog = await Catalog.load();
    } catch (_) {
      // Cards and suite labels are independently bundled.
    }
    final allModes = <String, HubCard>{
      for (final card in cards) card.route: card,
    };
    final nativeGroups = _nativeGroups(suites, catalog, allModes);
    final modalModes = <String, List<HubCard>>{};
    final extra = j['extra'] as Map<String, dynamic>? ?? const {};
    for (final mode in diogenModalModes) {
      final card = extra[mode.route];
      if (card is Map<String, dynamic>) {
        (modalModes[mode.parent] ??= []).add(HubCard.fromJson(card));
      }
    }
    final defaultGroups = [...widget.modeGroups, ...nativeGroups];
    final groupedOwners = {
      for (final group in defaultGroups)
        if (group.routes.every({
          ...allModes.keys,
          ...group.extras.map((card) => card.route),
        }.contains))
          ...group.routes,
    };
    final newGroups = [
      for (final card in cards)
        if (!groupedOwners.contains(card.route) &&
            modalModes.containsKey(card.route))
          HubModeGroup(card.nameKey, [card.route]),
    ];
    final placed = {for (final family in widget.families) ...family.routes};
    var groups = [...defaultGroups, ...newGroups];
    if (placed.isNotEmpty) {
      // Игра без семьи остаётся на виду своей карточкой.
      for (final group in groups) {
        if (!group.routes.any(placed.contains)) continue;
        for (final extra in group.extras) {
          if (!placed.contains(extra.route) &&
              cards.every((card) => card.route != extra.route)) {
            cards.add(extra);
          }
        }
      }
      groups = _familyGroups(groups, allModes, modalModes, placed);
    }
    for (final group in groups) {
      final byRoute = {
        for (final extra in group.extras) extra.route: extra,
        ...allModes,
      };
      if (!group.routes.every(byRoute.containsKey)) continue;
      final modes = <HubCard>[
        for (final route in group.routes)
          if (group.modeLabels[route] ??
                  (group.modePrefixes.containsKey(route)
                      ? byRoute[route]!.nameKey
                      : null)
              case final label?)
            HubCard(
              route: route,
              icon: byRoute[route]!.icon,
              nameKey: label,
              prefixKey: group.modePrefixes[route],
              descKey: group.modeDescriptions[route] ?? byRoute[route]!.descKey,
              type: byRoute[route]!.type,
              levelKey: byRoute[route]!.levelKey,
            )
          else
            byRoute[route]!,
        for (final owner in group.routes)
          for (final mode in modalModes[owner] ?? const <HubCard>[])
            if (!group.routes.contains(mode.route) &&
                !placed.contains(mode.route))
              mode,
      ];
      _unrankedModes.addAll(group.unrankedRoutes);
      if (group.nativeHomes) _nativeModeRoutes.addAll(group.routes);
      _nativeModeRoutes.addAll(
        group.routes.where(group.nativeHomeRoutes.contains),
      );
      _modeArtwork.addAll(group.art);
      _modeDetails.addAll(group.modeDetails);
      _modeExamples.addAll(group.modeExamples);
      final primary = modes.first;
      final representative = HubCard(
        route: primary.route,
        icon: primary.icon,
        nameKey: group.titleKey,
        descKey: group.routes.length == 1 ||
                (widget.families.isEmpty &&
                    widget.nativeModeSetupLevels.containsKey(primary.route))
            ? primary.descKey
            : '',
        type: null,
        levelKey: primary.levelKey,
      );
      _groupMembers[primary.route] = modes;
      _groups[primary.route] = group;
      if (group.pickerProgression.isNotEmpty) {
        _pickerProgressions[primary.route] = group.pickerProgression;
      }
      for (final mode in modes) {
        _groupRepresentatives[mode.route] = representative;
        allModes.putIfAbsent(mode.route, () => mode);
      }
      // Семья целиком из новых режимов входит в хаб одной карточкой.
      if (group.extras.any((extra) => extra.route == primary.route) &&
          cards.every((card) => !group.routes.contains(card.route))) {
        cards.add(primary);
      }
      for (final extra in group.extras) {
        if (!group.routes.contains(extra.route) &&
            cards.every((card) => card.route != extra.route)) {
          cards.add(extra);
        }
      }
    }
    final meta =
        (j['meta'] as Map<String, dynamic>)[widget.hubRoute]
            as Map<String, dynamic>?;
    var icons = const <String, dynamic>{};
    try {
      final b = await rootBundle.load('assets/game_icons/index.json');
      icons = jsonDecode(
        utf8.decode(b.buffer.asUint8List(b.offsetInBytes, b.lengthInBytes)),
      ) as Map<String, dynamic>;
    } catch (_) {
      // Нет карты — строки остаются со значками, развилка работает как прежде.
    }

    var artwork = const <String, dynamic>{};
    try {
      artwork = await HubArt.load();
    } catch (_) {
      // Optional presentation layer: existing icons and launch remain usable.
    }

    // Уровень каждой игры — из ОБЩЕЙ памяти, той же, что у веб-половины: на
    // карточке видно, где человек остановился, без захода в игру.
    final progress = SharedLevelStore(widget.state);
    for (final c in allModes.values) {
      // 🔴 КЛЮЧ УРОВНЯ БЕРЁТСЯ ИЗ ДАННЫХ, А АДРЕС — ТОЛЬКО ЗАПАСНОЙ ВАРИАНТ.
      // Вывод ключа из адреса верен для 110 карточек из 113 и ВРЁТ для трёх:
      // Шульте пишет уровень как `schulte_table`, два режима «Лаборатории» —
      // с суффиксом режима. Человеку на девятом уровне развилка показывала
      // «ур. 1» — замер 23.09.2026 пробой развилок «Поиска» и «Счёта».
      if (await _oneMapLevel(c.route) case final level?) {
        _levels[c.route] = level;
        continue;
      }
      final id = c.levelKey ?? StandaloneGameHomes.levelKey(c.route);
      // Reading a hub must not claim LevelLadder.current or clear a game's
      // lesson marker: those belong to the actual attempt, not its card.
      final uri = Uri.parse(c.route);
      final side = uri.path == '/games/sudoku'
          ? sideModeFrom(uri.queryParameters['mode'])
          : null;
      final puzzle = StandaloneGameHomes.puzzleMode(c.route);
      final progressKey = switch (side) {
        SideMode.towers || SideMode.unequal || SideMode.killer =>
          prefersSudokuGrowth(widget.state, side!)
              ? '${sudokuGrowthId(side)}.step'
              : 'sudoku_${side.name}.step',
        _ => '$id.level',
      };
      final map = await loadPuzzleOneMap(puzzle);
      final LevelStore levels = map.isEmpty
          ? progress
          : PuzzleMapStore(widget.state, PuzzleModes.all[puzzle]!, map);
      _levels[c.route] = (await levels.readInt(progressKey) ?? 1).clamp(
        1,
        999,
      );
    }
    // Наборы игр: карточка набора называет свои режимы, иначе за «Решения» не видно ни PRL, ни
    // Iowa, ни BART (отчёт 13.11: BART в «Конфликте внимания» не нашли).
    if (!mounted) return;
    // 🔴 КЛЮЧ СЛОВАРЯ ПРЕЖДЕ ТЕКСТА: `meta` несёт ключи, снятые с веб-экрана
    // развилки (embed-hubs.mjs), а русский текст — только запасной путь для
    // развилок без ключей. Без этого заголовок говорил по-русски на всех языках.
    String tr(String keyField, String? text) {
      final key = meta?[keyField] as String?;
      return (key != null && key.isNotEmpty) ? L.t(key) : (text ?? '');
    }

    setState(() {
      _cards = cards;
      _catalog = catalog;
      if (!_skills(cards).contains(_skill)) _skill = null;
      _suites = suites;
      _icons = icons;
      _hubArt = artwork;
      _title = tr('titleKey', meta?['title'] as String?);
      _desc = tr('descKey', meta?['desc'] as String?);
      _footnote = tr('footnoteKey', meta?['footnote'] as String?);
      _pick = tr('pickKey', j['pick'] as String? ?? _pick);
    });
    final resume = context.getInheritedWidgetOfExactType<HubModeResume>();
    final mode = resume?.route;
    if (mode != null) {
      final group = _groupRepresentatives[mode];
      if (group != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && (ModalRoute.of(context)?.isCurrent ?? true)) {
            _openCard(group, initialModeRoute: mode);
          }
        });
      }
    }
  }

  /// У этих игр лёгкие поля стоят в общей карте, и номер на карточке — место на
  /// ней: ступень одной из двух прежних записей показала бы другое число.
  Future<int?> _oneMapLevel(String route) async => switch (route) {
    '/games/sudoku-classic' => SudokuMapProgress.classic(widget.state).current,
    '/games/sudoku?mode=junior' =>
      SudokuMapProgress.junior(widget.state, juniorMapLayout).current,
    '/games/cats' =>
      await CatsMapStore(widget.state).readInt('cats.level') ?? 1,
    _ => null,
  };

  /// Прежние группы раздела, пересобранные в семьи. Одиночная карточка — группа из одной игры:
  /// вход у неё тот же, что и с витрины.
  List<HubModeGroup> _familyGroups(
    List<HubModeGroup> groups,
    Map<String, HubCard> cards,
    Map<String, List<HubCard>> modal,
    Set<String> placed,
  ) {
    final known = {
      ...cards.keys,
      for (final group in groups)
        for (final extra in group.extras) extra.route,
      for (final modes in modal.values)
        for (final mode in modes) mode.route,
    };
    final grouped = {for (final group in groups) ...group.routes};
    final from = [
      ...groups,
      for (final card in [
        ...cards.values,
        for (final group in groups)
          for (final extra in group.extras)
            if (!cards.containsKey(extra.route)) extra,
      ])
        if (!grouped.contains(card.route) || modal.containsKey(card.route))
          HubModeGroup(
            card.nameKey,
            [card.route],
            nativeHomes: !_standaloneHome(card.route),
          ),
      for (final modes in modal.values)
        HubModeGroup('', [for (final mode in modes) mode.route], extras: modes),
    ];
    final shown = [
      for (final family in widget.families) family.only(known.contains),
    ].where((family) => family.sections.isNotEmpty).toList();
    _cardOrder = [for (final family in shown) family.routes.first];
    return [
      for (final family in shown)
        if (family.routes.length > 1) family.group(from),
      for (final group in groups)
        if (!group.routes.any(placed.contains)) group,
    ];
  }

  List<HubModeGroup> _nativeGroups(
    List<GameSuite> suites,
    Catalog? catalog,
    Map<String, HubCard> cards,
  ) {
    final definitions = {
      for (final entry in catalog?.games ?? const <CatalogEntry>[])
        entry.route: entry,
    };
    final groups = <HubModeGroup>[];
    for (final suite in suites) {
      if (!widget.nativeModeSuites.contains(suite.id)) continue;
      final modes = Profiles.allProfilesAllGames
          ? suite.modes
          : GameSuites.openModes(widget.state, suite);
      if (modes.length < 2 ||
          !modes.any((mode) => cards.containsKey(mode.route))) {
        continue;
      }
      groups.add(
        HubModeGroup(
          suite.titleKey,
          [for (final mode in modes) mode.route],
          nativeHomes: true,
          modeLabels: {for (final mode in modes) mode.route: mode.labelKey},
          modeExamples: {
            for (final mode in modes)
              mode.route: ?widget.nativeModeSetupExamples[mode.route],
          },
          extras: [
            for (final mode in modes)
              if (!cards.containsKey(mode.route))
                HubCard(
                  route: mode.route,
                  icon: definitions[mode.route]?.icon ?? 'extension-puzzle',
                  nameKey: definitions[mode.route]?.nameKey ?? mode.labelKey,
                  descKey: definitions[mode.route]?.descKey ?? '',
                  type: null,
                ),
          ],
        ),
      );
    }
    return groups;
  }

  /// Подпись карточки. У карточки набора ([GameSuites]) вторая строка — ЕГО РЕЖИМЫ («Правило
  /// меняется · Четыре колоды · Надувай шар»): карточка одна на набор, и без списка не видно, что
  /// внутри есть ещё игры. Режимы — только открытые профилю; меньше двух — как у обычной карточки.
  Widget _subtitle(HubCard c, ColorScheme scheme) {
    final text = [
      if ((c.type ?? '').isNotEmpty) c.type!,
      if (c.desc.isNotEmpty) c.desc,
    ].join(' · ');
    final modes = _modeNames(c);
    if (modes.length < 2 || widget.nativeModeSetupLevels.containsKey(c.route)) {
      // ⚠️ ДВЕ СТРОКИ, А НЕ СКОЛЬКО ВЫЙДЕТ. На снимке описания растягивали карточку на четыре
      // строки, и в экран помещалось три с половиной карточки из восьми — то есть развилка
      // перестала показывать выбор.
      return Text(text, maxLines: 2, overflow: TextOverflow.ellipsis);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (text.isNotEmpty)
          Text(text, maxLines: 1, overflow: TextOverflow.ellipsis),
        Text(
          modes.join(' · '),
          key: ValueKey('hub-modes-${c.route}'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: scheme.primary,
          ),
        ),
      ],
    );
  }

  List<String> _modeNames(HubCard card) {
    final group = _groupMembers[card.route];
    if (group != null) {
      return _orderedModes(card.route, group.where(_inCatalogProfile).toList())
          .map((m) => m.name)
          .toList();
    }
    final suite = GameSuites.of(card.route, _suites);
    if (suite == null) return const [];
    return GameSuites.openModes(
      widget.state,
      suite,
    ).map((mode) => L.t(mode.labelKey)).toList();
  }

  CatalogEntry? _entry(HubCard c) {
    for (final e in _catalog?.entries ?? const <CatalogEntry>[]) {
      if (e.route == c.route) return e;
    }
    return null;
  }

  bool _inCatalogProfile(HubCard card) {
    final profile = _catalogProfile;
    if (profile == null || profile.includes(card.route, _entry(card)?.id)) {
      return true;
    }
    if (card.route == widget.pinnedTrail?.route) {
      final hub = _catalog?.entries
          .where((entry) => entry.route == widget.hubRoute)
          .firstOrNull;
      return profile.includes(widget.hubRoute, hub?.id);
    }
    final original = workshopByRoute[card.route]?.parent ?? switch (card.route) {
      '/games/sudoku-classic' => '/games/sudoku',
      '/games/pentomino?mode=blokus' ||
      '/games/pentomino?mode=kissing-polyominoes' ||
      '/games/pentomino?mode=pentasight' ||
      '/games/pentomino?mode=pento-paint' ||
      '/games/pentomino?mode=choco-banana-neptune' ||
      '/games/pentomino?mode=pentominous-venus' ||
      '/games/pentomino?mode=double-statue-park' ||
      '/games/pentomino?mode=quad-statue-park' ||
      '/games/pentomino?mode=pentasight-tetrasight' ||
      '/games/pentomino?mode=pentonuri-romanis' ||
      '/games/pentomino?mode=tetrasight' ||
      '/games/pentomino?mode=shape-filler' => '/games/pentomino',
      '/games/goods-sort-daily' || '/games/goods-sort-workshop' =>
        '/games/goods-sort',
      '/games/card-solitaire?mode=freecell' => '/games/card-solitaire',
      '/games/animal-queue?mode=before' ||
      '/games/animal-queue?mode=trait-chain' => '/games/animal-queue',
      '/games/ball-sort?mode=flip' => '/games/ball-sort',
      '/games/falling-blocks?mode=sand' ||
      '/games/falling-blocks?mode=fruit' => '/games/falling-blocks',
      '/games/number-slide?mode=easy' ||
      '/games/number-slide?mode=hard' => '/games/number-slide',
      '/games/number-chains?mode=easy' ||
      '/games/number-chains?mode=hard' => '/games/number-chains',
      _ => null,
    };
    final originalId = _catalog?.entries
        .where((entry) => entry.route == original)
        .firstOrNull
        ?.id;
    return original != null && profile.includes(original, originalId);
  }

  List<HubCard> _orderedModes(String parentRoute, List<HubCard> modes) {
    final progression = _pickerProgressions[parentRoute];
    if (progression != null) {
      final byRoute = {for (final mode in modes) mode.route: mode};
      return [
        for (final route in progression) ?byRoute.remove(route),
        ...byRoute.values,
      ];
    }
    final catalog = _catalog;
    final order = _catalogOrder;
    if (catalog == null || order == null) return modes;
    return CatalogRanking(widget.state, catalog).sort(
      modes,
      order,
      title: (mode) => mode.name,
      routes: (mode) => [mode.route],
    );
  }

  /// Навыки карточек этой развилки. Один навык на всех (сорок режимов Тэтхэма наследуют
  /// навык «Головоломок») — фильтра нет: список из одной строки ничего не отбирает.
  List<String> _skills(List<HubCard> cards) {
    final s = {for (final c in cards) ?_entry(c)?.skillKey}.toList()
      ..sort((a, b) => skillTitle(a).compareTo(skillTitle(b)));
    return s;
  }

  int? _searchRank(HubCard card) {
    final entry = _entry(card);
    // Ищут и то имя, что человек видит в списке режимов: в каталоге игра может зваться иначе.
    final ranks = [
      ?gameSearchRank(
        route: card.route,
        name: card.name,
        query: _query,
        aliases: _catalog?.aliases[card.route] ?? const [],
      ),
      if (entry != null) ?_catalog!.searchRank(entry, _query),
    ];
    return ranks.isEmpty ? null : ranks.reduce(math.min);
  }

  bool _shows(HubCard c) {
    if (!_inCatalogProfile(c)) return false;
    final e = _entry(c);
    if (_skill != null && e?.skillKey != _skill) return false;
    if (_query.trim().isEmpty) return true;
    final group = _groupRepresentatives[c.route];
    if (e != null) {
      final catalogMatch = _catalog!.matches(e, _query, null);
      if (catalogMatch || group == null) return catalogMatch;
    }
    return _searchRank(c) != null || (group != null &&
        normalizeGameSearch(group.name).contains(normalizeGameSearch(_query)));
  }

  HubModeOption _modeOption(HubCard card) {
    final ranked = !_unrankedModes.contains(card.route) &&
        !StandaloneGameHomes.unranked.contains(card.route);
    final brightness = Theme.of(context).brightness;
    final modeIcon = hubIconFile(_icons, card);
    return (
      route: card.route,
      name: card.name,
      description: card.desc,
      art:
          _modeArtwork[card.route] ??
          HubArt.resolve(_hubArt, card.route, brightness) ??
          (modeIcon == null ? null : 'assets/game_icons/$modeIcon'),
      icon: hubIcon(card.icon),
      level: ranked ? _levels[card.route] ?? 1 : null,
      levelKey: ranked
          ? card.levelKey ?? StandaloneGameHomes.levelKey(card.route)
          : null,
    );
  }

  Future<HubModeHomeChoice?> _openModeHome(
    BuildContext context,
    HubModeOption mode, {
    int? levelLimit,
    Widget? fieldExample,
  }) => Navigator.of(context).push(
    MaterialPageRoute<HubModeHomeChoice>(
      builder: (_) => HubModeHome(
        mode: mode,
        state: widget.state,
        levelLimit: levelLimit,
        fieldExample: fieldExample,
      ),
    ),
  );

  bool _standaloneHome(String route) =>
      widget.standaloneHomes.contains(route) ||
      (widget.onCardTap == null && StandaloneGameHomes.isTathamCard(route));

  Future<void> _openCard(HubCard c, {String? initialModeRoute}) async {
    var route = c.route;
    var params = const <String, String>{};
    String? resumeMode;
    final rawGroup = _groupMembers[route];
    final group = rawGroup == null
        ? null
        : _orderedModes(route, rawGroup.where(_inCatalogProfile).toList());
    if (group != null) {
      if (group.isEmpty) return;
      final nativeHomes = {
        for (final mode in group)
          if (_nativeModeRoutes.contains(mode.route) ||
              diogenModeByRoute.containsKey(mode.route) ||
              // Игра, у которой появились режимы, сохраняет свой вход с дорожкой уровней.
              (_modeHomes &&
                  mode.route == c.route &&
                  !_standaloneHome(c.route) &&
                  group.any((other) =>
                      diogenModeByRoute[other.route]?.parent == c.route)))
            mode.route,
      };
      final q = _query.trim().toLowerCase();
      final matched =
          (group.any((mode) => mode.route == initialModeRoute)
              ? initialModeRoute
              : null) ??
          (q.isEmpty
              ? (!_pickerProgressions.containsKey(c.route) &&
                        group.any((mode) => mode.route == c.route)
                    ? c.route
                    : group.first.route)
              : (group.fold<HubCard?>(null, (best, candidate) {
                    final rank = _searchRank(candidate);
                    return rank != null && (best == null || rank < _searchRank(best)!)
                        ? candidate : best;
                  }) ?? group.firstWhere(_shows, orElse: () => group.first)).route);
      final family = _groups[c.route];
      final previewAboveModes = family?.previewAboveModes ?? false;
      final options = group.map(_modeOption).toList();
      final selected = await Navigator.of(context).push<HubModeChoice>(
        MaterialPageRoute(
          builder: (_) => HubModePicker(
            title: c.name,
            initialRoute: matched,
            resumed: initialModeRoute != null || q.isNotEmpty,
            aliases: {
              for (final mode in group)
                mode.route: ?_catalog?.aliases[mode.route],
            },
            tabAccent: WebTheme.accent(widget.state),
            nativeSetupRoutes: nativeHomes,
            openSetup: _modeHomes
                ? (context, mode) async =>
                      // Раздел, где настройку показывала сама игра, и в семьях отдаёт её ей.
                      !widget.modeHomes && nativeHomes.contains(mode.route)
                      ? (tab: null, params: const <String, String>{})
                      : await _openModeHome(
                          context,
                          mode,
                          levelLimit: family?.setupLevelLimits[mode.route],
                          fieldExample:
                              family?.setupLevelLimits.containsKey(
                                    mode.route,
                                  ) ==
                                  true
                              ? _modeExamples[mode.route]
                              : null,
                        )
                : null,
            setupOnPlay: family?.setupOnPlay ?? false,
            setupOnPlayRoutes: family?.setupOnPlayRoutes ?? const {},
            showSetupShortcut: family?.showSetupShortcut ?? false,
            setupState: widget.state,
            standardSetup: widget.families.isNotEmpty,
            setupLevelLimits: {
              ...widget.nativeModeSetupLevels,
              ...?family?.setupLevelLimits,
            },
            quickParams: !(_modeHomes ||
                    group.any((mode) => _nativeModeRoutes.contains(mode.route)))
                ? null
                : (mode) => diogenModeByRoute.containsKey(mode.route)
                    ? const {}
                    : HubModeHome.quickParams(mode, widget.state),
            options: options,
            sections: [
              for (final section in family?.sections ?? const <HubModeSection>[])
                (title: L.t(section.titleKey), routes: section.routes.toSet()),
            ],
            details: {
              for (final mode in group)
                if (_modeDetails[mode.route] case final key?)
                  mode.route: L.t(key),
            },
            previewAboveModes: previewAboveModes,
            examples: {
              for (final mode in options)
                mode.route: ?(_modeExamples[mode.route] ??
                    widget.nativeModeSetupExamples[mode.route] ??
                    (previewAboveModes &&
                            (family?.previewRoutes?.contains(mode.route) ?? true)
                        ? HubModeFieldExample(
                            key: ValueKey('hub-mode-board-${mode.route}'),
                            route: mode.route,
                            level: mode.level ?? 1,
                            state: widget.state,
                            icon: mode.icon,
                          )
                        : null)),
            },
          ),
        ),
      );
      if (selected == null || !mounted) return;
      if (selected.tab) {
        Navigator.of(context).pop(HubCardTap(selected.route, tab: true));
        return;
      }
      route = selected.route;
      params = selected.params;
      resumeMode = selected.resumeMode;
      final newlyGroupedParent = route == c.route &&
          group.every((mode) =>
              mode.route == route || diogenModeByRoute[mode.route]?.parent == route);
      if (newlyGroupedParent && !_modeHomes && _standaloneHome(route)) {
        final owner = group.firstWhere((mode) => mode.route == route);
        final choice = await _openModeHome(context, _modeOption(owner));
        if (choice == null || !mounted) return;
        if (choice.tab case final tab?) {
          Navigator.of(context).pop(HubCardTap(tab, tab: true));
          return;
        }
        params = choice.params;
      }
    } else if (_standaloneHome(route)) {
      final selected = await _openModeHome(context, _modeOption(c));
      if (selected == null || !mounted) return;
      if (selected.tab case final tab?) {
        Navigator.of(context).pop(HubCardTap(tab, tab: true));
        return;
      }
      params = selected.params;
    }
    route = _catalogProfile?.playlist?.launchFor(route) ?? route;
    if (widget.onCardTap != null) {
      widget.onCardTap!(route);
    } else {
      Navigator.of(context).pop(
        HubCardTap(
          route,
          groupedMode: group != null,
          resumeMode: resumeMode,
          launchParams: params,
        ),
      );
    }
  }

  Widget _cardGrid(List<HubCard> cards) => LayoutBuilder(
    builder: (context, grid) {
      final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
      final columns = scale >= 1.7
          ? 1
          : grid.maxWidth < 330 || scale > 1.15
          ? 2
          : 3;
      final side = (grid.maxWidth - (columns - 1) * 10) / columns;
      final height = columns == 1 ? side * .75 : side * 1.22;
      return Wrap(
        key: ValueKey('hub-grid-$columns'),
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final card in cards)
            SizedBox(width: side, height: height, child: _gridCard(card)),
        ],
      );
    },
  );

  /// Поиск и фильтр — ОДНОЙ строкой, как в рефе Кодекса (поле слева, фильтр справа).
  Widget _search(List<String> skills) {
    final field = TextField(
      key: const ValueKey('hub-search'),
      controller: _queryText,
      style: WebTheme.fieldText(context),
      textInputAction: TextInputAction.search,
      decoration: WebTheme.field(context, hint: L.t('catalogSearch')),
      onChanged: (v) => setState(() => _query = v),
    );
    if (skills.length < 2) return field;
    final filter = DropdownButtonFormField<String?>(
      key: const ValueKey('hub-filter'),
      initialValue: _skill,
      isExpanded: true,
      decoration: WebTheme.field(context, hint: L.t('catalogFilter')),
      items: [
        DropdownMenuItem<String?>(
          value: null,
          child: Text(L.t('allGames'), overflow: TextOverflow.ellipsis),
        ),
        for (final k in skills)
          DropdownMenuItem<String?>(
            value: k,
            child: Text(skillTitle(k), overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (v) => setState(() => _skill = v),
    );
    final wide = MediaQuery.textScalerOf(context).scale(12) / 12 <= 1.15;
    if (!wide) {
      return Column(children: [field, const SizedBox(height: 8), filter]);
    }
    return Row(
      children: [
        Expanded(flex: 3, child: field),
        const SizedBox(width: 8),
        Expanded(flex: 2, child: filter),
      ],
    );
  }

  void _details(HubCard c) {
    if (_groupMembers.containsKey(c.route)) {
      _openCard(c);
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * .7,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(c.name, style: Theme.of(ctx).textTheme.titleLarge),
                const SizedBox(height: 12),
                if (!StandaloneGameHomes.unranked.contains(c.route))
                  Text(_levelLabel(c)),
                _subtitle(c, Theme.of(ctx).colorScheme),
                const SizedBox(height: 16),
                FilledButton.icon(
                  icon: const Icon(Icons.play_arrow),
                  label: Text(L.t('start')),
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _openCard(c);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 🔴 КАРТОЧКА ИГРЫ В РАЗВИЛКЕ — КРУПНАЯ КАРТИНКА, БЕЗ РАМКИ (Денис 13.11.2026:
  /// «у него большие были — уменьшили и вогнали в рамку», «делай без рамки, стилизацию
  /// не просил — по выводу иконок каталога»). Картинка Кодекса во всю верхнюю часть
  /// плитки, под ней название и уровень. Мягкая светлая плитка — цвета из схемы темы.
  String _levelLabel(HubCard c) =>
      '${L.t('unitLevelShort')} ${runnerCardLevel(widget.state, c.route) ?? _levels[c.route] ?? 1}';

  /// Обложки троп, забегов и головоломок нарисованы одной картинкой на обе темы.
  Widget _cover(HubCard card, Widget image, {String? asset}) =>
      card.coverAsset == null &&
          !(asset?.startsWith(PuzzleCoverArt.directory) ?? false) &&
          !(asset?.startsWith(HubArt.championshipDirectory) ?? false)
      ? image
      : HubArt.atNight(context, image);

  Widget _gridCard(HubCard c) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final file = hubIconFile(_icons, c);
    final group = _groupMembers.containsKey(c.route);
    final artwork =
        c.coverAsset ??
        (group ? HubArt.family(_hubArt, c.nameKey, theme.brightness) : null) ??
        HubArt.resolve(_hubArt, c.route, theme.brightness);
    final modes = _modeNames(c);
    final level = _levelLabel(c);
    Widget fallback() => file == null
        ? Icon(hubIcon(c.icon), size: 40)
        : Image.asset('assets/game_icons/$file', fit: BoxFit.contain);
    return Semantics(
      label: group || StandaloneGameHomes.unranked.contains(c.route)
          ? c.name
          : '${c.name}, $level',
      button: true,
      child: Material(
        color: scheme.surfaceContainerLow,
        elevation: 1.5,
        shadowColor: scheme.shadow.withValues(alpha: .25),
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('hub-card-${c.route}'),
          onTap: () => _openCard(c),
          onLongPress: () => _details(c),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (artwork != null)
                      KeyedSubtree(
                        key: ValueKey('hub-icon-${c.route}'),
                        // У обложек троп и забегов тёмной пары нет.
                        child: _cover(
                          c,
                          Image.asset(
                            artwork,
                            fit: BoxFit.cover,
                            excludeFromSemantics: true,
                            errorBuilder: (_, _, _) => fallback(),
                          ),
                          asset: artwork,
                        ),
                      )
                    else
                      KeyedSubtree(
                        key: ValueKey('hub-icon-${c.route}'),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: fallback(),
                        ),
                      ),
                    if ((widget.isNative?.call(c.route) ?? false))
                      PositionedDirectional(
                        top: 6,
                        start: 6,
                        child: Icon(
                          Icons.bolt,
                          size: 18,
                          color: scheme.primary,
                        ),
                      ),
                    if (modes.length >= 2)
                      PositionedDirectional(
                        top: 6,
                        end: 6,
                        child: Tooltip(
                          // Двести названий подряд не нужны ни глазу, ни экранному диктору.
                          message: modes.length <= 12
                              ? modes.join(' · ')
                              : '${modes.take(8).join(' · ')}…',
                          child: DecoratedBox(
                            key: ValueKey('hub-modes-badge-${c.route}'),
                            decoration: BoxDecoration(
                              color: scheme.secondaryContainer,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.layers_outlined,
                                    size: 12,
                                    color: scheme.onSecondaryContainer,
                                  ),
                                  const SizedBox(width: 2),
                                  Text(
                                    '${modes.length}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: scheme.onSecondaryContainer,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 5, 2, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _TileName(c.name),
                          if (!group || !_modeHomes)
                            DefaultTextStyle.merge(
                              style: TextStyle(
                                fontSize: 9.5,
                                color: scheme.onSurfaceVariant,
                              ),
                              child: _subtitle(c, scheme),
                            ),
                          if (!group && !StandaloneGameHomes.unranked.contains(c.route))
                            Text(
                              level,
                              key: ValueKey('hub-level-${c.route}'),
                              style: TextStyle(
                                fontSize: 10.5,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                    SizedBox.square(
                      dimension: 28,
                      child: IconButton(
                        key: ValueKey('hub-info-${c.route}'),
                        tooltip: L.t('btn_rules'),
                        padding: EdgeInsets.zero,
                        iconSize: 16,
                        icon: Icon(
                          Icons.info_outline,
                          color: scheme.onSurfaceVariant,
                        ),
                        onPressed: () => _details(c),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Тропы и забеги раздела стоят в шапке, а не среди плиток. Пока человек ищет,
  /// шапки нет и они лежат в найденном вместе со всеми.
  bool get _searching => _query.trim().isNotEmpty || _skill != null;

  bool _startsHere(HubCard card) =>
      card.route == widget.pinnedTrail?.route ||
      widget.moreTrails.contains(card.route) ||
      runnerCardLevel(widget.state, card.route) != null;

  HubWay _way(HubCard card) {
    final run = runnerCardLevel(widget.state, card.route);
    final level = run ?? _levels[card.route] ?? 1;
    final total = run == null ? null : runnerCardTotal(card.route);
    // Обложку по адресу получает только закреплённая тропа, а в шапке их бывает две.
    final cover = _withTrailCover(card);
    final artwork =
        cover.coverAsset ??
        HubArt.resolve(_hubArt, card.route, Theme.of(context).brightness);
    return (
      route: card.route,
      title: card.name,
      level: level,
      part: total == null ? ((level - 1) % 10) / 10 : (level - 1) / total,
      art: artwork == null
          ? Icon(hubIcon(card.icon), color: Colors.white)
          : _cover(
              cover,
              Image.asset(
                artwork,
                fit: BoxFit.cover,
                excludeFromSemantics: true,
                errorBuilder: (_, _, _) =>
                    Icon(hubIcon(card.icon), color: Colors.white),
              ),
            ),
      open: () => _openCard(card),
    );
  }

  Widget? _start(List<HubCard> cards) {
    final here = cards.where(_startsHere).toList();
    if (here.isEmpty) return null;
    final runs = [
      for (final card in here)
        if (runnerCardLevel(widget.state, card.route) != null) card,
    ];
    final trails = [
      for (final card in here)
        if (!runs.contains(card)) card,
    ];
    return HubStart(
      trails: [for (final card in trails) _way(card)],
      runs: [for (final card in runs) _way(card)],
      colors: widget.gradient,
      action: widget.heroAction,
    );
  }

  Widget _hero() => Container(
    key: const ValueKey('hub-gradient-header'),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      gradient: LinearGradient(
        colors: widget.gradient,
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(widget.icon, size: 40, color: Colors.white),
        const SizedBox(height: 8),
        Text(
          _title,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
        if (_desc.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(_desc, style: const TextStyle(color: Color(0xE6FFFFFF))),
        ],
        if (widget.heroAction != null) ...[
          const SizedBox(height: 8),
          widget.heroAction!,
        ],
      ],
    ),
  );

  Widget _aurora(List<HubCard>? cards, Widget? start, List<String> skills) => Scaffold(
    bottomNavigationBar: NativeTabs.tabs.isEmpty
        ? null
        : NativeTabBar(
            active: '/games',
            allowReselect: true,
            accent: WebTheme.accent(widget.state),
            onTap: (route) =>
                Navigator.of(context).pop(HubCardTap(route, tab: true)),
          ),
    body: DecoratedBox(
      decoration: AuroraGlass.backdrop(
        Theme.of(context).brightness == Brightness.dark,
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            AuroraTabHeader(
              route: widget.hubRoute,
              title: _title,
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                tooltip: L.t('back'),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
            Expanded(
              child: cards == null
                  ? const Center(child: CircularProgressIndicator())
                  : LayoutBuilder(
                      builder: (context, box) => Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 700),
                          child: ListView(
                            key: const ValueKey('hub-grid-scroll'),
                            padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
                            children: [
                              if (start != null) ...[
                                start,
                                const SizedBox(height: 12),
                              ] else if (widget.heroAction != null) ...[
                                _hero(),
                                const SizedBox(height: 12),
                              ],
                              if (_catalog != null) ...[
                                _search(skills),
                                const SizedBox(height: 12),
                              ],
                              if (widget.header != null) ...[
                                widget.header!,
                                const SizedBox(height: 12),
                              ],
                              if (cards.isEmpty)
                                Padding(
                                  key: const ValueKey('hub-nothing'),
                                  padding: const EdgeInsets.all(24),
                                  child: Text(
                                    L.t('catalogNothing'),
                                    textAlign: TextAlign.center,
                                  ),
                                )
                              else
                                _cardGrid(cards),
                              if (_footnote.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 16),
                                  child: Text(
                                    _footnote,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    onPopInvokedWithResult: (left, result) {
      if (left) _left(result);
    },
    child: PrimaryScrollController(
      controller: _scroll,
      automaticallyInheritForPlatforms: TargetPlatform.values.toSet(),
      child: Builder(builder: _page),
    ),
  );

  Widget _page(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final all = _cards;
    final seen = <String>{};
    final visible = all == null
        ? null
        : [
            for (final card in all)
              if ((_groupMembers[_groupRepresentatives[card.route]?.route]?.any(
                        _shows,
                      ) ??
                      _shows(card)) &&
                  seen.add(
                    _groupRepresentatives[card.route]?.route ?? card.route,
                  ))
                _groupRepresentatives[card.route] ?? card,
          ];
    final affinity = _affinity;
    final adaptive = visible == null || !_adaptiveOrder
        ? visible
        : PlayingAffinity.promote(visible, (card) {
            var top = affinity.score(card.route, card.levelKey);
            for (final mode in _groupMembers[card.route] ?? const <HubCard>[]) {
              final score = affinity.score(mode.route, mode.levelKey);
              if (score > top) top = score;
            }
            return top;
          });
    final catalog = _catalog;
    final order = _catalogOrder;
    final ranked = adaptive == null || catalog == null || order == null
        ? adaptive
        : (_ranking ??= CatalogRanking(widget.state, catalog)).sort(
            adaptive,
            order,
            title: (card) => card.name,
            routes: (card) =>
                _groupMembers[card.route]
                    ?.where(_inCatalogProfile)
                    .map((mode) => mode.route) ??
                [card.route],
          );
    final pin = widget.pinnedTrail?.route;
    final fixed = _cardOrder;
    if (ranked != null && fixed.isNotEmpty) {
      int at(HubCard card) => switch (fixed.indexOf(card.route)) {
        -1 => fixed.length,
        final found => found,
      };
      ranked.sort((a, b) => at(a).compareTo(at(b)));
    }
    final cards = ranked == null || pin == null
        ? ranked
        : [
            ...ranked.where((card) => card.route == pin),
            ...ranked.where((card) => card.route != pin),
          ];
    final skills = all == null ? const <String>[] : _skills(all);
    final start = cards == null || _searching ? null : _start(cards);
    final grid = start == null
        ? cards
        : [
            for (final card in cards!)
              if (!_startsHere(card)) card,
          ];
    if (ChromeArt.aurora(context)) return _aurora(grid, start, skills);
    return Scaffold(
      appBar: AppBar(
        title: Text(_title.isEmpty ? 'Развилка' : _title),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: L.t('back'),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: all == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                // Language controls stay above the bridge; other hubs keep
                // their existing workout-first order.
                if (start != null) ...[start, const SizedBox(height: 12)]
                else if (widget.heroAction != null) ...[
                  _hero(),
                  const SizedBox(height: 12),
                ],
                if (widget.header != null) ...[
                  widget.header!,
                  const SizedBox(height: 12),
                ],
                if (start == null && widget.heroAction == null && !_searching) ...[
                  _hero(),
                  const SizedBox(height: 16),
                ],
                /*
                 * 🔴 ПОИСК НАД КАРТОЧКАМИ, ФИЛЬТР НИЖЕ — РЕШЕНИЕ ДЕНИСА 04.10.2026 (99628ecf, п. 4):
                 * «в каждом хабе также видимый поиск над карточками, ниже фильтр… не подменять этот UX
                 * поиском в AppBar». Первая редакция (02.10) прятала поиск значком в верхней панели,
                 * потому что поле сдвигало девятую карточку «Конфликта внимания» за экран 390×844; это
                 * решение Денис отменил — развилка прокручивается. Фильтр — только по осмысленным
                 * признакам: навыков у карточек меньше двух — его нет (у «Головоломок» навык один).
                 */
                if (_catalog != null) ...[
                  TextField(
                    key: const ValueKey('hub-search'),
                    controller: _queryText,
                    // Рисунок — поле поиска веба (`HomeCatalogSearch.tsx`), как во вкладке «Игры».
                    style: WebTheme.fieldText(context),
                    textInputAction: TextInputAction.search,
                    decoration: WebTheme.field(
                      context,
                      hint: L.t('catalogSearch'),
                    ),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                  if (skills.length >= 2) ...[
                    const SizedBox(height: 8),
                    Semantics(
                      label: L.t('catalogFilter'),
                      child: DropdownButtonFormField<String?>(
                        key: const ValueKey('hub-filter'),
                        initialValue: _skill,
                        isExpanded: true,
                        decoration: WebTheme.field(context),
                        dropdownColor: WebTheme.of(context).surface,
                        style: WebTheme.fieldText(context),
                        iconEnabledColor: WebTheme.of(context).textSecondary,
                        items: [
                          DropdownMenuItem<String?>(
                            value: null,
                            child: Text(L.t('allGames')),
                          ),
                          for (final k in skills)
                            DropdownMenuItem<String?>(
                              value: k,
                              child: Text(
                                skillTitle(k),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (v) => setState(() => _skill = v),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                ],
                Text(_pick, style: TextStyle(color: scheme.onSurfaceVariant)),
                const SizedBox(height: 8),
                if (grid!.isEmpty)
                  Padding(
                    key: const ValueKey('hub-nothing'),
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      L.t('catalogNothing'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                _cardGrid(grid),
                if (_footnote.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    _footnote,
                    style: TextStyle(
                      fontSize: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}

/// Что вернул хаб оболочке: человек выбрал вот этот маршрут.
class HubCardTap {
  const HubCardTap(
    this.route, {
    this.replace = false,
    this.tab = false,
    this.groupedMode = false,
    this.resumeMode,
    this.launchParams = const {},
  });
  final String route;
  final bool groupedMode;

  /// Selection to restore in the picker after the native game route closes.
  final String? resumeMode;
  final Map<String, String> launchParams;

  /// A tab selection closes the nested hub; it must not reopen on game return.
  final bool tab;

  /// Переход ЗАМЕНОЙ экрана, а не выбором (плашка набора, смена режима — `router.replace` веба, PR #204):
  /// закрыв новый экран, человек возвращается туда, откуда открыл ПРЕЖНИЙ, — в развилку, а не в прежнюю игру
  /// (задача a0fd8105: пять «назад» из «Позиций» после четырёх плашек).
  final bool replace;
}

/// Navigation-only state; never becomes a game preset or a stored preference.
class HubModeResume extends InheritedWidget {
  const HubModeResume({super.key, required this.route, required super.child});

  final String route;

  @override
  bool updateShouldNotify(HubModeResume oldWidget) => route != oldWidget.route;
}

/// Имя на карточке: слово длиннее строки не рвётся посередине («Головоломк-и»), а мельчает.
class _TileName extends StatelessWidget {
  const _TileName(this.name);

  final String name;

  static const _style = TextStyle(
    fontSize: 12.5,
    height: 1.15,
    fontWeight: FontWeight.w800,
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final painter = TextPainter(
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      );
      var widest = 0.0;
      for (final word in name.split(RegExp(r'\s+'))) {
        painter
          ..text = TextSpan(
            text: word,
            style: DefaultTextStyle.of(context).style.merge(_style),
          )
          ..layout();
        widest = math.max(widest, painter.width);
      }
      painter.dispose();
      final fit = widest > box.maxWidth ? box.maxWidth / widest : 1.0;
      return Text(
        name,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        // Полпикселя запаса: ширина строки и сумма букв округляются порознь.
        style: _style.copyWith(
          fontSize: fit == 1 ? null : math.max(9, 12.5 * fit - .5),
        ),
      );
    },
  );
}
