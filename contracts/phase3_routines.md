# Phase 3 contract: routines as ONE entity, trip margins, learned averages, prayer-anchored sleep
Owner: Manager. Generated columns: `supabase/migrations/0008_phase3_routines.sql` (from `build/spec.py`). Executable spec: `tools/phase3_reference.py`. Vectors: `contracts/test_vectors/{routine_multiday,monday_full_day,routine_learning,sleep_anchor}.json`.
**Where prose and a vector disagree, the vector wins. Everything below is additive: old rows and old backups keep working.**

## 1. New columns (all defaulted/nullable)
| table | column | meaning |
|---|---|---|
| routines | `days_mask int?` | weekdays the routine runs on. **ISO numbering Mon=1..Sun=7, bit = isoDow-1** (Mon=1, Tue=2, Wed=4, Thu=8, Fri=16, Sat=32, Sun=64; every day=127). `null`/`0` = legacy: use `day_of_week` only |
| routines | `day_overrides jsonb` | per-weekday overrides, key = ISO weekday as string `"1"`..`"7"` (section 2) |
| routines | `from_place_id`, `to_place_id` | for commute routines: the known route between two places |
| routines | `margin_min int?` | overrides the trip margin for this routine (null = use settings) |
| routines | `learn bool` (default true) | learn from actual finish times (section 4); user can lock it |
| routines | `anchor_routine_id uuid?`, `anchor_side text?` | this routine is a **trip leg** glued to another routine (section 3b). Soft link, no DB foreign key |
| events | `actual_start_at`, `actual_end_at` | what really happened (section 4) |
| events | `from_place_id`, `to_place_id` | planned one-off trip between places |
| user_settings | `bedtime_prayer`, `bedtime_offset_min`, `wake_prayer`, `wake_offset_min` | prayer-anchored sleep/wake (section 6). `*_prayer` null = fixed time |
| user_settings | `trip_margin_min` (default 15) | buffer before and after every trip |
When `days_mask` is set, **`day_of_week` = the lowest selected ISO day** (it stays NOT NULL for old readers).

## 2. One routine over many days (rule R)
A routine runs on ISO weekday `w` when `active` and (`days_mask` has bit `w-1`, or `days_mask` is null/0 and `day_of_week == w`) and `day_overrides[w].active` is not `false`.
`day_overrides[w]` may hold only: `active`, `title`, `start_mode`, `start_time`, `start_prayer`, `start_offset_min`, `end_mode`, `end_time`, `end_prayer`, `end_offset_min`, `duration_min`. **Effective fields = routine fields shallow-merged with `day_overrides[w]`** (`active` is not merged). Example: university Sun+Mon 08:35-13:30 with `{"1": {"end_time": "14:45"}}` ends 14:45 on Monday.
UI contract: the routine form/page edits the ONE entity. "All days" edits the base fields; "this weekday only" writes `day_overrides[w]`; unticking a day removes the bit (and its override). Changes apply everywhere (day view, week, reminders, stats) because nothing is copied per day.
Per-date exceptions are unchanged: an event with `routine_id` and `is_exception=true` replaces that routine's block on that date; `status='skipped'` cancels it (holiday, class cancelled); `status='planned'` with other times = "change this day only".

## 3. Trips: margins, routes, one-off trips
- **Rule M (margin).** Every block of kind `commute` (routine or event) is surrounded by a margin of `m = routine.margin_min ?? settings.trip_margin_min` minutes before its start and after its end. Margin intervals are **clipped** by every non-margin block (blocks always win) and by the day window, and are never stored: they are computed, shown as the account `margin`, and are not free time.
- **Known route durations.** No new table. A commute routine with `from_place_id`/`to_place_id` and its duration IS the known duration of that route.
- **Rule P (prefill when adding a trip from A to B).** values = [duration of the matching commute routine, while the window has room] + the durations of the last 8 recorded `trips` for that pair (oldest first, window 8). `prefill = floor((2*S+n)/(2*n))` (round half up). No routine and no trips: no prefill. The user can always overwrite it.
- Planned one-off or sudden trips are `events` of kind `commute` (with optional `from_place_id`/`to_place_id`); recorded real trips stay in `trips`.

## 3b. Trips attached to a routine (rule T, vector `routine_trips.json`)
The routine form lets the owner add, in the same screen, **a trip to** and **a trip back from** the routine's place (from a chosen place, duration prefilled by rule P). Each leg is stored as a normal `commute` routine (own `from_place_id`/`to_place_id`, `duration_min`, optional `margin_min`) with `anchor_routine_id` = the main routine and `anchor_side` = `before` | `after`; its `start_mode` is `after_previous` and `end_mode` is `duration` (the engine ignores start fields of a leg).
- **before** ends exactly where the anchor starts (`start = anchor.start - duration`); **after** starts exactly where the anchor ends (`start = anchor.end`, `end = start + duration`).
- A leg runs on exactly the days its anchor runs (own `days_mask` ignored) and follows the anchor's effective times (weekday overrides, learned shift). In its own `day_overrides[w]` only `active` (no return trip that weekday) and `duration_min` (a longer trip on that weekday) are honoured.
- A leg is hidden when the anchor is hidden, **skipped**, or missing/deleted (orphan), or when a skipped exception event exists for the leg itself on that date ("today I continue to Damascus"). A **done** or **planned** exception on the anchor does NOT hide its legs: they glue to that event's effective times (`actual_* ?? starts_at/ends_at`), so finishing early moves the return leg earlier. Legs are real blocks: reports and `/stats` count them exactly like the day screen (vector case `ledger_case`).
- One level only: an anchor cannot itself be a leg, at most one `before` and one `after` leg per anchor. Complex multi-leg days (walk, wait for the bus, bus) stay explicit fixed-time commute routines as in the Monday vector.
- UI: the legs are edited inside the main routine's form and listed nested under it, never as separate entities in the routines list. Deleting the main routine soft-deletes its legs; saving writes the main routine and its legs together. Margins (rule M) apply to legs like any commute block.

