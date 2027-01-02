import 'soft_entry.dart';
import 'app_look.dart';
import 'aurora_scope.dart';
import 'aurora_readability.dart';
import 'main_tab_backdrop.dart';
import 'level_ladder.dart';
import 'reminders.dart';
import 'settings_screen.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'feedback_shot_upload.dart';

import '../games/corsi/screen.dart';
import '../games/puzzles/gardens.dart';
import '../games/sudoku/hub_families.dart';
import '../games/sudoku/rectangle_modes.dart';
import '../games/puzzles/screen.dart';
import '../games/diogen/game.dart';
import '../games/diogen/logic_game.dart';
import '../games/diogen/modal_routes.dart';
import '../games/diogen/screen.dart';
import '../games/n_back/screen.dart';
import '../games/find_move/screen.dart';
import '../games/knights_queens/screen.dart';
import '../games/solitaire_chess/screen.dart';
import '../games/picture_pairs/screen.dart';
import '../games/order_recall/model.dart' show RecallKind;
import '../games/order_recall/screen.dart' show OrderRecallScreen;
import '../games/digit_span/screen.dart';
import '../games/listening_span/screen.dart';
import '../games/language_championship/screen.dart'
    show ChampionshipGame, LanguageChampionshipScreen;
import '../games/language_championship/dictation_series.dart'
    show DictationSeriesKind, DictationSeriesScreen;
import '../games/chess_mate_bank/screen.dart' show MateBank, MateBankScreen;
import '../games/language_championship/hub_cards.dart'
    show championshipHearingCards, championshipLanguageCards;
import '../games/ant/screen.dart';
import '../games/bart/screen.dart';
import '../games/choice_rt/screen.dart';
import '../games/cpt/screen.dart';
import '../games/flanker/screen.dart';
import '../games/conflict_new/model.dart';
import '../games/conflict_new/screen.dart';
import '../games/gonogo/screen.dart';
import '../games/inhibition/screen.dart';
import '../games/iowa/screen.dart';
import '../games/reading_span/screen.dart';
import '../games/posner/screen.dart';
import '../games/proofreading/screen.dart';
import '../games/prl/screen.dart';
import '../games/simon/screen.dart';
import '../games/stop_signal/screen.dart';
import '../games/stroop_emotional/screen.dart';
import '../games/wcst/screen.dart';
import '../games/switching_task/screen.dart';
import '../games/targets/screen.dart';
import '../games/dots_connect/level_bank.dart';
import '../games/dots_connect/screen.dart';
import '../games/memory_matrix/screen.dart';
import '../games/stroop/screen.dart';
import '../games/submarines/duel_model.dart';
import '../games/submarines/screen.dart';
import '../games/logical_fleet/model.dart' show FleetMode, fleetShapesRoute;
import '../games/logical_fleet/retrograde.dart' show fleetRetrogradeRoute;
import '../games/logical_fleet/quad_screen.dart';
import '../games/logical_fleet/garland.dart';
import '../games/logical_fleet/screen.dart';
import '../games/one_line/screen.dart';
import '../games/anagrams/screen.dart';
import '../games/anagrams/links/screen.dart';
import '../games/anagrams/letter_grids/hexa_bank.dart';
import '../games/anagrams/letter_grids/model.dart';
import '../games/anagrams/letter_grids/screen.dart';
import '../games/word_connections/screen.dart';
import '../games/words_hub/championship/model.dart' show WordChampionshipMode;
import '../games/words_hub/championship/screen.dart'
    show ChampionshipWordScreen, championshipWordGroup;
import '../games/words_hub/families.dart';
import '../games/common_letters/screen.dart';
import '../games/alphabet_link/screen.dart';
import '../games/letter_walk/screen.dart';
import '../games/letter_weights/screen.dart';
import '../games/word_search/screen.dart';
import '../games/word_crossword/screen.dart';
import '../games/word_fill/screen.dart';
import '../games/vowel_pairs/screen.dart';
import '../games/kropki_word_pair/screen.dart';
import '../games/semantic_sort/odd_word.dart';
import '../games/anagrams/course/model.dart' show AnagramCourseKind;
import '../games/anagrams/course/screen.dart';
import '../games/anagrams/hub_group.dart';
import '../games/anagrams/all_words_screen.dart';
import '../games/anagrams/crossword_screen.dart';
import '../games/anagrams/ring_screen.dart';
import '../games/anagrams/guess/screen.dart';
import '../games/deep/screen.dart';
import '../games/fractal/screen.dart';
import '../games/goods_sort/challenges.dart';
import '../games/goods_sort/screen.dart';
import '../games/sort_tubes/board.dart' show TubeSkin;
import '../games/cake_sort/board.dart' show CakeSkin;
import '../games/cake_place/screen.dart';
import '../games/block_puzzles/screen.dart';
import '../games/block_puzzles/board.dart' show BlockMode;
import '../games/falling_blocks/fruit_screen.dart';
import '../games/falling_blocks/model.dart';
import '../games/falling_blocks/screen.dart';
import '../games/number_chains/model.dart';
import '../games/number_chains/screen.dart';
import '../games/number_slide/model.dart';
import '../games/number_slide/screen.dart';
import '../games/cake_sort/screen.dart';
import '../games/hanoi/screen.dart';
import '../games/card_layout/screen.dart';
import '../games/pentomino/placement_variants.dart';
import '../games/pentomino/pento_paint_screen.dart';
import '../games/pentomino/planet_rings_screen.dart';
import '../games/pentomino/garland_screen.dart';
import '../games/pentomino/statue_park_screen.dart';
import '../games/pentomino/screen.dart';
import '../games/tower_london/screen.dart';
import '../games/animal_queue/screen.dart';
import '../games/sorting_pilot/boards.dart'
    show beforeQueueRoute, traitChainRoute, flipTubesRoute;
import '../games/sorting_pilot/screen.dart'
    show beforeQueueScreen, traitChainScreen, flipTubesScreen;
import '../games/sorting_workshop/registry.dart' as sorting_workshop;
import '../games/sorting_workshop/screen.dart' show workshopScreen;
import '../games/kids_find/screen.dart';
import '../games/kids_sort/screen.dart';
import '../games/card_solitaire/screen.dart';
import '../games/freecell/screen.dart';
import '../games/traffic_jam/screen.dart';
import '../games/monster_traits/missing_screen.dart';
import '../games/monster_traits/screen.dart';
import '../games/number_run/screen.dart';
import '../games/runner/catalogue.dart';
import '../games/search_runner/screen.dart';
import '../games/roll_and_bank/screen.dart';
import '../games/hidden_character/screen.dart';
import '../games/sort_tubes/screen.dart';
import '../games/mental_rotation/screen.dart';
import '../games/navigator/cardinal_routes.dart';
import '../games/navigator/route_challenges/model.dart' show RouteChallenge;
import '../games/navigator/route_challenges/screen.dart' show RouteChallengeScreen;
import '../games/navigator/route_programs/model.dart' show ProgramMode;
import '../games/navigator/route_programs/screen.dart' show RouteProgramScreen;
import '../games/navigator/route_networks/model.dart' show NetworkMode;
import '../games/navigator/route_networks/screen.dart' show RouteNetworkScreen;
import '../games/navigator/spatial_workshop/model.dart' as spatial_workshop;
import '../games/navigator/spatial_workshop/screen.dart' show WorkshopScreen;
import '../games/navigator/dice_route.dart';
import '../games/navigator/hex_routes.dart';
import '../games/navigator/jump_sums.dart';
import '../games/navigator/screen.dart';
import '../games/trail_making/screen.dart';
import '../games/samurai/screen.dart';
import '../games/cube_route/screen.dart';
import '../games/flip/switch_panel.dart';
import '../games/spatial_hub/screen.dart' hide HubCard;
import '../games/spatial_hub/trail.dart';
import '../games/spatial_lab/hex_arrows.dart';
import '../games/spatial_lab/screen.dart';
import '../games/spatial_lab/tile_variants.dart';
import '../games/spatial_clock/screen.dart';
import '../games/spatial_cuts/grid_cuts.dart';
import '../games/spatial_cuts/screen.dart';
import '../games/spatial_cuts/hex_reassembly.dart';
import '../games/spatial_cuts/digit_reassembly.dart';
import '../games/spatial_cuts/triangular_cuts.dart';
import '../games/spatial_cuts/triangular_screen.dart';
import '../games/spatial_lamps/screen.dart';
import '../games/arrow_clearance/screen.dart';
import '../games/spatial_points/screen.dart';
import '../games/spatial_rings/screen.dart';
import '../games/spatial_pinball/screen.dart';
import '../games/spatial_vanes/screen.dart';
import '../games/spatial_pyramid/screen.dart';
import '../games/spatial_polyhedron/screen.dart';
import '../games/spatial_prime_snakes/screen.dart';
import '../games/spatial_arrow_loop/screen.dart';
import '../games/spatial_cuboid_snakes/screen.dart';
import '../games/spatial_winds/screen.dart';
import '../games/spatial_snakes/screen.dart';
import '../games/spatial_hex_loops/screen.dart';
import '../games/spatial_loop_editor/screen.dart';
import '../games/world_loops/catalogue.dart';
import '../games/world_loops/screen.dart';
import '../games/spatial_symmetry/screen.dart';
import '../games/spatial_unique_route/screen.dart';
import '../games/spatial_span/screen.dart';
import '../games/sudoku/modes.dart';
import '../games/sudoku/variant_modes.dart' show sudokuVariantRoute;
import '../games/cats/screen.dart';
import '../games/sudoku/screen.dart';
import '../games/sudoku/championship/puzzle.dart';
import '../games/sudoku/championship/screen.dart';
import '../games/mahjong/screen.dart';
import '../games/matchstick_math/screen.dart';
import '../games/mine_field/screen.dart';
import '../games/long_division/screen.dart';
import '../games/invisible_mathrax/screen.dart';
import '../games/suguru_dice/screen.dart';
import '../games/poker_divider/screen.dart';
import '../games/linesweeper/screen.dart';
import '../games/linesweeper_pair/screen.dart';
import '../games/mobile_balance/screen.dart';
import '../games/math_slider/screen.dart';
import '../games/championship_count/model.dart' show ChampionshipCountMode;
import '../games/championship_count/screen.dart' show ChampionshipCountScreen;
import '../games/math_sprint/screen.dart';
import '../games/number_bonds/screen.dart';
import '../games/number_triplets/screen.dart';
import '../games/ospan/screen.dart';
import '../games/sdmt/screen.dart';
import '../games/counter/screen.dart';
import '../games/sum_mixed/screen.dart';
import '../games/find_differences/screen.dart';
import '../games/counting_hub/screen.dart';
import '../games/authored_trails/registry.dart';
import 'update_news.dart';
import 'workout_trail_guest.dart';
import '../games/search_hub/screen.dart';
import '../games/span_hub/screen.dart';
import '../games/span_hub/trail_screen.dart';
import '../games/attention_trail/families.dart';
import '../games/attention_trail/screen.dart';
import '../games/attention_trail/inventory.dart' show attentionHubModeSuites;
import '../games/attention_trail/family_preview.dart';
import '../games/authored_trails/existing_cards.dart';
import '../games/languages/trail/screen.dart';
import '../games/rectangle_count/screen.dart';
import '../games/pointing_crowd/screen.dart';
import '../games/pyramid_climbers/screen.dart';
import '../games/fish_ships/screen.dart';
import '../games/domino_hitori/screen.dart';
import '../games/domino_square/screen.dart';
import '../games/open_pairs/screen.dart';
import '../games/championship_search/model.dart' show ChampionshipSearchMode;
import '../games/championship_search/screen.dart' show ChampionshipSearchScreen;
import '../games/visual_search/screen.dart';
import '../games/set_game/screen.dart';
import '../games/object_tracker/screen.dart';
import '../games/pattern/screen.dart';
import '../games/quick_count/screen.dart';
import '../games/schulte/screen.dart';
import '../games/schulte/series_screen.dart';
import '../games/pause/screen.dart';
import 'asset_server.dart';
import 'l10n.dart';
import 'leaderboard.dart';
import 'feedback_fab.dart';
import 'feedback_installation.dart';
import 'feedback_reply_notice.dart';
import 'feedback_screen.dart';
import 'mic_permission.dart';
import 'home_screen.dart';
import 'profile_picker.dart';
import 'profile_picker_model.dart';
import 'profiles.dart';
import 'playing_affinity.dart';
import 'screen_ui.dart';
import 'screen_model_recovery.dart';
import 'native_tabs.dart';
import 'stats_screen.dart';
import 'cloud_pilot.dart';
import 'streak_calendar_screen.dart';
import 'assessment_result_screen.dart';
import 'today_screen.dart';
import 'onboarding_screen.dart';
import 'friends_model.dart' show enterFriends;
import 'friends_screen.dart';
import 'shop_screen.dart';
import 'whats_new_screen.dart';
import 'pet_cat.dart';
import 'pet_screen.dart';
import 'info_screens.dart';
import 'walking_pet.dart';
import 'web_theme.dart';
import '../synapse/synapse_feed.dart';
import '../games/sorting_hub/screen.dart';
import '../games/faces_names/screen.dart';
import '../games/memory_palace/screen.dart';
import '../games/mnemonics/screen.dart';
import '../games/rmet/screen.dart';
import '../games/word_pairs/screen.dart';
import '../games/vocab_srs/screen.dart';
import '../games/languages/learning_hub_button.dart';
import '../games/languages/learning_profile.dart';
import '../games/semantic_sort/screen.dart';
import '../games/cloze/screen.dart';
import '../games/lexical_decision/screen.dart';
import '../games/story_recall/screen.dart';
import '../games/phonemic_fluency/screen.dart';
import '../games/pseudoword_echo/screen.dart';
import '../games/phoneme_pairs/screen.dart';
import '../games/chinese_tones/screen.dart';
import '../games/dictation/screen.dart';
import '../games/rhythm_pitch/screen.dart';
import 'catalog.dart';
import 'catalog_screen.dart';
import 'hub_screen.dart';
import 'standalone_game_homes.dart';
import 'warmup_bridge.dart';
import 'warmup_step_bridge.dart';
import 'warmup_owner.dart';
import 'game_pet.dart';
import 'tab_chrome.dart';
import 'session_report.dart';
import 'game_preset.dart';
import 'app_theme.dart';
import 'crystal_palette.dart';
import 'design_template.dart';
import 'game_rules.dart';
import 'level_transition.dart';
import 'game_sound_family.dart';
import 'game_shell.dart';
import 'puzzle_routes.g.dart';
import '../games/chess_blind/screen.dart';
import '../games/chess_hub/screen.dart';
import '../games/scholars_mate/screen.dart';
import 'shared_state.dart';
import 'restart_scope.dart';
import 'tap_latency.dart';
import 'warmup_screens.dart';

/// Ключи строк «чем вариант отличается» (SDK-03) — списком, чтобы
/// `tools/embed-l10n.mjs` собрал их в словарь: в коде они зовутся через
/// `modeDetails` данными, литералом в вызове их нет.
const sudokuHubDetailKeys = <String>[
  'sudokuHubDiffTowersNative',
  'sudokuHubDiffTowersTatham',
  'sudokuHubDiffUnequalNative',
  'sudokuHubDiffUnequalTatham',
];

/// ГИБРИД: снаружи Flutter, внутри — НЫНЕШНЕЕ ПРИЛОЖЕНИЕ ЦЕЛИКОМ.
///
/// 🔴 ПОЧЕМУ НЕ СВОЙ СПИСОК ИГР. Первый вариант пилота рисовал собственное меню
/// из перенесённых игр. Для замеров этого хватало, но продукту не годится: у
/// человека пропали бы главная, каталог, питомец, зарядки, статистика — всё, что
/// ещё не перенесено. Поэтому корень — веб-сборка как есть, а Flutter
/// ПЕРЕХВАТЫВАЕТ переход на перенесённые игры и показывает нативный экран.
/// Так переезд идёт по одной игре, и на каждом шаге приложение целое.
///
/// Прогресс общий: [SharedState] вливает снимок в страницу до её кода и ловит
/// каждую запись обратно.
class HybridApp extends StatefulWidget {
  static const nightWorkoutRoute = '/warmup-night';
  static const _languagesAccent = Color(0xFF0891B2);
  static const _languagesWarmup = WarmupBridgeHeader(
    bridgeId: 'languages',
    accent: _languagesAccent,
  );

  /// Скрипт страницы: дождаться адреса [path] (не дольше 60 кадров), ещё два кадра — и сказать
  /// оболочке `painted`. Адрес сверяется так же, как в [_onPagePath]: без `.html` и `/index`.
  static String paintedScript(int gen, String path) =>
      '(function(){var g=$gen,p=${jsonEncode(path)},n=0;'
      'var post=function(){try{window.${SharedState.channel}.postMessage(JSON.stringify({op:"painted",gen:g}));}catch(e){}};'
      'var here=function(){var x=location.pathname.replace(/\\.html\$/,"").replace(/\\/index\$/,"");return x||"/";};'
      'var wait=function(){if(here()!==p&&n++<60){requestAnimationFrame(wait);return;}'
      'requestAnimationFrame(function(){requestAnimationFrame(post);});};wait();})();';

  const HybridApp({
    super.key,
    required this.state,
    required this.server,
    this.cloudPilot,
  });

  final SharedState state;
  final CloudPilot? cloudPilot;

  /// Раздача вложенной веб-сборки — внутри приложения, см. [AssetServer].
  final AssetServer server;

  /// 🔴 ЭКРАНЫ ОБОЛОЧКИ — НЕ ИГРЫ: выбор зарядки и её итог (задача 748c3f5f,
  /// `warmup_screens.dart`). Отдельно от [native], потому что обходы-переписи проб
  /// считают каждый адрес [native] игрой с правилами, уровнями и разбором.
  /// Считает за ними по-прежнему страница — здесь только рисунок по её модели.
  static Map<String, Widget Function(SharedState)> get shell => {
    WarmupPickerScreen.route: (_) => const WarmupPickerScreen(),
    '/warmup-complete': (_) => const WarmupCompleteScreen(),
    '/warmup-bridge': (_) => const WarmupBridgeScreen(),
    // ⚠️ `/games` здесь больше НЕТ: вкладка «Игры» — не экран поверх страницы, а вкладка
    // оболочки рядом с ней (`NativeTabs.native`, задача 5136754e). См. `_onPagePath`.
    // Настройки на Flutter (задача eae0879c) — пишут те же ключи, что веб; главная открывает их по `/settings`.
    '/settings': (s) => SettingsScreen(state: s),
    // «Сегодня» (чек-лист тренажёров 07.12.2026): считает сам, модели страницы не ждёт. Здесь — для
    // адреса и проб; в приложении экран строит `_openNative` с переходом в игры (`_openFromCatalog`).
    TodayScreen.route: (s) => TodayScreen(state: s, onOpen: (_) {}),
  };

