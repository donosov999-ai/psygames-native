# Anagrams Native and Foreign Courses Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add separate native-language and foreign-language anagram courses with offline versioned word data, visible translations, measured difficulty, non-repeating deals, and independent progress.

**Architecture:** An offline builder produces one versioned JSON per language from the existing word packs, ring packs, translation catalogue, and local open dictionaries. A repository exposes acceptance separately from targets. A catalogue produces stable `AnagramDeal` objects; the four existing screens consume them without changing their legacy routes or saves.

**Tech Stack:** Dart/Flutter, Python 3 standard library, JSON assets, existing `GameShell`, `LevelLadder`, `SharedState`, Jest not required for the new Dart-only runtime.

## Global Constraints

- Legacy `/games/anagrams` and `?mode=all|cross|square` behaviour and save keys remain intact.
- New content version is `2026.12.20.1`; no migration or reset of standalone progress.
- Foreign deals require a non-empty translation for every target; missing translations are rejected before play.
- Native deals never request or display translations.
- Gameplay loads only bundled JSON; no network calls.
- Sources, SHA-256 revisions, licences, and transformation rules accompany generated data.
- No commit, merge, store upload, or production action is included in this plan.
- TDD is mandatory: each behaviour first fails on the current implementation, then passes after the minimal change.

---

### Task 1: Offline versioned content builder

**Files:**
- Create: `wordlist-build/build_anagram_course.py`
- Create: `flutter/assets/anagram_course/manifest.json`
- Create: `flutter/assets/anagram_course/<language>.json`
- Modify: `flutter/pubspec.yaml` asset directory list
- Test: `flutter/test/anagram_course_assets_test.dart`

**Interfaces:**
- Consumes: existing `assets/words/*.json`, `assets/rings/*.json`, `assets/vocab/*.json`, and local `ru_RU.dic`, `ru_full.txt`, `words_alpha.txt`, `en_50k.txt` when present.
- Produces: JSON fields `language`, `contentVersion`, `sources`, `acceptance`, `targets`, `packs`, and `rings`; every target has `word`, `rank`, and `translations`.

- [ ] **Write asset tests** that load every manifest language and assert version/source presence, unique accepted words, constructible targets, no duplicate pack IDs, and non-empty translations on translated targets.
- [ ] **Run** `flutter test test/anagram_course_assets_test.dart`; expect failure because the manifest is absent.
- [ ] **Implement** deterministic builder using SHA-256 file hashes as revisions. Build separate full acceptance and filtered target lists. Add small 4–5-letter packs with at least three targets and retain larger authored packs. Include only fully translated rings in the translated ring subset.
- [ ] **Run the builder twice** and require identical hashes on the second run.
- [ ] **Run the asset test**; expect all generated languages to pass.

### Task 2: Repository and language configuration

**Files:**
- Create: `flutter/lib/games/anagrams/course/model.dart`
- Create: `flutter/lib/games/anagrams/course/repository.dart`
- Test: `flutter/test/anagram_course_repository_test.dart`

**Interfaces:**
- `AnagramCourseKind { native, foreign }`.
- `AnagramCourseConfig({kind, baseLanguage, targetLanguage, secondLanguage, contentVersion})`; `progressId` contains all fields that change the course.
- `AnagramWordRepository.load(config)` exposes `accepts(String)`, `targets`, `packs`, `rings`, `translationFor(String, {required String language})`.
- `translationFor` throws `StateError` for a missing foreign translation; native mode returns `null`.

- [ ] **Write tests** for acceptance outside the authored target list, target/acceptance separation, native no-translation behaviour, foreign missing-translation failure, bilingual distinct-language validation, and distinct `progressId` values.
- [ ] **Run** the test and expect missing-class failure.
- [ ] **Implement** immutable model/repository parsing the generated JSON and normalising words consistently with existing games.
- [ ] **Run** the repository test; expect pass.

### Task 3: Stable deals, measured difficulty, and repeat exclusion

**Files:**
- Create: `flutter/lib/games/anagrams/course/catalog.dart`
- Test: `flutter/test/anagram_course_catalog_test.dart`

**Interfaces:**
- `AnagramDeal` fields: `id`, `mode`, `targets`, `tiles`, `translations`, `rank`, `trapCount`, `score`, `contentVersion`.
- `AnagramCatalog.deal(int level, {List<String> recentIds})` returns a deterministic deal or `null` when content is exhausted.
- `difficultyScore({maxLetters, targetCount, rarestRank, trapCount, bounds})` returns 0–100 using `log1p` for rank/traps.

- [ ] **Write tests** for mode bands 1–3/4–6/7–10 classic, 11–15 all, 16–20 cross, 21–25 square, later cycling, stable IDs, translation completeness, and `null` on exhausted content.
- [ ] **Write repeat tests** proving no repeat in the previous five IDs when at least six deals exist, no immediate repeat in a smaller set, and oldest-first fallback.
- [ ] **Write difficulty tests** for four axes, log compression, boss/megaboss markers, and a deliberately shuffled ladder failing monotonic validation except at declared recovery levels.
- [ ] **Run tests before implementation** and confirm missing API failures.
- [ ] **Implement** deterministic deals and history-aware choice. Never silently reuse the immediately previous deal.
- [ ] **Run tests**; expect pass.

