# -*- coding: utf-8 -*-
"""Single source of truth for the Yawmi contracts. Generates SQL / TS / Dart / Markdown."""
import re

ENUMS = {
    "block_kind": ["university", "course", "commute", "prayer", "sleep", "free", "work", "other"],
    "start_mode": ["fixed", "prayer_relative", "after_previous"],
    "end_mode": ["fixed", "prayer_relative", "duration"],
    "prayer_name": ["fajr", "sunrise", "dhuhr", "asr", "maghrib", "isha"],
    "place_kind": ["home", "university", "institute", "work", "other"],
    "event_status": ["planned", "done", "skipped"],
    "goal_domain": ["reading", "skill", "quran", "study", "course", "other"],
    "activity_status": ["planned", "done", "postponed"],
    "idea_kind": ["project", "book", "plan", "skill", "task", "other"],
    "idea_status": ["inbox", "active", "done", "archived"],
    "idea_source": ["typed", "voice", "share"],
    "trip_source": ["auto", "manual"],
    "sleep_source": ["watch", "manual"],
    "theme_pref": ["light", "dark", "system"],
}

AR = {
    "block_kind": ["جامعة", "كورس", "مواصلات", "صلاة", "نوم", "فراغ", "عمل", "أخرى"],
    "prayer_name": ["الفجر", "الشروق", "الظهر", "العصر", "المغرب", "العشاء"],
    "place_kind": ["البيت", "الجامعة", "المعهد", "العمل", "أخرى"],
    "event_status": ["مخطط", "منجز", "متخطى"],
    "goal_domain": ["قراءة", "مهارة", "قرآن", "دراسة", "كورس", "أخرى"],
    "activity_status": ["مخطط", "منجز", "مؤجل"],
    "idea_kind": ["مشروع", "كتاب", "خطة", "مهارة", "مهمة", "أخرى"],
    "idea_status": ["وارد", "قيد العمل", "منجز", "مؤرشف"],
}

# (name, type, sql_default)   type: uuid text int float bool timestamptz date jsonb text[] enum:<name>  (+ '?' = nullable)
E = {
    "user_settings": [
        ("display_name", "text?", None), ("locale", "text", "'ar'"), ("timezone", "text", "'UTC'"),
        ("city", "text?", None), ("latitude", "float?", None), ("longitude", "float?", None),
        ("prayer_method", "int", "3"), ("theme", "enum:theme_pref", "'system'"),
        ("week_start_day", "int", "6"), ("bedtime_after_isha_min", "int", "90"),
        ("safety_margin_pct", "int", "10"),
    ],
    "places": [
        ("name", "text", None), ("kind", "enum:place_kind", "'other'"),
        ("latitude", "float", None), ("longitude", "float", None),
        ("radius_m", "int", "150"), ("note", "text?", None),
    ],
    "routines": [
        ("title", "text", None), ("kind", "enum:block_kind", "'other'"),
        ("day_of_week", "int", None), ("sort_order", "int", "0"),
        ("start_mode", "enum:start_mode", "'fixed'"), ("start_time", "text?", None),
        ("start_prayer", "enum:prayer_name?", None), ("start_offset_min", "int", "0"),
        ("end_mode", "enum:end_mode", "'fixed'"), ("end_time", "text?", None),
        ("end_prayer", "enum:prayer_name?", None), ("end_offset_min", "int", "0"),
        ("duration_min", "int?", None), ("place_id", "uuid?", None),
        ("companion_goal_id", "uuid?", None), ("color", "text?", None), ("active", "bool", "true"),
    ],
    "events": [
        ("title", "text", None), ("kind", "enum:block_kind", "'other'"),
        ("starts_at", "timestamptz", None), ("ends_at", "timestamptz", None),
        ("status", "enum:event_status", "'planned'"), ("place_id", "uuid?", None),
        ("routine_id", "uuid?", None), ("notes", "text?", None), ("is_exception", "bool", "false"),
    ],
    "trips": [
        ("from_place_id", "uuid?", None), ("to_place_id", "uuid?", None),
        ("started_at", "timestamptz", None), ("ended_at", "timestamptz?", None),
        ("duration_min", "int?", None), ("distance_m", "int?", None),
        ("source", "enum:trip_source", "'manual'"), ("notes", "text?", None),
    ],
    "sleep_logs": [
        ("sleep_start", "timestamptz", None), ("sleep_end", "timestamptz", None),
        ("source", "enum:sleep_source", "'manual'"), ("quality", "int?", None), ("notes", "text?", None),
    ],
    "goals": [
        ("title", "text", None), ("domain", "enum:goal_domain", "'other'"),
        ("weekly_target_min", "int", "0"), ("color", "text?", None), ("active", "bool", "true"),
    ],
    "activities": [
        ("goal_id", "uuid?", None), ("title", "text", None), ("domain", "enum:goal_domain", "'other'"),
        ("started_at", "timestamptz", None), ("duration_min", "int", "0"),
        ("status", "enum:activity_status", "'done'"), ("event_id", "uuid?", None), ("notes", "text?", None),
    ],
    "journal_entries": [
        ("entry_date", "date", None), ("body", "text", "''"), ("mood", "int?", None),
        ("energy", "int?", None), ("audio_path", "text?", None),
    ],
    "ideas": [
        ("title", "text", None), ("body", "text?", None), ("kind", "enum:idea_kind", "'other'"),
        ("status", "enum:idea_status", "'inbox'"), ("priority", "int", "0"),
        ("tags", "text[]", "'{}'"), ("source", "enum:idea_source", "'typed'"),
        ("remind_at", "timestamptz?", None), ("link_url", "text?", None),
        ("meta", "jsonb", "'{}'"), ("pinned", "bool", "false"),
    ],
    "prayer_cache": [
        ("date", "date", None), ("latitude", "float", None), ("longitude", "float", None),
        ("method", "int", None), ("fajr", "text", None), ("sunrise", "text", None),
        ("dhuhr", "text", None), ("asr", "text", None), ("maghrib", "text", None), ("isha", "text", None),
    ],
}