  /*
   * 🔴 ЭКРАН ОБОЛОЧКИ ПО МОДЕЛИ СТРАНИЦЫ ОТКРЫВАЕТСЯ УВОДОМ СТРАНИЦЫ, А НЕ ПОВЕРХ НЕЁ.
   *
   * Выбор и итог зарядки и мост рисуют модель, которую считает страница НА ЭТОМ ЖЕ адресе
   * (`warmupUi.ts`). Положенный поверх Главной, экран ждал её вечно: белый экран с кругом —
   * «нажал Зарядку — приложение висит» (Денис 30.10; замер на эмуляторе: 2.56.44 и 2.56.45,
   * Classic «Выбрать» и «Аврора» — плитка и «СТАРТ» шапки). Вкладка «Зарядка» шла через страницу
   * (`_selectTab`) и работала: страница уходит на адрес, присылает `op:'route'`, перехват кладёт
   * экран и страница шлёт модель. Настройки модели страницы не ждут — их кладём сразу.
   */
  static bool opensThroughPage(String route) =>
      shell.containsKey(route) &&
      route != '/settings' &&
      route != TodayScreen.route;

  /// Игра перенесена → строится нативно. Ключ — путь маршрута веб-сборки.
  static Map<String, Widget Function(SharedState)> get native => {
    for (final bank in MateBank.values)
      bank.route: (s) => MateBankScreen(state: s, bank: bank),
    for (final game in diogenLogicGames)
      game.route: (s) => DiogenScreen.logic(state: s, game: game),
    suguruDiceRoute: (s) => SuguruDiceScreen(state: s),
    invisibleMathraxRoute: (s) => InvisibleMathraxScreen(state: s),
    pokerDividerRoute: (s) => PokerDividerScreen(state: s),
    longDivisionRoute: (s) => LongDivisionScreen(state: s),
    numericPyramidGame.route: (s) => DiogenScreen.logic(state: s, game: numericPyramidGame),
    balancedParityGame.route: (s) => DiogenScreen.logic(state: s, game: balancedParityGame),
    dicePokerGame.route: (s) => DiogenScreen.logic(state: s, game: dicePokerGame),
    tomTomGame.route: (s) => DiogenScreen.logic(state: s, game: tomTomGame),
    summonGame.route: (s) => DiogenScreen.logic(state: s, game: summonGame),
    largestNumberGame.route: (s) => DiogenScreen.logic(state: s, game: largestNumberGame),
    kakuroGame.route: (s) => DiogenScreen.logic(state: s, game: kakuroGame),
    productsGame.route: (s) => DiogenScreen.logic(state: s, game: productsGame),
    dartsGame.route: (s) => DiogenScreen.logic(state: s, game: dartsGame),
    kakurasuGame.route: (s) => DiogenScreen.logic(state: s, game: kakurasuGame),
    '/games/tent-pairs': (s) => DiogenScreen(state: s, game: DiogenGame.tentPairs),
    linesweeperPairRoute: (s) => LinesweeperPairScreen(state: s),
    linesweeperRoute: (s) => LinesweeperScreen(state: s),
    mineFieldRoute: (s) => MineFieldScreen(state: s),
    '/games/colored-mines': (s) => DiogenScreen(state: s, game: DiogenGame.coloredMines),
    '/games/tower-product': (s) => DiogenScreen(state: s, game: DiogenGame.towerProduct),
    '/games/strip-magnets': (s) => DiogenScreen(state: s, game: DiogenGame.stripMagnets),
    '/games/program-robot': (s) => DiogenScreen(state: s, game: DiogenGame.robot),
    '/games/broken-calculator': (s) => DiogenScreen(state: s, game: DiogenGame.calculator),
    '/games/rolling-maze': (s) => DiogenScreen(state: s, game: DiogenGame.rollingMaze),
    '/games/counting-circles': (s) => DiogenScreen(state: s, game: DiogenGame.circles),
    squareGardensRoute: (s) =>
        PuzzlesScreen(state: s, mode: 'Rectangles', gardens: gardensBoard),
    '/games/tower-minimax': (s) => DiogenScreen(state: s, game: DiogenGame.minimax),
    '/games/sudoku-creasing': (s) => DiogenScreen(state: s, game: DiogenGame.creasing),
    '/games/sudoku-alternating-stripes': (s) => DiogenScreen(state: s, game: DiogenGame.stripe),
    '/games/sudoku-flame-path': (s) => DiogenScreen(state: s, game: DiogenGame.flame),
    '/games/sudoku-pinocchio': (s) => DiogenScreen(state: s, game: DiogenGame.pinocchio),
    '/games/sudoku-clone': (s) => DiogenScreen(state: s, game: DiogenGame.clone),
    '/games/sudoku-anti-clone': (s) => DiogenScreen(state: s, game: DiogenGame.antiClone),
    if (hubTrailsPreview)
      for (final trail in HubTrailKind.values) trail.route: trail.screen,
    spatialTrailCard.route: (s) => SpatialRotationTrail(
      state: s,
      includeTatham: true,
      configureHubTrail: true,
    ),
    spanTrailCard.route: (s) => SpanTrailScreen(state: s),
    attentionTrailCard.route: (s) => AttentionTrailScreen(state: s),
    wordsTrailCard.route: (s) =>
        LanguageTrailScreen(state: s, standalone: true),
    /*
         * 🔴 АНАГРАММЫ — ЧЕТЫРЕ РАЗНЫЕ ИГРЫ ЗА ОДНИМ АДРЕСОМ, и каждая получает
         * свой ключ. Голый `/games/anagrams` ведёт на классику: это режим по
         * умолчанию на экране настройки, и человек, пришедший по ссылке без
         * хвоста, попадает туда же, куда попал бы в вебе.
         *
         * ⚠️ Включено ТОЛЬКО когда готовы все четыре. Один ключ без хвоста
         * накрыл бы разом все режимы, и человек, выбравший кроссворд, получил бы
         * классику — а проба бы этого не заметила: маршрут-то открывается.
         */
    '/games/anagrams?course=native': (s) =>
        AnagramCourseScreen(state: s, kind: AnagramCourseKind.native),
    '/games/anagrams?course=foreign': (s) =>
        AnagramCourseScreen(state: s, kind: AnagramCourseKind.foreign),
    '/games/anagrams': (s) => AnagramsScreen(state: s),
    '/games/semantic-sort?mode=odd-word': (s) => OddWordScreen(state: s),
    '/games/word-connections': (s) => WordConnectionsScreen(state: s),
    '/games/anagrams?mode=linked-grid': (s) =>
        LetterGridScreen(state: s, mode: LetterGridMode.linked),
    '/games/anagrams?mode=honeycomb': (s) =>
        LetterGridScreen(state: s, mode: LetterGridMode.honeycomb),
    hexaWordsRoute: (s) =>
        LetterGridScreen(state: s, mode: LetterGridMode.hexa),
    '/games/anagrams?mode=links': (s) => WordLinksScreen(state: s),
    '/games/anagrams?mode=classic': (s) => AnagramsScreen(state: s),
    '/games/anagrams?mode=all': (s) => AllWordsScreen(state: s),
    '/games/anagrams?mode=cross': (s) => CrosswordScreen(state: s),
    '/games/anagrams?mode=square': (s) => RingScreen(state: s),
    '/games/anagrams?mode=guess': (s) => GuessWordScreen(state: s),
    for (final mode in DotsMode.values)
      mode.route: (s) => DotsConnectScreen(state: s, mode: mode),
    '/games/one-line': (s) => OneLineScreen(state: s),
    '/games/reading-span': (s) => ReadingSpanScreen(state: s),
    '/games/digit-span': (s) => DigitSpanScreen(state: s),
    '/games/memory-matrix': (s) => MemoryMatrixScreen(state: s),
    '/games/corsi': (s) => CorsiScreen(state: s),
    '/games/n-back': (s) => NBackScreen(state: s),
    '/games/picture-pairs': (s) => PicturePairsScreen(state: s),
    '/games/picture-order': (s) =>
        OrderRecallScreen(state: s, kind: RecallKind.pictures),
    '/games/card-order': (s) => OrderRecallScreen(state: s, kind: RecallKind.cards),
    '/games/listening-span': (s) => ListeningSpanScreen(state: s),
    '/games/schulte': (s) => SchulteScreen(state: s),
    // Серия блоков — шаг зарядки `schulte-blocks` шлёт `?series=1` (задача 1b6338c1).
    '/games/schulte?series=1': (s) => SchulteSeriesScreen(state: s),
    // «Пауза / Зарядка» — хаб практик; `?set=…` доходит до экрана через GamePreset.
    '/games/pause': (s) => PauseScreen(state: s),
    // «Дыхание» слито в «Паузу» (решение Дениса 30.09): тот же экран, режим дыхания,
    // партия пишется под прежним `breathing`. Техника шага зарядки — `?tech=`.
    '/games/breathing': (s) =>
        PauseScreen(state: s, flavor: PauseFlavor.breathing),
    // «Гимнастика для глаз» слита туда же: лестница 15 уровней и 11 узоров перенесены
    // со сверкой по живому экрану, партия — под прежним `eye_gym`.
    '/games/eye-gym': (s) => PauseScreen(state: s, flavor: PauseFlavor.eyeGym),
    '/games/mahjong': (s) => MahjongScreen(state: s),
    '/games/matchstick-math': (s) => MatchstickMathScreen(state: s),
    matchstickRomanRoute: (s) => MatchstickMathScreen(state: s, roman: true),
    '/games/mobile-balance': (s) => MobileBalanceScreen(state: s),
    '/games/number-triplets': (s) => NumberTripletsScreen(state: s),
    arithmeticSquareGame.route: (s) =>
        DiogenScreen.logic(state: s, game: arithmeticSquareGame),
    '/games/math-slider': (s) => MathSliderScreen(state: s),
    '/games/object-tracker': (s) => ObjectTrackerScreen(state: s),
    '/games/quick-count': (s) => QuickCountScreen(state: s),
    '/games/pattern': (s) => PatternScreen(state: s),
    '/games/math-sprint': (s) => MathSprintScreen(state: s),
    for (final mode in ChampionshipCountMode.values)
      if (mode != ChampionshipCountMode.weekday)
        mode.route: (s) => ChampionshipCountScreen(state: s, mode: mode),
    '/games/calendar-weekday': (s) =>
        ChampionshipCountScreen(state: s, mode: ChampionshipCountMode.weekday),
    '/games/number-bonds': (s) => NumberBondsScreen(state: s),
    '/games/ospan': (s) => OspanScreen(state: s),
    '/games/sdmt': (s) => SdmtScreen(state: s),
    '/games/set-game': (s) => SetGameScreen(state: s),
    '/games/counter': (s) => CounterScreen(state: s),
    // «Собери сумму · Вперемешку» — режим набора, не игра реестра (`games/sum_mixed/route.dart`).
    '/games/counter?mode=mixed': (s) => SumMixedScreen(state: s),
    // «Числовой забег» (задача 41845727): на общем ядре дороги раннеров; веб-страница с WebGL
    // остаётся для веб-сборки, в приложении — нативный экран.
    '/games/number-run': (s) => NumberRunScreen(state: s),
    ...runnerRoutes,
    ...diogenModalRoutes,
    '/games/find-differences': (s) => FindDifferencesScreen(state: s),
    dominoHitoriRoute: (s) => DominoHitoriScreen(state: s),
    dominoSquareRoute: (s) => DominoPlacementScreen(state: s),
    dominoConstructionRoute: (s) => DominoPlacementScreen(state: s, construction: true),
    fishShipsRoute: (s) => FishShipsScreen(state: s),
    pyramidClimbersRoute: (s) => PyramidClimbersScreen(state: s),
    pointingCrowdRoute: (s) => PointingCrowdScreen(state: s),
    openPairsRoute: (s) => OpenPairsScreen(state: s),
    rectangleCountRoute: (s) => RectangleCountScreen(state: s),
    '/games/visual-search': (s) => VisualSearchScreen(state: s),
    for (final mode in ChampionshipSearchMode.values)
      mode.route: (s) => ChampionshipSearchScreen(state: s, mode: mode),
    '/games/stroop': (s) => StroopScreen(state: s),
    '/games/flanker': (s) => FlankerScreen(state: s),
    '/games/simon': (s) => SimonScreen(state: s),
    '/games/sudoku': (s) =>
        SudokuScreen(state: s, showLevelSetup: true, useAuthoredTrail: true),
    classicalSudokuCard.route: (s) =>
        SudokuScreen(state: s, mode: SideMode.classic, showLevelSetup: true),
    // Режимы той же доски: адрес отличается только хвостом, экран — тот же.
    '/games/sudoku?mode=classic': (s) => SoftEntryRoute(
      state: s,
      game: 'sudoku_classic',
      intro: (completed) => SudokuScreen(
        state: s,
        mode: SideMode.classic,
        showLevelSetup: true,
        onRegularLevels: completed,
      ),
      regular: (_) => SudokuScreen(state: s, mode: SideMode.classic),
    ),
    '/games/sudoku?mode=towers': (s) => SoftEntryRoute(
      state: s,
      game: 'sudoku_towers',
      intro: (completed) => SudokuScreen(
        state: s,
        mode: SideMode.towers,
        showLevelSetup: true,
        onRegularLevels: completed,
      ),
      regular: (_) => SudokuScreen(state: s, mode: SideMode.towers),
    ),
    '/games/sudoku?mode=unequal': (s) => SoftEntryRoute(
      state: s,
      game: 'sudoku_unequal',
      intro: (completed) => SudokuScreen(
        state: s,
        mode: SideMode.unequal,
        showLevelSetup: true,
        onRegularLevels: completed,
      ),
      regular: (_) => SudokuScreen(state: s, mode: SideMode.unequal),
    ),
    for (final mode in sudokuVariantModes)
      sudokuVariantRoute(mode): (s) =>
          SudokuScreen(state: s, mode: mode, showLevelSetup: true),
    // «Судоку для малышей» (4×4, звери) — только нативно: доски строит junior.dart.
    '/games/sudoku?mode=junior-size': (s) => SoftEntryRoute(
      state: s,
      game: 'sudoku_junior',
      intro: (completed) => SudokuScreen(
        state: s,
        mode: SideMode.animals,
        showLevelSetup: true,
        onRegularLevels: completed,
      ),
      regular: (_) => SudokuScreen(state: s, junior: true),
    ),
    '/games/sudoku?mode=junior': (s) =>
        SudokuScreen(state: s, junior: true, showLevelSetup: true),
    // «Киллер» и «Свободно» — режимы переключателя веб-экрана, потерянные при переносе
    // (задача 55b97845): карточки развилки ведут сюда.
    '/games/sudoku?mode=killer': (s) => SoftEntryRoute(
      state: s,
      game: 'sudoku_killer',
      intro: (completed) => SudokuScreen(
        state: s,
        mode: SideMode.killer,
        showLevelSetup: true,
        onRegularLevels: completed,
      ),
      regular: (_) => SudokuScreen(state: s, mode: SideMode.killer),
    ),
    '/games/sudoku?mode=free': (s) => SoftEntryRoute(
      state: s,
      game: 'sudoku_free',
      intro: (completed) => SudokuScreen(
        state: s,
        mode: SideMode.free,
        showLevelSetup: true,
        onRegularLevels: completed,
      ),
      regular: (_) => SudokuScreen(state: s, mode: SideMode.free),
    ),
    // «Кошки» (Queens / Star Battle) — первая игра, рождённая сразу нативной:
    // веб-страницы у неё нет вовсе, поэтому перехват не «отнимает» веб-версию,
    // а является единственным входом. Карточку в развилку кладёт координатор.
    '/games/cats?mode=sizes': (s) =>
        CatsScreen(state: s, showLevelSetup: true, sizeLadder: true),
    '/games/cats': (s) => CatsScreen(state: s, showLevelSetup: true),
    // Развилки раздела — на ОБЩЕМ экране каркаса: карточки уже лежат в
    // `assets/hubs.json`, вторая копия начала бы отставать молча.
    '/games/sudoku-linked': (s) => ChampionshipSudokuScreen(
      state: s, variant: ChampionshipVariant.linked,
    ),
    '/games/sudoku-hex-flower': (s) => ChampionshipSudokuScreen(
      state: s, variant: ChampionshipVariant.flower,
    ),
    '/games/sudoku-parity-polyomino': (s) => ChampionshipSudokuScreen(
      state: s, variant: ChampionshipVariant.polyomino,
    ),
    '/games/sudoku-hub': (s) => HubScreen(
      state: s,
      hubRoute: '/games/sudoku-hub',
      pinnedTrail: sudokuTrailCard,
      moreTrails: {HubTrailKind.puzzles.route},
      additionalCards: [
        ?HubTrailKind.puzzles.previewCard,
        classicalSudokuCard,
        ...sudokuHubExtraCards,
      ],
      absorbedRoutes: const {'/games/puzzles?mode=Solo'},
      cardOrder: [
        for (final sections in sudokuHubSections.values)
          sections.first.routes.first,
      ],
      icon: Icons.apps,
      gradient: const [Color(0xFF3B2F7A), Color(0xFF5B4D9E)],
      isNative: native.containsKey,
      standaloneHomes: StandaloneGameHomes.sudoku,
      modeHomes: true,
      modeGroups: sudokuHubFamilies,
    ),
    '/games/sudoku-samurai': (s) =>
        SamuraiScreen(state: s, showLevelSetup: true),
    '/games/sudoku-fractal': (s) =>
        FractalScreen(state: s, showLevelSetup: true),
    '/games/sudoku-fractal-deep': (s) =>
        DeepScreen(state: s, showLevelSetup: true),
    '/games/go-no-go': (s) => GoNoGoScreen(state: s),
    '/games/mental-rotation': (s) => MentalRotationScreen(state: s),
    stoneRoute: (s) =>
        CardinalRouteScreen(state: s, mode: CardinalRouteMode.stones),
    columnMazeRoute: (s) =>
        CardinalRouteScreen(state: s, mode: CardinalRouteMode.maze),
    diceRoute: (s) => DiceRouteScreen(state: s),
    for (final mode in RouteChallenge.values)
      mode.route: (s) => RouteChallengeScreen(state: s, mode: mode),
    for (final mode in ProgramMode.values)
      mode.route: (s) => RouteProgramScreen(state: s, mode: mode),
    for (final mode in NetworkMode.values)
      mode.route: (s) => RouteNetworkScreen(state: s, mode: mode),
    for (final mode in spatial_workshop.WorkshopMode.values)
      mode.route: (s) => WorkshopScreen(state: s, mode: mode),
    hexCycleRoute: (s) => HexRouteScreen(state: s, mode: HexRouteMode.cycle),
    hexRallyRoute: (s) => HexRouteScreen(state: s, mode: HexRouteMode.rally),
    jumpSumsRoute: (s) => JumpSumsScreen(state: s),
    '/games/navigator': (s) => NavigatorScreen(state: s),
    '/games/trail-making': (s) => TrailMakingScreen(state: s),
    '/games/spatial-span': (s) => SpatialSpanScreen(state: s),
    markedCubeRoute: (s) => CubeRouteScreen(state: s, mode: CubeRouteMode.dots),
    numberedCubeRoute: (s) =>
        CubeRouteScreen(state: s, mode: CubeRouteMode.faces),
    switchPanelRoute: (s) => SwitchPanelScreen(state: s),
    // Все четыре упражнения лаборатории перенесены, поэтому перехват честен: адрес с
    // `?mode=` попадает в ту же строку карты, и ни один режим не остаётся в вебе.
    symmetricLineRoute: (s) => SymmetricLineScreen(state: s),
    sectionSnakeRoute: (s) =>
        LoopEditorScreen(state: s, mode: LoopEditorMode.sections),
    cityWallRoute: (s) => LoopEditorScreen(state: s, mode: LoopEditorMode.city),
    for (final mode in worldModes)
      mode.route: (s) => WorldLoopScreen(state: s, rule: mode),
    robotLoopRoute: (s) =>
        LoopEditorScreen(state: s, mode: LoopEditorMode.robots),
    cubeNumberLoopRoute: (s) =>
        LoopEditorScreen(state: s, mode: LoopEditorMode.cube),
    honeycombLoopsRoute: (s) => HexLoopScreen(state: s, mode: HexLoopMode.many),
    markedHexLoopRoute: (s) =>
        HexLoopScreen(state: s, mode: HexLoopMode.clockwise),
    hiddenSnakeRoute: (s) => SnakeScreen(state: s, mode: SnakeMode.hidden),
    stripedSnakeRoute: (s) => SnakeScreen(state: s, mode: SnakeMode.striped),
    uniqueRoute: (s) => UniqueRouteScreen(state: s),
    countedLoopRoute: (s) => SnakeScreen(state: s, mode: SnakeMode.loop),
    digitReassemblyRoute: (s) => DigitReassemblyScreen(state: s),
    hexReassemblyRoute: (s) => HexReassemblyScreen(state: s),
    cuboidSnakesRoute: (s) => CuboidSnakesScreen(state: s),
    arrowLoopRoute: (s) => ArrowLoopScreen(state: s),
    primeSnakesRoute: (s) => PrimeSnakesScreen(state: s),
    polyhedronFlyRoute: (s) => PolyhedronFlyScreen(state: s),
    pyramidRoute: (s) => PyramidScreen(state: s),
    pinballRoute: (s) => PinballScreen(state: s),
    weatherVanesRoute: (s) => WeatherVanesScreen(state: s),
    fiveRingsRoute: (s) => FiveRingsScreen(state: s),
    fourWindsRoute: (s) => FourWindsScreen(state: s),
    arithmeticCutsRoute: (s) =>
        TriangleCutScreen(state: s, mode: TriangleCutMode.areas),
    similarCutsRoute: (s) =>
        TriangleCutScreen(state: s, mode: TriangleCutMode.similar),
    fewestCutsRoute: (s) => GridCutScreen(state: s, mode: GridCutMode.fewest),
    tenCutsRoute: (s) => GridCutScreen(state: s, mode: GridCutMode.ten),
    cornerCutsRoute: (s) => GridCutScreen(state: s, mode: GridCutMode.corners),
    clockSectorsRoute: (s) => ClockSectorsScreen(state: s),
    '/games/arrow-clearance': (s) => ArrowClearanceScreen(state: s),
    fourLampsRoute: (s) => FourLampsScreen(state: s),
    distancesRoute: (s) =>
        PointPuzzleScreen(state: s, mode: PointPuzzleMode.distances),
    trianglesRoute: (s) =>
        PointPuzzleScreen(state: s, mode: PointPuzzleMode.triangles),
    hexArrowsRoute: (s) => HexArrowsScreen(state: s),
    keypadRoute: (s) =>
        TileVariantScreen(state: s, variant: TileVariant.keypad),
    slidePipeRoute: (s) =>
        TileVariantScreen(state: s, variant: TileVariant.pipe),
    '/games/spatial-lab': (s) => SpatialLabScreen(state: s),
    '/games/spatial-hub': (s) => SpatialHubScreen(state: s),
    goodsClassicRoute: (s) => GoodsSortScreen(state: s),
    goodsDailyRoute: (s) => GoodsSortScreen(state: s, daily: true),
    goodsWorkshopRoute: (s) => GoodsSortScreen(state: s, workshop: true),
    '/games/water-sort': (s) => SortTubesScreen(
      state: s,
      gameId: 'water_sort',
      title: L.t('waterSort'),
      skin: TubeSkin.water,
    ),
    '/games/ball-sort': (s) => SortTubesScreen(
      state: s,
      gameId: 'ball_sort',
      title: L.t('ballSort'),
      skin: TubeSkin.balls,
    ),
    '/games/nut-sort': (s) => SortTubesScreen(
      state: s,
      gameId: 'nut_sort',
      title: L.t('nutSort'),
      skin: TubeSkin.nuts,
    ),
    '/games/cake-sort': (s) => CakeSortScreen(
      state: s,
      gameId: 'cake_sort',
      title: L.t('cakeSort'),
      skin: CakeSkin.cake,
    ),
    '/games/pizza-sort': (s) => CakeSortScreen(
      state: s,
      gameId: 'pizza_sort',
      title: L.t('pizzaSort'),
      skin: CakeSkin.pizza,
    ),
    // «Расстановка» (24.12.2026): тарелки ставят на стол, экран только нативный.
    '/games/number-slide': (s) => NumberSlideScreen(state: s, mode: SlideDifficulty.medium),
    for (final mode in SlideDifficulty.values.where((m) => m != SlideDifficulty.medium))
      mode.route: (state) => NumberSlideScreen(state: state, mode: mode),
    '/games/number-chains': (s) => NumberChainsScreen(state: s, difficulty: ChainDifficulty.medium),
    for (final difficulty in ChainDifficulty.values.where((m) => m != ChainDifficulty.medium))
      difficulty.route: (s) => NumberChainsScreen(state: s, difficulty: difficulty),
    '/games/falling-blocks': (s) => FallingBlocksScreen(state: s, mode: FallingMode.numbers),
    for (final mode in FallingMode.values.where((m) => m != FallingMode.numbers))
      mode.route: (s) => mode == FallingMode.fruit
          ? FruitScreen(state: s)
          : FallingBlocksScreen(state: s, mode: mode),
    '/games/block-puzzles': (s) =>
        BlockPuzzlesScreen(state: s, initialMode: BlockMode.classic),
    for (final mode in BlockMode.values)
      if (mode != BlockMode.classic)
        mode.route: (s) => BlockPuzzlesScreen(state: s, initialMode: mode),
    '/games/cake-place': (s) => CakePlaceScreen(state: s),
    '/games/hanoi': (s) => HanoiScreen(state: s),
    '/games/card-layout': (s) => CardLayoutScreen(state: s),
    '/games/pentomino': (s) => PentominoScreen(state: s),
    pentoPaintRoute: (s) => PentoPaintScreen(state: s),
    for (final mode in PlanetMode.values)
      mode.route: (s) => PlanetRingsScreen(state: s, mode: mode),
    garlandRoute: (s) => GarlandScreen(state: s),
    pentonuriRoute: (s) => PentoPaintScreen(state: s, romanis: true),
    for (final mode in StatueParkMode.values)
      mode.route: (s) => StatueParkScreen(state: s, mode: mode),
    for (final mode in PlacementVariant.values)
      mode.route: (s) => PentominoScreen(state: s, variant: mode),
    '/games/tower-london': (s) => TowerLondonScreen(state: s),
    // MindLab (решение Дениса 30.09.2026): только нативные, веб-двойника у них нет.
    '/games/animal-queue': (s) => AnimalQueueScreen(state: s),
    beforeQueueRoute: beforeQueueScreen,
    traitChainRoute: traitChainScreen,
    for (final mode in sorting_workshop.WorkshopMode.values)
      mode.route: (state) => workshopScreen(state, mode),
    flipTubesRoute: flipTubesScreen,
    '/games/kids-sort': (s) => KidsSortScreen(state: s),
    // «Косынка» (19.12.2026): карточный пасьянс в «Сортировке», экран только нативный.
    '/games/card-solitaire': (s) => CardSolitaireScreen(state: s),
    freeCellRoute: (s) => FreeCellScreen(state: s),
    // MindLab у координатора (задача f5034811): тоже только нативные, карточки — в
    // развилках «Пространство», «Поиск глазами», «Конфликт внимания», «Головоломки».
    '/games/traffic-jam': (s) => TrafficJamScreen(state: s),
    '/games/monster-traits': (s) => MonsterTraitsScreen(state: s),
    // MindLab «Найди» (kids/find.py) — раздел «Поиск», задача c8a2783f: только нативная.
    '/games/kids-find': (s) => KidsFindScreen(state: s),
    // MindLab «Подлодки» (submarinos/sea.py) — раздел «Поиск», задача c8a2783f: только нативная.
    '/games/submarines': (s) => switch (SeaDuelOpponent.parse(GamePreset.str('duel'))) {
      final opponent? => SeaDuelScreen(state: s, opponent: opponent),
      null => SubmarinesScreen(state: s),
    },
    for (final opponent in SeaDuelOpponent.values)
      opponent.route: (s) => SeaDuelScreen(state: s, opponent: opponent),
    '/games/logical-fleet': (s) => LogicalFleetScreen(state: s),
    quadFleetRoute: (s) => QuadFleetScreen(state: s),
    fleetRetrogradeRoute: (s) =>
        LogicalFleetScreen(state: s, initialMode: FleetMode.retrograde),
    fleetShapesRoute: (s) =>
        LogicalFleetScreen(state: s, initialMode: FleetMode.shapes),
    '/games/logical-fleet?mode=lighthouse': (s) =>
        LogicalFleetScreen(state: s, initialMode: FleetMode.lighthouse),
    fleetGarlandRoute: (s) =>
        LogicalFleetScreen(state: s, initialMode: FleetMode.garland),
    '/games/logical-fleet?mode=minesweeper': (s) =>
        LogicalFleetScreen(state: s, initialMode: FleetMode.minesweeper),
    // Второй режим «Найди признак» — «Кого не хватает» (MindLab Missing, задача 664b414a).
    '/games/monster-traits?mode=missing': (s) => MonsterMissingScreen(state: s),
    '/games/roll-and-bank': (s) => RollAndBankScreen(state: s),
    '/games/hidden-character': (s) => HiddenCharacterScreen(state: s),
    // Раннер «Поиска глазами» (задача 5386c0e8): сразу нативный, веб-двойника нет.
    '/games/search-runner': (s) => SearchRunnerScreen(state: s),
    /*
         * 🔴 РАЗВИЛКА ТОЖЕ ПЕРЕХВАТЫВАЕТСЯ. Она ведёт на восемь игр, из которых
         * все восемь уже нативные: оставь её в вебе — и каждый заход в игру шёл
         * бы через веб-страницу, которую мы всё равно перехватим кадром позже.
         * Какую игру чем открыть, решает оболочка (см. `_openNative`), а не хаб.
         */
    '/games/sorting-hub': (s) =>
        SortingHubScreen(state: s, isNative: native.containsKey),
    // Развилки моего раздела: состав — данными, ход в веб даёт хост гибрида.
    '/games/search-hub': (s) =>
        SearchHubScreen(state: s, isNative: native.containsKey),
    '/games/counting-hub': (s) =>
        CountingHubScreen(state: s, isNative: native.containsKey),
    // Развилка «Релаксация» (07.10.2026, b271f702): состав — данными (hubs.json), вид — общий хаб.
    '/games/relaxation-hub': (s) => HubScreen(
      state: s,
      hubRoute: '/games/relaxation-hub',
      pinnedTrail: HubTrailKind.relaxation.previewCard,
      icon: Icons.spa_outlined,
      gradient: const [Color(0xFF0F766E), Color(0xFF36D1DC)],
      isNative: native.containsKey,
    ),
    // Развилка «Объём памяти» — адрес без хвоста `-hub`, развилкой её делает
    // запись в `assets/hubs.json`. Неперенесённые карточки открывает
    // веб-половина: какую чем — решает оболочка, а не хаб.
    '/games/span': (s) => SpanHubScreen(state: s, isNative: native.containsKey),
    '/games/choice-rt': (s) => ChoiceRtScreen(state: s),
    '/games/stop-signal': (s) => StopSignalScreen(state: s),
    '/games/posner': (s) => PosnerScreen(state: s),
    '/games/stroop-emotional': (s) => EmoStroopScreen(state: s),
    // «Доска в уме» перенесена целиком: партия (лестница, ходы по одному,
    // варианты, помеха) и серия (часы блоков, разности, прогресс) — 01.10.2026.
    '/games/chess-blind': (s) => ChessBlindScreen(state: s),
    '/games/find-move': (s) => FindMoveScreen(state: s),
    '/games/solitaire-chess': (s) => SolitaireChessScreen(state: s),
    '/games/knights-queens': (s) => KnightsQueensScreen(state: s),
    // «Детский мат» перенесён целиком: лестница, узоры, микс, жертва и поток.
    '/games/scholars-mate': (s) => ScholarsMateScreen(state: s),
    '/games/switching-task': (s) => SwitchingTaskScreen(state: s),
    '/games/targets': (s) => TargetsScreen(state: s),
    '/games/inhibition': (s) => InhibitionScreen(state: s),
    '/games/faces-names': (s) => FacesNamesScreen(state: s),
    '/games/memory-palace': (s) => MemoryPalaceScreen(state: s),
    '/games/mnemonics': (s) => MnemonicsScreen(state: s),
    '/games/rmet': (s) => RmetScreen(state: s),
    '/games/ant': (s) => AntScreen(state: s),
    // РАЗВИЛКА «КОНФЛИКТ ВНИМАНИЯ» — НА ОБЩЕМ ЭКРАНЕ, СВОЕГО НЕ ПИШЕМ. Девять
    // карточек уже лежат в `assets/hubs.json` (выгружены из hubContents.ts),
    // заголовок — там же в `meta`, подписи — в словарях. Своя копия списка стала
    // бы вторым реестром и отстала бы молча. Все девять карточек ведут на
    // нативные экраны: раздел перенесён целиком. Градиент — как в вебе
    // (`attention-conflict.tsx`, GRADIENT).
    '/games/attention-conflict': (s) => HubScreen(
      state: s,
      hubRoute: '/games/attention-conflict',
      pinnedTrail: attentionTrailCard,
      icon: Icons.psychology_alt,
      gradient: const [Color(0xFF7C3AED), Color(0xFFEC4899)],
      isNative: native.containsKey,
      nativeModeSuites: attentionHubModeSuites,
      nativeModeSetupLevels: attentionFamilyLevels,
      nativeModeSetupExamples: attentionFamilyExamples,
      families: attentionDisplayFamilies,
      additionalCards: [
        const HubCard(route: '/games/stroop-extended', icon: 'color-palette', nameKey: 'stroopExtended', descKey: '', type: null, levelKey: 'stroop_extended'),
        const HubCard(route: '/games/flanker-extended', icon: 'arrow-forward', nameKey: 'flankerExtended', descKey: '', type: null, levelKey: 'flanker_extended'),
        const HubCard(route: '/games/simon-extended', icon: 'contrast', nameKey: 'simonExtended', descKey: '', type: null, levelKey: 'simon_extended'),
        const HubCard(route: '/games/switching-extended', icon: 'git-compare', nameKey: 'switchingExtended', descKey: '', type: null, levelKey: 'switching_task_extended'),
        for (final game in ConflictGame.values)
          HubCard(
            route: conflictGameRoutes[game]!,
            icon: switch (game) {
              ConflictGame.numberSize => 'calculator',
              ConflictGame.nestedShapes => 'grid-outline',
              ConflictGame.opposite => 'git-compare',
              ConflictGame.oddDigit => 'eye-outline',
            },
            nameKey: conflictGameKeys[game]!,
            descKey: switch (game) {
              ConflictGame.numberSize => 'conflictRuleValue',
              ConflictGame.nestedShapes => 'conflictRuleOuter',
              ConflictGame.opposite => 'conflictRuleReverse',
              ConflictGame.oddDigit => 'conflictRuleUnique',
            },
            type: null,
            levelKey: 'conflict_${game.name}',
          ),
      ],
    ),
    '/games/conflict-number-size': (s) => ConflictNewScreen(state: s, game: ConflictGame.numberSize),
    '/games/conflict-nested-shapes': (s) => ConflictNewScreen(state: s, game: ConflictGame.nestedShapes),
    '/games/conflict-opposite': (s) => ConflictNewScreen(state: s, game: ConflictGame.opposite),
    '/games/conflict-odd-digit': (s) => ConflictNewScreen(state: s, game: ConflictGame.oddDigit),
    '/games/stroop-extended': (s) => StroopScreen(state: s, extended: true),
    '/games/flanker-extended': (s) => FlankerScreen(state: s, extended: true),
    '/games/simon-extended': (s) => SimonScreen(state: s, extended: true),
    '/games/switching-extended': (s) => SwitchingTaskScreen(state: s, extended: true),
    '/games/iowa': (s) => IowaScreen(state: s),
    '/games/prl': (s) => PrlScreen(state: s),
    '/games/bart': (s) => BartScreen(state: s),
    '/games/wcst': (s) => WcstScreen(state: s),
    '/games/cpt': (s) => CptScreen(state: s),
    '/games/proofreading': (s) => ProofreadingScreen(state: s),
    /*
         * 🔴 СОРОК ТРИ АДРЕСА ОДНОГО ЭКРАНА — СГЕНЕРИРОВАНЫ, А НЕ ВПИСАНЫ.
         *
         * Головоломки устроены не как остальные игры: экран один, а режимов 42, и
         * отличает их только хвост `?mode=`. Сорок две строки, переписанные с
         * реестра, — сорок два места молча разойтись с ним. Поэтому карта их
         * адресов собирается из `assets/puzzles/modes.json`
         * (`tools/embed-puzzle-routes.mjs`), и там же лежит правило кодирования
         * пробела в именах вроде «Light Up».
         *
         * ⚠️ Перехват включён 23.09.2026 — ПОСЛЕ того, как замер показал, что
         * открываются все 42 (до этого у 28 из них экран падал на пустом списке
         * ступеней; см. `test/puzzles_all_modes_open_test.dart`).
         */
    ...puzzleRoutes(),
    for (final mode in WordSearchMode.values)
      mode.route: (s) => WordSearchScreen(state: s, mode: mode),
    commonLettersRoute: (s) => CommonLettersScreen(state: s),
    letterWeightsRoute: (s) => LetterWeightsScreen(state: s),
    alphabetLinkRoute: (s) => AlphabetLinkScreen(state: s),
    vowelPairsRoute: (s) => VowelPairsScreen(state: s),
    kropkiWordPairRoute: (s) => KropkiWordPairScreen(state: s),
    for (final mode in WordFillMode.values)
      mode.route: (s) => WordFillScreen(state: s, mode: mode),
    for (final mode in WordChampionshipMode.values)
      mode.route: (s) => ChampionshipWordScreen(state: s, mode: mode),
    for (final mode in WordCrosswordMode.values)
      mode.route: (s) => WordCrosswordScreen(state: s, mode: mode),
    for (final mode in LetterWalkMode.values)
      mode.route: (s) => LetterWalkScreen(state: s, mode: mode),
    '/games/word-pairs': (s) => WordPairsScreen(state: s),
    // «Языки»: словарь SRS — узнавание, припоминание, печать и два языка сразу.
    // Настройки шага языковой зарядки (`targetLang`, `bilingual`, `lang2`,
    // `direction`, `newLimit`) экран берёт из хвоста адреса через GamePreset.
    '/games/vocab-srs': (s) => VocabSrsScreen(state: s),
    '/games/semantic-sort': (s) => SemanticSortScreen(state: s),
    '/games/cloze': (s) => ClozeScreen(state: s),
    '/games/lexical-decision': (s) => LexicalDecisionScreen(state: s),
    '/games/story-recall': (s) => StoryRecallScreen(state: s),
    '/games/phonemic-fluency': (s) => PhonemicFluencyScreen(state: s),
    for (final game in ChampionshipGame.values)
      game.route: (state) => LanguageChampionshipScreen(state: state, game: game),
    for (final kind in DictationSeriesKind.values)
      kind.route: (state) => DictationSeriesScreen(state: state, kind: kind),
    '/games/pseudoword-echo': (s) => PseudowordEchoScreen(state: s),
    '/games/phoneme-pairs': (s) => PhonemePairsScreen(state: s),
    '/games/chinese-tones': (s) => ChineseTonesScreen(state: s),
    '/games/dictation': (s) => DictationScreen(state: s),
    '/games/rhythm-pitch': (s) => RhythmPitchScreen(state: s),
    /*
         * Развилка «Слух» — на общем каркасе: над списком у неё в вебе ничего нет.
         */
    '/games/hearing-hub': (s) => HubScreen(
      state: s,
      hubRoute: '/games/hearing-hub',
      additionalCards: championshipHearingCards,
      pinnedTrail: HubTrailKind.hearing.previewCard,
      icon: Icons.hearing,
      gradient: const [Color(0xFF0D9488), Color(0xFF84CC16)],
      heroAction: languageLearningPilot
          ? LearningHubButton(state: s, compact: true)
          : null,
      isNative: native.containsKey,
    ),
    /*
         * 🔴 «Слова» и «Языки» — с ЗАРЯДКОЙ РАЗДЕЛА над списком, как в вебе. До
         * 30.09.2026 они оставались в вебе целиком: запустить серию из натива было
         * нечем, и перехват отнял бы рабочую зарядку. Теперь шапка — мост к
         * веб-карточке (`warmup_bridge.dart`): подписи и число подходов берутся у
         * неё, запуск — её же `startPlaylist`.
         */
    // «Шахматы»: развилка с шахматной зарядкой-мостом в шапке (01.10.2026).
    '/games/chess-hub': (s) =>
        chessHubScreen(state: s, isNative: native.containsKey),
    '/games/words-hub': (s) => HubScreen(
      state: s,
      hubRoute: '/games/words-hub',
      pinnedTrail: wordsTrailCard,
      icon: Icons.text_fields,
      gradient: const [Color(0xFF8B5CF6), Color(0xFFEC4899)],
      heroAction: languageLearningPilot
          ? LearningHubButton(state: s, compact: true)
          : null,
      header: const WarmupBridgeHeader(
        bridgeId: 'words',
        accent: Color(0xFF8B5CF6),
      ),
      isNative: native.containsKey,
      additionalCards: wordsHubCards(s.wordLanguage),
      modeGroups: [
        anagramHubGroup(s.activeProfile, language: s.wordLanguage),
        semanticSortHubGroup(s.wordLanguage),
        ?wordSearchHubGroup(s.wordLanguage),
        ?letterWalkGroup(s.wordLanguage),
        ?wordCrosswordGroup(s.wordLanguage),
        ?championshipWordGroup(s.wordLanguage),
      ],
      families: wordsFamilies,
    ),
    '/games/languages-hub': (s) => HubScreen(
      state: s,
      hubRoute: '/games/languages-hub',
      additionalCards: championshipLanguageCards,
      pinnedTrail: HubTrailKind.languages.previewCard,
      icon: Icons.translate,
      gradient: const [_languagesAccent, Color(0xFFA855F7)],
      heroAction: languageLearningPilot ? LearningHubButton(state: s) : null,
      header: _languagesWarmup,
      isNative: native.containsKey,
    ),
    /*
         * 🔴 РАЗВИЛКА «МНЕМОТЕХНИКИ» ПЕРЕХВАТЫВАЕТСЯ, ПОТОМУ ЧТО ЗА НЕЙ УЖЕ
         * НАТИВНО ЧЕТЫРЕ ЭКРАНА ИЗ ПЯТИ: «Дворец памяти», «Лица и имена»,
         * «Пары слов» и «Прочти эмоцию». Пятая — «Мнемоника» — ещё в вебе, и
         * `isNative` честно показывает это на карточке: открывать её будет
         * оболочка, а не хаб.
         *
         * ⚠️ Карточки берутся из `assets/hubs.json`, как у остальных развилок:
         * свой список в коде был бы вторым реестром рядом с `hubContents.ts`.
         */
    '/games/mnemonics-hub': (s) => HubScreen(
      state: s,
      hubRoute: '/games/mnemonics-hub',
      pinnedTrail: HubTrailKind.mnemonics.previewCard,
      icon: Icons.link,
      gradient: const [Color(0xFFD946EF), Color(0xFFF59E0B)],
      isNative: native.containsKey,
    ),
  };