## 4. Actual times and learned averages (rule L)
- **Occurrence event.** When the user marks a routine occurrence done ("finished now" or edits the real times), create an event: `routine_id`, `is_exception=true`, `status='done'`, `title`/`kind` copied, **`starts_at`/`ends_at` = the BASELINE plan of that date (effective fields of section 2, without any learned shift)**, `actual_start_at`/`actual_end_at` = what happened. Display and ledger of that day use `actual_* ?? planned`.
- **Learning key** = (routine, ISO weekday): Sunday and Monday learn separately.
- `deviation = actual_end_at - ends_at` in minutes (negative = finished early), over `done` occurrence events, not deleted, **dated strictly before the day being resolved** (a later occurrence never changes an earlier day), oldest first.
- `|deviation| > 90` is ignored (strike, cancelled class). Take the last 8 deviations; if fewer than 8, **prepend a 0 (the plan itself counts as the first observation)**.
- `shift = floor((2*S+n)/(2*n))` with integer math (**round half UP**; JS `Math.round`, Dart `round()` and Python `round()` all differ on negative halves, do not use them). Owner's example: plan 20:10, first actual 20:00 gives 20:05, then actual 20:10 gives 20:07.
- Future days of that routine/weekday use `end + shift` when `learn=true`, `shift != 0` and the result stays at least 5 min after the start. Show both: "planned 20:10, average 20:07"; offer a one-tap reset (set `learn=false` or ignore). Stored plans are never silently rewritten.

## 4b. Day window and skipped events (rule W, vector `day_rules.json`)
- **Window start** = `wake_prayer`+offset if set, else `target_wake_time` if set, else fajr (the old behaviour). **Window end** = `bedtime_prayer`+offset if set, else `target_bedtime` (hour >= 12 same day, else next day), else isha + `bedtime_after_isha_min`. Every screen and both platforms use this one window (day view, reports, stats, reminders).
- **Any** event with `status='skipped'` (exception or not) occupies no time: it is not a block, not in the gaps and not in the ledger. The UI may still list it struck-through.

## 5. The time ledger (rule A): every minute belongs to exactly one account
Window = rule W of that day. Accounts = the block kinds (`university`, `course`, `commute`, `prayer`, ...) + `margin`. The balancing account is **free time**. Overlaps: the earliest start wins, margins yield to everything. Gaps of 15+ minutes are `free` (with `usable_min = floor(minutes*(100-safety_margin_pct)/100)`); gaps under 15 minutes are `crumbs`.
**Invariant (tested in `monday_full_day.json`): sum(accounts) + free + crumbs = window length.** Each account has its own journal (its transaction table): a routine's occurrence events, goals' `activities`, `trips`. Stats (`/reports`, `/stats`) read the same ledger.

## 6. Sleep and wake anchors (rule S)
Each of bedtime and wake is either fixed (`target_bedtime`/`target_wake_time`, unchanged) or anchored: prayer time of the relevant day + offset minutes (offset may be negative). Bedtime target belongs to the night's date, wake target to the date of `sleep_end`. Adherence compares each night to **that night's** target, so the target moves with the prayer times. The day window (section 5) and the bedtime reminder use the same anchored targets.

## 7. Unchanged / out of scope
`after_previous` start mode, safety margin %, free-gap threshold, the sync rules and RLS are unchanged. Backups: new columns are optional with the defaults above (an old file imports as before). Out of scope for this phase: automatic travel before/after a class, learning of start times.

## 8. Quick tasks (no new table)
A task is an `ideas` row with `kind='task'`. **Open = `inbox` or `active`** (a task made from the generic idea form starts as `inbox`), `done` = ticked, `archived` hidden. Order (rule K, vector `tasks.json`): urgent first, then due/overdue, then the rest; newest first inside each group. **Urgent = `priority >= 3`** (scale 0..3 as today). Optional due date = `remind_date` (+ `remind_prayer`/`remind_offset_min`/`remind_at` as already defined for ideas). Quick add = title only (`kind='task'`, `status='active'`, `source` as usual). The Ideas list **hides** `kind='task'` by default; tasks live in their own screen `/tasks` (web route exported by `features/ideas/routes.tsx`, mobile route `/tasks`) and in a compact "today's tasks" panel on the day view (open tasks, urgent first, then due today/overdue). Ticking sets `status='done'` and un-ticking sets it back to `active`.

## 9. Daily achievement on a goal
`activities` already stores it (`goal_id`, `started_at`, `duration_min`, `status='done'`). The goal card/row must offer a **quick log**: one tap on preset minutes (5/10/15/20/30), a custom minutes field, defaulting to `started_at = now`, `status='done'`, domain = the goal's domain; the weekly progress and today's total update at once. The full activity form stays for backdating and notes.
