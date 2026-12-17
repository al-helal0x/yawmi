# Phase 4 contract: generated prayer blocks, now-and-next, measurement calibration
Owner: Manager. Columns: `supabase/migrations/0011_phase4_prayer.sql` (from `build/spec.py`). Executable spec: `tools/phase4_reference.py` (chained by `python tools/phase3_reference.py`). Vectors: `contracts/test_vectors/{prayer_blocks,free_gaps_with_prayer,now_and_next,prayer_calibration}.json`.
**Where prose and a vector disagree, the vector wins. Engines on web and mobile must match the vectors to the minute.** Challenge/weekly-review are out of scope (deferred).

## 1. Storage (no new table, no enum change)
| where | column | meaning |
|---|---|---|
| user_settings | `prayer_settings jsonb?` (object or NULL) | the configuration of section 2. **NULL = generated prayer blocks are OFF** (old behaviour, all older vectors stay valid); a stored object merges per section over the defaults |
| (phone only) | measurement log | local SQLite log on the phone, never synced, backed up or exported by the server (privacy and scope) |
| places | `prayer_venue text?` | marks a place as a mosque: `mosque_home` \| `mosque_campus` \| `mosque_travel`; `places.kind` is unchanged. **"venue" (prayer) is a different concept from `place_kind`.** |
Generated prayer blocks are computed, never stored. They use the existing block kind `prayer`; the engine output marks them `source: generated`.

## 2. `prayer_settings`
`venues` (per venue `mosque_home|mosque_campus|mosque_travel|home`: `prep_min, walk_min, prayer_min, return_min`), `iqama_offset_min` (per prayer: minutes from adhan to congregation), `jumuah` (`prep_min, walk_min, prayer_min, return_min, iqama_offset_min`), `enabled` (per prayer), `venue_overrides` (list of `{"days":[ISO weekdays],"prayers":[...],"venue":...}`; **later entries win**; default venue `mosque_home`). Defaults: see the vector. Settings merge per section over the defaults.

## 3. Rule P: generating prayer blocks (vector `prayer_blocks.json`)
For every enabled prayer: `jama = adhan + iqama_offset_min`; `start = max(adhan, jama - (prep + walk))` (**nothing is ever deducted before the adhan**: the time between the adhan and `start` stays free; round D); `end = jama + prayer + return`. On ISO weekday 5 the dhuhr entry uses `jumuah` instead (offset included). Parts in order: prep, walk, prayer, return.
- **Suppression ("explicit wins")**: skip the generated block of a prayer when any explicit block of kind `prayer` STARTS inside that prayer's legal time `[adhan, boundary)`: fajr to sunrise, dhuhr to asr, asr to maghrib, maghrib to isha, isha to the end of the day window (`prayer_cache.sunrise` supplies sunrise). A hand-written dhuhr at 13:30 therefore cancels the generated 11:55 one although they do not intersect.
- **Minute ownership**: explicit blocks first (earliest start wins), then generated blocks (they never overwrite an explicit minute; `overlap=true` when any generated minute was lost to an explicit block, `visible` lists what the prayer really owns, possibly empty), then trip margins (rule M). Two generated blocks that overlap are simply a union (no flag).
- Everything is clipped to the day window (rule W). Generated blocks come from the engine only; reminders must not be scheduled inside a visible prayer segment.

**Clarifications (accepted in round B, binding on both platforms):**
- *Adhan alert:* the adhan notification ("it is time for prayer X") is NOT suppressed even when it falls inside a visible generated prayer segment. Only heads-up reminders (preparation and sleep reminders) are moved to one minute before such a segment.
- *Adjacent generated prayers:* all generated blocks share one segment key (as in `tools/phase4_reference.py`), so touching or overlapping generated prayers read as one segment titled by the first one in rule N. This is deliberate for now (parity with the reference); revisit only after real use.
- *Defaults (round D, owner-confirmed):* the time between the adhan and the congregation is 20 minutes for fajr, dhuhr and asr and **10 minutes for maghrib and isha** (`iqama_offset_min` = 20/20/20/10/10). The Jumuah offset stays 15.
- *Generated blocks are not user entries:* they are never edited from the UI and are not counted in the "blocks" counter of the day screen (they do count in the ledger).

## 4. Ledger and gaps
Generated minutes belong to the existing account `prayer`; `prayer_and_related` is only a display label for that account (+ no new account). The invariant stays: sum(accounts) + free + crumbs = window length (tested in the vector). Gaps are computed after the deduction with the unchanged 15-minute minimum (`MIN_GAP_MIN`) and `usable_min = floor(minutes*(100-safety_margin_pct)/100)` (vector `free_gaps_with_prayer.json`).