E_BASE = {k: list(v) for k, v in E.items()}   # phase 1 (already deployed: migration 0001)
# Phase 2 additions: ALL nullable or defaulted, so existing code and existing rows keep working.
P2 = {
    "user_settings": [
        ("target_bedtime", "text?", None), ("bedtime_tolerance_min", "int", "30"),
        ("target_wake_time", "text?", None), ("wake_tolerance_min", "int", "30"),
    ],
    "events": [
        ("anchor_prayer", "enum:prayer_name?", None), ("anchor_offset_min", "int", "0"),
    ],
    "ideas": [
        ("remind_prayer", "enum:prayer_name?", None), ("remind_offset_min", "int", "0"), ("remind_date", "date?", None),
    ],
}
for _t, _f in P2.items():
    E[_t] = E[_t] + _f

# Phase 3 additions (routines as ONE entity over many days, trip margins, prayer-anchored sleep, actual times).
# Again ALL nullable or defaulted. Weekday numbering = ISO (Mon=1..Sun=7); days_mask bit (isoDow-1).
P3 = {
    "user_settings": [
        ("bedtime_prayer", "enum:prayer_name?", None), ("bedtime_offset_min", "int", "0"),
        ("wake_prayer", "enum:prayer_name?", None), ("wake_offset_min", "int", "0"),
        ("trip_margin_min", "int", "15"),
    ],
    "routines": [
        ("days_mask", "int?", None), ("day_overrides", "jsonb", "'{}'"),
        ("from_place_id", "uuid?", None), ("to_place_id", "uuid?", None),
        ("margin_min", "int?", None), ("learn", "bool", "true"),
    ],
    "events": [
        ("actual_start_at", "timestamptz?", None), ("actual_end_at", "timestamptz?", None),
        ("from_place_id", "uuid?", None), ("to_place_id", "uuid?", None),
    ],
}
for _t, _f in P3.items():
    E[_t] = E[_t] + _f

# Phase 3b: a routine can be a TRIP attached to another routine (leg before / after it). Soft link, no DB foreign key
# (sync pushes rows in batches; the engine ignores a companion whose anchor is missing or deleted).
P3B = {
    "routines": [("anchor_routine_id", "uuid?", None), ("anchor_side", "text?", None)],
}
for _t, _f in P3B.items():
    E[_t] = E[_t] + _f

# Phase 4: prayer settings / measurement log live in user_settings (jsonb objects, no new table); a place can be a prayer venue.
P_PRAYER = {
    "user_settings": [("prayer_settings", "jsonb?", None)],
    "places": [("prayer_venue", "text?", None)],
}
for _t, _f in P_PRAYER.items():
    E[_t] = E[_t] + _f

# Phase 4, round E: field mode (the app asks what really happened) + goals in pages. NO new table: what the answers record
# already has a home (explicit prayer events with actual times, occurrence events, sleep_logs, activities); see
# contracts/phase4_field.md. Additive only. Units are text + CHECK (no new enum type).
P_FIELD = {
    "user_settings": [("field_mode", "bool", "false"), ("field_state", "jsonb", "'{}'")],
    "goals": [("unit", "text", "'minutes'"), ("weekly_target_pages", "int", "0")],
    "activities": [("pages", "int?", None)],
    # tasks (ideas of kind task): extra reminders BEFORE the due moment (minutes) and a named batch of tasks
    "ideas": [("remind_before_min", "int[]", "'{}'"), ("group_name", "text?", None)],
}
for _t, _f in P_FIELD.items():
    E[_t] = E[_t] + _f

# Round G: Quran memorization storage (contracts/quran_memory.md + quran_ui.md). Two NEW tables + one settings column (NULL = feature off).
# Phase 1 (0001) and 0012 are deployed history, so they keep iterating BASE_ORDER; 0014 creates everything for the new tables.
P_QURAN = {"user_settings": [("quran", "jsonb?", None)]}
for _t, _f in P_QURAN.items():
    E[_t] = E[_t] + _f
QURAN_TABLES = {
    "quran_segments": [
        ("surah", "int", None), ("ayah_from", "int", None), ("ayah_to", "int", None), ("page", "int", None),
        ("halves", "int", "2"), ("rating10", "int", None), ("memorized_on", "date", None), ("is_new", "bool", "false"),
    ],
    # append-only log. segment_id is nullable only because of "on delete set null"; the app always writes it.
    "quran_tests": [
        ("segment_id", "uuid?", None), ("tested_on", "date", None), ("at", "timestamptz", None),
        ("errors", "int?", None), ("start", "text?", None), ("other", "bool", "false"), ("error_ayat", "int[]", "'{}'"),
    ],
}
E.update(QURAN_TABLES)

# Round L: habits (contracts/habits.md). Two NEW tables; 0015 creates everything for them.
HABIT_TABLES = {
    "habits": [
        ("title", "text", None), ("color", "text?", None), ("freq", "text", "'daily'"), ("days_mask", "int", "0"),
        ("weekly_count", "int", "0"), ("time_mode", "text", "'any'"), ("prayer", "enum:prayer_name?", None),
        ("time_of_day", "text?", None), ("measure", "text", "'check'"), ("target", "int", "1"), ("unit", "text?", None),
        ("goal_id", "uuid?", None), ("start_date", "date", None), ("sort_order", "int", "0"), ("active", "bool", "true"),
    ],
    # habit_id is nullable only because of "on delete set null"; the app always writes it.
    "habit_logs": [("habit_id", "uuid?", None), ("date", "date", None), ("value", "int", "0")],
}
E.update(HABIT_TABLES)

