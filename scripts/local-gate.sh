#!/usr/bin/env bash
# psygames-local-gate · VER 3 · 06.12.2026 · Claude·MAC (psygames-claude-mac)
# Автор: Denis Onosov (ODV999) · ⚠️ Информация конфиденциальная
#
# ЛОКАЛЬНЫЙ ГЕЙТ ПЕРЕД PUSH — те же проверки, что в CI, но только по изменённому.
# Правило Дениса 05.12.2026: чинить по кругам CI запрещено (круг ≈30–37 мин).
# Сначала этот скрипт за минуты → потом один push → CI = приёмка, а не отладка.
#
# Запуск из корня репозитория (или любой папки внутри):
#   scripts/local-gate.sh            — быстрый: гейты + tsc + линт + jest/Flutter по изменённому
#   scripts/local-gate.sh --full     — плюс ПОЛНЫЙ jest, затем ПОЛНЫЙ flutter test (по очереди!)
#   BASE=<ref> scripts/local-gate.sh — с чем сравнивать (по умолчанию merge-base с origin/main)
#
# 🔴 Почему по очереди: 05.12.2026 полный jest и flutter test, запущенные вместе,
# задушили друг друга — 6,5 часа и 57 ложных падений по таймауту. Здесь шаги идут
# строго последовательно, у каждого потолок времени (STEP_LIMIT, по умолчанию 20 мин).
#
# Чего здесь НЕТ (остаётся CI): веб-гейты Playwright (нужен expo export),
# smoke-игры, сборки Android/iOS/desktop.

set -u
ROOT="$(git rev-parse --show-toplevel)" || exit 2
cd "$ROOT"
FULL=0; [ "${1:-}" = "--full" ] && FULL=1
STEP_LIMIT="${STEP_LIMIT:-1200}"
NAME_CAP="${NAME_CAP:-15}"     # имя файла, упомянутое в >15 пробах, не расширяет выбор
IMPORT_CAP="${IMPORT_CAP:-60}" # файл, который импортируют >60 наборов, не расширяет выбор
LOG="$(mktemp -d)/local-gate"; mkdir -p "$LOG"

# ── База сравнения ────────────────────────────────────────────────────────────
if [ -z "${BASE:-}" ]; then
  git rev-parse -q --verify origin/main >/dev/null || git fetch -q --no-tags origin main:refs/remotes/origin/main
  BASE="$(git merge-base HEAD origin/main)"
fi
CHANGED="$LOG/changed.txt"
{ git diff --name-only "$BASE"; git ls-files --others --exclude-standard; } | sort -u > "$CHANGED"
echo "▶ база: $(git log -1 --format='%h %s' "$BASE" | cut -c1-70)"
echo "▶ изменено файлов: $(wc -l < "$CHANGED" | tr -d ' ')"

# ── Нагрузка Мака: на перегруженной машине пробы падают по таймауту ложно ─────
CORES="${CORES:-$(sysctl -n hw.ncpu 2>/dev/null || nproc)}"
# 🔴 Проб одновременно — две, а не «по числу ядер». 02.01.2027 ступень троп шла без ограничения:
# семь процессов, подкачка 14,4 из 15 ГБ, место на диске кончилось у всех чатов Мака.
# Свободный Мак и никого рядом — `JOBS=4 scripts/local-gate.sh`.
export JOBS="${JOBS:-2}"
LOAD="$(sysctl -n vm.loadavg 2>/dev/null | awk '{print int($2)}')"
if [ -n "$LOAD" ] && [ "$LOAD" -gt "$CORES" ]; then
  echo "⚠️  нагрузка $LOAD при $CORES ядрах — закрой симулятор/сборки, иначе будут ложные таймауты"
  echo "    (05.12: при нагрузке 35 goods-sort шёл 902 с вместо 124, анализатор 294 с вместо 22)"
fi

