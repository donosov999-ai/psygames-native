import 'package:flutter/material.dart';

import '../../shell/hub_screen.dart';
import '../authored_trails/registry.dart';
import '../../shell/standalone_game_homes.dart';
import '../../shell/shared_state.dart';
import '../../shell/warmup_bridge.dart';
import '../chess_mate_bank/screen.dart';
import 'families.dart';

/// РАЗВИЛКА «ШАХМАТЫ» — тонкий маршрут поверх общего хаба, как в вебе.
///
/// Различаются ровно три вещи: ключ развилки, значок и градиент. Содержимое —
/// данными из `assets/hubs.json`, своего списка игр здесь нет и быть не должно.
///
/// ⚠️ ЧЕМ ЭТА РАЗВИЛКА ОТЛИЧАЕТСЯ ОТ ДРУГИХ — этим она и собрана (просьба Дениса
/// 05.09.2026 «надо все упражнения по шахматам заказать в хаб шахматы»). Доска
/// одна, а навыка два, и слить их в один экран с переключателем нельзя:
/// «Доска в уме» убирает позицию из виду и меряет, что человек удержал;
/// «Детский мат» оставляет её на виду и меряет, за сколько секунд узнан узор.
/// У каждого своя лестница и своя цифра роста.
///
/// 🔴 НАД ВЫБОРОМ — ШАХМАТНАЯ ЗАРЯДКА, КАК В ВЕБЕ. Она ставит оба упражнения
/// подряд по их собственным лестницам (`components/warmups/ChessWarmup.tsx`).
/// Шапка — мост к той же веб-карточке (`shell/warmup_bridge.dart`, bridgeId
/// «chess»): подписи и число подходов берёт у неё, запускает её же
/// `startPlaylist`. Второй копии состава зарядки здесь нет. До 01.10.2026 слота
/// под шапку не было, и маршрут нарочно не перехватывался.
///
/// ⚠️ ФУНКЦИЯ, А НЕ СВОЙ ВИДЖЕТ-ОБЁРТКА: маршрут отдаёт тот же общий
/// [HubScreen], что у «Слов» и «Языков», — и общая проба моста зарядки видит
/// его шапку, а не обёртку.
HubScreen chessHubScreen({
  required SharedState state,
  bool Function(String route)? isNative,
}) => HubScreen(
  state: state,
  hubRoute: '/games/chess-hub',
  pinnedTrail: HubTrailKind.chess.previewCard,
  icon: Icons.grid_on_outlined,
  // Акцент раздела — тот же, что в вебе (АКЦЕНТ_ШАХМАТЫ), чтобы развилка
  // не сменила цвет на переезде.
  gradient: const [Color(0xFF8E5B2F), Color(0xFF2F2A24)],
  header: const WarmupBridgeHeader(
    bridgeId: 'chess',
    accent: Color(0xFF8E5B2F),
  ),
  isNative: isNative,
  standaloneHomes: StandaloneGameHomes.chess,
  families: chessFamilies,
  additionalCards: championshipChessCards,
);
