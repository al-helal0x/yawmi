# Phase 4 contract: generated prayer blocks, now-and-next, measurement calibration
Owner: Manager. Columns: `supabase/migrations/0011_phase4_prayer.sql` (from `build/spec.py`). Executable spec: `tools/phase4_reference.py` (chained by `python tools/phase3_reference.py`). Vectors: `contracts/test_vectors/{prayer_blocks,free_gaps_with_prayer,now_and_next,prayer_calibration}.json`.
**Where prose and a vector disagree, the vector wins. Engines on web and mobile must match the vectors to the minute.** Challenge/weekly-review are out of scope (deferred).

## 1. Storage (no new table, no enum change)
| where | column | meaning |
|---|---|---|
| user_settings | `prayer_settings jsonb` (object, default `{}`) | the configuration of section 2; missing keys fall back to the defaults printed in `prayer_blocks.json` |
| user_settings | `prayer_observations jsonb` (object, default `{}`) | measurement log `{"items": [...]}`; written by the phone only; keep the newest 500; each item `{"at": ISO, "kind": walk|return|prayer|iqama, "venue"?, "prayer"?, "minutes": int}` |
| places | `prayer_venue text?` | marks a place as a mosque: `mosque_home` \| `mosque_campus` \| `mosque_travel`; `places.kind` is unchanged. **"venue" (prayer) is a different concept from `place_kind`.** |
Generated prayer blocks are computed, never stored. They use the existing block kind `prayer`; the engine output marks them `source: generated`.

## 2. `prayer_settings`
`venues` (per venue `mosque_home|mosque_campus|mosque_travel|home`: `prep_min, walk_min, prayer_min, return_min`), `iqama_offset_min` (per prayer: minutes from adhan to congregation), `jumuah` (`prep_min, walk_min, prayer_min, return_min, iqama_offset_min`), `enabled` (per prayer), `venue_overrides` (list of `{"days":[ISO weekdays],"prayers":[...],"venue":...}`; **later entries win**; default venue `mosque_home`). Defaults: see the vector. Settings merge per section over the defaults.

## 3. Rule P: generating prayer blocks (vector `prayer_blocks.json`)
For every enabled prayer: `jama = adhan + iqama_offset_min`; `start = jama - (prep + walk)`; `end = jama + prayer + return`. On ISO weekday 5 the dhuhr entry uses `jumuah` instead (offset included). Parts in order: prep, walk, prayer, return.
- **Suppression ("explicit wins")**: skip the generated block of a prayer when any explicit block of kind `prayer` STARTS inside that prayer's legal time `[adhan, boundary)`: fajr to sunrise, dhuhr to asr, asr to maghrib, maghrib to isha, isha to the end of the day window (`prayer_cache.sunrise` supplies sunrise). A hand-written dhuhr at 13:30 therefore cancels the generated 11:55 one although they do not intersect.
- **Minute ownership**: explicit blocks first (earliest start wins), then generated blocks (they never overwrite an explicit minute; `overlap=true` when any generated minute was lost to an explicit block, `visible` lists what the prayer really owns, possibly empty), then trip margins (rule M). Two generated blocks that overlap are simply a union (no flag).
- Everything is clipped to the day window (rule W). Generated blocks come from the engine only; reminders must not be scheduled inside a visible prayer segment.

## 4. Ledger and gaps
Generated minutes belong to the existing account `prayer`; `prayer_and_related` is only a display label for that account (+ no new account). The invariant stays: sum(accounts) + free + crumbs = window length (tested in the vector). Gaps are computed after the deduction with the unchanged 15-minute minimum (`MIN_GAP_MIN`) and `usable_min = floor(minutes*(100-safety_margin_pct)/100)` (vector `free_gaps_with_prayer.json`).

## 5. Rule N: now-and-next (vector `now_and_next.json`)
`current.type` is one of `event` (university, course, work, other), `prayer`, `gap`, `commute`, `margin`, `sleep`, `before_window`, `after_window`; a block that starts at `now` is current; the window end is exclusive. `next` = first non-margin segment starting strictly after now; `minutes_left = ceil((start-now)/60 s)`. `suggestion`: `null` while in a commute; otherwise the rest of the current gap when at least 15 whole minutes remain, else the next gap of 15+ minutes after now. Choosing an activity for the gap stays with the goals logic and is capped by `usable_min`.

## 6. Rule C: calibration (vector `prayer_calibration.json`)
Observations come from the measurement release: `walk` = leaving home until entering the mosque geofence, `return` = leaving the mosque until entering home, `prayer` = the optional "congregation started" tap until leaving the mosque, `iqama` = that tap minus the adhan; the manual fallback buttons ("arrived", "left") produce the same kinds; nothing is inferred when a measurement is missing. Out-of-range values are dropped first (walk/return > 60, prayer > 90, iqama outside 0..60, negative). A group (`<venue>.walk_min|return_min|prayer_min` or `iqama.<prayer>`) needs at least 5 remaining observations; the median rounds half UP with integers (`(a+b+1)//2` for an even count); a suggestion appears only if the median differs from the current value; output sorted by group. Preparation time is never measured (a one-time slider).

## 7. Language
No wording may blame or punish ("failed", "late", "lost", ...): a missing measurement or a skipped prayer block produces no message. A test scans the `strings` files on both platforms for a banned word list.