# Round M: routine steps (contracts/routine_insights.md). Two NEW tables (0016); not related to `routines`.
STEP_TABLES = {
    "step_lists": [
        ("title", "text", None), ("start_time", "text", None), ("days_mask", "int", "127"),
        ("steps", "jsonb", "'{\"items\":[]}'"), ("start_date", "date", None), ("sort_order", "int", "0"), ("active", "bool", "true"),
    ],
    # list_id is nullable only because of "on delete set null"; the app always writes it.
    "step_logs": [("list_id", "uuid?", None), ("step_id", "text", None), ("date", "date", None), ("state", "text", "'none'")],
}
E.update(STEP_TABLES)

COMMON = [("id", "uuid"), ("user_id", "uuid"), ("created_at", "timestamptz"),
          ("updated_at", "timestamptz"), ("deleted_at", "timestamptz?")]

EXTRA_SQL = {
    "user_settings": "  unique (user_id)",
    "prayer_cache": "  unique (user_id, date, method)",
}
FK = {("routines", "from_place_id"): "places", ("routines", "to_place_id"): "places",
      ("events", "from_place_id"): "places", ("events", "to_place_id"): "places",
      ("routines", "place_id"): "places", ("routines", "companion_goal_id"): "goals",
      ("events", "place_id"): "places", ("events", "routine_id"): "routines",
      ("trips", "from_place_id"): "places", ("trips", "to_place_id"): "places",
      ("activities", "goal_id"): "goals", ("activities", "event_id"): "events",
      ("quran_tests", "segment_id"): "quran_segments",
      ("habits", "goal_id"): "goals", ("habit_logs", "habit_id"): "habits",
      ("step_logs", "list_id"): "step_lists"}
ORDER = ["user_settings", "places", "goals", "routines", "events", "trips", "sleep_logs",
         "activities", "journal_entries", "ideas", "prayer_cache"]
BASE_ORDER = list(ORDER)                                  # the 11 tables of 0001 / 0012
ORDER = BASE_ORDER + ["quran_segments", "quran_tests", "habits", "habit_logs", "step_lists", "step_logs"]    # parents before children (sync and import order)


def camel(s):
    p = s.split("_")
    return p[0] + "".join(x.title() for x in p[1:])


def pascal(s):
    return "".join(x.title() for x in s.split("_"))


CLASS = {"user_settings": "UserSettings", "places": "Place", "routines": "Routine", "events": "CalEvent",
         "trips": "Trip", "sleep_logs": "SleepLog", "goals": "Goal", "activities": "Activity",
         "journal_entries": "JournalEntry", "ideas": "Idea", "prayer_cache": "PrayerDay",
         "quran_segments": "QuranSegmentRow", "quran_tests": "QuranTestRow",
         "habits": "Habit", "habit_logs": "HabitLog",
         "step_lists": "StepList", "step_logs": "StepLog"}   # "Row": the engines own QuranSegment / QuranTest


def split_type(t):
    nullable = t.endswith("?")
    t = t.rstrip("?")
    return t, nullable


def sql_type(t):
    if t.startswith("enum:"):
        return t[5:]
    return {"uuid": "uuid", "text": "text", "int": "integer", "float": "double precision", "bool": "boolean",
            "timestamptz": "timestamptz", "date": "date", "jsonb": "jsonb", "text[]": "text[]", "int[]": "integer[]"}[t]


def gen_sql(base=False):
    E_ = E_BASE if base else E
    o = ["-- GENERATED from build/spec.py. DO NOT EDIT. Owner: Manager. %s" % ("(Member 1 adds 0002+ migrations.)" if base else "(REFERENCE: full schema = 0001 + 0007 + 0008; apply migrations, not this file)"),
         "create extension if not exists pgcrypto;", ""]
    for n, vals in ENUMS.items():
        o.append("create type %s as enum (%s);" % (n, ", ".join("'%s'" % v for v in vals)))
    o += ["", "create or replace function set_updated_at() returns trigger language plpgsql as $$",
          "begin new.updated_at = now(); return new; end $$;", ""]
    tables_ = BASE_ORDER if base else ORDER
    for tb in tables_:
        cols = ["  id uuid primary key default gen_random_uuid()",
                "  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade",
                "  created_at timestamptz not null default now()",
                "  updated_at timestamptz not null default now()",
                "  deleted_at timestamptz"]
        for (n, t, d) in E_[tb]:
            bt, nl = split_type(t)
            line = "  %s %s" % (n, sql_type(bt))
            if not nl:
                line += " not null"
            if d is not None:
                line += " default %s" % d
            if (tb, n) in FK:
                line += " references %s(id) on delete set null" % FK[(tb, n)]
            cols.append(line)
        if tb in EXTRA_SQL:
            cols.append(EXTRA_SQL[tb])
        o.append("create table %s (\n%s\n);" % (tb, ",\n".join(cols)))
        o.append("create index %s_user_updated_idx on %s (user_id, updated_at);" % (tb, tb))
        o.append("create trigger %s_set_updated before update on %s for each row execute function set_updated_at();" % (tb, tb))
        o.append("alter table %s enable row level security;" % tb)
        for op, clause in (("select", "using"), ("insert", "with check"), ("update", "using"), ("delete", "using")):
            o.append('create policy "%s_%s_own" on %s for %s to authenticated %s (user_id = auth.uid());' % (tb, op, tb, op, clause))
        o.append("")
    o.append("-- full-text search for the ideas inbox (used by rpc search_ideas, implemented by Member 1)")
    o.append("alter table ideas add column search tsvector generated always as (to_tsvector('simple', coalesce(title,'') || ' ' || coalesce(body,''))) stored;")
    o.append("create index ideas_search_idx on ideas using gin (search);")
    o.append("alter publication supabase_realtime add table %s;" % ", ".join(tables_))
    return "\n".join(o) + "\n"