## 5. Rule N: now-and-next (vector `now_and_next.json`)
`current.type` is one of `event` (university, course, work, other), `prayer`, `gap`, `commute`, `margin`, `sleep`, `before_window`, `after_window`; a block that starts at `now` is current; the window end is exclusive. `next` = first non-margin segment starting strictly after now; `minutes_left = ceil((start-now)/60 s)`. `suggestion`: `null` while in a commute; otherwise the rest of the current gap when at least 15 whole minutes remain, else the next gap of 15+ minutes after now. Choosing an activity for the gap stays with the goals logic and is capped by `usable_min`.

## 6. Rule C: calibration (vector `prayer_calibration.json`)
Observations come from the measurement release: `walk` = leaving home until entering the mosque geofence, `return` = leaving the mosque until entering home, `prayer` = the optional "congregation started" tap until leaving the mosque, `iqama` = that tap minus the adhan; the manual fallback buttons ("arrived", "left") produce the same kinds; nothing is inferred when a measurement is missing. Out-of-range values are dropped first (walk/return > 60, prayer > 90, iqama outside 0..60, negative). A group (`<venue>.walk_min|return_min|prayer_min` or `iqama.<prayer>`) needs at least 5 remaining observations; the median rounds half UP with integers (`(a+b+1)//2` for an even count); a suggestion appears only if the median differs from the current value; output sorted by group. Preparation time is never measured (a one-time slider).

## 7. Language
No wording may blame or punish ("failed", "late", "lost", ...): a missing measurement or a skipped prayer block produces no message. A test scans the `strings` files on both platforms for a banned word list: `web/src/shared/constants/language.test.ts` and `mobile/test/language_test.dart` scan every file under `features/` whose path contains both `prayer` and `strings` (so ALL new phase-4 UI text must live in such files, e.g. `strings.prayer.ts` / `schedule_prayer_strings.dart`).

## 8. Interface (round C)
**8.1 Now-and-next card** (both platforms; top of the Today screen, shown only when the shown date is today, refreshed every minute): line 1 = the current state from rule N `current.type`: `event` -> the block title; `prayer` -> "الصلاة"; `gap` -> "وقت فراغ"; `commute` -> "في الطريق"; `margin` -> "هامش"; `sleep` -> "وقت النوم"; `before_window` -> "قبل بداية اليوم"; `after_window` -> "بعد نهاية اليوم". Line 2 (only if `next` exists), literally `التالي: {title} بعد {left}` (`left` = `minutes_left` in the platform's usual duration format). Line 3 (only if `suggestion` exists), literally `الوقت المتاح: {total}، الصالح منه: {usable}` (`minutes` and `usable_min`). The phrasing is identical on both platforms; only the duration style (words on the web, compact `س`/`د` on the phone) follows each platform. Missing parts produce no text and no message. The card works with or without `prayer_settings`.

**8.2 Prayer settings section** (in the settings screen; one section named "الصلاة"):
- *Switch* "تفعيل كتل الصلاة": on writes the defaults object (`mergedPrayerSettings(null)` serialised in full); off writes `NULL`. Turning off shows an inline (not a dialog) note that the values are cleared, with an explicit confirm button.
- When on: per venue (`mosque_home`, `mosque_campus`, `mosque_travel`, `home`) four integers (prep, walk, prayer, return); per prayer the iqama offset and an enable switch; the Jumuah block (the four integers + iqama offset); the venue overrides list (add/remove rows: ISO weekdays 1-7, prayers, venue).
- *Bounds* (integers): prep 0-60, walk 0-60, prayer 1-90 (Jumuah 1-120), return 0-60, iqama offset 0-90. An out-of-range or non-numeric entry keeps the previous value and shows the neutral hint "أدخل رقماً بين X وY".
- Saving reads the newest `user_settings` row first and writes the whole `prayer_settings` object (last write wins).

**8.3 Day and week screens:** generated blocks (`source = generated`) are shown with the normal prayer style, have no edit/delete menu, and are excluded from the block counter. **8.4 Reports (web) and statistics (phone):** the `prayer` account is shown under the display label "الصلاة وما يتصل بها" (`prayer_and_related`); numbers are read-only and equal the ledger of the same day (vector `free_gaps_with_prayer.json`, case `with_prayer`).
