# Entities — the single source of truth for names

> GENERATED. Every table also has: `id uuid`, `user_id uuid`, `created_at`, `updated_at`, `deleted_at` (soft delete).

Conventions: `day_of_week` is ISO (1=Mon … 7=Sun). Times of day are `'HH:MM'` strings (24h, in the user's timezone). `date` = `'YYYY-MM-DD'`. Prayer offsets are minutes (negative = before).

## `user_settings`  (TS: `UserSettings`, Dart: `UserSettings`)
| column | type | default | Dart field |
|---|---|---|---|
| `display_name` | text? | — | `displayName` |
| `locale` | text | 'ar' | `locale` |
| `timezone` | text | 'UTC' | `timezone` |
| `city` | text? | — | `city` |
| `latitude` | float? | — | `latitude` |
| `longitude` | float? | — | `longitude` |
| `prayer_method` | int | 3 | `prayerMethod` |
| `theme` | enum:theme_pref | 'system' | `theme` |
| `week_start_day` | int | 6 | `weekStartDay` |
| `bedtime_after_isha_min` | int | 90 | `bedtimeAfterIshaMin` |
| `safety_margin_pct` | int | 10 | `safetyMarginPct` |
| `target_bedtime` | text? | — | `targetBedtime` |
| `bedtime_tolerance_min` | int | 30 | `bedtimeToleranceMin` |
| `target_wake_time` | text? | — | `targetWakeTime` |
| `wake_tolerance_min` | int | 30 | `wakeToleranceMin` |
| `bedtime_prayer` | enum:prayer_name? | — | `bedtimePrayer` |
| `bedtime_offset_min` | int | 0 | `bedtimeOffsetMin` |
| `wake_prayer` | enum:prayer_name? | — | `wakePrayer` |
| `wake_offset_min` | int | 0 | `wakeOffsetMin` |
| `trip_margin_min` | int | 15 | `tripMarginMin` |
| `prayer_settings` | jsonb? | — | `prayerSettings` |
| `field_mode` | bool | false | `fieldMode` |
| `field_state` | jsonb | '{}' | `fieldState` |
| `quran` | jsonb? | — | `quran` |

## `places`  (TS: `Place`, Dart: `Place`)
| column | type | default | Dart field |
|---|---|---|---|
| `name` | text | required | `name` |
| `kind` | enum:place_kind | 'other' | `kind` |
| `latitude` | float | required | `latitude` |
| `longitude` | float | required | `longitude` |
| `radius_m` | int | 150 | `radiusM` |
| `note` | text? | — | `note` |
| `prayer_venue` | text? | — | `prayerVenue` |

## `goals`  (TS: `Goal`, Dart: `Goal`)
| column | type | default | Dart field |
|---|---|---|---|
| `title` | text | required | `title` |
| `domain` | enum:goal_domain | 'other' | `domain` |
| `weekly_target_min` | int | 0 | `weeklyTargetMin` |
| `color` | text? | — | `color` |
| `active` | bool | true | `active` |
| `unit` | text | 'minutes' | `unit` |
| `weekly_target_pages` | int | 0 | `weeklyTargetPages` |

## `routines`  (TS: `Routine`, Dart: `Routine`)
| column | type | default | Dart field |
|---|---|---|---|
| `title` | text | required | `title` |
| `kind` | enum:block_kind | 'other' | `kind` |
| `day_of_week` | int | required | `dayOfWeek` |
| `sort_order` | int | 0 | `sortOrder` |
| `start_mode` | enum:start_mode | 'fixed' | `startMode` |
| `start_time` | text? | — | `startTime` |
| `start_prayer` | enum:prayer_name? | — | `startPrayer` |
| `start_offset_min` | int | 0 | `startOffsetMin` |
| `end_mode` | enum:end_mode | 'fixed' | `endMode` |
| `end_time` | text? | — | `endTime` |
| `end_prayer` | enum:prayer_name? | — | `endPrayer` |
| `end_offset_min` | int | 0 | `endOffsetMin` |
| `duration_min` | int? | — | `durationMin` |
| `place_id` | uuid? | — | `placeId` |
| `companion_goal_id` | uuid? | — | `companionGoalId` |
| `color` | text? | — | `color` |
| `active` | bool | true | `active` |
| `days_mask` | int? | — | `daysMask` |
| `day_overrides` | jsonb | '{}' | `dayOverrides` |
| `from_place_id` | uuid? | — | `fromPlaceId` |
| `to_place_id` | uuid? | — | `toPlaceId` |
| `margin_min` | int? | — | `marginMin` |
| `learn` | bool | true | `learn` |
| `anchor_routine_id` | uuid? | — | `anchorRoutineId` |
| `anchor_side` | text? | — | `anchorSide` |

## `events`  (TS: `CalEvent`, Dart: `CalEvent`)
| column | type | default | Dart field |
|---|---|---|---|
| `title` | text | required | `title` |
| `kind` | enum:block_kind | 'other' | `kind` |
| `starts_at` | timestamptz | required | `startsAt` |
| `ends_at` | timestamptz | required | `endsAt` |
| `status` | enum:event_status | 'planned' | `status` |
| `place_id` | uuid? | — | `placeId` |
| `routine_id` | uuid? | — | `routineId` |
| `notes` | text? | — | `notes` |
| `is_exception` | bool | false | `isException` |
| `anchor_prayer` | enum:prayer_name? | — | `anchorPrayer` |
| `anchor_offset_min` | int | 0 | `anchorOffsetMin` |
| `actual_start_at` | timestamptz? | — | `actualStartAt` |
| `actual_end_at` | timestamptz? | — | `actualEndAt` |
| `from_place_id` | uuid? | — | `fromPlaceId` |
| `to_place_id` | uuid? | — | `toPlaceId` |

## `trips`  (TS: `Trip`, Dart: `Trip`)
| column | type | default | Dart field |
|---|---|---|---|
| `from_place_id` | uuid? | — | `fromPlaceId` |
| `to_place_id` | uuid? | — | `toPlaceId` |
| `started_at` | timestamptz | required | `startedAt` |
| `ended_at` | timestamptz? | — | `endedAt` |
| `duration_min` | int? | — | `durationMin` |
| `distance_m` | int? | — | `distanceM` |
| `source` | enum:trip_source | 'manual' | `source` |
| `notes` | text? | — | `notes` |

## `sleep_logs`  (TS: `SleepLog`, Dart: `SleepLog`)
| column | type | default | Dart field |
|---|---|---|---|
| `sleep_start` | timestamptz | required | `sleepStart` |
| `sleep_end` | timestamptz | required | `sleepEnd` |
| `source` | enum:sleep_source | 'manual' | `source` |
| `quality` | int? | — | `quality` |
| `notes` | text? | — | `notes` |

## `activities`  (TS: `Activity`, Dart: `Activity`)
| column | type | default | Dart field |
|---|---|---|---|
| `goal_id` | uuid? | — | `goalId` |
| `title` | text | required | `title` |
| `domain` | enum:goal_domain | 'other' | `domain` |
| `started_at` | timestamptz | required | `startedAt` |
| `duration_min` | int | 0 | `durationMin` |
| `status` | enum:activity_status | 'done' | `status` |
| `event_id` | uuid? | — | `eventId` |
| `notes` | text? | — | `notes` |
| `pages` | int? | — | `pages` |

## `journal_entries`  (TS: `JournalEntry`, Dart: `JournalEntry`)
| column | type | default | Dart field |
|---|---|---|---|
| `entry_date` | date | required | `entryDate` |
| `body` | text | '' | `body` |
| `mood` | int? | — | `mood` |
| `energy` | int? | — | `energy` |
| `audio_path` | text? | — | `audioPath` |

## `ideas`  (TS: `Idea`, Dart: `Idea`)
| column | type | default | Dart field |
|---|---|---|---|
| `title` | text | required | `title` |
| `body` | text? | — | `body` |
| `kind` | enum:idea_kind | 'other' | `kind` |
| `status` | enum:idea_status | 'inbox' | `status` |
| `priority` | int | 0 | `priority` |
| `tags` | text[] | '{}' | `tags` |
| `source` | enum:idea_source | 'typed' | `source` |
| `remind_at` | timestamptz? | — | `remindAt` |
| `link_url` | text? | — | `linkUrl` |
| `meta` | jsonb | '{}' | `meta` |
| `pinned` | bool | false | `pinned` |
| `remind_prayer` | enum:prayer_name? | — | `remindPrayer` |
| `remind_offset_min` | int | 0 | `remindOffsetMin` |
| `remind_date` | date? | — | `remindDate` |
| `remind_before_min` | int[] | '{}' | `remindBeforeMin` |
| `group_name` | text? | — | `groupName` |

## `prayer_cache`  (TS: `PrayerDay`, Dart: `PrayerDay`)
| column | type | default | Dart field |
|---|---|---|---|
| `date` | date | required | `date` |
| `latitude` | float | required | `latitude` |
| `longitude` | float | required | `longitude` |
| `method` | int | required | `method` |
| `fajr` | text | required | `fajr` |
| `sunrise` | text | required | `sunrise` |
| `dhuhr` | text | required | `dhuhr` |
| `asr` | text | required | `asr` |
| `maghrib` | text | required | `maghrib` |
| `isha` | text | required | `isha` |

## `quran_segments`  (TS: `QuranSegmentRow`, Dart: `QuranSegmentRow`)
| column | type | default | Dart field |
|---|---|---|---|
| `surah` | int | required | `surah` |
| `ayah_from` | int | required | `ayahFrom` |
| `ayah_to` | int | required | `ayahTo` |
| `page` | int | required | `page` |
| `halves` | int | 2 | `halves` |
| `rating10` | int | required | `rating10` |
| `memorized_on` | date | required | `memorizedOn` |
| `is_new` | bool | false | `isNew` |

## `quran_tests`  (TS: `QuranTestRow`, Dart: `QuranTestRow`)
| column | type | default | Dart field |
|---|---|---|---|
| `segment_id` | uuid? | — | `segmentId` |
| `tested_on` | date | required | `testedOn` |
| `at` | timestamptz | required | `at` |
| `errors` | int? | — | `errors` |
| `start` | text? | — | `start` |
| `other` | bool | false | `other` |
| `error_ayat` | int[] | '{}' | `errorAyat` |

## `habits`  (TS: `Habit`, Dart: `Habit`)
| column | type | default | Dart field |
|---|---|---|---|
| `title` | text | required | `title` |
| `color` | text? | — | `color` |
| `freq` | text | 'daily' | `freq` |
| `days_mask` | int | 0 | `daysMask` |
| `weekly_count` | int | 0 | `weeklyCount` |
| `time_mode` | text | 'any' | `timeMode` |
| `prayer` | enum:prayer_name? | — | `prayer` |
| `time_of_day` | text? | — | `timeOfDay` |
| `measure` | text | 'check' | `measure` |
| `target` | int | 1 | `target` |
| `unit` | text? | — | `unit` |
| `goal_id` | uuid? | — | `goalId` |
| `start_date` | date | required | `startDate` |
| `sort_order` | int | 0 | `sortOrder` |
| `active` | bool | true | `active` |

## `habit_logs`  (TS: `HabitLog`, Dart: `HabitLog`)
| column | type | default | Dart field |
|---|---|---|---|
| `habit_id` | uuid? | — | `habitId` |
| `date` | date | required | `date` |
| `value` | int | 0 | `value` |

## `step_lists`  (TS: `StepList`, Dart: `StepList`)
| column | type | default | Dart field |
|---|---|---|---|
| `title` | text | required | `title` |
| `start_time` | text | required | `startTime` |
| `days_mask` | int | 127 | `daysMask` |
| `steps` | jsonb | '{"items":[]}' | `steps` |
| `start_date` | date | required | `startDate` |
| `sort_order` | int | 0 | `sortOrder` |
| `active` | bool | true | `active` |

## `step_logs`  (TS: `StepLog`, Dart: `StepLog`)
| column | type | default | Dart field |
|---|---|---|---|
| `list_id` | uuid? | — | `listId` |
| `step_id` | text | required | `stepId` |
| `date` | date | required | `date` |
| `state` | text | 'none' | `state` |

## Enums
- **block_kind** (TS `BlockKind`, Dart `BlockKind`): `university`, `course`, `commute`, `prayer`, `sleep`, `free`, `work`, `other`
- **start_mode** (TS `StartMode`, Dart `StartMode`): `fixed`, `prayer_relative`, `after_previous`
- **end_mode** (TS `EndMode`, Dart `EndMode`): `fixed`, `prayer_relative`, `duration`
- **prayer_name** (TS `PrayerName`, Dart `PrayerName`): `fajr`, `sunrise`, `dhuhr`, `asr`, `maghrib`, `isha`
- **place_kind** (TS `PlaceKind`, Dart `PlaceKind`): `home`, `university`, `institute`, `work`, `other`
- **event_status** (TS `EventStatus`, Dart `EventStatus`): `planned`, `done`, `skipped`
- **goal_domain** (TS `GoalDomain`, Dart `GoalDomain`): `reading`, `skill`, `quran`, `study`, `course`, `other`
- **activity_status** (TS `ActivityStatus`, Dart `ActivityStatus`): `planned`, `done`, `postponed`
- **idea_kind** (TS `IdeaKind`, Dart `IdeaKind`): `project`, `book`, `plan`, `skill`, `task`, `other`
- **idea_status** (TS `IdeaStatus`, Dart `IdeaStatus`): `inbox`, `active`, `done`, `archived`
- **idea_source** (TS `IdeaSource`, Dart `IdeaSource`): `typed`, `voice`, `share`
- **trip_source** (TS `TripSource`, Dart `TripSource`): `auto`, `manual`
- **sleep_source** (TS `SleepSource`, Dart `SleepSource`): `watch`, `manual`
- **theme_pref** (TS `ThemePref`, Dart `ThemePref`): `light`, `dark`, `system`