def ts_type(t):
    bt, nl = split_type(t)
    if bt.startswith("enum:"):
        r = pascal(bt[5:])
    else:
        r = {"uuid": "string", "text": "string", "int": "number", "float": "number", "bool": "boolean",
             "timestamptz": "string", "date": "string", "jsonb": "Record<string, unknown>", "text[]": "string[]", "int[]": "number[]"}[bt]
    return r + (" | null" if nl else "")


def gen_ts_enums():
    o = ["// GENERATED from build/spec.py. DO NOT EDIT. Owner: Manager.", ""]
    for n, vals in ENUMS.items():
        P = pascal(n)
        o.append("export const %sValues = [%s] as const;" % (P, ", ".join("'%s'" % v for v in vals)))
        o.append("export type %s = (typeof %sValues)[number];" % (P, P))
        if n in AR:
            o.append("export const %sLabelAr: Record<%s, string> = { %s };" % (
                P, P, ", ".join("%s: '%s'" % (v, a) for v, a in zip(vals, AR[n]))))
        o.append("")
    o.append("export const BLOCK_KIND_COLORS: Record<BlockKind, string> = { university: '#2563eb', course: '#7c3aed', commute: '#64748b', prayer: '#0f766e', sleep: '#334155', free: '#16a34a', work: '#ea580c', other: '#94a3b8' };")
    return "\n".join(o) + "\n"


def gen_ts_entities():
    o = ["// GENERATED from build/spec.py. DO NOT EDIT. Owner: Manager.",
         "// Field names are EXACTLY the Postgres column names (snake_case). Timestamps are ISO strings, dates 'YYYY-MM-DD', times 'HH:MM'.",
         "import type { %s } from './enums';" % ", ".join(pascal(n) for n in ENUMS), "",
         "export interface BaseRow { id: string; user_id: string; created_at: string; updated_at: string; deleted_at: string | null; }",
         "export type NewRow<T extends BaseRow> = Partial<Pick<T, 'id'>> & Omit<T, keyof BaseRow>;", ""]
    for tb in ORDER:
        o.append("export interface %s extends BaseRow {" % CLASS[tb])
        p2names = {n for (n, _t, _d) in P2.get(tb, []) + P_FIELD.get(tb, []) + P_QURAN.get(tb, [])}
        for (n, t, d) in E[tb]:
            if n in p2names:  # phase 2 and round E columns: optional in TS so existing code/fixtures keep compiling; undefined = default
                o.append("  %s?: %s;" % (n, ts_type(t)))
            else:
                o.append("  %s: %s;" % (n, ts_type(t)))
        o.append("}")
        o.append("")
    o.append("export type TableName = %s;" % " | ".join("'%s'" % t for t in ORDER))
    o.append("export const TABLES: TableName[] = [%s];" % ", ".join("'%s'" % t for t in ORDER))
    o.append("export interface TableMap { %s }" % " ".join("%s: %s;" % (t, CLASS[t]) for t in ORDER))
    return "\n".join(o) + "\n"


def gen_dart_enums():
    o = ["// GENERATED from build/spec.py. DO NOT EDIT. Owner: Manager.", ""]
    for n, vals in ENUMS.items():
        P = pascal(n)
        items = []
        for i, v in enumerate(vals):
            ar = AR[n][i] if n in AR else v
            items.append("  %s('%s', '%s')" % (camel(v), v, ar))
        o.append("enum %s {\n%s;\n  const %s(this.wire, this.labelAr);\n  final String wire;\n  final String labelAr;\n  static %s fromWire(String s) => values.firstWhere((e) => e.wire == s);\n}\n" % (P, ",\n".join(items), P, P))
    return "\n".join(o)


def dart_type(t):
    bt, nl = split_type(t)
    if bt.startswith("enum:"):
        r = pascal(bt[5:])
    else:
        r = {"uuid": "String", "text": "String", "int": "int", "float": "double", "bool": "bool",
             "timestamptz": "DateTime", "date": "String", "jsonb": "Map<String, dynamic>", "text[]": "List<String>", "int[]": "List<int>"}[bt]
    return r + ("?" if nl else "")


def dart_default(t, d):
    bt, _ = split_type(t)
    if d is None:
        return None
    if bt.startswith("enum:"):
        return "%s.%s" % (pascal(bt[5:]), camel(d.strip("'")))
    if bt in ("text[]", "int[]"):
        return "const []"
    if bt == "jsonb":
        return "const {}"
    return d


def from_json_expr(t, key):
    bt, nl = split_type(t)
    v = "j['%s']" % key
    if bt.startswith("enum:"):
        P = pascal(bt[5:])
        return "%s == null ? null : %s.fromWire(%s as String)" % (v, P, v) if nl else "%s.fromWire(%s as String)" % (P, v)
    if bt == "timestamptz":
        return "%s == null ? null : DateTime.parse(%s as String).toUtc()" % (v, v) if nl else "DateTime.parse(%s as String).toUtc()" % v
    if bt == "float":
        return "(%s as num?)?.toDouble()" % v if nl else "(%s as num).toDouble()" % v
    if bt == "int":
        return "(%s as num?)?.toInt()" % v if nl else "(%s as num).toInt()" % v
    if bt == "text[]":
        return "((%s as List?) ?? const []).map((e) => e as String).toList()" % v
    if bt == "int[]":
        return "((%s as List?) ?? const []).map((e) => (e as num).toInt()).toList()" % v
    if bt == "jsonb":
        if nl:   # nullable jsonb keeps NULL (e.g. prayer_settings: NULL = feature off), it must not become {}
            return "%s == null ? null : Map<String, dynamic>.from(%s as Map)" % (v, v)
        return "Map<String, dynamic>.from((%s as Map?) ?? const {})" % v
    return "%s as %s" % (v, dart_type(t))


