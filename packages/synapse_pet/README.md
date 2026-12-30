# synapse_pet

Synapse pet for Flutter apps: Lottie rig (front / side / lying), speech bubble with fact-grounded lines
from `synapse_advisor`, "Next", sleep and wake with lie-down / get-up transitions.

App side: `SynapseController.onGameSaved(fact, history, game: …)` only after a NEW result is
acknowledged by storage; `SynapsePet(controller: …)` in safe, non-blocking space.
The package owns its assets (0.1.7 candidate:43gzip JSON +59PNG, including3header faces).
Apps pin a full Git SHA and copy no poses.
Default `assetsPackage: 'synapse_pet'` resolves both animation and image assets through the package.

Runtime 0.1.1: `cancel()` / `dismiss()` / disable / dispose invalidate pending replies and timers.
Cancelled replies do not commit anti-repeat memory. Finished does not mean won: its whole queue
stays neutral. Actual Lottie observes `MediaQuery.disableAnimations`, including live changes.

Tests: `flutter test` (23 pet tests); `cd ../synapse_advisor && dart test` (22 advisor tests).
Independent fixed-SHA review: 48 PASS / 0 skip, including actual Lottie and 25 independent cases.
This is local runtime acceptance, not phone, artwork or four-app integration acceptance.

See [INTEGRATION.md](INTEGRATION.md) for the full contract and
[RUNTIME_ACCEPTANCE.md](RUNTIME_ACCEPTANCE.md) for tested revision, limitations and migration gates.
The example also uses package-owned assets; no asset copy is required.

Compact native header face: `SynapseAvatar(controller: …, size: 44, active: …,
onTap: …)`. See [HEADER_AVATAR.md](HEADER_AVATAR.md) for lifecycle, reduced-motion,
canonical image provenance and acceptance boundaries. This candidate is not an app release.

## 0.2.0 — векторный Синапс (30.12.2026, ветка claude/synapse-vector-20261230)

- Набор: `assets/synapse/vector/*.json.gz` — 52 позы, картинок внутри нет; собирается в фоновом изоляте (`lib/src/pose_codec.dart`). Имена поз прежние.
- Облик: `controller.look = SynapseLook(weight: -1..1, dirt: 0..1, sad: 0..1, coat: Color?)`. Окрас — любой цвет, готовые в `SynapseCoats`, null — родной лиловый; менять через `look.copyWith(coat: …)`, вернуть родной — `nativeCoat: true`. Вес меняется плавно на экране. Числа считает приложение.
- **Правила ухода — общие для всех приложений**, числа в `lib/src/care.dart` (`SynapseCareRules`):

  | Что | Норма | Что меняется |
  |---|---|---|
  | Еда | 1–2 раза за календарный день | третье кормление делает день «лишним» (больше трёх — то же самое); 21 такой день подряд — шарик; на обычной еде лишнее уходит за те же три недели |
  | Голод | до 36 часов без еды | дальше худеет, на 21-й день кожа да кости; еда возвращает худому +0,1 за раз |
  | Мытьё | первые двое суток чистый | дальше пачкается, на 14-й день весь в грязи; `wash()` / `bath()` — сразу чистый |
  | Игра | первые сутки весёлый | дальше грустнеет, на 7-й день уши и хвост повисли; `play()` или партия — сразу весёлый |

  Подключение: `SynapseController(care: SynapseCare.fromJson(сохранённое) ?? SynapseCare.fresh(DateTime.now()), onCare: (c) => сохранить(c.toJson()))`, при возврате в приложение — `refreshCare()`. Без `care` вид задаёт само приложение через `look`.
- Новые команды: `toilet() dance() work() dig() lick() bath() meditate() phone()`. Длительности `greetFor/feedFor/playFor/washFor` теперь равны циклу новых поз.
- Обновить набор: `node tool/pack_vector_assets.mjs <mascot-engine>/gen/synapse-vector/lite`; сверка облика с эталоном: `tool/dump_poses.dart` + `tool/compare_looks.mjs`.
- При переходе с 0.1.x: папок `packed/` и `images/codex-release-20261009/` в сборке больше нет. Chess & Go берёт оттуда картинку кнопки (`lib/synapse/entry_button.dart`) — заменить на `assets/synapse/images/synapse/head.png`.
