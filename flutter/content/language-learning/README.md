# Word catalog and placement source receipts

## Learning catalog

The Flutter pilot reads the original translation catalog, followed by the open
CLDR and Wikidata packs already reviewed in PsyGames commit
`5bcf03c9ee968675e157628e98f2483f9ca1e098`. The accompanying ledgers record
the original sources. The original rows win English identity conflicts, and
their `v:<English headword>` storage IDs stay valid. The separate Shestov
preview is excluded pending independent redistribution evidence.

The 1,500 cards each have strings in all 12 app languages. The expansion
adds 838 entries to the original 662 and preserves those card IDs. Each new
multilingual card starts from a single translation sense in English
Wiktionary, extracted by Kaikki/Wiktextract. The build selects attested
translations for all app languages, rejects partial sets and uncommon
registers where marked, and applies a small set of editorial corrections.
New translations are screened against the forms in the original catalog,
so a new synonym does not make an existing puzzle answer ambiguous.
The release ledger maps the English headword to the chosen sense, part of
speech, reviewed locale overrides and SHA-256 of the source JSONL.
See the bundled `word-bank-school-notice.txt` for attribution and licensing.
The 17 original rows in `word-bank-everyday.json` add everyday demonstratives,
family, study and object vocabulary. These translations use new stable
English headword IDs. The ranking is regenerated for all 12 languages from the
existing pinned wordfreq sources. Mandarin headwords were checked against the
[MDBG CC-CEDICT export](https://cc-cedict.org/editor/editor.php?handler=Download)
(SHA-256 `39185ae607d7c955cadb7f0dcb51876bbf1282d509cdab231c5f1d1a0a7d8114`).
The Japanese entries used in the new square configurations were checked
against [JMdict release 3.6.2+20261123231529](https://github.com/scriptin/jmdict-simplified/releases/tag/3.6.2%2B20261123231529)
(SHA-256 `fbeabd2f9dce8d5b2c831e1ee6f859f8f200dd6c96d7a16f0f0004dd5bc9c786`).
These lookups verified forms and senses. The app ships the original selected
translations and no full third-party lookup tables.
 An expanded
card without a category or a matching phrase can appear in SRS, but it does
not become a sorting or Cloze question just because it exists in the catalog.

`flutter/tools/build-vocabulary-levels.py` uses pinned wordfreq inputs to
order cards independently for each study language. Beginner, Elementary,
Intermediate and Upper intermediate add 500, 500, 350 and 150 entries,
for cumulative targets of 500, 1,000, 1,350 and 1,500. The targets use the
published English school vocabulary sizes as reference points. The labels
are PsyGames teaching tiers. The words follow the app catalog and its source
coverage, without claiming a school-equivalent syllabus, CEFR certification
or separate standardized targets for the other languages. Entries without
a corpus rank fill the end of the sequence. In languages with limited
corpus coverage, this can begin before the top tier. A few entries with
authored phrases or playable Mandarin tones are moved between levels
to give those exercises shared cards at every starting level.

Rebuild the offline bank from the Flutter directory with
`uv run --with msgpack==1.1.2 --with opencc-python-reimplemented==0.1.7 python tools/build-school-vocabulary.py /path/to/cache`
and then run `uv run --with msgpack==1.1.2 python tools/build-vocabulary-levels.py`.
The local cache captures the source snapshot. The JSONL source endpoints
change as Kaikki updates the underlying Wiktionary dump.

Starting groups belong to each study language. New cards from a later band
are offered automatically after durable recall of 80% of the current band's
cards, rounded up. This threshold is a pilot rule. For a new card, mastery
requires unaided recall on two different dates. In the pilot SRS **Type**
mode the full translation is entered before the answer is shown. A wrong
or revealed answer goes back to review. Already introduced cards remain eligible for review even after
a manual change of starting group. Unranked entries become available after
the last band. A player can choose a later group manually without marking
earlier words as learned. Existing daily and active-card limits still apply.

The pilot keeps SRS decks by app profile and language pair. Original decks
predate profile IDs. The first active profile to open the pilot on a device
with legacy decks can read them and retain their dates and custom words.
Pilot edits go to the profile deck. Other profiles use their own decks and
the original keys remain available for rollback.

## Author-hosted placement tests

- OpenVLT by EnglishCentral, for English:
  [landing page](https://www.englishcentral.com/vocab),
  [MIT Angular client](https://github.com/englishcentral/ovlt/tree/f4487e4736d703ca9477dab0666b87754981df4a),
  [specification](https://docs.google.com/document/d/17IYOE4Ry2F7MJJ8ZxdyR-XjEddt_sqkRME0dQl3YryM/edit),
  [OSF record](https://osf.io/afcg2/).
  The OSF supplied zip is the client, whose adaptive call is implemented via
  EnglishCentral's model service. The author's specification separately links
  [OpenVLT 1.8 item material](https://docs.google.com/spreadsheets/d/1wxez5KNW7ZC1i4RUjbj1F8gqZOY9eopW07FesHAfx4M/edit?gid=2015164192#gid=2015164192).
  The public CSV includes targets, example sentences, definitions, and CEFR
  columns. It has no Rasch calibration or complete multiple-choice forms.
  The EnglishCentral link opens the author's OpenVLT sign-in page.
- WikiVocab by van Rijn et al.:
  [site](https://vocabtest.org/),
  [source](https://github.com/polvanrijn/VocabTest/tree/2d7967f2202cd9ccd46a1f7dad377efed389aec3),
  [original paper](https://arxiv.org/abs/2302.01614).
  On 2026-11-28 the public website metadata and live stimuli endpoints
  returned nonempty WikiVocab CSVs for all 12 app languages. The repository
  does not declare a license in GitHub metadata. Access to the test does not
  by itself establish permission to bundle its bank or validation of levels
  for each target-language learner population.

The first card in the hub is **С чего начать? / Where to start?**.
Its **Выбрать язык / Choose a language** button opens the target-language
selector with a translation-language setting. SRS also has a starting-set
button for the active language. This
makes all 12 languages available as targets, including Russian with an
English translation language and a Russian interface. In the next dialog,
players can choose from four levels with sample words and cumulative vocabulary sizes or take the
PsyGames catalog check in any available target/anchor pair. The other tests
open from their own button and do not need to be passed to choose a set.
The catalog check and the English recall exercise built from OpenVLT materials
use eight questions per level and advance at six correct, up to 32 questions. Afterward
the player confirms a group. Only the catalog check recommends a group.
The English exercise reports correct answers by band and leaves the group
choice to the player. It contains 135 distinct
source rows. It uses no OpenVLT Rasch or CEFR scoring. The original English
OpenVLT is available via the authors' sign-in page outside PsyGames.

The in-app **Word recognition** exercise ships a PsyGames bank of 120 real
forms and 120 invented forms for each of the 12 languages. It loads a CSV
from the Flutter asset bundle and draws 30 of each per session. The
exercise shows each form for two seconds, then enables the answer
buttons. It reports overall accuracy and separate counts for the two
item types. Players can continue to the catalog check or choose a group
manually. The score measures performance on these items only.

The published WikiVocab task informed the format. No author-hosted bank
is packaged. Real forms come from the existing PsyGames vocabulary
packs. The generator replaces a same-script letter or syllable, rejects
collisions with the catalog and the pinned wordfreq corpus used for the
learning bands, and writes the 12 assets. The corpus is an exclusion
check and cannot cover every rare form or name. The items have not been
validated as a standardized proficiency assessment. Rebuild at
development time from the Flutter directory with
`uv run --with msgpack==1.1.2 python tools/build-word-recognition-bank.py`.
The corpus is only retrieved by that development command.

## Additional assessment references

- [ITT Leipzig vocabulary tests](https://itt-leipzig.de/about-the-vocabulary-tests-2-2/?lang=en)
  has author-hosted receptive and productive vocabulary tests for 11 of the
  pilot languages (all except Hindi). Each language has a version history.
  PsyGames does not open the institute's site or import its items or scores.

- [LexTALE on GitHub](https://github.com/gasparl/lextale) includes a
  [browser implementation](https://gasparl.github.io/lextale/) for German,
  English, and Mandarin (also Dutch). It is a documentation reference.
  It tests recognition of real forms or characters, so a LexTALE score stays
  separate from the PsyGames starting group.
- [Lextale-Esp, Izura et al.](https://biblio.ugent.be/publication/5774107) and
  [LexRus, HSE Centre for Language and Brain](https://neuroling.hse.ru/en/lextale/)
  are language-specific research references. Neither bank is shipped by
  PsyGames. The Spanish and Russian in-app start options use the teaching
  catalog and the bundled PsyGames recognition bank.
- [McLean and Kramer's New Vocabulary Levels Test](https://teval.jalt.org/sites/default/files/19-02-1_McLean_Kramer.pdf)
  is a receptive assessment by frequency band. It is a design reference for
  the meaning-recognition format, while PsyGames samples its own teaching
  words. The 6-of-8 threshold is a product heuristic.

## Game integration in the Flutter pilot

- The native Languages hub opens the same starting-set dialog as SRS for any
  target other than the current anchor. Choosing a set writes only that
  language's starting group in the active profile.
  **My vocabulary** shows the words currently being learned, words recalled
  confidently and words whose scheduled review is due. The language picker
  changes only the view. The screen reads saved personal cards and shows
  the recorded unaided recall count once there are responses seven or more
  days after introduction.
- Word Pairs uses the shared profile in Translation mode. It chooses due
  cards first and uses the translation language from the hub, with a
  different reference language when the chosen target matches it. It omits
  ambiguous labels on either side of the board. Displayed pairs count toward
  the target language's daily and workout limits, and correct matches record
  recognition in that language. Short practice rounds are reported with the
  actual number of pairs and keep the game level. Random pairs use the
  original memory exercise.
- Listening Span uses the shared vocabulary across all 12 study languages.
  Due cards are selected before new ones. Spoken words use an installed
  voice or an indexed recording, and the answer grid opens after the whole
  sequence plays. A failed playback can retry the same sequence.
  Words are introduced after they are played, within the shared daily
  and workout limits. A correct selection in order records listening
  evidence. A mistake in the order has no effect on vocabulary mastery.
  When fewer cards are available than the current game level asks for,
  the player can complete a shorter practice round at the current level.
- SRS, semantic sorting, Cloze and dictation share the per-language word state.
  Dictation uses the English headword ID carried by its existing authored
  phrase, prioritizes reviews, and admits a word immediately before its phrase.
  A clean transcription after successful audio playback records listening,
  without setting cross-day recall. The input opens only after the prompt
  plays. The game offers the same phrase again if playback fails.
- Cloze and dictation use the existing 420 phrases for English, Russian,
  Spanish, Portuguese, German, Chinese and Hindi. The pilot adds 300 original
  phrases in `learning-cloze-phrases.json` (60 each for French, Italian,
  Japanese, Korean and Arabic), keyed to the shared catalog across all three
  frequency bands. Every additional phrase has exactly one blank and one
  target ID. The expanded bank is shared by both games. Dictation relies on an
  installed system voice for phrases without recordings. Native-speaker
  review of the new phrases and device checks for system voices and IMEs
  remain open.
- Lexical decision uses the shared word pool in its standard practice mode
  for all 12 languages. It runs with equal numbers of catalog words and
  generated distractors. The distractors are checked against the PsyGames
  catalog and are separate from the bundled word-recognition exercise.
  The form result does not change the review date or record meaning recall.
  The separate spelling norm mode uses its authored examples as before.
- Classic anagrams choose their targets from the shared set in all 12
  languages. They use grapheme tiles and right-to-left Arabic slots.
  Bilingual play preserves sets of three translations of the same concept
  across the reference and two study languages. The reference round counts
  toward the puzzle score and leaves the reference vocabulary quota and
  mastery untouched. Monolingual play accepts
  permitted alternate answers from the puzzle lexicon. An unassisted exact
  solution records form evidence.
- All Words, Crossword and Word Square use the same starting group and
  review priorities to choose compatible authored puzzles near the current
  difficulty. Their authored targets and full answer rules still apply.
  A shared term records form evidence when solved without help. The
  authored packs cover 10, 9 and 8 languages respectively. In All Words,
  Mandarin and Hindi now generate their wheels from unambiguous shared
  dictionary forms in the selected course. The wheel uses up to eight whole
  graphemes. Each target can be solved entirely from its tiles, and the
  puzzle needs at least two eligible words. Crossword generates compact
  connected grids for Arabic, Mandarin and Hindi using the same vocabulary
  and complete grapheme tiles. Arabic horizontal words run right to left.
  All four anagram modes cover 12 pilot languages. Word Square generates
  Arabic, Hindi, Mandarin and Japanese boards from four different shared words
  whose corners meet. The shared catalog supports playable squares
  containing vocabulary from that group. Squares use the remaining daily
  allowance and can reuse reviewed words. Arrows show each side's reading
  direction. Generated Japanese squares preserve kana and kanji as written in
  the catalog. A supplied authored pack without a shared match remains
  playable. The authored kana and jamo packs use the corresponding normalized
  catalog forms when the match is unambiguous.
- Story Recall offers four original short stories for each of the 12 study
  languages, with five catalog-linked details per story. Shared review
  priority and the starting group guide the choice. Remembering an admitted
  term after the delay records form evidence without upgrading vocabulary
  mastery. Other details still count toward the story result. The original
  two-language memory corpus remains in regular builds. The new text and
  accepted inflections still need native-speaker review.
- Fluency offers vocabulary practice by topic in all 12 languages. Six
  topics combine the core semantic labels with selected entries from the
  expanded catalog. The prompt follows the highest-priority eligible card.
  A correct word from the topic counts once, and only admitted shared
  cards add form evidence. Topic practice uses a distinct ladder and report
  mode. The original Russian and English letter exercise is also available
  in the pilot.
- Phoneme pairs covers all 12 languages in the pilot. The six legacy banks
  stay available and 53 original contrast pairs add French, Italian, Japanese,
  Korean, Hindi and Arabic. The game prioritizes catalog-linked sounds when
  they fit the current contrast bank. Listening evidence requires successful
  playback and an answer. Missing playback keeps the answers disabled and
  offers replay. Pronunciation spot checks used the [IPA Dict source at
  972cd67](https://github.com/open-dict-data/ipa-dict/tree/972cd67dd5f96bc5660e28070cde26e3928abcd7)
  for French, Japanese, Korean and Arabic. No IPA tables are distributed
  with these pairs. Device voice and native-speaker review remain open.
- Chinese tones uses 90 catalog-linked single characters when a Mandarin
  system voice is available. The original audio bank contributed 57 verified
  links. Another 33 were selected from the shared vocabulary by requiring a
  unique catalog ID and exactly one tone-marked reading in
  [pinyin-data at fe29ad3](https://github.com/mozillazg/pinyin-data/blob/fe29ad32bdf352b31a02b9936e537f575432e9a6/pinyin.txt)
  ([MIT, copyright 2016 mozillazg](https://github.com/mozillazg/pinyin-data/blob/fe29ad32bdf352b31a02b9936e537f575432e9a6/LICENSE)).
  The resulting first, second and third groups have 43, 44 and 3 characters
  respectively. The third group includes 鹅, 蒜 and 鸽. The selections and
  source checksum are in `learning-tone-hanzi.json`.
  On a device without a system voice, only prompts with an indexed recording
  are eligible. An answer after confirmed playback updates tone evidence.
  Device voice quality remains a separate check.
- Pseudoword Echo runs in all 12 languages in the pilot. The current
  language and the learner's starting group and available review cards
  guide source-word selection. Echo generates distractors locally and
  rejects matches with the shared dictionary. Mandarin uses verified
  single-reading hanzi shared with Chinese Tones. The learner's current set
  and earlier vocabulary supply both the prompt and distractor syllables,
  with pinyin shown as the answer options. The exercise records its own
  game score only.
  Synthetic spellings still need pronunciation checks with real voices.
- Rhythm and Pitch retains its original nonverbal exercises and adds an
  optional Word Rhythm mode. It selects available spoken forms from the
  same language profile, plays three words with short and long gaps, and
  counts how often the player locates the longer gap. It offers playback
  retry and enables answers only after three successful utterances. Its
  five-question score is separate from the tone ladder and vocabulary
  reviews. Playback cadence still needs testing with real device voices.
  The legacy web implementation is separate from this pilot.