  /// ЗАМЕР: открыть ту же игру в НЫНЕШНЕЙ версии на том же устройстве.
  ///
  /// Перехват выключается флагом сборки, и приложение целиком остаётся веб-версией:
  ///   flutter run --dart-define=WEB_ONLY=true
  /// Без этого сравнить отклик двух версий на одном экране невозможно: перенесённая
  /// игра всегда открывается нативно, а замер на РАЗНЫХ играх сравнивал бы разное.
  static const bool webOnly = bool.fromEnvironment('WEB_ONLY');

  /// ЗАМЕР И ПРОВЕРКА РУКАМИ: открыть приложение сразу на нужном маршруте.
  ///
  /// Пустая строка — обычный запуск с главной. Иначе, например:
  ///   flutter run --dart-define=START_ROUTE=/games/stroop
  /// Нужно для замера отклика: обе версии открываются на ОДНОМ экране, без
  /// прохода по меню, который сам по себе ничего не проверяет.
  static const String startRoute = String.fromEnvironment('START_ROUTE');

  /// 🔴 ОТКРЫТЬ ЛЮБОЙ МАРШРУТ ПРИЛОЖЕНИЯ ИЗ НАТИВНОГО ЭКРАНА (добавлено 23.09.2026 разделом
  /// «Пространство» ради развилок). Перенесённый маршрут открывается нативно, НЕ перенесённый —
  /// в WebView, как и раньше.
  ///
  /// ⚠️ ЗАЧЕМ ЭТО ПОНАДОБИЛОСЬ. Развилка — это меню, и половина её карточек ведёт в игры, которые
  /// ещё в вебе: у «Пространства» перенесено пять карточек из девяти. Нативная развилка без
  /// такого хода была бы тупиком — человек нажал бы «Клоцки» и не попал никуда. Правок
  /// `game_shell.dart` при этом НОЛЬ: счёт каркаса держится, тронут только хост гибрида.
  static void Function(String route)? open;