### Task 4: Native and foreign entries with independent saves

**Files:**
- Create: `flutter/lib/games/anagrams/course/screen.dart`
- Create: `flutter/lib/games/anagrams/course/draft_store.dart`
- Modify: `flutter/lib/games/anagrams/hub_group.dart`
- Modify: `flutter/lib/shell/hybrid_app.dart` route registration only
- Test: `flutter/test/anagram_course_screen_test.dart`

**Interfaces:**
- Routes `/games/anagrams?course=native` and `/games/anagrams?course=foreign`.
- `AnagramCourseScreen(state, kind)` displays configuration and `LevelLadder` for `config.progressId`.
- `CourseDraftStore` reads/writes JSON under a key containing `progressId`, mode, level, and content version.

- [ ] **Write widget tests** proving both entries are visible in the existing Anagrams section, routes resolve to the right course, progress keys differ by kind and language configuration, legacy keys remain unchanged, and an unfinished draft restores only in its own configuration.
- [ ] **Run** the test; expect missing route/store failures.
- [ ] **Implement** two visible entries and versioned draft storage; do not change legacy IDs.
- [ ] **Run** widget and route tests; expect pass.

### Task 5: Connect all four existing game screens

**Files:**
- Modify: `flutter/lib/games/anagrams/screen.dart`
- Modify: `flutter/lib/games/anagrams/all_words_screen.dart`
- Modify: `flutter/lib/games/anagrams/crossword_screen.dart`
- Modify: `flutter/lib/games/anagrams/ring_screen.dart`
- Create: `flutter/lib/games/anagrams/course/runtime.dart`
- Test: `flutter/test/anagram_course_runtime_test.dart`

**Interfaces:**
- `AnagramCourseRuntime.active()` reads the registered course configuration.
- `load(config)` returns repository/catalogue data and the current stable deal.
- Existing screens use the course ladder and draft store only when the corresponding course query is active.

- [ ] **Write real-play tests** for each mode: open a course level, enter the actual target using existing controls, verify completion, verify only the active course gains progress, and verify the standalone key does not change.
- [ ] **Write repeat tests** across levels 1–5 and both course entry routes.
- [ ] **Run** and confirm current screens ignore the course query.
- [ ] **Implement** adapters without duplicating game rules. Crossword rejects disconnected/incomplete grids; empty content returns a retryable empty state.
- [ ] **Run** all runtime tests plus existing four screen suites.

### Task 6: Visible structured translations in every mode

**Files:**
- Modify: `flutter/lib/games/anagrams/screen.dart`
- Modify: `flutter/lib/games/anagrams/all_words_board.dart`
- Modify: `flutter/lib/games/anagrams/crossword_board.dart`
- Modify: `flutter/lib/games/anagrams/ring_board.dart`
- Test: `flutter/test/anagram_course_translations_test.dart`

**Interfaces:**
- Classic uses the existing hint slot above answer cells.
- All Words accepts a translation map and places each translation with its own target row.
- Crossword places translations in a compact scrollable clue list keyed by the placed cell and direction, not by an unstructured paragraph.
- Ring places translations in a compact list keyed by `top/right/bottom/left`.

- [ ] **Write widget tests** asserting every foreign target has a visible linked translation in each mode and native mode has no translation widgets.
- [ ] **Test** 390×844, 360×640, large text, scrolling, and absence of overflow.
- [ ] **Run** before changes; expect missing translation failures.
- [ ] **Implement** structured translations using the existing shared cell styling and `GameShell` geometry.
- [ ] **Run** translation and existing screen tests.

### Task 7: Full-level audit and acceptance artifacts

**Files:**
- Create: `flutter/tool/audit_anagram_course.dart`
- Create test output only under the requested local artifact directory; no unsolicited report file in the repository.
- Test: `flutter/test/anagram_course_audit_test.dart`

**Interfaces:**
- Audit prints per language: accepted/target counts, translated coverage, unique deals/rings, level 1–5 IDs, score curve points, and every invalid level.

- [ ] **Write audit tests** including deliberate ladder shuffling and forced missing translation; both must fail validation.
- [ ] **Run** the full catalogue for every generated language and every published level; expect zero invalid deals and no forbidden repeats.
- [ ] **Capture** first levels and all four modes of both courses in Aurora at 390×844 and a short-screen pass.
- [ ] **Run** `flutter analyze lib/games/anagrams`, all anagram suites, and `scripts/local-gate.sh` on the final tree.
- [ ] **Verify** legacy saves, drafts, real wins, skip/next transitions, and no network dependency.
- [ ] **Deliver** numeric output and screenshots to Denis. Commit, merge, TestFlight, Play, and production remain separate permissions.
