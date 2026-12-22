# Glossary and invariants: `<tag>` (`<English name>` / `<native name>`)

Copy to `whatdate-folder/docs/localization/GLOSSARY_<tag>.md` BEFORE translating. Model: `GLOSSARY_hi.md`.
`values-<qualifier>/strings.xml` stays authoritative; this records the decisions behind it.

## Decisions the owner must confirm (ask once, record the answer and date; do not guess)

| Decision | Default if the owner has no preference | Answer / date |
|---|---|---|
| Numerals | International `0-9` (standing ruling; confirm it still holds for this script) | |
| Brand `WhatDate` / `WhatTYPE` | Latin script, never transliterated | |
| Native name shown in the picker | The language in its own script, alone | |
| Formal or informal register ("you") | | |
| Script, if the language has more than one (sr, zh, pa, ur...) | | |
| Reference reviewer (a native speaker who signs off) | | |

## Terms
Fill every row; the first 13 mirror `GLOSSARY_hi.md`. Reuse the English concept, not the English word order.

| English | `<tag>` | Note |
|---|---|---|
| Reminder | | |
| Recurrence / Repeat | | |
| One-time | | |
| Every year / month / week / weekday | | |
| Packs | | |
| At time of event | | asserted by test once added |
| To-do (WhatTYPE name) | | asserted by test once added |
| Done / Passed | | |
| Recent misses | | |
| Save / Cancel | | |

## Language facts that drive code (fill from CLDR / the platform, then verify on a device)

| Fact | Value | Where it lands in code |
|---|---|---|
| CLDR plural categories | e.g. one/other, or one/few/many/other | every `<plurals>`; the parity test's quantity check |
| Writing direction | LTR / RTL | `FitMatrix.EXTRA` `phone-rtl`; padding/margins |
| AM/PM words in this locale | | `AppLanguages.normalizeAmPm` |
| Default region for the bare tag | | `AppLanguages.effectiveLocale` |
| Weekday/month abbreviation quirks | | `CalendarPanel` weekday header, `EngineLocale` tile labels |
| Does the locale default to non-ASCII digits? | yes/no | `-u-nu-latn` must hold; test it |
| Text expansion vs English (measured) | | Fit matrix results |
