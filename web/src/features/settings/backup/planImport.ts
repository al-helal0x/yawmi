// OWNER: Member 2 — builds the import preview (Dry-run) and the list of writes. Pure and deterministic:
// the same input yields the same numbers on web and mobile (contracts/backup_format.md rules 2–7, 9).
import type { TableName } from '@/shared/types/entities';
import { TABLES } from '@/shared/types/entities';
import { FKS, SPECS, SYNC_TABLES, type ColSpec } from './tableSpec';
import type { ParsedBackup } from './parseBackup';

export type Row = Record<string, unknown>;
export interface Counts { new: number; updated: number; skipped: number; invalid: number }
export type LocalState = Partial<Record<TableName, { id: string; updated_at?: string | null }[]>>;
export interface PlanOptions {
  /** «استيراد الإعدادات» — `user_settings` is ignored unless true. */
  includeSettings: boolean;
  /** CSV mode: a row whose id already exists locally is skipped whatever its timestamp. */
  existingWins?: boolean;
}
export interface ImportPlan {
  mode: 'merge';
  include_settings: boolean;
  preview: Partial<Record<TableName, Counts>>;
  warnings: string[];
  stripped_columns: string[];
  /** Rows to write (new + updated), cleaned, in FK-safe table order. */
  writes: { table: TableName; rows: Row[] }[];
}

export const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const DATE_RE = /^\d{4}-\d{2}-\d{2}$/;
const ts = (v: unknown): number => (typeof v === 'string' ? Date.parse(v) : NaN);

function valueOk(c: ColSpec, v: unknown): boolean {
  switch (c.type) {
    case 'uuid': return typeof v === 'string' && UUID_RE.test(v);
    case 'text': return typeof v === 'string';
    case 'int': return typeof v === 'number' && Number.isInteger(v);
    case 'float': return typeof v === 'number' && Number.isFinite(v);
    case 'bool': return typeof v === 'boolean';
    case 'ts': return !Number.isNaN(ts(v));
    case 'date': return typeof v === 'string' && DATE_RE.test(v) && !Number.isNaN(Date.parse(v));
    case 'tags': return Array.isArray(v) && v.every((x) => typeof x === 'string');
    case 'ints': return Array.isArray(v) && v.length <= 5 && v.every((x) => typeof x === 'number' && Number.isInteger(x) && x >= 1 && x <= 43200);
    case 'ayat': return Array.isArray(v) && v.length <= 50 && v.every((x) => typeof x === 'number' && Number.isInteger(x) && x >= 1 && x <= 286);
    case 'json': return v !== null && typeof v === 'object' && !Array.isArray(v);
    case 'enum': return typeof v === 'string' && !!c.enumValues?.includes(v);
    default: return false;
  }
}

/**
 * Cleans one row: drops unknown columns (and `user_id`/`search`), reports them, and validates every known value.
 * Returns null when the row is invalid (missing/invalid id, missing required value, wrong type, unknown enum, bad date).
 */
export function sanitizeRow(table: TableName, raw: unknown, stripped: string[]): Row | null {
  if (!raw || typeof raw !== 'object' || Array.isArray(raw)) return null;
  const src = raw as Row;
  const known = new Set(SPECS[table].map((c) => c.name));
  for (const k of Object.keys(src)) if (!known.has(k) && !['rev', 'base_rev', 'write_id'].includes(k) && !stripped.includes(k)) stripped.push(k);

  const out: Row = {};
  for (const c of SPECS[table]) {
    const v = src[c.name];
    if (v === undefined) { if (c.required) return null; continue; }          // absent → the DB default applies
    if (v === null) { if (c.required || !c.nullable) return null; out[c.name] = null; continue; }
    if (!valueOk(c, v)) return null;
    out[c.name] = v;
  }
  if (out.updated_at === undefined) {                                         // older exports: fall back to created_at
    if (out.created_at === undefined) return null;
    out.updated_at = out.created_at;
  }
  // Phase 3b (routines_p3b_check): a trip leg has BOTH anchor_routine_id and anchor_side, and is never its own anchor. Otherwise the DB would reject the row.
  if (table === 'routines') {
    const a = out.anchor_routine_id ?? null, s = out.anchor_side ?? null;
    if ((a === null) !== (s === null) || a === out.id) return null;
  }
  return out;
}

const emptyCounts = (): Counts => ({ new: 0, updated: 0, skipped: 0, invalid: 0 });