  /// 🔴 ВЫПОЛНИТЬ JS В СТРАНИЦЕ ПОД НАТИВНЫМ ЭКРАНОМ И ВЕРНУТЬ РЕЗУЛЬТАТ (30.09.2026,
  /// раздел «Языки»). Нужен мосту зарядки: развилка рисуется нативно поверх
  /// веб-развилки, а серия запускается только там (`WarmupContext.startPlaylist`).
  /// Через этот ход шапка берёт у карточки подписи и зовёт запуск — см.
  /// `warmup_bridge.dart`. Снимается вместе с хостом, как [open].
  static Future<Object?> Function(String js)? runJs;

  /// Увести страницу на [route] её же роутером: [push] — в историю, иначе заменой.
  ///
  /// Сразу после загрузки документа роутера ещё нет. Просить `location.replace` в этот миг
  /// нельзя: страница тут же встаёт на Главную своим `replaceState` и отменяет переход. Замер
  /// 02.01.2027: холодный запуск нажатием на «Зарядку» приводил на Главную. Поэтому ждём
  /// роутер (до 15 с); новая просьба отменяет прежнюю.
  static String pageGoJs(String origin, String route, {bool push = false}) {
    final target = jsonEncode(route);
    final full = jsonEncode('$origin$route');
    final go = push ? '__psyPush' : '__psyReplace';
    return '(function () {'
        'var left = 300, mine = window.__psyGo = (window.__psyGo || 0) + 1;'
        '(function go() {'
        'if (window.__psyGo !== mine) return;'
        'if (window.$go) { try { window.$go($target); return; } catch (e) {} }'
        'if (left-- > 0) { setTimeout(go, 50); return; }'
        'location.${push ? 'assign' : 'replace'}($full);'
        '})();'
        '})();';
  }

  /// Путь маршрута из любого вида ссылки: и `…/games/one-line.html`, и
  /// `file:///…/games/one-line`, и с якорем или запросом.
  static String? routeOf(String url) {
    if (webOnly) return null;
    final noHash = url.split('#').first;
    final qi = noHash.indexOf('?');
    final query = qi < 0 ? '' : noHash.substring(qi);
    var u = qi < 0 ? noHash : noHash.substring(0, qi);
    if (u.endsWith('.html')) u = u.substring(0, u.length - 5);
    for (final k in shell.keys) {
      if (u.endsWith(k)) return k;
    }
    final i = u.indexOf('/games/');
    if (i < 0) return null;
    final r = u.substring(i);
    /*
     * 🔴 СНАЧАЛА ИЩЕМ АДРЕС ВМЕСТЕ С ХВОСТОМ, И ТОЛЬКО ПОТОМ БЕЗ НЕГО.
     *
     * Часть игр — это РЕЖИМЫ одного экрана, и отличает их только хвост:
     * `/games/sudoku?mode=towers` — «Небоскрёбы», `?mode=unequal` — «Неравенства»,
     * у каждого своя мини-лестница и свой счётчик. Прежний разбор срезал хвост до
     * поиска, поэтому обе карточки развилки открывали бы ОБЫЧНУЮ судоку: человек
     * жмёт «Небоскрёбы» и получает не ту игру. Игры без режимов это не задевает —
     * для них ключа с хвостом в карте просто нет, и ответ прежний.
     */
    if (query.isNotEmpty && native.containsKey('$r$query')) return '$r$query';
    /*
     * ⚠️ И ТОТ ЖЕ ХВОСТ В ДРУГОМ НАПИСАНИИ. У четырёх головоломок в имени пробел,
     * веб-версия ходит на `?mode=Light%20Up`, но адрес доходит до нас и в
     * раскодированном виде — смотря кто его вернул: `location.href` или переход
     * документа. Одно написание в карте, оба — при разборе.
     */
    if (query.isNotEmpty) {
      // Only registered selectors identify a screen. Language, level and
      // warmup settings must not turn a mode link into the base game.
      try {
        final actual = Uri.splitQueryString(query.substring(1));
        String? best;
        var specificity = 0;
        for (final key in native.keys) {
          final separator = key.indexOf('?');
          if (separator < 0 || key.substring(0, separator) != r) continue;
          final selectors = Uri.splitQueryString(key.substring(separator + 1));
          if (selectors.length > specificity &&
              selectors.entries.every((e) => actual[e.key] == e.value)) {
            best = key;
            specificity = selectors.length;
          }
        }
        if (best != null) return best;
      } on FormatException {
        // Malformed query is not a reason to crash the navigation delegate.
      } on ArgumentError {
        // Bad percent-encoding (`%zz`) throws this, not FormatException.
      }
    }
    return native.containsKey(r) ? r : null;
  }

  /// Настройки шага из хвоста адреса: `?wu=1&diff=hard&trials=20`.
  ///
  /// 🔴 БЕЗ ЭТОГО ПЕРЕНОС ТЕРЯЕТ ЗАРЯДКУ ЦЕЛИКОМ. `routeOf` отвечает на вопрос «какой
  /// экран открыть», и хвост ему для этого чаще всего не нужен. Но в хвосте едут
  /// настройки шага зарядки — и признак `wu=1`, при котором лестница НЕ двигается
  /// (`useGamePreset.ts:22`, правило стоит в 53 веб-экранах). Нативные экраны хвоста
  /// не видели вовсе, и шаг зарядки молча менял личный уровень игрока.
  static Map<String, String> queryOf(String url) {
    final noHash = url.split('#').first;
    final q = noHash.indexOf('?');
    if (q < 0) return const {};
    return Uri.splitQueryString(noHash.substring(q + 1));
  }

  @override
  State<HybridApp> createState() => _HybridAppState();
}

/// Что делать с нативным экраном, когда страница сменила адрес.
enum RouteAction {
  /// Адрес тот же — ничего.
  keep,

  /// Страница ушла туда, где нативного экрана нет: снять открытый.
  close,

  /// Страница ушла на другую перенесённую игру: снять открытый и открыть новый.
  closeThenOpen,

  /// Ничего не открыто, адрес перенесённый: просто открыть.
  open,
}

/// Решение о судьбе нативного экрана — ОТДЕЛЬНО от самого съёма.
///
/// 🔴 Вынесено ради пробы. Дефект 24.09.2026 («зарядка перевела шаг, а нативный
/// экран остался лежать поверх») жил именно в этом решении, а не в рисовании.
/// Пока решение было вплетено в обработчик сообщения, проверить его можно было
/// только живым телефоном — то есть на деле никак, и оно доехало до людей.
/// Снимать ли настройки шага и отметку, когда закрылся экран [route].
///
/// 🔴 Только если поверх ещё не открыт следующий: страница, ушедшая вперёд,
/// открывает новый экран РАНЬШЕ, чем досрабатывает закрытие старого, — и старый
/// стёр бы настройки шага нового (живой прогон 30.09.2026, см. `_openNative`).
bool routeOwnsPreset(String? opened, String route) => opened == route;

RouteAction routeAction(String? opened, String? next) {
  if (opened == next) return RouteAction.keep;
  if (opened == null) return next == null ? RouteAction.keep : RouteAction.open;
  return next == null ? RouteAction.close : RouteAction.closeThenOpen;
}

class _HybridAppState extends State<HybridApp> {
  late final WebViewController _c;
  bool _loading = true;
  late bool _firstProfile;
  late Future<Profiles> _firstProfiles;
  bool _nativeFirstGame = false;

  /// Экран сняли МЫ, потому что страница ушла вперёд, — а не человек кнопкой.
  final Set<Route<dynamic>> _pagesClosedByWeb = {};
  Route<dynamic>? _openedPage;
  WarmupOwner? _openedWarmupOwner;
  WarmupResultGate? _openedWarmupContinuation;

  /// Какой нативный экран сейчас открыт поверх страницы.
  ///
  /// ⚠️ Нужен из-за того, что перехват теперь идёт по СМЕНЕ АДРЕСА: страница
  /// может сообщить об одном и том же маршруте дважды (`replaceState` после
  /// `pushState` — обычное дело у роутера), и без этого поля поверх экрана
  /// открылся бы его же двойник.
  String? _openedRoute;
  final _marks = WebMarkTimer();

  /*
   * 🔴 ВКЛАДКИ — У ОБОЛОЧКИ (задачи 5136754e, 99628ecf; решение Дениса 07.10.2026).
   * Тело — две вкладки рядом (IndexedStack): страница в WebView и нативная «Игры». Полоса снизу —
   * нативная, по правилам `tabBar.ts` ([NativeTabs]); веб свою прячет (`__psyNativeTabs`).
   * Источник правды о том, где человек, — адрес страницы: оболочка уводит страницу на вкладку
   * тем же `router.replace`, что и веб-полоса, поэтому «назад» из веб-игры приходит на `/games`, и
   * эта смена адреса выбирает нативную вкладку, а не кладёт каталог поверх.
   */
  String _pagePath = '/';
  String? _nativeTab;
  bool _tabsReady = false;
  String _catalogQuery = '';
  CatalogFilter? _catalogFilter;
  int _catalogGen = 0;

