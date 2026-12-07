# Режимы и уровни: где режимы стоят в лестнице, а где нет

*Автор: Denis Onosov (ODV999) + Claude · ⚠️ Информация конфиденциальная*
*Замер: 07.12.2026, `origin/main` e4f93f485 (2.74.18), только `flutter/lib/games/*`.*

Это отчёт замера, он устаревает. Перед правкой игры заново проверить её файлы.

## Как мерил

- **Режим** — это `enum …Mode`/`…Kind` или строковый `mode`, который меняет **задание целиком**: поле, правило, материал.
  - Чередование проб внутри одной партии режимом не считается: congruent/incongruent, cue, правило сортировки.
  - Такие перечисления вынесены в §4, чтобы не путались с режимами.
- **Уровней** столько, сколько задаёт `maxLevel` в `LevelLadder(...)` или константа `…MaxLevel`/`…Levels` в модуле.
  - `999` означает, что потолка нет: лестница растёт параметром без конца.
- **«В уровнях»** означает, что номер ступени сам выбирает или открывает режим, то есть есть функция от `level`.
  - «Выбор игрока» означает, что режим ставится чипом в настройке и на всех режимах лестница одна, общая.
  - «Вне уровней» означает, что режим лестницу не двигает: свободная игра, отработка, дуэль.
- Команды:
  - `grep -rn "LevelLadder(" flutter/lib/games`;
  - `grep -rn "enum \w*\(Mode\|Kind\)"`;
  - функции `…ModeForLevel`, `unlockedKinds`, `LevelParams.of`.
  - Сводный скан всех 103 папок игр лежит в `modes_scan.json`. Это рабочий файл, в репозиторий он не входит.

## 1. Режимы уже вшиты в лестницу (11 игр). Подключать нечего

| игра | уровней | режимы | как ступень выбирает режим |
|---|---|---|---|
| `mental_rotation` «Поворот» | 50 | 11 видов: rotation, projection, net, viewpoint, same, assembly, memory, formation, section, missing, oblique | `kindUnlock` открывает виды на ступенях 1/3/5/7/9/11/13/15/18/21/24. С 24-й в партии все 11 вперемешку, поворотных проб ≥ доли `minRotationShare`. Отработка одного вида лестницу не двигает |
| `schulte` Шульте | 18 значимых (`schulteLevelsTop`) | цифры / буквы / смесь (Горбов), прямой / обратный, цвет, сюрприз, движение | `LevelParams.of`: 1–5 цифры, 6–7 буквы, 8–11 цвет, 12–15 смесь, 16–18 сюрприз и движение. `centerOut` и «группы» есть только в свободной игре |
| `corsi` | `LevelLadder` | вперёд / назад | обратный порядок со ступени 10 |
| `digit_span` | `LevelLadder` | вперёд / назад / вразброс | назад с 11-й, вразброс после 14-й (`dsVolumeTop`) |
| `cpt` | 15 | X / AX | X до 5-й, дальше AX |
| `navigator` | 33 | routeRecall / turnSequence / homeDirection | `navigatorModeForLevel` чередует по кругу |
| `rhythm_pitch` | 31 | ритм / высота | `rhythmPitchModeForLevel` по кругу |
| `trail_making` | 15 | A / B | `TrailLevel`: A, затем B |
| `knights_queens` | 24 | queens / tour | `KqMode` прописан в `ladder.dart` |
| `scholars_mate` | 40 | mate / fromGames / threat / defend / sacrifice | `ScholarsKind` по ступеням в `ladder.dart` |
| `chess_blind` | своя `ladder.dart` | pick / locate | `PuzzleQuizType` по ступеням |

## 2. Режим = своя лестница (5 игр). Работает, но единой прогрессии нет

У каждого режима отдельный ключ уровня, поэтому прогресс в одном режиме не переносится на другой.

| игра | ключ лестницы | режимы |
|---|---|---|
| `spatial_lab` | `spatial_lab_<mode>` | twiddle / net / sixteen / netslide |
| `anagrams` | `anagrams_<mode>` | classic / all / cross / square |
| `puzzles` (Тэтхэм) | `_mode.levelKey`, `maxLevel` = число шагов | по головоломке |
| `sudoku` | дорога `SudokuRoadStore` (основная) | боковые towers / unequal / killer идут шагами `sideStepsOf`, free — без уровня |
| `pause` | `pause` / `eye_gym` (15) / `breathing` | solo / parallel / charge — выбор игрока |

Решение не требуется: это осознанная схема «режим — отдельная дорожка».

## 3. 🔴 Режим есть, а лестница его не использует (13 игр)