export function planImport(backup: ParsedBackup, local: LocalState, opts: PlanOptions): ImportPlan {
  const warnings: string[] = [];
  const stripped: string[] = [];
  const preview: Partial<Record<TableName, Counts>> = {};

  for (const key of Object.keys(backup.tables)) if (!(TABLES as string[]).includes(key)) warnings.push(`unknown_table:${key}`);

  // ---- phase A: clean + validate every accepted table
  type Valid = { row: Row; id: string };
  const valid: Partial<Record<TableName, Valid[]>> = {};
  for (const t of SYNC_TABLES) {
    if (!(t in backup.tables)) continue;
    const rows = backup.tables[t];
    if (!Array.isArray(rows)) { warnings.push(`invalid_table:${t}`); continue; }
    const c = (preview[t] = emptyCounts());
    if (t === 'prayer_cache') { c.skipped = rows.length; continue; }                  // never imported (rule 2)
    if (t === 'user_settings' && !opts.includeSettings) { c.skipped = rows.length; continue; }
    const list: Valid[] = [];
    for (const raw of rows) {
      const row = sanitizeRow(t, raw, stripped);
      if (!row) c.invalid++;
      else list.push({ row, id: row.id as string });
    }
    valid[t] = list;
  }

  // ids that exist after the import (file ∪ local) — used to null dangling foreign keys
  const known: Partial<Record<TableName, Set<string>>> = {};
  for (const t of SYNC_TABLES) known[t] = new Set([...(local[t] ?? []).map((r) => r.id), ...(valid[t] ?? []).map((v) => v.id)]);

  // ---- phase B: merge
  const nulled: string[] = [];
  const writes: ImportPlan['writes'] = [];
  for (const t of SYNC_TABLES) {
    const list = valid[t];
    if (!list) continue;
    const c = preview[t] as Counts;

    // a repeated id inside the file: the newest copy wins, the others are skipped
    const best = new Map<string, Valid>();
    for (const v of list) {
      const cur = best.get(v.id);
      if (!cur) best.set(v.id, v);
      else { c.skipped++; if (ts(v.row.updated_at) > ts(cur.row.updated_at)) best.set(v.id, v); }
    }
    let candidates = [...best.values()];

    // user_settings is unique per user: only the newest file row counts and it maps onto the local row (if any)
    const localMap = new Map((local[t] ?? []).map((r) => [r.id, r.updated_at ?? null]));
    if (t === 'user_settings') {
      candidates.sort((a, b) => ts(b.row.updated_at) - ts(a.row.updated_at));
      c.skipped += Math.max(0, candidates.length - 1);
      candidates = candidates.slice(0, 1);
      const mine = local.user_settings?.[0];
      if (mine && candidates[0]) { candidates[0] = { id: mine.id, row: { ...candidates[0].row, id: mine.id } }; localMap.set(mine.id, mine.updated_at ?? null); }
    }

    const out: Row[] = [];
    for (const v of candidates) {
      const exists = localMap.has(v.id);
      if (exists) {
        const localTs = Date.parse(localMap.get(v.id) ?? '');
        const newer = Number.isNaN(localTs) || ts(v.row.updated_at) > localTs;
        if (opts.existingWins || !newer) { c.skipped++; continue; }
        c.updated++;
      } else c.new++;

      const row = { ...v.row };
      for (const [col, ref] of Object.entries(FKS[t] ?? {})) {
        const val = row[col];
        if (typeof val === 'string' && !known[ref]?.has(val)) { row[col] = null; nulled.push(`${t}.${col}`); }
      }
      out.push(row);
    }
    if (out.length) writes.push({ table: t, rows: out });
  }

  // one warning per (table.column), with a count, in table/column order
  const tally = new Map<string, number>();
  for (const k of nulled) tally.set(k, (tally.get(k) ?? 0) + 1);
  const order = SYNC_TABLES.flatMap((t) => Object.keys(FKS[t] ?? {}).map((col) => `${t}.${col}`));
  for (const k of order) if (tally.has(k)) warnings.push(`fk_nulled:${k}:${tally.get(k)}`);

  return { mode: 'merge', include_settings: opts.includeSettings, preview, warnings, stripped_columns: stripped, writes };
}

export const totalWrites = (p: ImportPlan) => p.writes.reduce((s, w) => s + w.rows.length, 0);