  /// Адрес страницы сменился — где показывать человека: нативная вкладка или страница.
  /// Возвращает, была ли это нативная вкладка (тогда перехвату делать нечего).
  bool _onPagePath(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null) return false;
    var path = uri.path;
    if (path.endsWith('.html')) path = path.substring(0, path.length - 5);
    if (path.endsWith('/index')) path = path.substring(0, path.length - 6);
    if (path.isEmpty) path = '/';
    final tab = NativeTabs.native.contains(path) || _bodyPages.contains(path)
        ? path
        : null;
    // Знакомство считает модель само: вход на него — с первого слайда, обучение ли — по адресу (`tutorial`).
    if (tab == OnboardingScreen.route && _nativeTab != tab) {
      OnboardingScreen.enter(
        tutorial: uri.queryParametersAll['tutorial']?.contains('1') ?? false,
      );
    }
    // «Друзья» живут на Dart: на каждом входе свой код и круг спрашиваются заново (`useFocusEffect` веба).
    if (tab == FriendsScreen.route && _nativeTab != tab) enterFriends();
    final search = tab == null ? null : uri.queryParameters['search'];
    final filter = tab == '/games' ? uri.queryParameters['filter'] : null;
    final hubsOnly = filter == 'hubs';
    // Плитка раздела в «Любимых разделах» «Авроры» (Q1 Дениса 29.10): `/games?filter=section:memory`.
    final section = filter != null && filter.startsWith('section:')
        ? filter.substring(8)
        : null;
    if (!mounted) return tab != null;
    final before = _shownIndex();
    if (_nativeTab != tab) _leaveModelWait(_nativeTab);
    setState(() {
      _pagePath = path;
      _nativeTab = tab;
      // Поиск, начатый на главной (`catalogSearchRoute`, задача Кодекса d4a39beb9), доезжает в поле.
      if (search != null && search.trim().isNotEmpty) {
        _catalogQuery = search;
        _catalogFilter = null;
        _catalogGen++;
      }
      // «Все развилки ›» с Главной (b271f702): вкладка открывается с фильтром «только развилки».
      if (hubsOnly) {
        _catalogQuery = '';
        _catalogFilter = const CatalogFilter.hubs();
        _catalogGen++;
      }
      if (section != null && section.isNotEmpty) {
        _catalogQuery = '';
        _catalogFilter = CatalogFilter.section(section);
        _catalogGen++;
      }
    });
    _holdUntilPainted(before, path);
    return tab != null;
  }

  /*
   * 🔴 БЕЗ ПРЫЖКА С НАТИВНОГО ЭКРАНА НА СТРАНИЦУ (Денис 07.10.2026: «то веб-вью, то флаттер — перескакивает»).
   *
   * Замер на эмуляторе 07.10, Главная → «Питомец», запись экрана 20 кадров/с: после нажатия 2 кадра
   * показывали СТАРЫЙ кадр страницы (питомец с прошлого визита), 3 кадра — веб-Главную, и только потом
   * новый экран. Две причины:
   *   · страница под нативным экраном не рисовалась (IndexedStack её не показывает), и, открывшись,
   *     WebView отдавал последний кадр, снятый до ухода;
   *   · тело переключалось на страницу СРАЗУ, а веб рисует новый адрес на кадр-другой позже.
   * Поэтому страница теперь всегда стоит под нативным слоем и рисуется (слой — сверху, непрозрачный и
   * забирает касания), а уход с нативного экрана на страницу ждёт, пока она нарисует новый адрес:
   * скрипт в странице дожидается адреса и двух кадров и шлёт `painted`. Ответа нет за [_holdMax] —
   * открываем всё равно: прежний экран дольше держать хуже, чем мигнуть.
   */
  int? _holdIndex;
  int _holdGen = 0;
  Timer? _holdTimer;
  static const _holdMax = Duration(milliseconds: 700);

  /// Что тело показывает СЕЙЧАС: пока страница рисует новый адрес — прежний нативный экран.
  int _shownIndex() => _holdIndex ?? _bodyIndex();

  /// Тело ушло с нативного экрана [before] на страницу — держать его до `painted` от страницы.
  void _holdUntilPainted(int before, String path) {
    final next = _bodyIndex();
    if (next != 0 || before == 0) {
      if (_holdIndex != null) _release(_holdGen);
      return;
    }
    final gen = ++_holdGen;
    setState(() => _holdIndex = before);
    _holdTimer?.cancel();
    _holdTimer = Timer(_holdMax, () => _release(gen));
    unawaited(
      _c
          .runJavaScript(HybridApp.paintedScript(gen, path))
          .catchError((Object _) => _release(gen)),
    );
  }

  void _release(Object? gen) {
    if (gen != _holdGen || _holdIndex == null || !mounted) return;
    _holdTimer?.cancel();
    setState(() => _holdIndex = null);
  }

  /// Нативные вкладки в порядке детей тела после страницы (индекс 0 — страница).
  static const _bodyTabs = [
    HomeScreen.route,
    '/games',
    StatsScreen.route,
    StreakCalendarScreen.route,
    AssessmentResultScreen.route,
    OnboardingScreen.route,
    SourcesScreen.route,
    CollectionScreen.route,
    AchievementsScreen.route,
    LeaguesScreen.route,
    FriendsScreen.route,
    ShopScreen.route,
    WhatsNewScreen.route,
    PetScreen.route,
  ];

  /// Экраны по модели веба, которые НЕ вкладки полосы: страница уходит на них своим переходом
  /// (`router.push`/`replace`), а тело показывает нативный рисунок. Полоса — по правилу веба
  /// (`tabBar.ts`): на календаре стоит, на итоге оценки её нет.
  static const _bodyPages = {
    StreakCalendarScreen.route,
    AssessmentResultScreen.route,
    OnboardingScreen.route,
    SourcesScreen.route,
    CollectionScreen.route,
    AchievementsScreen.route,
    LeaguesScreen.route,
    FriendsScreen.route,
    ShopScreen.route,
    WhatsNewScreen.route,
  };

  /// Что показывает тело: страницу (0) или нативную вкладку.
  ///
  /// Missing data never changes a native route into its old WEB interface.
  /// The live web runtime stays underneath for remaining services only.
  int _bodyIndex() {
    final tab = _nativeTab;
    if (tab == null) return 0;
    final i = _bodyTabs.indexOf(tab) + 1;
    if (i == 0) return 0;
    if (!_needsModel(tab)) return i;
    _watchModel(tab);
    return i;
  }

  static const _modelWait = Duration(seconds: 6);

  /// Вкладки, которые считают модель сами (вариант Б, d6a60b02): модели страницы не ждут, и запасной
  /// показ страницы им не нужен. Главная — с 7б (`home_inputs.dart`).
  static const _ownModel = {
    ShopScreen.route,
    StatsScreen.route,
    HomeScreen.route,
    StreakCalendarScreen.route,
    SourcesScreen.route,
    CollectionScreen.route,
    AchievementsScreen.route,
    LeaguesScreen.route,
    WhatsNewScreen.route,
    PetScreen.route,
    OnboardingScreen.route,
    FriendsScreen.route,
  };
  final _modelTimers = <String, Timer>{};
  final _modelGaveUp = <String>{};

  bool _needsModel(String? route) =>
      route != null &&
      _bodyTabs.contains(route) &&
      ScreenUi.routes.contains(route) &&
      !_ownModel.contains(route) &&
      (ScreenUi.model(route).value == null ||
          ScreenUi.model(route).value?['loading'] != null);

  void _leaveModelWait(String? route) {
    _modelTimers.remove(route)?.cancel();
    _modelGaveUp.remove(route);
  }

  Timer _watchModel(String route) => _modelTimers.putIfAbsent(
    route,
    () => Timer(_modelWait, () {
      if (mounted && _needsModel(route)) {
        setState(() => _modelGaveUp.add(route));
      }
    }),
  );

  void _retryModel(String route) {
    if (!mounted || _nativeTab != route || !_needsModel(route)) return;
    _modelTimers.remove(route)?.cancel();
    setState(() => _modelGaveUp.remove(route));
    final attempt = _watchModel(route);
    // Read-only replay: no reload, navigation, session write or reward action.
    unawaited(
      ScreenUi.requestModel(route).catchError((Object _) {
        if (mounted &&
            _nativeTab == route &&
            _needsModel(route) &&
            _modelTimers[route] == attempt) {
          attempt.cancel();
          setState(() => _modelGaveUp.add(route));
        }
      }),
    );
  }

  void _onScreenModel() {
    if (!mounted) return;
    final came = {
      for (final r in _modelTimers.keys)
        if (!_needsModel(r)) r,
    };
    for (final r in came) {
      _modelTimers.remove(r)?.cancel();
    }
    setState(() => _modelGaveUp.removeAll(came));
  }

  /// Чип профиля на нативной Главной — нативный переключатель профилей (5b3513bd).
  Future<void> _openSwitcher() async {
    final plist = Profiles.current.list.isEmpty
        ? await Profiles.load()
        : Profiles.current;
    if (!mounted || plist.list.isEmpty) return;
    final old = widget.state.activeProfile;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (ctx) => ProfilePicker(
          profiles: plist,
          initial: old,
          state: widget.state,
          origin: widget.server.origin,
          onConfirm: (id) async {
            if (await plist.switchTo(widget.state, id) && ctx.mounted) {
              Navigator.of(ctx).pop();
            }
          },
        ),
      ),
    );
    if (mounted && old != widget.state.activeProfile) {
      await _c.runJavaScript(widget.state.bootstrapJs());
      if (mounted) await _c.runJavaScript('location.reload();');
    }
  }

  Future<void> _finishProfile(String id, {required bool play}) async {
    await finishFirstProfile(widget.state, id);
    String? game;
    if (play) {
      try {
        final catalog = await Catalog.load();
        game = firstProfileGame(
          id,
          catalog,
          HybridApp.native.containsKey,
          state: widget.state,
        );
      } catch (_) {
        // Saving a profile must still succeed if a bundled catalogue is unreadable.
      }
    }
    if (!mounted) return;
    setState(() {
      _firstProfile = false;
      _nativeTab = '/';
    });
    if (game case final route?) {
      _nativeFirstGame = true;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => unawaited(_playFirstGame(route)),
      );
    }
    // The picker and first native game never wait for a WebView model.
    unawaited(
      _c
          .loadRequest(Uri.parse('${widget.server.origin}/'))
          .catchError((Object _) {}),
    );
  }

  Future<void> _playFirstGame(String url) async {
    try {
      if (!mounted || _openedRoute != null) return;
      final uri = Uri.parse(url);
      await _openNative(
        uri.path,
        query: {...uri.queryParameters, 'auto': '1', 'diff': 'easy'},
      );
    } finally {
      _nativeFirstGame = false;
    }
  }

  /// Нажатие на нижнюю вкладку: тело переключается сразу, страница уводится `router.replace`.
  Future<void> _selectTab(String route) async {
    // Адрес может нести параметры вкладки (`/games?filter=hubs`) — вкладку выбирает путь, а параметры
    // разбирает тот же `_onPagePath`, что и смену адреса от страницы: тело переключается сразу.
    if (Uri.parse(route).hasQuery) {
      _onPagePath('${widget.server.origin}$route');
    } else {
      final before = _shownIndex();
      if (_nativeTab != route) _leaveModelWait(_nativeTab);
      setState(
        () => _nativeTab = NativeTabs.native.contains(route) ? route : null,
      );
      _holdUntilPainted(before, route);
    }
    await _c.runJavaScript(HybridApp.pageGoJs(widget.server.origin, route));
  }

  /// Лист отзыва поверх всего, пока он открыт; null — закрыт.
  Route<void>? _feedbackRoute;
  bool _uploadingFeedbackShot = false;

  Future<void> _replyFeedbackCredential(Map<dynamic, dynamic> message) async {
    final id = message['id'];
    if (!feedbackAuthorBackendEnabled ||
        id is! String ||
        !RegExp(r'^[0-9a-f]{32}$').hasMatch(id)) {
      return;
    }
    try {
      final local = Uri.parse(widget.server.origin).origin;
      final actual = Uri.tryParse(await _c.currentUrl() ?? '');
      if (!mounted || actual == null || actual.origin != local) return;
      final credential = await FeedbackInstallation.instance.getOrCreate();
      if (!mounted) return;
      final payload = credential == null ? null : {
        'key': credential.key,
        'scope': credential.scope,
      };
      // Recheck the origin in JS as well: navigation may have changed while
      // the secure vault was being read. Never mirror this into SharedState.
      await _c.runJavaScript(
        'if (window === window.top && location.origin === ${jsonEncode(local)}) '
        'window.__psyFeedbackCredentialResult?.(${jsonEncode(id)},'
        '${jsonEncode(payload)});',
      );
    } catch (_) {
      // Do not surface keys via WebView errors or fall back to another store.
    }
  }

  Future<void> _uploadFeedbackShot(Map<dynamic, dynamic> message) async {
    if (!Platform.isIOS ||
        _feedbackRoute?.isActive != true ||
        _uploadingFeedbackShot) {
      return;
    }
    final upload = FeedbackShotUpload.parse(message);
    if (upload == null) return;
    _uploadingFeedbackShot = true;
    String? result;
    try {
      final current = Uri.tryParse(await _c.currentUrl() ?? '');
      final local = Uri.parse(widget.server.origin);
      if (!mounted ||
          _feedbackRoute?.isActive != true ||
          current == null ||
          current.scheme != local.scheme ||
          current.host != local.host ||
          current.port != local.port) {
        return;
      }
      result = await upload.send();
    } catch (_) {
      // The JS request also has a deadline (e.g. the page was torn down).
    } finally {
      _uploadingFeedbackShot = false;
    }
    if (mounted && result != null) {
      await _c
          .runJavaScript(
            'window.__psyFeedbackShotResult && window.__psyFeedbackShotResult('
            '${jsonEncode(upload.id)},${jsonEncode(result)});',
          )
          .catchError((Object _) {});
    }
  }

  /// Страница уже сказала «открыто» на этот лист: только после этого её «закрыто» закрывает лист.
  /// Иначе старая модель (`open: false`, пришедшая до `open`) захлопнула бы лист сразу.
  bool _feedbackSeenOpen = false;

  /// Форма отзыва — нативный лист по модели окна `#feedback` ОСНОВНОЙ страницы (задача c092cd47),
  /// откуда бы ни звали: из игры ([GameExit.feedback]) или кнопкой на нативной вкладке ([FeedbackFab]).
  /// Второго экземпляра страницы (`/feedback`) больше нет — с ним приходили «Что нового» поверх формы
  /// и закрытие игры сообщением Главной. Снимок — кадр нативного экрана ДО листа: страница под ним
  /// устарела; забирает его страница с нашего же сервера ([AssetServer.putShot]).
  Future<void> _openFeedback(
    String source, [
    Map<String, Object?>? gameState,
  ]) async {
    if (_feedbackRoute != null) return;
    final png = await FeedbackHost.snap();
    if (!mounted || _feedbackRoute != null) return;
    final shot = png == null ? null : widget.server.putShot(png);
    var metadata = <String, Object?>{};
    try {
      metadata = await FeedbackHost.reportMetadata();
    } catch (_) {}
    if (!mounted || _feedbackRoute != null) return;
    _showFeedback();
    // Третий аргумент — живое состояние партии из шапки ([GameShell.feedbackState], задача 75348e44);
    // без игры (кнопка на вкладке) — null, и страница сбрасывает прежний снимок.
    await ScreenUi.act(FeedbackHost.route, 'open', [
      source,
      shot,
      gameState,
      if (metadata.isNotEmpty) metadata,
    ]);
  }

  Future<void> _openFeedbackReply(String source, String reply) async {
    if (_feedbackRoute != null || !mounted) return;
    _showFeedback();
    // Reading a reply isn't a new report: don't capture or upload the screen.
    await ScreenUi.act(FeedbackHost.route, 'open', [
      source, null, null, null, reply,
    ]);
  }

  /// После обновления: то же окно, карточка новой версии развёрнута и наверху. Не новый отчёт — без снимка.
  void _openUpdateNews(String source, String version) {
    if (_feedbackRoute != null || !mounted) return;
    FeedbackHost.freshVersion = version;
    _showFeedback();
    unawaited(ScreenUi.actWhenReady(FeedbackHost.route, 'open', [source, null, null, null, '']));
  }

  void _showFeedback() {
    if (_feedbackRoute != null || !mounted) return;
    _feedbackSeenOpen = false;
    final r = FeedbackHost.sheetRoute();
    _feedbackRoute = r;
    Navigator.of(context).push(r).whenComplete(() {
      if (_feedbackRoute == r) _feedbackRoute = null;
      FeedbackHost.freshVersion = null;
    });
  }

  /// Модель окна: открыла страница (кнопка отзыва на веб-экране, окно правил) — показать лист;
  /// закрыла (после «спасибо», 3,2 с; с потерянной записью — 9 с) — убрать лист.
  void _onFeedbackModel() {
    final open = ScreenUi.model(FeedbackHost.route).value?['open'] == true;
    if (open) {
      _showFeedback();
      _feedbackSeenOpen = true;
      return;
    }
    final r = _feedbackRoute;
    if (_feedbackSeenOpen && r != null && r.isActive && mounted) {
      Navigator.of(context).removeRoute(r);
    }
  }

  /// Игра из нативного каталога: перенесённая — нативно поверх, остальная — страницей В ИСТОРИЮ
  /// (`router.push`), чтобы «назад» из неё вернул на вкладку «Игры».
  /// Нажали на напоминание: открыть ровно то, о чём оно, даже если приложение осталось на
  /// настройках или в другой игре. Та же игра уже открыта — ничего не трогаем.
  void _openReminder() {
    final opened = PsyGamesReminders.instance?.opened;
    final route = opened?.value;
    if (route == null || !mounted || _loading || _firstProfile) return;
    opened!.value = null;
    if (_openedPage != null) {
      if (HybridApp.routeOf('${widget.server.origin}$route') == _openedRoute) return;
      _closeNativeBecausePageMoved();
    }
    unawaited(
      NativeTabs.tabs.any((tab) => tab.route == route)
          ? _selectTab(route)
          : _openReminderGame(route),
    );
  }

  /// Приложение запустили нажатием: страница под игрой ещё только докладывает, что она на
  /// Главной. Это не уход с игры — как и у первой игры нового человека.
  Future<void> _openReminderGame(String route) async {
    _nativeFirstGame = true;
    try {
      await _openFromCatalog(route);
    } finally {
      _nativeFirstGame = false;
    }
  }

  Future<void> _openFromCatalog(String route) async {
    if (!HybridApp.webOnly && route == HybridApp.nightWorkoutRoute) {
      await _startNightWorkout();
      return;
    }
    final native = HybridApp.routeOf('${widget.server.origin}$route');
    if (native != null && !HybridApp.opensThroughPage(native)) {
      await _openNative(native, query: HybridApp.queryOf(route));
      return;
    }
    await _c.runJavaScript(
      HybridApp.pageGoJs(widget.server.origin, route, push: true),
    );
  }

  Future<void> _syncShopWrites(List<String> keys) async {
    if (!mounted) return;
    AppLook.refresh(widget.state);
    final values = jsonEncode({
      for (final key in keys) key: widget.state.get(key),
    });
    try {
      await _c.runJavaScript(
        'window.__psyMirrorNativeValues && window.__psyMirrorNativeValues($values);',
      );
      await ScreenUi.act(ShopScreen.route, 'refreshNativeLook');
    } catch (error) {
      debugPrint(
        '[Shop] Web mirror will catch up at bootstrap: ${error.runtimeType}',
      );
    }
  }

  /// Сообщение от веб-половины. Кроме записи в общую память здесь одно особое
  /// действие: смена ЯЗЫКА должна доехать до нативных экранов сразу.
  ///
  /// ⚠️ Иначе получается тихое расхождение: человек переключил язык в настройках
  /// (они пока в вебе), веб-половина заговорила по-новому, а перенесённые экраны
  /// остались на старом словаре до перезапуска приложения — и это читается как
  /// «перевод сломан», хотя перевод на месте.
  Future<void> _fromWeb(String message) async {
    // 🔴 СМЕНА МАРШРУТА ВНУТРИ СТРАНИЦЫ — ЕДИНСТВЕННЫЙ РАБОЧИЙ ПЕРЕХВАТ.
    //
    // `onNavigationRequest` ниже ловит только настоящую загрузку документа, а
    // приложение ходит по экранам через History API, и WebView о таком переходе
    // не сообщает. Замер раздела «Зарядки» 23.09.2026 на симуляторе: перенесённые
    // экраны открывались ВЕБ-версиями, то есть перехват не работал ни разу.
    // Делегат оставлен: он нужен для внешних ссылок и первой загрузки.
    try {
      final m = jsonDecode(message);
      if (m is Map && m['op'] == 'feedbackShotUpload') {
        unawaited(_uploadFeedbackShot(m));
        return;
      }
      if (m is Map && m['op'] == 'feedbackInstallationCredential') {
        unawaited(_replyFeedbackCredential(m));
        return;
      }
      // Модель экрана зарядки, который рисуем мы (`warmup_screens.dart`).
      if (WarmupUi.accept(m)) return;
      // Ответ веб-питомца нативному гуляке (`walking_pet.dart`).
      if (PetBridge.accept(m)) return;
      // Модель главного экрана, который рисуем мы (`screen_ui.dart`, `hostScreens.ts`).
      if (ScreenUi.accept(m)) return;
      // Страница нарисовала новый адрес — прежний нативный экран можно снять (см. [_holdUntilPainted]).
      if (m is Map && m['op'] == 'painted') {
        _release(m['gen']);
        return;
      }
      if (m is Map && m['op'] == 'warmupStepDone') {
        unawaited(_warmupStepDone(Map<String, Object?>.from(m)));
        return;
      }
      if (m is Map && m['op'] == 'warmupLastStepDone') {
        unawaited(_warmupLastStepDone(Map<String, Object?>.from(m)));
        return;
      }
      if (m is Map && m['op'] == 'route') {
        final url = '${m['url']}';
        if (_onPagePath(url)) {
          // Страница пришла на нативную вкладку: экран поверх, если он был, уходит вместе с ней.
          if (_openedRoute != null &&
              !(_nativeFirstGame && _nativeTab == '/')) {
            _closeNativeBecausePageMoved();
          }
          return;
        }
        final route = HybridApp.routeOf(url);
        final visited = Uri.tryParse(url);
        if (route == null &&
            visited != null &&
            visited.path.startsWith('/games/') &&
            !visited.path.endsWith('-hub')) {
          unawaited(
            rememberGameLaunch(widget.state, visited).catchError((Object _) {}),
          );
        }
        final incomingOwner = WarmupOwner.fromQuery(HybridApp.queryOf(url));
        final action =
            _openedRoute == route &&
                _openedRoute != null &&
                incomingOwner != _openedWarmupOwner
            ? RouteAction.closeThenOpen
            : routeAction(_openedRoute, route);
        switch (action) {
          case RouteAction.keep:
            break;
          case RouteAction.close:
            _closeNativeBecausePageMoved();
          case RouteAction.closeThenOpen:
            _closeNativeBecausePageMoved();
            _openNative(route!, query: HybridApp.queryOf(url));
          case RouteAction.open:
            _openNative(route!, query: HybridApp.queryOf(url));
        }
        return;
      }
    } catch (_) {
      // не наше сообщение — ниже разберёт общая память
    }
    final was = L.ui;
    await widget.state.applyFromWeb(message);
    // Веб сменил тему, профиль или надетый акцент — нативные экраны следом (app_look.dart).
    AppLook.refresh(widget.state);
    final now = widget.state.uiLanguage;
    if (now != was) {
      await L.load(now);
      if (mounted) setState(() {});
    }
  }

  @override
  void initState() {
    super.initState();
    _firstProfile =
        HybridApp.startRoute.isEmpty &&
        needsFirstProfile(widget.state.snapshot());
    if (_firstProfile) {
      unawaited(UpdateNews.skipFor(widget.state));
      _firstProfiles = Profiles.current.list.isEmpty
          ? Profiles.load()
          : Future.value(Profiles.current);
    }
    // Ступень-переход (level_transition.dart) открывает чужую игру по маршруту — экраны
    // знает только оболочка.
    LevelTransition.resolve = (url) {
      final route = HybridApp.routeOf(url);
      final game = route == null ? null : HybridApp.native[route];
      // Тем же правилом, что `_openNative`: неготовая игра и под «Авророй» — классическая.
      return game == null
          ? null
          : (SharedState s) => GameSoundScope(state: s, route: route!, child: AuroraGameScope(route: route, child: game(s)));
    };
    // 🔴 ПРИЁМНИК ПАРТИЙ. Перенесённая игра не хранит партию сама — она отдаёт
    // результат сюда, а здесь он уходит в ТУ ЖЕ `saveSession` веб-половины,
    // которую зовёт непереносённая игра. Одна реализация на обе половины:
    // вторая разошлась бы с первой молча (см. SessionReport).
    //
    // ⚠️ Страница может быть ещё не готова — например, человек открыл нативный
    // экран сразу со старта. Веб-сторона на этот случай копит отчёты в очередь
    // и разбирает её, когда регистрирует приёмник; здесь просто отдаём.
    // Питомец в шапке нативных игр берёт кадры из вложенной веб-сборки —
    // они там уже лежат, класть их второй раз в ассеты Flutter значило бы
    // 4,2 МБ впустую.
    // Уход векторного Синапса считается с первого запуска с ним.
    unawaited(PetCat.begin(widget.state));
    PetHost.bind(
      this,
      widget.state,
      widget.server.origin,
      widget.server.assetRevision,
    );
    TabChromeHost.bind(this, _openFromCatalog);
    PsyGamesReminders.instance?.opened.addListener(_openReminder);
    Leaderboard.bind(widget.state);
    // Синапс (852e4b4a) пишет реплики по партиям в общую память — ту же, что у веба.
    SynapseFeed.state = widget.state;
    LevelTransition.workoutGuestStarted = (attempt) {
      if (_openedWarmupOwner?.attemptId == attempt) _workoutTrailReport = null;
    };
    SessionReport.sink = (json) async {
      if (_captureWorkoutTrailReport(json)) return;
      await _c.runJavaScript(
        'window.__psySaveSession && window.__psySaveSession($json);',
      );
    };
    /*
     * 🔴 «НА ГЛАВНУЮ» ИЗ ПАУЗЫ. Нативный экран про главную ничего не знает — её
     * рисует веб-половина внутри оболочки. Поэтому уход на главную делаем здесь:
     * снимаем нативный экран и уводим страницу в корень.
     *
     * ⚠️ Уводим именно `location.replace`, а не `history.back()`: назад вернуло бы в
     * ту же игру, из которой человек только что попросился уйти.
     */
    GameExit.home = () async {
      if (!mounted) return;
      final nav = Navigator.of(context);
      while (nav.canPop()) {
        nav.pop();
      }
      _openedRoute = null;
      await _c.runJavaScript("location.replace('${widget.server.origin}/');");
    };
    GameExit.feedback = () {
      if (!mounted) return;
      final route = Uri.parse(GameRules.currentRoute ?? '/games');
      final params = {...route.queryParameters, ...GamePreset.params};
      _openFeedback(
        route
            .replace(queryParameters: params.isEmpty ? null : params)
            .toString(),
        GameShell.feedbackState,
      );
    };
    // Голос в отзыве: микрофон по запросу страницы и звук без жеста (`mic_permission.dart`).
    _c = MicPermission.pageController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        SharedState.channel,
        onMessageReceived: (m) => _fromWeb(m.message),
      )
      ..addJavaScriptChannel(
        latencyChannel,
        onMessageReceived: (m) {
          final line = _marks.onMark(m.message);
          // ignore: avoid_print — прибор нарочно пишет в журнал устройства
          if (line != null) print(line);
        },
      )
      ..setOnConsoleMessage((m) {
        // Замеры страницы (ПОКАЗ/ОТКЛИК) уходят в журнал устройства вместе со строками Flutter.
        if (tapLatencyProbe &&
            (m.message.startsWith('ОТКЛИК') || m.message.startsWith('ПОКАЗ'))) {
          // ignore: avoid_print — прибор нарочно пишет в журнал устройства
          print(m.message);
        }
      })
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (req) {
            final route = HybridApp.routeOf(req.url);
            if (route == null) return NavigationDecision.navigate;
            // 🔴 ПЕРЕХВАТ. Веб-версию перенесённой игры не открываем никогда:
            // иначе человек увидел бы старый экран там, где уже есть новый, и
            // прогресс писался бы дважды разными путями.
            _openNative(route, query: HybridApp.queryOf(req.url));
            return NavigationDecision.prevent;
          },
          onPageStarted: (_) {
            _c.runJavaScript(widget.state.bootstrapJs());
            _c.runJavaScript(_hostWarmupJs());
          },
          onPageFinished: (url) {
            // Загрузка документа (первый адрес, `location.replace`) смену адреса через History API
            // не шлёт — вкладку определяем здесь.
            _onPagePath(url);
            _c.runJavaScript(widget.state.bootstrapJs());
            _c.runJavaScript(_hostWarmupJs());
            if (tapLatencyProbe) {
              _c.runJavaScript(webTapLatencyJs('Веб/страница'));
              _c.runJavaScript(webStimulusMarkJs());
            }
            if (mounted) setState(() => _loading = false);
            _openReminder();
          },
        ),
      );
    // 🔴 КОРЕНЬ, А НЕ /index.html. Замер 23.09.2026: по адресу `/index.html`
    // приложение грузится целиком (связка на 29,7 МБ доезжает), но
    // маршрутизатор такого маршрута не знает и показывает «страница не
    // найдена» — в журнале это видно по запросу unmatched.png. Корень он
    // разбирает как главную.
    if (!_firstProfile) {
      unawaited(
        _c.loadRequest(
          Uri.parse('${widget.server.origin}${HybridApp.startRoute}'),
        ),
      );
    }
    // 🔴 СМЕНИЛАСЬ ВЛОЖЕННАЯ СБОРКА — СБРАСЫВАЕМ КЭШ WebView.
    //
    // 📍 Отчёт Дениса 24.09.2026 (71a0c36e): после обновления «картинки пропали
    // — логотипы, и питомец в верхнем правом углу тоже», при нуле ошибок в
    // журнале. Адрес страницы у нас постоянный (127.0.0.1:47355 — он держит
    // корзину localStorage), поэтому WebView спокойно берёт из кэша СТАРУЮ
    // страницу, а она просит файлы со старыми хешами: в новой сборке их нет.
    //
    // ⚠️ Сбрасываем ТОЛЬКО кэш и только при смене отпечатка. `clearLocalStorage`
    // здесь звать нельзя ни в каком виде: на нём держится весь прогресс.
    unawaited(_dropStaleCache());
    if (NativeTabs.tabs.isNotEmpty) {
      _tabsReady = true;
    } else {
      unawaited(
        NativeTabs.load()
            .then((_) {
              if (mounted) setState(() => _tabsReady = true);
            })
            .catchError((Object _) {
              // Нет выгрузки — полосы нет, страница работает как раньше.
            }),
      );
    }
    if (!WebTheme.loaded) {
      // До загрузки палитра — значения веба по умолчанию; выгрузка лишь уточняет их.
      unawaited(
        WebTheme.load()
            .then((_) {
              if (mounted) setState(() {});
            })
            .catchError((Object _) {}),
      );
    }
    _pagePath = Uri.tryParse(HybridApp.startRoute)?.path ?? '/';
    HybridApp.open = _open;
    HybridApp.runJs = _runJs;
    WarmupUi.run = _runUi;
    SettingsScreen.webEval = _runJs;
    PetBridge.run = (js) => _c.runJavaScript(js);
    ScreenUi.run = (js) => _c.runJavaScript(js);
    for (final r in _bodyTabs) {
      ScreenUi.model(r).addListener(_onScreenModel);
    }
    ScreenUi.model(FeedbackHost.route).addListener(_onFeedbackModel);
    PetBridge.probe = _runJs;
    // Перенесённая игра по START_ROUTE: перехват на первой загрузке не срабатывает
    // (это не переход, а первый адрес), поэтому открываем нативный экран сами.
    final first = HybridApp.routeOf(
      '${widget.server.origin}${HybridApp.startRoute}',
    );
    if (first != null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) =>
            _openNative(first, query: HybridApp.queryOf(HybridApp.startRoute)),
      );
    }
  }

  @override
  void dispose() {
    LevelTransition.workoutGuestStarted = null;
    SessionReport.sink = null;
    PetHost.unbind(this);
    TabChromeHost.unbind(this);
    PsyGamesReminders.instance?.opened.removeListener(_openReminder);
    Leaderboard.unbind(widget.state);
    if (SynapseFeed.state == widget.state) SynapseFeed.state = null;
    GameExit.home = null;
    GameExit.feedback = null;
    PetBridge.run = null;
    ScreenUi.run = null;
    for (final r in _bodyTabs) {
      ScreenUi.model(r).removeListener(_onScreenModel);
    }
    ScreenUi.model(FeedbackHost.route).removeListener(_onFeedbackModel);
    for (final t in _modelTimers.values) {
      t.cancel();
    }
    _holdTimer?.cancel();
    PetBridge.probe = null;
    // Хук снимается вместе с хостом: оставленный, он звал бы мёртвый WebView.
    if (HybridApp.open == _open) HybridApp.open = null;
    if (HybridApp.runJs == _runJs) HybridApp.runJs = null;
    if (WarmupUi.run == _runUi) WarmupUi.run = null;
    if (SettingsScreen.webEval == _runJs) SettingsScreen.webEval = null;
    super.dispose();
  }

  Future<Object?> _runJs(String js) => _c.runJavaScriptReturningResult(js);
  Future<void> _runUi(String js) => _c.runJavaScript(js);

  /// Маршрут из нативного экрана: перенесённый — нативно, остальной — страницей в WebView.
  Future<void> _open(String route) async {
    if (!HybridApp.webOnly && route == HybridApp.nightWorkoutRoute) {
      await _startNightWorkout();
      return;
    }
    final native = HybridApp.routeOf('${widget.server.origin}$route');
    if (native != null) {
      await _openNative(native, query: HybridApp.queryOf(route));
      return;
    }
    if (!mounted) return;
    // Возвращаемся к странице и уводим её на нужный адрес: нативные экраны поверх WebView
    // закрываются, иначе человек остался бы смотреть на развилку, под которой уже другая игра.
    Navigator.of(context).popUntil((r) => r.isFirst);
    await _c.loadRequest(Uri.parse('${widget.server.origin}$route'));
  }

  /// The Flutter card calls the shared workout controller directly. In the
  /// standalone web app the existing route still works for deep links.
  Future<bool> _startNightWorkout() async {
    final saved = int.tryParse(
      widget.state.get('psygames_warmup_duration_night') ?? '',
    );
    final minutes = saved == 10 || saved == 15 ? saved : 5;
    try {
      final result = await _runJs(
        'window.__psyWarmupHost?.startNight?.($minutes) === true;',
      );
      if (result == true || result == 'true') return true;
    } catch (_) {
      // The WebView controller may not yet be ready. Leave the card usable.
    }
    if (mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text('${L.t('slotNight')} · ${L.t('retry')}')),
      );
    }
    return false;
  }

  /*
   * 🔴 СТРАНИЦА УШЛА ВПЕРЁД — НАТИВНЫЙ ЭКРАН ОБЯЗАН УЙТИ С НЕЙ.
   *
   * Нашёл раздел «Сортировки» 24.09.2026 (задача a912f656), и дефект точный.
   * Зарядка после партии через две секунды переводит шаг сама
   * (`WarmupContext.advanceToNext`), а нативный экран оставался лежать поверх:
   * снимался он только действием человека, потому что `_openNative` ждал
   * `Navigator.push`. Человек видел ту же игру, и ни победа, ни поражение ничего
   * не двигали — под экраном зарядка уже была на следующем шаге.
   * Бьёт по всем перехваченным играм, то есть по зарядке целиком.
   *
   * ⚠️ И ЗНАНИЕ ОБ ЭТОМ В КОДЕ БЫЛО. Ниже стоит комментарий «страница могла уехать
   * сама (например, зарядка перевела шаг)» — а ветки поведения не было. Комментарий
   * не заменяет кода: вот ровно этот случай.
   */
  void _closeNativeBecausePageMoved() {
    final page = _openedPage;
    if (_openedRoute == null || !mounted || page == null || !page.isActive) {
      return;
    }
    // Возврата страницы назад быть не должно: она ушла вперёд НАМЕРЕННО, и
    // `history.back()` вернул бы человека в игру, из которой зарядка его вывела.
    _pagesClosedByWeb.add(page);
    final navigator = Navigator.of(context);
    // Pause and feedback are routes above the game, not the game itself.
    navigator.popUntil((candidate) => identical(candidate, page));
    navigator.removeRoute(page);
  }

  /*
   * 🔴 МЕЖДУ ДВУМЯ НАТИВНЫМИ ШАГАМИ ЗАРЯДКИ ПЕРЕХОД ВЕДЁТ ОБОЛОЧКА (решение Дениса
   * 01.10.2026: «зачем вебом скреплять переходы между двумя упражнениями? это
   * лишний глюк»). Раньше: партия → 2 с → веб-мост `/warmup-bridge` → 5 с → смена
   * адреса → перехват → «закрыть старый / открыть новый». Теперь веб, засчитав
   * нативную партию, шлёт `warmupStepDone` (`frontend/src/services/hostWarmup.ts`),
   * а оболочка показывает свой мост (`warmup_step_bridge.dart`) и сама открывает
   * следующую игру. Веб остаётся учётом: `goTo` двигает номер шага и ставит адрес
   * страницы на тот же шаг — для перехвата это «тот же экран» (`RouteAction.keep`).
   */

  /// Метка «поверх страницы нативный экран» (`window.__psyNativeOver`, задача 5f9d4ea0): пока она
  /// стоит, `saveSession` страницы принимает только партии оболочки — веб-копия игры под нативным
  /// экраном стартует сама (SDMT при `wu=1`) и сохранила бы партию, которую человек не играл
  /// (`frontend/src/services/hostSessions.ts`). Метка — номер открытия: снятие старого экрана не
  /// снимает метку следующего.
  String? _nativeOver;
  int _nativeOverSeq = 0;

  String _markNativeOver(String route) {
    final token = '${++_nativeOverSeq} $route';
    _nativeOver = token;
    unawaited(
      _c
          .runJavaScript(
            'window.__psyNativeOver=${jsonEncode(token)};'
            'window.__psyMusicNativeRoute=${jsonEncode({'token': token, 'route': route})};'
            'window.dispatchEvent(new Event("psygames-music-route"));',
          )
          .catchError((Object _) {}),
    );
    return token;
  }

  /// Снять метку — через 1,5 с: на «назад» веб-копия размонтируется и может сохранить недоигранное,
  /// это тоже фантом. Новый нативный экран за это время ставит свою метку, и старая её не трогает.
  void _unmarkNativeOver(String token) {
    if (_nativeOver == token) _nativeOver = null;
    // Music ownership is separate from the 1.5s phantom-session quarantine.
    // An old native screen must not clear the next game's music hold.
    unawaited(
      _c
          .runJavaScript(
            '(function(t){if(window.__psyMusicNativeRoute && window.__psyMusicNativeRoute.token===t){'
            'window.__psyMusicNativeRoute=null;window.dispatchEvent(new Event("psygames-music-route"));}})(${jsonEncode(token)});',
          )
          .catchError((Object _) {}),
    );
    unawaited(
      _c
          .runJavaScript(
            '(function(t){setTimeout(function(){if(window.__psyNativeOver===t)window.__psyNativeOver=null;},1500);})'
            '(${jsonEncode(token)});',
          )
          .catchError((Object _) {}),
    );
  }

  /// Какие адреса оболочка рисует сама и на каком языке говорит человек — по этому
  /// веб решает, отдать ли переход между шагами зарядки оболочке.
  String _hostWarmupJs() {
    final routes = {
      for (final r in HybridApp.native.keys) r.split('?').first,
      ...HybridApp.shell.keys,
    }.toList()..sort();
    return 'window.__psyWorkoutTrailLevels=$workoutTrailLevels;'
        'window.__psyHostNativeRoutes=${jsonEncode(routes)};'
        'window.__psyNativeFeedbackShot=${Platform.isIOS};'
        'window.__psyMusicNativeRoute=${jsonEncode(_nativeOver == null || _openedRoute == null ? null : {'token': _nativeOver, 'route': _openedRoute})};'
        // Страница перезагрузилась под открытым нативным экраном — метка возвращается (5f9d4ea0).
        'window.__psyNativeOver=${jsonEncode(_nativeOver)};'
        'window.__psyHostLang=${jsonEncode(widget.state.language)};'
        // Полосой владеет оболочка — веб свою не рисует (`BottomTabBar.tsx`).
        'window.__psyNativeTabs=true;'
        // На этих вкладках гуляет питомец оболочки — веб своего прячет (`WalkingPet.tsx`).
        'window.__psyNativeTabRoutes=${jsonEncode(NativeTabs.native.toList())};'
        // Эти экраны рисуем по модели — веб-экран под нами отдаёт её (`hostScreens.ts`).
        'window.__psyHostScreens=${jsonEncode(ScreenUi.routes.toList())};'
        'window.__psyNativeShopActions=${!HybridApp.webOnly};';
  }

  Future<void> _loadStepInfo(
    ValueNotifier<WarmupStepInfo?> into,
    WarmupOwner? owner,
  ) async {
    try {
      final raw = await _c.runJavaScriptReturningResult(
        'JSON.stringify(window.__psyWarmupHost && window.__psyWarmupHost.info ? window.__psyWarmupHost.info() : null)',
      );
      // WebKit отдаёт строку как есть, Android — ещё раз в кавычках (как в warmup_bridge.dart).
      Object? v = raw;
      for (var i = 0; i < 2 && v is String; i += 1) {
        v = jsonDecode(v);
      }
      final info = WarmupStepInfo.fromJson(v);
      if (mounted && _openedWarmupOwner == owner && info?.owner == owner) {
        into.value = info;
      }
    } catch (_) {
      // Нет ответа — полоска остаётся без номера, ⏭ работает.
    }
  }

  /// ⏭ нативного шага — туда же, куда веб-⏭: `skipCurrent` веба.
  Future<bool> _skipNativeStep(Route<dynamic> page, WarmupOwner? owner) async {
    if (!_ownsWarmupPage(page, owner)) return false;
    try {
      final accepted = await _c.runJavaScriptReturningResult(
        'Boolean(window.__psyWarmupHost?.skip?.(${jsonEncode(owner!.toJson())}))',
      );
      if (accepted != true && accepted != 'true') return false;
      if (_ownsWarmupPage(page, owner)) _closeNativeBecausePageMoved();
      return true;
    } catch (_) {
      /* Keep the original step open so the user can retry. */
    }
    return false;
  }

  Map<String, Object?>? _workoutTrailReport;

  bool _captureWorkoutTrailReport(String raw) {
    final report = jsonDecode(raw) as Map<String, Object?>;
    final details = report['details'];
    if (details is! Map || details['workout_trail_guest'] is! String) {
      return false;
    }
    final owner = _openedWarmupOwner;
    if (owner != null &&
        details['workout_trail_guest'] == owner.attemptId &&
        details['workout_trail_run'] == GamePreset.str('ladderRun')) {
      _workoutTrailReport = report;
    }
    return true;
  }

  Future<void> _finishWorkoutTrail(
    Route<dynamic> page,
    WarmupOwner owner,
    TransitOutcome outcome,
  ) async {
    if (!_ownsWarmupPage(page, owner)) return;
    final report = _workoutTrailReport;
    _workoutTrailReport = null;
    final completed = outcome == TransitOutcome.passed ||
        outcome == TransitOutcome.passedAndPaused ||
        outcome == TransitOutcome.failed;
    if (completed && report != null) {
      final details = Map<String, Object?>.from(report['details'] as Map)
        ..remove('workout_trail_guest')
        ..remove('workout_trail_run')
        ..['workout_trail_played'] = true
        ..['warmup_owner'] = owner.toJson();
      await _c.runJavaScript(
        'window.__psySaveSession?.(${jsonEncode({...report, 'details': details})});',
      );
      return;
    }
    await _skipNativeStep(page, owner);
  }

  /// One issued attempt, not an index/time debounce shared between different runs.
  WarmupOwner? _stepDoneOwner;

  bool _ownsWarmupPage(Route<dynamic>? page, WarmupOwner? owner) =>
      mounted &&
      page != null &&
      page.isActive &&
      identical(_openedPage, page) &&
      owner != null &&
      _openedWarmupOwner == owner;

  Future<void> _waitWarmupResult(
    bool evening,
    Object? credit, {
    bool last = false,
  }) {
    final duration = Duration(milliseconds: evening ? 3500 : 2000);
    return _openedWarmupContinuation?.wait(
          duration,
          credit: credit is int ? credit : null,
          last: last,
        ) ??
        Future<void>.delayed(duration);
  }

  Object? _decodeHostResult(Object? raw) {
    for (var i = 0; i < 2 && raw is String; i++) {
      raw = jsonDecode(raw);
    }
    return raw;
  }

  Future<WarmupStepInfo?> _hostStep(
    String method,
    WarmupOwner owner, [
    int? index,
  ]) async {
    final args =
        '${index == null ? '' : '$index,'}${jsonEncode(owner.toJson())}';
    final raw = await _c.runJavaScriptReturningResult(
      'JSON.stringify(window.__psyWarmupHost && window.__psyWarmupHost.$method($args))',
    );
    return WarmupStepInfo.fromJson(_decodeHostResult(raw));
  }

  Future<bool> _replaceNativeStep(
    Route<dynamic> page,
    WarmupOwner owner,
  ) async {
    if (!_ownsWarmupPage(page, owner) || _stepDoneOwner == owner) return false;
    try {
      final info = await _hostStep('replace', owner);
      final next = info?.owner;
      final url = info?.url;
      if (next == null ||
          url == null ||
          next == owner ||
          next.runId != owner.runId ||
          next.stepIdx != owner.stepIdx ||
          info?.idx != owner.stepIdx) {
        return false;
      }
      final query = HybridApp.queryOf(url);
      if (WarmupOwner.fromQuery(query) != next) return false;
      // The host updates the underlying URL too. If it already opened the new
      // frame, don't close it or launch the same attempt a second time.
      if (!_ownsWarmupPage(page, owner)) return true;
      _closeNativeBecausePageMoved();
      final target = HybridApp.routeOf(url);
      if (target != null) {
        unawaited(_openNative(target, query: query, stepInfo: info));
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _retryNativeStep(
    Route<dynamic> page,
    ValueNotifier<WarmupStepInfo?> step,
  ) async {
    final owner = _openedWarmupOwner;
    if (!_ownsWarmupPage(page, owner)) return false;
    try {
      final info = await _hostStep('retry', owner!);
      if (!_ownsWarmupPage(page, owner) ||
          info?.owner == null ||
          info?.url == null ||
          info!.owner!.runId != owner.runId ||
          info.idx != owner.stepIdx ||
          info.owner == owner ||
          WarmupOwner.fromQuery(HybridApp.queryOf(info.url!)) != info.owner) {
        return false;
      }
      _openedWarmupOwner = info.owner;
      GamePreset.set(HybridApp.queryOf(info.url!));
      step.value = info;
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _warmupStepDone(Map<String, Object?> m) async {
    final done = WarmupStepDone.fromJson(m);
    final owner = done?.owner;
    final page = _openedPage;
    final next = done == null
        ? null
        : HybridApp.routeOf('${widget.server.origin}${done.nextUrl}');
    // 🔴 ВЕБ ЖДЁТ ОТВЕТА: свой переход он в этом случае не планирует. Вести не можем
    // (экран уже закрыт, следующий шаг не наш) — возвращаем переход вебу.
    if (done == null ||
        owner?.stepIdx != done.fromIdx ||
        !_ownsWarmupPage(page, owner) ||
        owner == _stepDoneOwner) {
      return;
    }
    _stepDoneOwner = owner;
    // Игра успевает показать свой итог — как у веб-зарядки (2 с, вечером 3,5).
    if (m['trailResultShown'] != true) {
      await _waitWarmupResult(done.evening, done.walletCredit);
    }
    if (!mounted || !_ownsWarmupPage(page, owner)) return;
    if (next == null || m['viaWeb'] == true) {
      // iOS may suspend background WebView timers. Make the bridge visible
      // before asking it to navigate (overtime or a non-native next game).
      _closeNativeBecausePageMoved();
      await _c.runJavaScript(
        'window.__psyWarmupHost && window.__psyWarmupHost.advance(${done.fromIdx},${jsonEncode(owner!.toJson())});',
      );
      return;
    }
    final choice = await Navigator.of(context).push<WarmupBridgeChoice>(
      MaterialPageRoute(builder: (_) => WarmupStepBridge(done: done)),
    );
    if (!_ownsWarmupPage(page, owner)) return;
    switch (choice) {
      case WarmupBridgeChoice.go:
        // Accept in the provider BEFORE opening the next native game.
        WarmupStepInfo? info;
        try {
          info = await _hostStep('goTo', owner!, done.fromIdx + 1);
        } catch (_) {
          return;
        }
        if (!_ownsWarmupPage(page, owner) ||
            info?.owner == null ||
            info?.url == null ||
            info!.owner!.runId != owner.runId ||
            info.idx != done.fromIdx + 1 ||
            WarmupOwner.fromQuery(HybridApp.queryOf(info.url!)) != info.owner) {
          return;
        }
        final target = HybridApp.routeOf(info.url!);
        if (target == null) return;
        _closeNativeBecausePageMoved();
        unawaited(
          _openNative(
            target,
            query: HybridApp.queryOf(info.url!),
            stepInfo: info,
          ),
        );
      case WarmupBridgeChoice.skip:
        // Следующий шаг пропущен: страница сама уйдёт на шаг через один (или на итог),
        // а перехват откроет его, если он наш.
        _closeNativeBecausePageMoved();
        await _c.runJavaScript(
          'window.__psyWarmupHost && window.__psyWarmupHost.goTo(${done.fromIdx + 2},${jsonEncode(owner!.toJson())});',
        );
      case WarmupBridgeChoice.stop:
      case null:
        _closeNativeBecausePageMoved();
        await _c.runJavaScript(
          'window.__psyWarmupHost && window.__psyWarmupHost.stop(${jsonEncode(owner!.toJson())});',
        );
    }
  }

  /*
   * 🔴 ПОСЛЕДНИЙ ШАГ ЗАРЯДКИ НАТИВНЫЙ — КОНЕЦ ВЕДЁТ ОБОЛОЧКА (08.10.2026, Денис, iPhone: «зарядка
   * закончилась, а окно продолжает висеть, не закрывается автоматом», кадр «6/6», N-back).
   * Раньше после последней партии веб ставил СВОЙ таймер на 2 с и уходил на итог сменой адреса —
   * а под нативной игрой невидимому WebView iOS таймеры придерживаются: 2 с не наступали.
   * Теперь ждём здесь (таймер Dart), снимаем игру — страница становится видна — и только потом
   * просим её перейти: `advance` уводит на `/warmup-complete`, перехват откроет итог.
   * Повтор того же шага — тот же замок, что у [_warmupStepDone].
   */
  Future<void> _warmupLastStepDone(Map<String, Object?> m) async {
    final from = m['fromIdx'];
    final owner = WarmupOwner.fromJson(m['owner']);
    final page = _openedPage;
    if (from is! int ||
        from != owner?.stepIdx ||
        !_ownsWarmupPage(page, owner) ||
        owner == _stepDoneOwner) {
      return;
    }
    _stepDoneOwner = owner;
    // Игра успевает показать свой итог — как между шагами (2 с, вечером 3,5).
    if (m['trailResultShown'] != true) {
      await _waitWarmupResult(
        m['evening'] == true,
        m['walletCredit'],
        last: true,
      );
    }
    if (!_ownsWarmupPage(page, owner)) return;
    _closeNativeBecausePageMoved();
    await _c.runJavaScript(
      'window.__psyWarmupHost && window.__psyWarmupHost.advance($from,${jsonEncode(owner!.toJson())});',
    );
  }

  /// Возвращает, ушёл ли человек с экрана САМ (назад) — а не страница увела его дальше и
  /// не выбор в развилке/каталоге открыл следующий экран. По этому признаку выбор
  /// открывается снова, когда человек вернулся из выбранной в нём игры.
  Future<bool> _openNative(
    String route, {
    Map<String, String> query = const {},
    WarmupStepInfo? stepInfo,
    String? resumeHubMode,
    bool fromNativeModePicker = false,
  }) async {
    final game = HybridApp.native[route];
    final settingsOriginTab = NativeTabs.activeTab(_nativeTab ?? _pagePath);
    // Игра без отметки готовности остаётся в классической теме и под «Авророй» — см. [AuroraGameScope].
    final nativeBuilder = route == '/settings'
        ? (SharedState s) => SettingsScreen(
            state: s,
            cloudPilot: widget.cloudPilot,
            originTab: settingsOriginTab,
            origin: widget.server.origin,
            onFeedback: () => unawaited(_openFeedback('/settings')),
          )
        : route == TodayScreen.route
        ? (SharedState s) => TodayScreen(
            state: s,
            onOpen: (r) => unawaited(_openFromCatalog(r)),
          )
        : route == WarmupPickerScreen.route
        ? (SharedState s) => WarmupPickerScreen(
            floatingFeedback: FeedbackFab(
              state: s,
              onOpen: () => unawaited(_openFeedback(route)),
            ),
          )
        : game != null
        ? (SharedState s) => GameSoundScope(state: s, route: route, child: AuroraGameScope(route: route, child: game(s)))
        : HybridApp.shell[route];
    if (nativeBuilder == null) return false;
    Widget build(SharedState state) {
      final screen = nativeBuilder(state);
      return resumeHubMode == null
          ? screen
          : HubModeResume(route: resumeHubMode, child: screen);
    }

    if (game != null && (!fromNativeModePicker || query['auto'] == '1')) {
      final launchQuery = fromNativeModePicker
          ? (Map<String, String>.of(query)..remove('auto'))
          : query;
      unawaited(
        rememberGameLaunch(
          widget.state,
          Uri(path: route, queryParameters: launchQuery),
        ).catchError((Object _) {}),
      );
    }
    _openedRoute = route;
    _openedWarmupOwner = WarmupOwner.fromQuery(query);
    _workoutTrailReport = null;
    final over = _markNativeOver(route);
    // Настройки шага живут ровно столько, сколько открыт экран, — как
    // `useLocalSearchParams` в вебе. См. [GamePreset].
    GamePreset.set(query);
    // Адрес нужен каркасу, чтобы показать правило ИМЕННО этой игры.
    GameRules.currentRoute = route;
    LevelLadder.newScreen(); // пауза «проще/сложнее» берёт лестницу ЭТОЙ игры (654b5a60)
    // Снимок шапки прошлой игры не должен уехать в отзыв этой: экран без каркаса его не перепишет.
    GameShell.feedbackState = null;
    // 🔴 ШАГ ЗАРЯДКИ — В РАМКЕ С ПОЛОСКОЙ «N/M · ⏭» (задача 63bccf96): веб рисует её в
    // своём каркасе, а нативный экран лежит поверх страницы. Номер шага знает веб —
    // спрашиваем; когда переход ведёт сама оболочка, он известен заранее.
    final launchOwner = _openedWarmupOwner;
    final step = GamePreset.isWarmup
        ? ValueNotifier<WarmupStepInfo?>(
            stepInfo ??
                (launchOwner == null
                    ? null
                    : WarmupStepInfo(
                        idx: launchOwner.stepIdx,
                        total: 0,
                        title: '',
                        owner: launchOwner,
                      )),
          )
        : null;
    final continuation = step == null ? null : WarmupResultGate();
    // Снимок ключей, которые веб читает при запуске: после нативных настроек сравним.
    final watchedBefore = _watchedSnapshot();
    if (step != null && stepInfo == null) {
      unawaited(_loadStepInfo(step, _openedWarmupOwner));
    }
    // 🔴 ОДИН ЖУК bugFX НА ЭКРАН (канон §bugFX, решение Дениса 04.11). Экраны оболочки поверх
    // страницы (вкладка «Зарядка», развилки разделов) входа не имели вовсе: плавающая кнопка
    // стоит на корневом Scaffold и закрыта маршрутом. Игре — не нужно: у неё жук в шапке каркаса.
    Widget withFeedbackFab(Widget child) => Builder(
      builder: (context) => route == WarmupPickerScreen.route ||
          AuroraReadability.tab(context, route)
          ? child
          : Stack(
              fit: StackFit.expand,
              children: [
                child,
                FeedbackFab(
                  state: widget.state,
                  onOpen: () => unawaited(_openFeedback(route)),
                ),
              ],
            ),
    );
    late final MaterialPageRoute<dynamic> page;
    page = MaterialPageRoute<dynamic>(
      // «Заново» в паузе любой игры — пересоздание экрана в RestartScope (restart_scope.dart).
      // 🔴 Экран-вкладка (`/warmup-picker`), открытый со страницы (карточка «Зарядка» на главной),
      // ложится маршрутом поверх корневого Scaffold — и нижние вкладки пропадали (Кодекс 31.10,
      // лаборатория aurora-chrome-parallel). Такой странице — своя полоса вкладок.
      builder: (pageContext) => step == null
          ? _tabsReady && NativeTabs.tabs.any((t) => t.route == route)
                ? Scaffold(
                    body: MainTabBackdrop(
                      state: widget.state,
                      origin: widget.server.origin,
                      child: withFeedbackFab(
                        RestartScope(builder: (_) => build(widget.state)),
                      ),
                    ),
                    bottomNavigationBar: NativeTabBar(
                      active: route,
                      accent: WebTheme.accent(widget.state),
                      onTap: (target) {
                        _closeNativeBecausePageMoved();
                        unawaited(_selectTab(target));
                      },
                    ),
                  )
                : game == null && route != '/settings'
                ? withFeedbackFab(
                    RestartScope(builder: (_) => build(widget.state)),
                  )
                : RestartScope(builder: (_) => build(widget.state))
          : WarmupStepFrame(
              info: step,
              continuation: continuation,
              chromeTheme:
                  route == '/games/breathing' &&
                      (query['dim'] == '1' || query['dim'] == 'true')
                  ? appShellTheme(
                      widget.state,
                      brightness: Brightness.dark,
                      templateOverride: Theme.of(pageContext)
                          .extension<UiTemplateTheme>()
                          ?.template,
                      crystalOverride: Theme.of(pageContext)
                          .extension<CrystalPalette>(),
                    )
                  : null,
              onSkip: () => _skipNativeStep(page, _openedWarmupOwner),
              onReplace: (owner) => _replaceNativeStep(page, owner),
              validateSkip: (info) => _ownsWarmupPage(page, info?.owner),
              child: RestartScope(
                beforeRestart: () => _retryNativeStep(page, step),
                builder: (_) {
                  final owner = _openedWarmupOwner;
                  final trailMode = GamePreset.str('workoutTrail');
                  if (workoutTrailLevels && hubTrailsPreview &&
                      owner != null && trailMode.isNotEmpty) {
                    final address = Uri.parse(route);
                    final mode = query['mode'];
                    return WorkoutTrailGuest(
                      state: widget.state,
                      route: mode == null ? route : address.replace(
                        queryParameters: {...address.queryParameters, 'mode': mode},
                      ).toString(),
                      selectionOnly: trailMode == 'selection',
                      fallback: () => build(widget.state),
                      finish: (outcome) => _finishWorkoutTrail(page, owner, outcome),
                    );
                  }
                  return build(widget.state);
                },
              ),
            ),
    );
    _openedPage = page;
    _openedWarmupContinuation = continuation;
    final result = await Navigator.of(context).push(page);
    if (continuation != null) {
      unawaited(page.completed.then((_) => continuation.dispose()));
    }
    // Хозяин шага зарядки на момент закрытия (после «Заново» он новый) — ниже он завершает зарядку.
    final stepOwnerAtClose = step != null && identical(_openedPage, page)
        ? _openedWarmupOwner
        : null;
    // ⚠️ Отметку снимаем, ТОЛЬКО если она всё ещё наша: когда страница ушла вперёд,
    // поверх уже открыт следующий экран, и его отметку затирать нельзя.
    /*
     * 🔴 НАСТРОЙКИ ШАГА — ПОД ТЕМ ЖЕ УСЛОВИЕМ. Нашёл раздел «Языки» 30.09.2026
     * живым прогоном: развилка «Языки» → «Начать» зарядку → «Словарь» открылся
     * ЭКРАНОМ НАСТРОЕК вместо шага. Порядок: страница ушла вперёд → хост снял
     * развилку и СРАЗУ открыл «Словарь» с `wu=1` → продолжение этого метода для
     * развилки срабатывает микрозадачей позже и стирало `GamePreset` уже нового
     * экрана, а тот читает его после `await`. Бьёт по любой зарядке, где
     * нативный экран сменяется нативным.
     */
    if (identical(_openedPage, page)) {
      _openedPage = null;
      _openedRoute = null;
      _openedWarmupOwner = null;
      _openedWarmupContinuation = null;
      GamePreset.clear();
    }
    _unmarkNativeOver(over);
    if (_openedPage == null && GameRules.currentRoute == route) {
      GameRules.currentRoute = null;
      GameShell.feedbackState = null;
    }
    final closedByPage = _pagesClosedByWeb.remove(page);
    // 🔴 СТРАНИЦА ПОД НАМИ ОСТАЛАСЬ НА АДРЕСЕ ИГРЫ. Перехват срабатывает ПОСЛЕ
    // того, как роутер уже сменил адрес, — значит под нативным экраном веб-половина
    // стоит на той же игре. Не вернуть её назад — человек, закрыв нативный экран,
    // увидит веб-версию той же игры, то есть ровно то, что перехват и должен был
    // предотвратить.
    // ⚠️ Возврат делаем ТОЛЬКО если адрес всё ещё игровой: пока человек играл,
    // страница могла уехать сама (например, зарядка перевела шаг).
    /*
     * 🔴 ШАГ НАЗАД ДЕЛАЕМ, ТОЛЬКО ЕСЛИ НИКУДА НЕ ИДЁМ ДАЛЬШЕ.
     *
     * Найдено по отчёту Дениса 23.09.2026: «ни одна игра из хаба головоломок не
     * запускается, вылетает на главную». Развилка — нативный экран, и страница под
     * ней стоит на `/games/<раздел>-hub`. Мы делали `history.back()` (то есть уводили
     * страницу на главную) и СРАЗУ следом просили загрузить выбранную игру. Два
     * перехода в одном такте: `history.back()` в WebKit исполняется асинхронно и
     * прилетает ПОСЛЕ нашей загрузки, затирая её. Человек видит главную.
     *
     * Поэтому: выбрали карточку — идём сразу туда, шаг назад не нужен вовсе.
     */
    final goingOn = result is HubCardTap || closedByPage;
    /*
     * 🔴 НАТИВНЫЕ НАСТРОЙКИ ПОМЕНЯЛИ ТО, ЧТО ВЕБ ЧИТАЕТ ОДИН РАЗ ПРИ ЗАПУСКЕ.
     * Тема, язык, профиль, звук, питомец живут у веба в памяти контекстов
     * (`ThemeContext`, `feedback.ts`…): новый снимок в localStorage их не обновит, и
     * человек вернулся бы в старый вид. Поэтому страница уходит назад и
     * ПЕРЕЗАГРУЖАЕТСЯ — тогда снимок вливается до её кода (`bootstrapJs`).
     * ⚠️ Перезагрузка — по событию `popstate`, а не следом: `history.back()` в WebKit
     * асинхронный, и перезагрузка в том же такте застала бы страницу на старом адресе.
     */
    // `takeWebDirty` — после переноса кодом / восстановления копии: прогресс переписан целиком.
    final reloadWeb =
        (_watchedSnapshot() != watchedBefore) | SettingsScreen.takeWebDirty();
    /*
     * 🔴 ЧЕЛОВЕК ЗАКРЫЛ ШАГ ЗАРЯДКИ САМ — ЭТО ВЫХОД ИЗ ЗАРЯДКИ, А НЕ ШАГ ИСТОРИИ НАЗАД
     * (задача 3795a9be, 21.10.2026, 3 из 3 на 2.56.32/2.56.33). Шаг, открытый после
     * отсчёта моста, веб ставит на адрес через `router.replace` (`goTo`) — записи
     * «до шага» в истории нет, `history.back()` оставлял страницу на ВЕБ-копии игры:
     * без нижней панели, с идущим таймером, поверх — веб-«Что нового». Веб сам на
     * «Назад» во время зарядки делает `stop` и уходит на главную (`WarmupContext`,
     * hardwareBackPress) — оболочка просит ровно это хозяином закрытого шага. Хозяин
     * чужой или хоста нет — прежний путь назад.
     */
    final stopWarmup = stepOwnerAtClose == null
        ? ''
        : 'var h=window.__psyWarmupHost;if(h&&h.stop&&h.stop(${jsonEncode(stepOwnerAtClose.toJson())})){'
              '${reloadWeb ? 'setTimeout(function(){location.reload();},800);' : ''}return;}';
    if (mounted && !goingOn) {
      await _c.runJavaScript(
        '(function(){$stopWarmup${reloadWeb ? "var d=false;function r(){if(d)return;d=true;location.reload();}"
                  "if(String(location.pathname).indexOf('$route')>=0){window.addEventListener('popstate',r,{once:true});history.back();setTimeout(r,800);}else r();" : "if (String(location.pathname).indexOf('$route') >= 0) history.back();"}})();',
      );
    } else if (mounted &&
        reloadWeb &&
        result is HubCardTap &&
        HybridApp.native.containsKey(result.route)) {
      // Дальше откроется нативный экран, а страница под ним осталась бы в старом виде.
      await _c.runJavaScript('location.reload();');
    }
    // Вернулись из нативной игры — страница обязана перечитать прогресс,
    // иначе на карте уровней останется старое число.
    if (mounted) await _c.runJavaScript(widget.state.bootstrapJs());
    // Под игрой стояла Главная по модели — страница под ней фокуса не теряла и сама не
    // перечитает «Сегодня», монеты и рекомендации; просим (`refresh`, `app/index.tsx`).
    final tab = _nativeTab;
    if (mounted && tab != null && ScreenUi.routes.contains(tab)) {
      await ScreenUi.act(tab, 'refresh');
    }
    // Партия позади, новая не начата — самое время спросить про напоминания.
    if (mounted && !goingOn && step == null && route.startsWith('/games/')) {
      unawaited(PsyGamesReminders.askAfterGame());
    }
    /*
     * 🔴 РАЗВИЛКА ВЕРНУЛА ВЫБРАННЫЙ МАРШРУТ. Перенесённую игру открываем
     * нативно, остальные — в веб-половине: хаб про это ничего не знает и знать
     * не должен, иначе он станет второй оболочкой.
     */
    if (!mounted || result is! HubCardTap) return !goingOn;
    if (result.tab && NativeTabs.tabs.any((t) => t.route == result.route)) {
      await _selectTab(result.route);
      return false;
    }
    final next = result.route;
    if (!HybridApp.webOnly && next == HybridApp.nightWorkoutRoute) {
      if (await _startNightWorkout() || !mounted) return false;
      return _openNative(route, query: query);
    }
    // Адрес карточки — как его пишет веб (`?mode=Light%20Up`); ключ карты ищем тем же
    // разбором, что и у перехвата страницы.
    final nativeNext = HybridApp.routeOf(next);
    if (nativeNext != null &&
        (HybridApp.native.containsKey(nativeNext) ||
            HybridApp.shell.containsKey(nativeNext))) {
      final cameBack = await _openNative(
        nativeNext,
        fromNativeModePicker: result.resumeMode != null,
        query: {
          ...HybridApp.queryOf(next),
          ...result.launchParams,
          if (result.groupedMode) 'hubModePicked': '1',
          if (route.startsWith('/games/') && nativeNext.startsWith('/games/'))
            'hubLevelSetup': '1',
        },
      );
      /*
       * 🔴 ВЕРНУЛСЯ ИЗ ВЫБРАННОГО — СНОВА В ВЫБОР, НАТИВНЫЙ (задача f5025027).
       *
       * Страница под нами всё это время стояла на адресе выбора (`/games`, развилки), и
       * после закрытия игры человек видел ВЕБ-версию того же экрана: каталог без поиска,
       * развилку другим видом. Шаг «назад» отсюда не делаем — его сделает сам выбор, когда
       * человек закроет и его.
       */
      // Плашка набора и смена режима — ЗАМЕНА экрана (a0fd8105): закрыли новый — возвращаемся туда, откуда
      // открыли прежний (развилка снова откроется в своём кадре), а не в прежнюю игру.
      if (result.replace) return cameBack;
      if (mounted && cameBack) {
        return _openNative(
          route,
          query: query,
          resumeHubMode: result.resumeMode,
        );
      }
      HubPlace.forget();
      return false;
    }
    HubPlace.forget();
    await _c.loadRequest(Uri.parse('${widget.server.origin}$next'));
    return false;
  }

  String _watchedSnapshot() =>
      [for (final k in SettingsScreen.watched) widget.state.get(k) ?? '']
          .join('\u0001');

  /// Сброс кэша при смене вложенной сборки — см. пояснение в `initState`.
  Future<void> _dropStaleCache() async {
    const key = 'psygames_embedded_build';
    final now = await widget.server.fingerprint();
    if (now.isEmpty) return;
    if (widget.state.get(key) == now) return;
    await _c.clearCache();
    await widget.state.set(key, now);
  }

  @override
  Widget build(BuildContext context) {
    if (_firstProfile) {
      return FutureBuilder<Profiles>(
        future: _firstProfiles,
        builder: (context, snapshot) {
          if (snapshot.data case final profiles?
              when profiles.list.isNotEmpty) {
            return ProfilePicker(
              profiles: profiles,
              initial: 'free',
              state: widget.state,
              origin: widget.server.origin,
              onConfirm: (id) => _finishProfile(id, play: true),
              onSkip: () => _finishProfile('free', play: false),
            );
          }
          if (snapshot.connectionState != ConnectionState.done) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          return ProfilePicker(
            profiles: Profiles.empty,
            initial: 'free',
            onConfirm: (_) async {},
            onSkip: () => _finishProfile('free', play: false),
          );
        },
      );
    }
    final path = _nativeTab ?? _pagePath;
    final readableTab = AuroraReadability.tab(context, path);
    final bar = _tabsReady && NativeTabs.barVisible(path);
    final shown = _shownIndex();
    final waiting = shown != 0 && _needsModel(_nativeTab);
    final chromeRoute = waiting ? null : path;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && (_nativeTab ?? _pagePath) == path) {
        TabChromeHost.update(this, chromeRoute);
      }
    });
    final scaffold = Scaffold(
      // Полоса под часами и фон вкладки — `colors.background` веба, а не цвет семени Material.
      backgroundColor: WebTheme.of(context).background,
      body: SafeArea(
        bottom: !bar,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Страница — всегда под нативным слоем и всегда рисуется (см. [_holdUntilPainted]); чтец экрана
            // её не видит, пока она закрыта.
            ExcludeSemantics(
              excluding: shown != 0,
              child: Stack(
                children: [
                  WebViewWidget(controller: _c),
                  if (_loading)
                    const Center(child: CircularProgressIndicator()),
                ],
              ),
            ),
            Offstage(
              offstage: shown == 0,
              // Слой непрозрачный и забирает касания целиком: страница под ним не должна ни
              // просвечивать, ни ловить нажатия мимо нативных кнопок.
              child: Listener(
                key: const ValueKey('native-cover'),
                behavior: HitTestBehavior.opaque,
                child: MainTabBackdrop(
                  state: widget.state,
                  origin: widget.server.origin,
                  child: ExcludeSemantics(
                    excluding: waiting,
                    child: IgnorePointer(
                      ignoring: waiting,
                      child: IndexedStack(
                        index: shown == 0 ? 0 : shown - 1,
                        children: [
                          // Главная (7c88c0b8) считает модель сама (вариант Б, 7б); от страницы под ней на «/» — только
                          // события и действия.
                          HomeAccent(
                            color: WebTheme.accent(widget.state),
                            child: HomeScreen(
                              state: widget.state,
                              origin: widget.server.origin,
                              onOpen: _openFromCatalog,
                              onTab: _selectTab,
                              onSwitcher: _openSwitcher,
                              active: shown == 1,
                            ),
                          ),
                          // Вкладка «Игры» живёт рядом со страницей, а не поверх неё: поиск и фильтр
                          // переживают уход на другую вкладку и игру (99628ecf, п. 6).
                          if (_tabsReady)
                            CatalogScreen(
                              key: ValueKey('catalog-tab-$_catalogGen'),
                              state: widget.state,
                              embedded: true,
                              initialQuery: _catalogQuery,
                              initialFilter: _catalogFilter,
                              onOpen: _openFromCatalog,
                              standaloneGameHomes: true,
                            )
                          else
                            const SizedBox.shrink(),
                          // «Прогресс» по модели веба (6ff4a966): считает страница под ним на `/statistics`.
                          StatsScreen(onTab: _selectTab, state: widget.state),
                          // Календарь серии (cd77367d) и итог оценки (455d71b1) — страницы, не вкладки.
                          StreakCalendarScreen(state: widget.state),
                          AssessmentResultScreen(state: widget.state),
                          // Знакомство (a8aa91e0): подбор и обучение — страница, полосы нет (noBar веба).
                          OnboardingScreen(
                            origin: widget.server.origin,
                            state: widget.state,
                          ),
                          // Источники, коллекция, достижения, лиги (78165c68, 8111eea4, 56660caa, ac902ebf) — страницы по модели.
                          SourcesScreen(state: widget.state),
                          CollectionScreen(state: widget.state),
                          AchievementsScreen(state: widget.state),
                          LeaguesScreen(state: widget.state),
                          // «Друзья» (7bb8035b) — живут на Dart (вариант Б): свой вызов Supabase, логика и модель.
                          FriendsScreen(state: widget.state),
                          ShopScreen(
                            origin: widget.server.origin,
                            state: widget.state,
                            active: _nativeTab == ShopScreen.route,
                            syncWrites: _syncShopWrites,
                          ),
                          // «Что нового»: полный архив и модель на Dart; legacy WEB fixtures — только без state.
                          WhatsNewScreen(state: widget.state),
                          // «Питомец» (d1e147b0) — вкладка по модели веба; кадры — тем же PetFrames, что у гуляки.
                          PetScreen(
                            origin: widget.server.origin,
                            state: widget.state,
                            active:
                                shown != 0 &&
                                path == PetScreen.route &&
                                !waiting,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (waiting)
              ScreenModelRecovery(
                failed: _modelGaveUp.contains(_nativeTab),
                onRetry: () => _retryModel(_nativeTab!),
                onHome: () => unawaited(_selectTab(HomeScreen.route)),
              ),
          ],
        ),
      ),
      bottomNavigationBar: bar
          ? NativeTabBar(
              active: NativeTabs.activeTab(path),
              onTap: _selectTab,
              accent: WebTheme.accent(widget.state),
            )
          : null,
    );
    // Кнопку отзыва на страницах рисует веб; на нативной вкладке страница скрыта вместе с ней —
    // кнопка оболочки встаёт на то же место окна.
    // ⚠️ Корень — всегда Stack (под постоянной обёрткой PopScope): смена корня между Scaffold и Stack
    // при переходе по вкладкам пересоздала бы WebView вместе со страницей.
    //
    // 🔴 СИСТЕМНАЯ «НАЗАД» ANDROID (живой замер на эмуляторе 07.10.2026: на календаре серии, «Прогрессе»
    // и любой странице она закрывала приложение целиком — обработчика не было ни здесь, ни в main).
    // Правило: на Главной — выход из приложения; на другой вкладке — на Главную; на странице — назад по
    // её истории тем же `goBackOrHome`, что у кнопки «назад» веба (`window.__psyBack`). Игры поверх —
    // свои маршруты Navigator, их «назад» сюда не доходит.
    final here = _nativeTab ?? _pagePath;
    return PopScope(
      canPop: here == '/',
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (NativeTabs.tabs.any((t) => t.route == here)) {
          unawaited(_selectTab('/'));
        } else {
          unawaited(
            _c.runJavaScript(
              'window.__psyBack ? window.__psyBack() : history.back();',
            ),
          );
        }
      },
      child: Stack(
        children: [
          Positioned.fill(child: scaffold),
          // Питомец страницы скрыт вместе с ней — на нативной вкладке гуляет питомец оболочки
          // (облик и реплики — у веба, мостом `__psyPet`). Ниже кнопки отзыва, как `zIndex` веба.
          // На вкладке «Питомец» гуляки нет — питомец и так на экране (как `routeAllowed` веба).
          if (_nativeTab != null &&
              _nativeTab != PetScreen.route &&
              bar &&
              !readableTab)
            WalkingPet(
              origin: widget.server.origin,
              lift: NativeTabs.height,
              accent: WebTheme.accent(widget.state),
              onOpenPet: () => _openFromCatalog('/pet'),
              onOpenRoute: _openFromCatalog,
            ),
          // Кнопка отзыва веба стоит везде, кроме формы отзыва, — с полосой и без (итог оценки).
          if (_nativeTab != null && !readableTab)
            FeedbackFab(
              state: widget.state,
              onOpen: () => _openFeedback(_nativeTab!),
            ),
          if (NativeTabs.tabs.any((t) => t.route == here) && !waiting && !_loading)
            PositionedDirectional(
              start: 12,
              end: 12,
              top: 0,
              child: SafeArea(
                bottom: false,
                child: FeedbackReplyNotice(
                  state: widget.state,
                  onOpen: (reply) => unawaited(_openFeedbackReply(here, reply)),
                ),
              ),
            ),
          if (NativeTabs.tabs.any((t) => t.route == here) && !waiting && !_loading && !_firstProfile)
            UpdateNewsGate(state: widget.state, onOpen: (version) => _openUpdateNews(here, version)),
        ],
      ),
    );
  }
}