Здесь режим выбирает только игрок в настройке. Игрок, который просто идёт по уровням, режима не увидит никогда.

| # | игра | уровней | режимы | где режим сейчас | предлагаю подключить |
|---|---|---|---|---|---|
| 1 | `n_back` | 20 | 8 практик: shape, color, multi, cross, reverse, count, arithmetic, selfPaced | вне уровней, уровень не двигают | открывать по ступеням как в «Повороте»: multi после 6, cross после 10, reverse после 14. Остальные оставить отработкой |
| 2 | `memory_matrix` | общая | static / sequential | выбор игрока, режим меняет `cellsNeeded` | sequential чередовать на чётных ступенях после 8 |
| 3 | `stroop` | общая | ink / word | выбор игрока | word включить со средней ступени (обратный Струп труднее) |
| 4 | `switching_task` | 15 | mix / num2 / num3 / letters | выбор игрока | num2 → num3 → letters → mix по ступеням |
| 5 | `inhibition` | 15 | goNoGo / stopSignal / mixed | выбор игрока | goNoGo 1–5, stopSignal 6–10, mixed 11–15 |
| 6 | `targets` | 15 | field / joker | выбор игрока | joker со ступени 8 |
| 7 | `mnemonics` | общая | words / numbers / pegs | выбор игрока | спорно: это разные системы запоминания. Скорее нужны свои лестницы, как в §2 |
| 8 | `semantic_sort` | общая | baskets / single | выбор игрока | single как ступени-усложнения после baskets |
| 9 | `word_pairs` | 15 | random / translation | выбор игрока | не подключать: translation — учебный режим по словарю, это другая задача |
| 10 | `number_run` | своя `level.dart` | levels / free | free вне уровней | не подключать: free и есть «без уровней» |
| 11 | `picture_pairs` | общая | levels / free / duel / kids | вне уровней | не подключать: дуэль и детский — другая аудитория |
| 12 | `prl` | 15 | levels / free | free вне уровней | не подключать |
| 13 | `proofreading` | 15 | letters / fillwords (`task_mode`) | fillwords — отдельная проба со своим генератором | спорно: fillwords вписать ступенями-вставками или оставить отдельно |

Итог по §3:
- **Подключать в лестницу — 6 игр (п. 1–6).** Режим там — ось трудности того же навыка. Сейчас прогресс по уровням её не трогает: игрок дошёл до 15-й ступени Струпа, а обратного Струпа не видел.
- **Обсудить — 3 игры (п. 7, 8, 13).**
- **Не подключать — 4 игры (п. 9–12).** Режим там другой по назначению, а не по трудности.

## 4. Не режимы, а чередование проб внутри партии. В лестницу не нужно

`simon` SimonKind · `flanker` FlankerKind · `wcst` SortRule · `ant` CueType · `kids_sort` KidsRule (ступень и так меняет правило) · `sum_mixed` SumRule (случайно внутри партии) · `ospan` _IntroKind · `submarines` AiKind (соперник) · `fractal`, `sudoku` _StepKind · `animal_queue` ClueKind · `spatial_lab` CommandKind · `inhibition` TrialKind.

## 5. Без режимов (≈60 игр)

Лестница одна, режимов нет:
- `math_sprint`, `quick_count`, `number_bonds`, `object_tracker`, `set_game`, `find_differences` — без потолка (999);
- `bart`, `iowa`, `gonogo`, `stop_signal`, `choice_rt`, `posner`, `story_recall` — 15;
- `samurai` 12;
- `counter` 20;
- `fractal` 30;
- `math_slider` 52;
- `faces_names` 33;
- `object_tracker`: значимых ступеней 41 (`trackerLevels`), дальше лестница без потолка;
- `memory_palace` 15;
- банки уровней: `cake_sort`, `dots_connect`, `sort_tubes`, `tower_london`, `search_runner`;
- языковые и слуховые игры.

Кандидаты на **новые** режимы — чек-лист «24 упражнения рынка → режимы» (07.12):
- posner «Центр и край»;
- quick_count «Люди в доме»;
- mental_rotation «Вид сбоку» и «Сосчитай кубики»;
- memory_matrix «Значки» и «Что пропало».

⚠️ Новый режим заводить сразу со ступенью, на которой он открывается (§1), а не вторым чипом в настройке. Иначе он попадёт в §3.

## 6. Правило на будущее

Новый режим, который усложняет **тот же навык**, обязан появиться в лестнице: в функции от `level`, как `kindUnlock` или `navigatorModeForLevel`.

Режим с **другим назначением** (свободная игра, дуэль, учебный словарь, детский) лестницу не трогает и помечается в этом файле в §3 как «не подключать».