def to_json_expr(t, field):
    bt, nl = split_type(t)
    if bt.startswith("enum:"):
        return "%s%s.wire" % (field, "?" if nl else "")
    if bt == "timestamptz":
        return "%s%s.toUtc().toIso8601String()" % (field, "?" if nl else "")
    return field


def gen_dart_models():
    o = ["// GENERATED from build/spec.py. DO NOT EDIT. Owner: Manager.",
         "// JSON keys are the Postgres column names (snake_case); Dart fields are camelCase.",
         "import 'package:uuid/uuid.dart';", "import '../enums.dart';", "import '../entity.dart';", ""]
    for tb in ORDER:
        C = CLASS[tb]
        fields = [(camel(n), t, n, d) for (n, t, d) in E[tb]]
        o.append("class %s implements Entity {" % C)
        o.append("  static const table = '%s';" % tb)
        for f, t in (("id", "uuid"), ("userId", "uuid"), ("createdAt", "timestamptz"), ("updatedAt", "timestamptz"), ("deletedAt", "timestamptz?")):
            o.append("  final %s %s;" % (dart_type(t), f))
        for f, t, n, d in fields:
            o.append("  final %s %s;" % (dart_type(t), f))
        # full ctor
        o.append("  const %s({required this.id, required this.userId, required this.createdAt, required this.updatedAt, this.deletedAt," % C)
        for f, t, n, d in fields:
            dd = dart_default(t, d)
            if t.endswith("?"):
                o.append("    this.%s," % f)
            elif dd is not None:
                o.append("    this.%s = %s," % (f, dd))
            else:
                o.append("    required this.%s," % f)
        o.append("  });")
        # create factory
        o.append("  /// New local row: id generated here, userId empty (server fills it from auth.uid()).")
        o.append("  factory %s.create({" % C)
        for f, t, n, d in fields:
            dd = dart_default(t, d)
            if t.endswith("?"):
                o.append("    %s %s," % (dart_type(t), f))
            elif dd is not None:
                o.append("    %s %s = %s," % (dart_type(t), f, dd))
            else:
                o.append("    required %s %s," % (dart_type(t), f))
        o.append("  }) {")
        o.append("    final now = DateTime.now().toUtc();")
        o.append("    return %s(id: const Uuid().v4(), userId: '', createdAt: now, updatedAt: now," % C)
        o.append("      %s);" % ", ".join("%s: %s" % (f, f) for f, t, n, d in fields))
        o.append("  }")
        o.append("  factory %s.fromJson(Map<String, dynamic> j) => %s(" % (C, C))
        o.append("    id: j['id'] as String, userId: (j['user_id'] as String?) ?? '',")
        o.append("    createdAt: DateTime.parse(j['created_at'] as String).toUtc(), updatedAt: DateTime.parse(j['updated_at'] as String).toUtc(),")
        o.append("    deletedAt: j['deleted_at'] == null ? null : DateTime.parse(j['deleted_at'] as String).toUtc(),")
        for f, t, n, d in fields:
            if d is not None and not t.endswith("?"):
                dd = dart_default(t, d)
                o.append("    %s: j['%s'] == null ? %s : %s," % (f, n, dd, from_json_expr(t, n)))
            else:
                o.append("    %s: %s," % (f, from_json_expr(t, n)))
        o.append("  );")
        o.append("  @override")
        o.append("  Map<String, dynamic> toJson() => {")
        o.append("    'id': id, if (userId.isNotEmpty) 'user_id': userId,")
        o.append("    'created_at': createdAt.toUtc().toIso8601String(), 'updated_at': updatedAt.toUtc().toIso8601String(),")
        o.append("    'deleted_at': deletedAt?.toUtc().toIso8601String(),")
        for f, t, n, d in fields:
            o.append("    '%s': %s," % (n, to_json_expr(t, f)))
        o.append("  };")
        o.append("  /// Patch with JSON keys (snake_case), e.g. item.copyWithJson({'status': 'done'}).")
        o.append("  %s copyWithJson(Map<String, dynamic> patch) => %s.fromJson({...toJson(), ...patch});" % (C, C))
        o.append("}")
        o.append("")
    return "\n".join(o)


def gen_dart_registry():
    o = ["// GENERATED from build/spec.py. DO NOT EDIT. Owner: Manager.",
         "import 'entity.dart';"]
    for tb in ORDER:
        o.append("import 'models/%s.dart';" % tb) if False else None
    o = ["// GENERATED from build/spec.py. DO NOT EDIT. Owner: Manager.",
         "import 'entity.dart';", "import 'models/models.dart';", "",
         "const kSyncTables = [%s];" % ", ".join("'%s'" % t for t in ORDER), "",
         "/// table name -> fromJson. Used by the sync engine and repo bootstrap.",
         "final Map<String, Entity Function(Map<String, dynamic>)> kEntityFactories = {"]
    for tb in ORDER:
        o.append("  '%s': %s.fromJson," % (tb, CLASS[tb]))
    o.append("};")
    return "\n".join(o) + "\n"