# ── Обвязка шагов ─────────────────────────────────────────────────────────────
RESULTS=(); FAILED=0
step() {  # step "<имя>" <папка> <команда...>
  local name="$1" dir="$2"; shift 2
  local out="$LOG/$(echo "$name" | tr -c 'a-zA-Z0-9' '_').log" t0=$SECONDS rc
  printf '… %-46s' "$name"
  ( cd "$ROOT/$dir" && perl -e 'alarm shift; exec @ARGV' "$STEP_LIMIT" "$@" ) >"$out" 2>&1
  rc=$?
  local dt=$((SECONDS - t0))
  if [ $rc -eq 0 ]; then echo " ✅ ${dt}s"; RESULTS+=("✅ ${dt}s  $name")
  else
    [ $rc -eq 142 ] && echo " ⏱ ${dt}s (потолок $STEP_LIMIT с)" || echo " ❌ ${dt}s"
    RESULTS+=("❌ ${dt}s  $name  → $out"); FAILED=1
    grep -E '●|\[E\]|error|Error|FAIL|✖|не хватает|Expected|Received' "$out" | head -12 | sed 's/^/     /'
  fi
}
has() { grep -qE "$1" "$CHANGED"; }

# ── 1. Быстрые гейты из CI (секунды) ──────────────────────────────────────────
step "гейт changelog (feedback-loop)"   .        node scripts/feedback-loop-gate.mjs
step "карточка обновления (release-notes)" .     node scripts/release-notes-gate.mjs
step "служебные слова на экране (ui-words)" .     python3 scripts/ui-words.py
# self-decided: в CI checkout неглубокий и без тегов — гейт там пропускается сам.
# Локально он находит старый тег и краснеет на чужой истории, поэтому здесь он справочный.
if node scripts/self-decided-gate.mjs >"$LOG/self-decided.log" 2>&1; then RESULTS+=("✅  тексты названы в выпуске (self-decided)")
else RESULTS+=("🟡  self-decided: справочно, в CI пропускается без тегов → $LOG/self-decided.log"); fi
step "таблица рекордов (leaderboard)"   .        node scripts/leaderboard-rules-gate.mjs

if has '^frontend/'; then
  step "дисциплина проб (.only/.skip)"  frontend node scripts/test-discipline-gate.mjs
  step "a11y: кнопки с подписью"        frontend node scripts/a11y-audit.mjs
  step "absoluteFill не на <Image>"     frontend node scripts/image-absolute-fill-gate.mjs
  step "линт: долг не вырос"            frontend node scripts/lint-ratchet.mjs
  step "TypeScript (tsc --noEmit)"      frontend npx tsc --noEmit
fi
has '^frontend/src/(games/sudoku|__gates__)' && step "Судоку: уровни решаемы (test:levels)" frontend npm run -s test:levels

# ── 2. jest по изменённому ────────────────────────────────────────────────────
# findRelatedTests ловит импорты; но многие пробы читают исходник через fs (регулярками),
# поэтому добавляем пробы, где упомянуто ИМЯ изменённого файла.
if [ $FULL -eq 1 ]; then
  step "jest — ВЕСЬ набор"              frontend env SAMURAI_FULL=1 npx jest --ci --silent
