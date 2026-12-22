---
name: add-language
description: "Add (or extend) a shipped UI language in WhatDate (Android + shared KMP + Windows) end to end: register it, translate resources and the shared sentence engines, wire numerals/formatters, adjust layouts for the script, and prove it. Use whenever a ticket or the owner says add/ship/enable a language (Spanish, Tamil, Arabic...). Not for fixing one wrong translation, and not for voice/search language support."
---

# Add a Language

One language = one ticket, run in this order. Scripts are in `scripts/`, templates in `references/`.
Plan and language order: `whatdate-folder/docs/LANGUAGE_SUPPORT_PLAN.md`. The worked example is Hindi: WD-515, WD-997,
WD-999, WD-1025 and `whatdate-folder/docs/localization/GLOSSARY_hi.md`.

## What is the same for every language, and what is not (read first)

**Same every time:** the registry entry, `values-<qualifier>/strings.xml`, the shared `*Texts` bundles, numeral/am-pm
rules, the Fit matrix proof, the gates. That is the checklist below.

**Different per language (the agent must decide or ask, never copy from Hindi):** the translation and glossary;
CLDR plural categories (Hindi uses only `one`/`other`; Arabic, Russian, Polish need more); writing direction;
AM/PM words; default region; whether the locale defaults to non-ASCII digits; script typography (line height, clipping,
glyph coverage in the Appearance fonts); the owner's register/brand decisions.

**Current state (checked 22 Dec 2026, run `scripts/preflight.ps1` to re-check):** `en`, `hi`, `es`, `ru` and `kn` ship, and
`preflight.ps1` exits 0. The 50 Hindi-specific code spots counted on 13 Nov 2026 are gone, so Step 0b is history unless
preflight finds new ones.

## Step 0 - Preflight (always)

```powershell
cd <project root>      # whatdate-folder
powershell -NoProfile -File <symphony>\skills\add-language\scripts\preflight.ps1 -Root .
```

- Exit **0**: nothing Hindi-specific remains. Go to Step 1.
- Exit **1**: do **Step 0b first**, as its own ticket (own number, own commit). Do not add a language on top of Hindi-specific spots.

### Step 0b - One-time generalization (its own ticket, done once)

Target design, so every later language is data, not code surgery:

1. `EngineLocale` stops taking `hindi: Boolean`. It resolves a language **bundle by tag** (`AppLanguages.effectiveTag`)
   and returns that language's `RecurrenceSentenceTexts`, `CountdownLabelTexts`, `DetailStoryTexts`, `OobDayTexts`,
   `ProminenceTexts`, `WhatTypeLookTexts`, `WhatTypeContractTexts`, `TagDefaultsSummaryTexts`, `WhatTypeTileCopyTexts`,
   `ReminderPermissionTexts`, `LinkTitleTexts`, `FriendRequestTexts`. An unknown tag falls back to English.
   Callers with a null context stay English (pure-JVM tests keep their exemplars).
2. The inline Hindi literals in `EngineLocale`, `WhatDateSectionAdapter` ("अगला विशेष", "पूरा दिन") and
   `WhatDateCardBinder` ("केवल एक बार", "दोहराता है") move into the bundle or into `strings.xml`.
3. `CategoryStarterCatalog.isDefaultSeedDisplayName` checks **every** tag in `AppLanguages.supportedTags()`, not just `"hi"`.
4. `AppLanguages.effectiveLocale` (`hi` -> `IN`) and `normalizeAmPm` (Devanagari AM/PM words) read a per-language table.
   `CalendarPanel`'s `eff.language == "hi"` weekday-header rule joins that table.