def gen_entities_md():
    o = ["# Entities — the single source of truth for names", "",
         "> GENERATED. Every table also has: `id uuid`, `user_id uuid`, `created_at`, `updated_at`, `deleted_at` (soft delete).", "",
         "Conventions: `day_of_week` is ISO (1=Mon … 7=Sun). Times of day are `'HH:MM'` strings (24h, in the user's timezone). `date` = `'YYYY-MM-DD'`. Prayer offsets are minutes (negative = before).", ""]
    for tb in ORDER:
        o.append("## `%s`  (TS: `%s`, Dart: `%s`)" % (tb, CLASS[tb], CLASS[tb]))
        o.append("| column | type | default | Dart field |")
        o.append("|---|---|---|---|")
        for (n, t, d) in E[tb]:
            o.append("| `%s` | %s | %s | `%s` |" % (n, t, d if d else ("—" if t.endswith("?") else "required"), camel(n)))
        o.append("")
    o.append("## Enums")
    for n, vals in ENUMS.items():
        o.append("- **%s** (TS `%s`, Dart `%s`): %s" % (n, pascal(n), pascal(n), ", ".join("`%s`" % v for v in vals)))
    return "\n".join(o) + "\n"


def gen_migration_p2():
    o = ["-- GENERATED from build/spec.py (phase 2). DO NOT EDIT. Owner: Manager.",
         "-- Additive only: every column is nullable or has a default. Safe to re-run.", ""]
    for tb, fs in P2.items():
        for (n, t, d) in fs:
            bt, nl = split_type(t)
            line = "alter table %s add column if not exists %s %s" % (tb, n, sql_type(bt))
            if not nl:
                line += " not null"
            if d is not None:
                line += " default %s" % d
            o.append(line + ";")
        o.append("")
    o += [
        "-- value checks",
        "alter table user_settings drop constraint if exists user_settings_p2_check;",
        "alter table user_settings add constraint user_settings_p2_check check (",
        "  (target_bedtime is null or target_bedtime ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$')",
        "  and (target_wake_time is null or target_wake_time ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$')",
        "  and bedtime_tolerance_min between 5 and 180 and wake_tolerance_min between 5 and 180);",
        "alter table events drop constraint if exists events_anchor_check;",
        "alter table events add constraint events_anchor_check check (anchor_offset_min between -720 and 720);",
        "alter table ideas drop constraint if exists ideas_remind_check;",
        "alter table ideas add constraint ideas_remind_check check (remind_offset_min between -720 and 720);",
        "",
    ]
    return "\n".join(o)


def gen_migration_p3():
    o = ["-- GENERATED from build/spec.py (phase 3). DO NOT EDIT. Owner: Manager.",
         "-- Additive only: every column is nullable or has a default. Safe to re-run.", ""]
    for tb, fs in P3.items():
        for (n, t, d) in fs:
            bt, nl = split_type(t)
            line = "alter table %s add column if not exists %s %s" % (tb, n, sql_type(bt))
            if not nl:
                line += " not null"
            if d is not None:
                line += " default %s" % d
            if (tb, n) in FK:
                line += " references %s(id) on delete set null" % FK[(tb, n)]
            o.append(line + ";")
        o.append("")
    o += [
        "-- value checks",
        "alter table user_settings drop constraint if exists user_settings_p3_check;",
        "alter table user_settings add constraint user_settings_p3_check check (",
        "  bedtime_offset_min between -720 and 720 and wake_offset_min between -720 and 720",
        "  and trip_margin_min between 0 and 60);",
        "alter table routines drop constraint if exists routines_p3_check;",
        "alter table routines add constraint routines_p3_check check (",
        "  (days_mask is null or days_mask between 0 and 127)",
        "  and (margin_min is null or margin_min between 0 and 60)",
        "  and jsonb_typeof(day_overrides) = 'object');",
        "",
    ]
    return "\n".join(o)


def gen_migration_p3b():
    o = ["-- GENERATED from build/spec.py (phase 3b). DO NOT EDIT. Owner: Manager.",
         "-- Additive only. Soft link (no foreign key): see contracts/phase3_routines.md section 3b.", ""]
    for tb, fs in P3B.items():
        for (n, t, d) in fs:
            bt, nl = split_type(t)
            o.append("alter table %s add column if not exists %s %s%s;" % (tb, n, sql_type(bt), "" if nl else " not null"))
    o += ["",
          "alter table routines drop constraint if exists routines_p3b_check;",
          "alter table routines add constraint routines_p3b_check check (",
          "  (anchor_side is null or anchor_side in ('before', 'after'))",
          "  and ((anchor_routine_id is null) = (anchor_side is null))",
          "  and anchor_routine_id is distinct from id);", ""]
    return "\n".join(o)


def gen_migration_p4():
    """0010: same-owner triggers (reviewed SQL kept verbatim in build/static/0010_same_owner.sql)."""
    import os
    src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "static", "0010_same_owner.sql"), encoding="utf-8").read()
    return "-- GENERATED from build/spec.py + build/static/0010_same_owner.sql. DO NOT EDIT. Owner: Manager.\n" + src.rstrip("\n") + "\n"


def gen_migration_prayer():
    o = ["-- GENERATED from build/spec.py (phase 4, prayer). DO NOT EDIT. Owner: Manager.",
         "-- Additive only. prayer_settings is a jsonb object or NULL (NULL = prayer blocks disabled; see contracts/phase4_prayer.md).", ""]
    for tb, fs in P_PRAYER.items():
        for (n, t, d) in fs:
            bt, nl = split_type(t)
            line = "alter table %s add column if not exists %s %s%s" % (tb, n, sql_type(bt), "" if nl else " not null")
            if d is not None:
                line += " default %s" % d
            o.append(line + ";")
    o += ["",
          "alter table user_settings drop constraint if exists user_settings_prayer_check;",
          "alter table user_settings add constraint user_settings_prayer_check check (",
          "  prayer_settings is null or jsonb_typeof(prayer_settings) = 'object');",
          "alter table places drop constraint if exists places_prayer_venue_check;",
          "alter table places add constraint places_prayer_venue_check check (",
          "  prayer_venue is null or prayer_venue in ('mosque_home', 'mosque_campus', 'mosque_travel'));", ""]
    return "\n".join(o)


