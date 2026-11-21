# A–C word-bank expansion (local preview)

Source supplied by Denis: `/Users/denisonosov/dev/typerighting/public/content/engRus.json`, SHA-256 `74b6630647f14c2500153949bf09cc94aa156724b6a3c8daaeacab3808553737`.
Input exports: `/Users/denisonosov/Downloads/Codex/2026-11-21/shestov-lexicon/`.

Of 504 distinct basic English spellings, 31 overlap with the original bank
(including existing English infinitives), and `are` / `is` are held back for
contextual practice. Of the remaining 471 words, 101 complete cards are in
`assets/vocab/word-bank-expansion.json`. Luna accounted for all 370 rows in
`translation-backlog.tsv`: 326 draft cards and 44 held for context. An
editorial pass corrected 24 of the 326 and held four more (see
`preview-review.tsv`). The resulting 322 cards are in
`assets/vocab/word-bank-shestov-reviewed.json`. The local bank therefore
contains 283 original + 101 first-batch + 322 reviewed-preview entries.
This is an editorial pass, not approval by native speakers.

Add a new entry to the expansion only when its single sense has been reviewed
across all 12 locales. Keep the English spelling stable after activation, since
SRS progress uses `v:<english>` keys. The common loader rejects missing locales
and normalized duplicates. Do not invent translations by falling back to
English. The 48 held entries and original drafts remain outside the Flutter
asset tree.

For incoming helper files, run the read-only gate from the repository root:

```sh
node flutter/tools/check-word-bank-draft.mjs '/Users/denisonosov/dev/psygames-game-lab/_local/shestov-luna-20261121'
```

Use `--partial` for an intermediate batch only. Final delivery must account
for every backlog row, either drafted in `draft.json` or deferred with a source
row, reason, and suggestion in `review.tsv`. The gate reports spelling matches
for human review. A clean run validates structure, not translation accuracy.

The preview does not change the shared 283-word asset, Cloze, Dictation,
category-dependent exercises, or the existing IPA asset. SRS is the first
reader; other games should explicitly request the languages and data they
need. New IPA entries need an independently verified source.

The source is a partial A–C list, not a verified complete course dictionary.
The owner approved continuing the local review and preview in chat. This
branch does not mark publication or provide independent proof of the source
rights; store integration is a separate step.