5. `HindiResourcesWd997Test` becomes a parametrized parity test over `supportedTags()` minus `en` (the parity logic
   is already `parity.ps1`'s; keep the brand and glossary asserts per language). Its fixed `one`/`other` plural
   check becomes "the CLDR categories for that language".
6. The Fit harness gets a language axis. Checked 13 Nov 2026: `FitMatrix.Config` (in `FitAudit.kt`) is `name, qualifiers, fontScale, ...`
   with no language field; a language can only ride in the qualifier string today.
7. **Acceptance:** `preflight.ps1` exits 0; Hindi behaves exactly as before (every existing Hindi test green, same counts);
   no English text changes.

## Per-language steps

### 1. Ticket
`ticket-management` rules. Take the **next free number from `tickets/` and `ticketorder.md`**, not from memory (WD-1019
collided during the Hindi merge and had to be renumbered WD-1025). Work on `main`; no branch unless the owner asks
(branch rules: `global-skill` 13 Nov 2026).

### 2. Glossary and owner decisions
Copy `references/glossary-template.md` to `docs/localization/GLOSSARY_<tag>.md`. Ask the owner the open decisions
once and record answer plus date. Do not translate before the glossary exists. AI-drafted text is `AI_DRAFT` in the
ticket until a native speaker reviews it (plan: "AI-drafted with a glossary, reviewed by a native speaker"). Never mark
it reviewed yourself.

### 3. Register the language
- `AppLanguages.SHIPPED`: `Choice("<tag>", "<name in its own script>")`. This alone adds it to Settings -> Language,
  the Android 13+ per-app list (`generateLocaleConfig true`) and the install default (`matchShippedTag` matches the
  exact tag, then the base language; legacy `in`/`iw`/`ji` are mapped).
- `FirstRunLanguageChoice`: add a `GREETING` entry, and extend `TITLE` and `CONTINUE` ("the title is in every shipped
  language"). `preflight.ps1` flags a missing greeting.
- Do **not** touch `res/resources.properties` (`unqualifiedResLocale=en-US`) or `generateLocaleConfig`.

### 4. Resources
- Folder `app/src/main/res/values-<qualifier>/strings.xml`. Qualifier must match `^values(-[a-z]{2,3}(-r[A-Z]{2})?)?$`
  (`es`, `ta`, `pt-rBR`). BCP-47 forms such as `b+sr+Latn` **fail the Windows build** (`syncAndroidStrings`).
- Same keys as English. Omit `translatable="false"` keys. Keep positional specifiers (`%1$s`) and every plural
  quantity the language needs. Keep `WhatDate` / `WhatTYPE` Latin unless the glossary says otherwise.
- Run until clean (seconds, no Gradle):
  ```powershell
  powershell -NoProfile -File <symphony>\skills\add-language\scripts\parity.ps1 -Qualifier <qualifier> -Root .
  ```
  Exit 0 needed. It reports MISSING, EXTRA, BLANK, FORMAT, PLURAL and ARRAY. Read its `SAME-as-English` warning list:
  brand words and units are fine, untranslated sentences are not. (Validated: passes Hindi at 3068/53/3 and catches
  planted defects.)

### 5. Shared engines (KMP, `shared/src/commonMain`)
One bundle per `*Texts` interface, modelled on its `English*` object. The 12 bundles live in `EngineTextsCommon.kt` (3),
`UiTextsCommon.kt` (7), `OobDayPolicyCommon.kt` (1), `FriendRequestStatus.kt` (1). Abstract members force completeness at
compile time; members with **default values compile silently untranslated** (for example `PanchangaDayWords`), so grep each
interface for defaults and translate them. Word order follows the language (Hindi is SOV), not English templates.
Add `commonTest` exemplar tests per engine.

### 6. Wire-up
Add the language to the registry from Step 0b. Everything user-visible outside an `AppCompatActivity` (Application,
Service, BroadcastReceiver, widget, Worker, ViewModel, dialogs built from a plain Context) must read strings through
`AppLanguages.localizedContext(context)` and format dates with `AppLanguages.dateFormatter(...)`. On Android 7-12 only
an AppCompatActivity is wrapped automatically; this was most of WD-1025.

### 7. Numerals and formatting
Always `0-9`: `AppLanguages.effectiveLocale` forces `-u-nu-latn`, formatters use `DecimalStyle.STANDARD`. A locale that
defaults to other digits (Arabic, Persian, Bengali, Marathi...) is where this breaks: add a test that formats a date,
a time and a count in that locale and asserts ASCII digits. AM/PM: add the language's words to `normalizeAmPm`'s table.

### 8. Layout adjustment for the script
Follow the project's Fit canon (`whatdate-folder/SKILL.md`, "Prove it on the Fit matrix"): `FitMatrix.CONFIGS + EXTRA`
at font scale 1.0, 1.3 and 2.0, `phone-rtl` for right-to-left languages, `wide-fonts`; `FitAudit.problems(root)` and
`FitAudit.space(root, ...)` must both be empty, with the config named in any failure. For the new language:
- Run **every screen the language touches** in that language. Put the language in the Robolectric qualifier string
  (`hi-w393dp-h852dp-port-xxhdpi` form). `AppLanguages` reads the AppCompat application locale, so if a screen still
  renders English, also call `AppLanguages.apply("<tag>")` in the test. Neither is confirmed for a third language yet:
  prove it on the first one with a screenshot, and use the Step 0b language axis once it exists.
- Expect text expansion (Hindi measured at roughly 15-25% in the plan). Fix by wrapping, `minHeight`/`lineHeight`,
  or removing fixed widths. Never cut text with an ellipsis where it carries a date or time, and never shrink touch
  targets under 48dp.
- Scripts with tall or stacked marks (Devanagari, Thai, Arabic, Tamil) need line-height checks for clipped marks.
- Check each Appearance font renders the script or falls back cleanly. A missing-glyph box is a failure.
- RTL: start/end attributes, mirrored icons and `setPadding` calls that are not RTL-aware. The debug pseudo-locale
  `ar-XB` exists to check this before Arabic or Urdu ships.
- Save the renders under `.workspace-temp/` and look at them. The audit measures, only eyes judge balance.

### 9. Gates (run once, when the work is done; commands are in `whatdate-folder/SKILL.md`)
- `scripts/parity.ps1` exit 0, and the language's parity test.
- `.\rtest.bat --platform common` (shared engines) and `.\rtest.bat --tests "com.whatdate.locks.*" -PfastTests`.
- `:app:testOnlineDebugUnitTest -PfastTests` and `:app:testOfflineDebugUnitTest -PfastTests`.
- `:app:assembleOnlineDebug :app:assembleOnlineHandover`; `--platform windows` (it syncs `values-*` into Compose resources).
- `LanguageSupportWd515LocksTest`: `LAYOUT_MAX` and `TOAST_MAX` are `0` and **never go up**. New visible text lives in resources.
- Never `--full-cold` or `clean` unless the owner asks. Report exact counts from the XML (`total/failed/skipped`);
  never extrapolate or round a run you did not make.

### 10. Device pass
Only on the device the owner names; never choose one. Walk: switch language in Settings (screen recreates live),
fresh install on a phone set to that language (install default), Android 13+ per-app picker, Home, Detail, Quick Add,
Calendar, To-do, Panchanga day page, a notification, the alarm screen, the widget, the daily briefing. Confirm user
data stayed untouched, numerals are `0-9`, and nothing is clipped.

### 11. Other surfaces
- **Windows:** strings flow from `values-*` through `syncAndroidStrings` (WD-923 fixture maps `hi`, `pt-rBR`). Confirm how
  Windows picks its language on the first language you add.
- **iOS:** `iosApp/WhatDate/Localizable.xcstrings` is generated from the Android resources by `tools/gen_ios_strings.py`
  (check with `--check`). Regenerate it with the new language and confirm its string count; do not claim iOS parity
  until the iOS build has run.
- **Portal:** out of scope.
- **Play:** the listing is translated separately. Never tick a language we maintain in Play's auto-translation (it
  overrides ours). Release notes: add one line.
- **Voice and natural-language search:** stay English with the on-screen disclaimer, until the owner tickets them.

### 12. Close
Ticket `[DONE]` with the verification record (exact counts, `AI_DRAFT` or `NATIVE_REVIEWED`), update
`docs/LANGUAGE_SUPPORT_PLAN.md` and `MEMORY.md`, commit and push to `main`, tell the owner what to review.

## Never
- Translate user-created content, stored/wire values, the brand tokens, or legal texts.
- Raise `LAYOUT_MAX`/`TOAST_MAX`, `@Ignore` or loosen a lock, or edit a test to pass (retarget locks only per the guard rule).
- Mark a translation native-reviewed yourself, or invent glossary decisions the owner has not made.
- Use a `values-` qualifier the Windows sync rejects.
- Put a language into `SHIPPED` before its `values-<qualifier>/strings.xml` passes `parity.ps1`.

## Gotchas collected from Hindi
- PowerShell strips embedded `"` when calling `rg`: use `\x22` in patterns (`preflight.ps1` documents this) and treat rg exit 2 as an error.
- PowerShell's XML adapter resolves `$_.Name` to the `name=` attribute: use `.LocalName` (cost `parity.ps1` a false "PARITY OK").
- A checker that reads nothing must fail, not pass. Both scripts exit 2 when they read zero items.
- Long paths: `git worktree remove` can fail with "Filename too long" on this PC; remove with `cmd /c rmdir /s /q \\?\<path>`, then `git worktree prune`.