def gen_migration_field():
    o = ["-- GENERATED from build/spec.py (phase 4, round E: field mode, goals in pages, task reminders). DO NOT EDIT. Owner: Manager.",
         "-- Additive only; every column is defaulted or nullable. No new table (see contracts/phase4_field.md). Safe to re-run.", ""]
    for tb, fs in P_FIELD.items():
        for (n, t, d) in fs:
            bt, nl = split_type(t)
            line = "alter table %s add column if not exists %s %s%s" % (tb, n, sql_type(bt), "" if nl else " not null")
            if d is not None:
                line += " default %s" % d
            o.append(line + ";")
    o += ["",
          "alter table user_settings drop constraint if exists user_settings_field_state_check;",
          "alter table user_settings add constraint user_settings_field_state_check check (jsonb_typeof(field_state) = 'object');",
          "alter table goals drop constraint if exists goals_unit_check;",
          "alter table goals add constraint goals_unit_check check (unit in ('minutes', 'pages', 'both'));",
          "alter table goals drop constraint if exists goals_weekly_target_pages_check;",
          "alter table goals add constraint goals_weekly_target_pages_check check (weekly_target_pages >= 0);",
          "alter table activities drop constraint if exists activities_pages_check;",
          "alter table activities add constraint activities_pages_check check (pages is null or pages >= 0);",
          "alter table ideas drop constraint if exists ideas_remind_before_check;",
          "alter table ideas add constraint ideas_remind_before_check check (",
          "  cardinality(remind_before_min) <= 5 and array_position(remind_before_min, null) is null",
          "  and 1 <= all(remind_before_min) and 43200 >= all(remind_before_min));",
          "alter table ideas drop constraint if exists ideas_group_name_check;",
          "alter table ideas add constraint ideas_group_name_check check (group_name is null or char_length(group_name) between 1 and 60);", ""]
    return "\n".join(o)


def gen_migration_grants():
    """0012: table privileges for the signed-in role. New Supabase projects do not grant public tables automatically
    (found by member 1, confirmed on the owner's cloud project), and RLS alone is not enough: the role needs the privilege too."""
    tables = ", ".join("public.%s" % t for t in BASE_ORDER)
    o = ["-- GENERATED from build/spec.py (phase 4, API grants). DO NOT EDIT. Owner: Manager.",
         "-- Only the signed-in role gets table privileges; anon gets nothing. Row Level Security stays the barrier. Safe to re-run.",
         "grant usage on schema public to authenticated;",
         "grant select, insert, update, delete on", "  " + tables, "to authenticated;", ""]
    return "\n".join(o)


def _new_tables(o, tables):
    """A new synced table with everything an existing one has: index, trigger, RLS, grants, realtime."""
    for tb, fs in tables.items():
        cols = ["  id uuid primary key default gen_random_uuid()",
                "  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade",
                "  created_at timestamptz not null default now()",
                "  updated_at timestamptz not null default now()",
                "  deleted_at timestamptz"]
        for (n, t, d) in fs:
            bt, nl = split_type(t)
            line = "  %s %s" % (n, sql_type(bt)) + ("" if nl else " not null")
            if d is not None:
                line += " default %s" % d
            if (tb, n) in FK:
                line += " references %s(id) on delete set null" % FK[(tb, n)]
            cols.append(line)
        o.append("create table if not exists %s (\n%s\n);" % (tb, ",\n".join(cols)))
        o.append("create index if not exists %s_user_updated_idx on %s (user_id, updated_at);" % (tb, tb))
        o.append("drop trigger if exists %s_set_updated on %s;" % (tb, tb))
        o.append("create trigger %s_set_updated before update on %s for each row execute function set_updated_at();" % (tb, tb))
        o.append("alter table %s enable row level security;" % tb)
        for op, clause in (("select", "using"), ("insert", "with check"), ("update", "using"), ("delete", "using")):
            o.append('drop policy if exists "%s_%s_own" on %s;' % (tb, op, tb))
            o.append('create policy "%s_%s_own" on %s for %s to authenticated %s (user_id = auth.uid());' % (tb, op, tb, op, clause))
        o.append("grant select, insert, update, delete on public.%s to authenticated;" % tb)
        o.append("do $$ begin\n  if not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = '%s') then\n    alter publication supabase_realtime add table %s;\n  end if;\nend $$;" % (tb, tb))
        o.append("")


def gen_migration_quran():
    """0014: the two Quran tables with everything an existing table has (RLS, grants, trigger, index, realtime, same-owner) + settings column."""
    o = ["-- GENERATED from build/spec.py (round G: Quran memorization storage). DO NOT EDIT. Owner: Manager.",
         "-- Additive only. Safe to re-run.", "",
         "alter table user_settings add column if not exists quran jsonb;",
         "alter table user_settings drop constraint if exists user_settings_quran_check;",
         "alter table user_settings add constraint user_settings_quran_check check (quran is null or jsonb_typeof(quran) = 'object');", ""]
    _new_tables(o, QURAN_TABLES)
    o += [
        "alter table quran_segments drop constraint if exists quran_segments_range_check;",
        "alter table quran_segments add constraint quran_segments_range_check check (",
        "  surah between 1 and 114 and ayah_from >= 1 and ayah_to >= ayah_from and ayah_to <= 286",
        "  and page between 1 and 604 and halves in (1, 2) and rating10 between 0 and 100);",
        "alter table quran_tests drop constraint if exists quran_tests_result_check;",
        "alter table quran_tests add constraint quran_tests_result_check check (",
        "  (errors is not null or start is not null)",
        "  and (errors is null or errors between 0 and 99)",
        "  and (start is null or start in ('direct', 'cued', 'none'))",
        "  and cardinality(error_ayat) <= 50 and array_position(error_ayat, null) is null);",
        "",
        "drop trigger if exists quran_tests_same_owner on quran_tests;",
        "create trigger quran_tests_same_owner before insert or update of user_id, segment_id",
        "  on quran_tests for each row execute function enforce_same_owner('segment_id','quran_segments');", ""]
    return "\n".join(o)