elif has '^(frontend/|flutter/assets/|CHANGELOG)'; then
  JLIST="$LOG/jest.txt"; : > "$JLIST"
  grep -E '^frontend/.*\.(test|gate)\.tsx?$' "$CHANGED" | sed 's#^frontend/##' >> "$JLIST"
  while read -r f; do
    b="$(basename "$f")"; b="${b%.*}"; [ ${#b} -lt 4 ] && continue
    hits="$(grep -rlF "$b" frontend/src/__tests__ 2>/dev/null)"
    # Частое имя (LanguageContext, profiles…) цепляет сотни проб — это уже полный набор,
    # его гоняет CI или --full. Берём имя, только если оно встречается в ≤ $NAME_CAP файлах.
    [ "$(printf '%s\n' "$hits" | grep -c .)" -le "$NAME_CAP" ] && printf '%s\n' "$hits" | sed 's#^frontend/##' >> "$JLIST"
  done < <(grep -vE '\.(test|gate)\.tsx?$' "$CHANGED")
  # По импортам — тоже с потолком: словари (LanguageContext, translations/*) импортирует
  # почти каждая проба, и один такой файл превращает выбор в полный jest (замер 05.12: 433).
  while read -r src; do
    rel="$(cd frontend && npx jest --listTests --findRelatedTests "$src" 2>/dev/null)"
    n="$(printf '%s\n' "$rel" | grep -c .)"
    if [ "$n" -le "$IMPORT_CAP" ]; then printf '%s\n' "$rel" | sed "s#^$ROOT/frontend/##" >> "$JLIST"
    else echo "   · $src тянет $n наборов — пропускаю (это полный jest: --full или CI)"; fi
  done < <(grep -E '^frontend/(src|app)/.*\.(ts|tsx)$' "$CHANGED" | grep -v __tests__ | sed 's#^frontend/##')
  # Словари пропущены выше как «полный jest», но их собственные пробы обязательны.
  has '^frontend/src/contexts/(LanguageContext\.tsx|translations/)' && \
    printf '%s\n' src/__tests__/i18n-coverage.test.ts src/__tests__/dictionary-duplicates.test.ts >> "$JLIST"
  sort -u "$JLIST" | grep -E '\.(test|gate)\.tsx?$' | grep -v fixtures > "$JLIST.u"
  N="$(wc -l < "$JLIST.u" | tr -d ' ')"
  if [ "$N" -gt 0 ]; then
    step "jest — затронутые наборы ($N)" frontend env SAMURAI_FULL=1 npx jest --ci --silent --runTestsByPath $(tr '\n' ' ' < "$JLIST.u")
  fi
fi

# ── 3. Flutter: генераторы, анализатор, пробы по изменённому ──────────────────
if has '^(flutter/|frontend/src/(constants|contexts|games|services)|CHANGELOG)' && command -v flutter >/dev/null; then
  GEN='node tools/embed-hubs.mjs >/dev/null && node tools/embed-puzzle-modes.mjs >/dev/null && node tools/embed-puzzle-routes.mjs >/dev/null && node tools/audit-result-frames.mjs --check >/dev/null && node tools/embed-sources.mjs >/dev/null && node tools/embed-whats-new.mjs >/dev/null && node --test tools/embed-whats-new.test.mjs >/dev/null && node tools/embed-progression.mjs >/dev/null && node tools/embed-collection.mjs >/dev/null && node tools/embed-achievements.mjs >/dev/null && node tools/embed-stats.mjs >/dev/null && node tools/embed-l10n.mjs >/dev/null && node tools/embed-look.mjs >/dev/null && git diff --exit-code --stat -- assets/hubs.json assets/puzzles/modes.json assets/l10n assets/look.json assets/sources.json assets/whats_new.json assets/progression.json assets/collection.json assets/achievements.json assets/stats_rules.json lib/shell/puzzle_routes.g.dart'
  step "Flutter: сгенерированное совпадает" flutter bash -c "$GEN"
  if has '^(flutter/(assets/(levels/sudoku-(ladder|modes|trail)\.json|puzzles/modes\.json)|lib/games/(cats/(expert_boards|upper_level_seeds)|puzzles/(counting_levels|ladder)|sudoku/(modes|trail_plan))\.dart|test/sudoku_trail_plan_test\.dart|tool/sync_sudoku_trail\.sh)|frontend/src/games/tatham-bridge/sections/)'; then
    step "Судоку: дописать новые уровни в карту" flutter bash tool/sync_sudoku_trail.sh --write
  fi
  step "Внимание: синхронизировать карту" flutter bash tool/sync_attention_trail.sh --write
  step "Flutter: анализатор"                flutter flutter analyze
  if has '^flutter/(lib/games/picture_pairs/|tool/sync_picture_pairs_progression\.dart)'; then
    step "Flutter: карта Парных картинок" flutter dart tool/sync_picture_pairs_progression.dart --check
  fi
  if has '^flutter/(lib/games/(span_hub|corsi|memory_matrix|n_back|picture_pairs|quick_count|spatial_span|targets)/|assets/levels/span-trail\.json|tool/sync_span_trail\.dart)'; then
    step "Flutter: карта Объёма памяти" flutter dart tool/sync_span_trail.dart --check
  fi
  if has '^flutter/(lib/shell/trail/generator\.dart|lib/games/(counting_trail|search_trail|mnemonics_trail|hearing_trail)/|assets/levels/(counting|search)-trail\.json|tool/sync_(trail_manifest|(counting|search|mnemonics|hearing)_trail)\.dart)'; then
    step "Flutter: общий генератор четырёх троп" flutter bash -ec '
      for hub in counting search mnemonics hearing; do
        dart "tool/sync_${hub}_trail.dart" --check
      done
    '
  fi
  if has '^flutter/(lib/shell/trail/generator\.dart|lib/games/sorting_hub/|assets/levels/(sorting-trail-candidate|goods_sort|sort_tubes|cake_sort|tower_london)\.json|tool/sync_sorting_trail\.dart)'; then
    step "Flutter: карта сортировок" flutter dart tool/sync_sorting_trail.dart --check
  fi
  if has '^flutter/(lib/shell/trail/generator\.dart|lib/games/attention_trail/|assets/levels/attention-trail\.json|tool/sync_attention_trail\.sh)'; then
    step "Flutter: карта конфликта внимания" flutter bash tool/sync_attention_trail.sh --check
  fi
  if has '^flutter/(lib/games/sudoku/trail_plan\.dart|assets/levels/sudoku-trail\.json|tool/sync_sudoku_trail\.sh)'; then
    step "Flutter: карта Судоку" flutter bash tool/sync_sudoku_trail.sh --check
  fi
  if has '^flutter/(lib/shell/trail/generator\.dart|assets/(puzzles/modes\.json|levels/(spatial[^/]*|dots_connect|one_line|traffic_jam)\.json)|tools/(embed-puzzle-modes|spatial-trail-inventory)|tool/sync_spatial_trail\.dart)'; then
    step "Flutter: карта Пространства" flutter dart tool/sync_spatial_trail.dart --check
  fi
  if has '^flutter/(lib/shell/trail/generator\.dart|assets/(levels/language-trail|vocab/(language-trail-levels|translation-vocab|lang-names))\.json|tool/(sync_language_trail|language_trail_inventory))'; then
    step "Flutter: источники языковой тропы" flutter node --test tool/language_trail_inventory.test.mjs
    step "Flutter: карта языковой тропы" flutter dart tool/sync_language_trail.dart --check
  fi
  if has '^flutter/(lib/(shell/trail/generator\.dart|games/(phonemic_fluency|story_recall)/)|assets/levels/word-games-trail\.json|tool/sync_word_games_trail\.dart)'; then
    step "Flutter: задачи беглости речи и пересказа" flutter dart tool/sync_word_games_trail.dart --check
  fi
  if has '^(flutter/(lib/(games/(puzzles|sudoku)/|shell/)|test/(sudoku_counting_wave1|tatham_soft_entry_completion|lesson_button_and_player|puzzle_drag_and_second_action|puzzle_rules_reach_the_screen)_test\.dart)|frontend/src/games/tatham-bridge/)'; then
    if [ -f flutter/build/tatham/libtatham.dylib ] || [ -f flutter/build/tatham/libtatham.so ]; then
      step "Flutter: нативные партии Тэтхэма" flutter flutter test -j "$JOBS" --reporter expanded --dart-define=PSYGAMES_RUN_TATHAM_SOFT_ENTRY=true test/tatham_soft_entry_completion_test.dart test/tatham_soft_entry_deals_test.dart test/tatham_soft_entry_phases_test.dart test/tatham_soft_entry_matrix_test.dart test/sudoku_counting_wave1_test.dart test/lesson_button_and_player_test.dart test/puzzle_drag_and_second_action_test.dart test/puzzle_rules_reach_the_screen_test.dart
    else
      echo "   · локальный движок Тэтхэма не собран; эти партии будут проверены в CI (flutter/tool/build_tatham.sh)"
    fi
  fi
  if has '^flutter/(lib/(games|shell)/|assets/levels/[^/]+-(trail|ladder-transit)\.json|test/(attention_[^/]*|span_grid_trail|spatial_(rotation|tatham|hub)_trail[^/]*|trail_shell_outcomes|language_trail|level_transition[^/]*|sudoku_resume|arcade_announcer|level_result|shared_outcome_policy|victory_style)_test\.dart|tool/check_trail_gamification\.sh)'; then
    step "Flutter: общие итоги и переходы троп" flutter bash tool/check_trail_gamification.sh
  fi
  if [ $FULL -eq 1 ]; then
    step "Flutter — ВСЕ пробы"               flutter flutter test -j "$JOBS"
  else
    FLIST="$LOG/flutter.txt"; : > "$FLIST"
    grep -E '^flutter/test/.*_test\.dart$' "$CHANGED" | sed 's#^flutter/##' >> "$FLIST"
    while read -r f; do
      b="$(basename "$f")"; b="${b%.*}"; [ ${#b} -lt 4 ] && continue
      hits="$(grep -rlF "$b" flutter/test --include='*_test.dart' 2>/dev/null)"
      [ "$(printf '%s\n' "$hits" | grep -c .)" -le "$NAME_CAP" ] && printf '%s\n' "$hits" | sed 's#^flutter/##' >> "$FLIST"
    done < <(grep -E '^(flutter/(lib|assets)|frontend/src)/' "$CHANGED")
    # Имя файла (screen.dart) почти всегда шире NAME_CAP и выбор не расширяет. Поэтому ещё:
    # (а) пробы, импортирующие изменённую папку игры/модуля целиком (≤ IMPORT_CAP);
    while read -r d; do
      hits="$(grep -rlE "(lib|package:[a-z_]+)/${d#flutter/lib/}/" flutter/test --include='*_test.dart' 2>/dev/null)"
      [ "$(printf '%s\n' "$hits" | grep -c .)" -le "$IMPORT_CAP" ] && printf '%s\n' "$hits" | sed 's#^flutter/##' >> "$FLIST"
    done < <(grep -E '^flutter/lib/.+/' "$CHANGED" | sed 's#/[^/]*$##' | sort -u)
    # (б) гейты-сканеры всего lib/ (канон каркаса, зашитый текст, долг) — при любой правке lib/.
    #     Без них 05.12.2026 #549 прошёл локально и упал в CI на 4 таких гейтах.
    if has '^flutter/lib/'; then
      grep -rlE "Directory\(['\"](\.\./)?lib|listSync\(recursive" flutter/test --include='*_test.dart' \
        | sed 's#^flutter/##' >> "$FLIST"
    fi
    # (в) переписи по всем играм (support/hub_routes.dart: разбор, итог, маршруты) — при правке игр.
    if has '^flutter/lib/games/'; then
      grep -rlE "support/hub_routes\.dart" flutter/test --include='*_test.dart' | sed 's#^flutter/##' >> "$FLIST"
    fi
    sort -u "$FLIST" > "$FLIST.u"; N="$(wc -l < "$FLIST.u" | tr -d ' ')"
    if [ "$N" -gt 0 ]; then
      step "Flutter — затронутые пробы ($N)" flutter flutter test -j "$JOBS" $(tr '\n' ' ' < "$FLIST.u")
    fi
  fi
  [ -d "$LOG" ] && ls "$ROOT/flutter/assets/web" >/dev/null 2>&1 && \
    echo "⚠️  flutter/assets/web лежит на диске — в CI его нет; пробы, зависящие от веб-сборки, тут пройдут, а там могут упасть"
fi
for pkg in practice_kit ecosystem_coach reminders_kit; do
  if has "^packages/$pkg/"; then
    step "пакет $pkg: анализатор + пробы" "packages/$pkg" bash -c 'flutter pub get >/dev/null && flutter analyze && flutter test -j "$JOBS"'
  fi
done

# ── Итог ──────────────────────────────────────────────────────────────────────
echo; echo "──── итог ($SECONDS с) ────"; printf '%s\n' "${RESULTS[@]}"
if [ $FAILED -eq 0 ]; then
  echo "✅ МОЖНО ПУШИТЬ. Веб-гейты Playwright, smoke и сборки проверит CI."
else
  echo "❌ НЕ ПУШИТЬ: почини красное, логи в $LOG"; exit 1
fi
