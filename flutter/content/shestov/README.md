# A–C word-bank expansion (local preview)

Source supplied by Denis: `/Users/denisonosov/dev/typerighting/public/content/engRus.json`, SHA-256 `74b6630647f14c2500153949bf09cc94aa156724b6a3c8daaeacab3808553737`.
Input exports: `/Users/denisonosov/Downloads/Codex/2026-11-21/shestov-lexicon/`.

Of 504 distinct basic English spellings, 31 overlap with the original bank
(including existing English infinitives), and `are` / `is` are held back for
contextual practice. The 471 remaining words are split into 101 complete
12-language preview entries in `assets/vocab/word-bank-expansion.json` and
370 unshipped entries in `translation-backlog.tsv`. The Russian glosses
in the backlog are drafts, not reviewed answers.

Add a new entry to the expansion only when its single sense has been reviewed
across all 12 locales. Keep the English spelling stable after activation, since
SRS progress uses `v:<english>` keys. The common loader rejects missing locales
and normalized duplicates. Do not invent translations by falling back to
English. The undelivered backlog is outside the Flutter asset tree.

The preview does not change the shared 283-word asset, Cloze, Dictation,
category-dependent exercises, or the existing IPA asset. SRS is the first
reader; other games should explicitly request the languages and data they
need. New IPA entries need an independently verified source.

Both source coverage and permission to redistribute the source-derived
word list remain unverified. Keep this preview out of store releases pending
content review and confirmation.