def gen_migration_habits():
    """0015: the two habit tables (contracts/habits.md). No unique (habit, date): the newest row wins."""
    o = ["-- GENERATED from build/spec.py (round L: habits). DO NOT EDIT. Owner: Manager.",
         "-- Additive only. Safe to re-run.", ""]
    _new_tables(o, HABIT_TABLES)
    o += [
        "alter table habits drop constraint if exists habits_values_check;",
        "alter table habits add constraint habits_values_check check (",
        "  char_length(title) between 1 and 80",
        "  and freq in ('daily', 'days', 'weekly') and days_mask between 0 and 127 and weekly_count between 0 and 7",
        "  and (freq <> 'days' or days_mask > 0) and (freq <> 'weekly' or weekly_count > 0)",
        "  and time_mode in ('any', 'prayer', 'time') and (time_mode <> 'prayer' or prayer is not null)",
        "  and (time_of_day is null or time_of_day ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$')",
        "  and (time_mode <> 'time' or time_of_day is not null)",
        "  and measure in ('check', 'count', 'minutes') and target >= 1 and (measure <> 'check' or target = 1));",
        "alter table habit_logs drop constraint if exists habit_logs_value_check;",
        "alter table habit_logs add constraint habit_logs_value_check check (value >= 0);",
        "create index if not exists habit_logs_habit_date_idx on habit_logs (habit_id, date);",
        "",
        "drop trigger if exists habits_same_owner on habits;",
        "create trigger habits_same_owner before insert or update of user_id, goal_id",
        "  on habits for each row execute function enforce_same_owner('goal_id','goals');",
        "drop trigger if exists habit_logs_same_owner on habit_logs;",
        "create trigger habit_logs_same_owner before insert or update of user_id, habit_id",
        "  on habit_logs for each row execute function enforce_same_owner('habit_id','habits');", ""]
    return "\n".join(o)


def gen_migration_steps():
    """0016: routine step tables (contracts/routine_insights.md). No unique (list, step, date): the newest row wins."""
    o = ["-- GENERATED from build/spec.py (round M: routine steps). DO NOT EDIT. Owner: Manager.",
         "-- Additive only. Safe to re-run.", ""]
    _new_tables(o, STEP_TABLES)
    o += [
        "alter table step_lists drop constraint if exists step_lists_values_check;",
        "alter table step_lists add constraint step_lists_values_check check (",
        "  char_length(title) between 1 and 80",
        "  and start_time ~ '^([01][0-9]|2[0-3]):[0-5][0-9]$' and days_mask between 1 and 127",
        "  and jsonb_typeof(steps) = 'object' and coalesce(jsonb_typeof(steps -> 'items') = 'array', false));",
        "alter table step_logs drop constraint if exists step_logs_values_check;",
        "alter table step_logs add constraint step_logs_values_check check (",
        "  char_length(step_id) between 1 and 64 and state in ('done', 'skipped', 'none'));",
        "create index if not exists step_logs_list_date_idx on step_logs (list_id, date);",
        "",
        "drop trigger if exists step_logs_same_owner on step_logs;",
        "create trigger step_logs_same_owner before insert or update of user_id, list_id",
        "  on step_logs for each row execute function enforce_same_owner('list_id','step_lists');", ""]
    return "\n".join(o)


def _surahs():
    import json, os
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "contracts")
    with open(os.path.join(root, "quran_positions.json"), encoding="utf-8") as f:
        rows = json.load(f)["rows"]
    with open(os.path.join(root, "quran_surahs.json"), encoding="utf-8") as f:
        names = json.load(f)["names"]
    return rows, names


# contract section 4: the owner's weekday focus, written when the feature is switched on
QURAN_FOCUS = {"6": [5], "7": [4], "1": [13, 14], "2": [6], "3": [7, 3], "4": [2], "5": list(range(67, 115))}


def gen_ts_quran():
    import json
    rows, names = _surahs()
    j = lambda v: json.dumps(v, ensure_ascii=False, separators=(",", ":"))
    return "\n".join([
        "// GENERATED from build/spec.py + contracts/quran_positions.json + quran_surahs.json. DO NOT EDIT. Owner: Manager.",
        "// Numbers and surah names only: NO Quran text.",
        "/** [surah, ayah, page, juz, hizb, rub] for the 6236 ayahs, in order. */",
        "export const QURAN_ROWS: number[][] = %s;" % j(rows),
        "/** index = surah - 1 */",
        "export const SURAH_NAMES: string[] = %s;" % j(names),
        "/** user_settings.quran written when the feature is switched on. */",
        "export const QURAN_ENABLE_SETTINGS: { focus: Record<string, number[]> } = %s;" % j({"focus": QURAN_FOCUS}), ""])


def gen_dart_quran():
    import json
    rows, names = _surahs()
    j = lambda v: json.dumps(v, ensure_ascii=False, separators=(",", ":"))
    return "\n".join([
        "// GENERATED from build/spec.py + contracts/quran_positions.json + quran_surahs.json. DO NOT EDIT. Owner: Manager.",
        "// Numbers and surah names only: NO Quran text.",
        "/// [surah, ayah, page, juz, hizb, rub] for the 6236 ayahs, in order.",
        "const List<List<int>> kQuranRows = %s;" % j(rows),
        "/// index = surah - 1",
        "const List<String> kSurahNames = %s;" % j(names).replace("$", "\\$"),
        "/// user_settings.quran written when the feature is switched on.",
        "const Map<String, dynamic> kQuranEnableSettings = %s;" % j({"focus": QURAN_FOCUS}), ""])
