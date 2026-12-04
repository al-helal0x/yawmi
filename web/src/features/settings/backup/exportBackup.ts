// OWNER: Member 2 — builds the backup file (format `yawmi-backup`, version 2) and names the downloads.
import { TABLES, type TableName } from '@/shared/types/entities';
import type { Row } from './planImport';

export interface BackupFile { format: 'yawmi-backup'; version: 2; exported_at: string; tables: Record<string, Row[]> }

export function buildBackup(tables: Partial<Record<TableName, Row[]>>, now: Date = new Date()): BackupFile {
  const out: Record<string, Row[]> = {};
  for (const t of TABLES) out[t] = tables[t] ?? [];
  return { format: 'yawmi-backup', version: 2, exported_at: now.toISOString(), tables: out };
}

/**
 * Normalises the `export-data` response: it should already carry format/version (phase 2), but an older deployment
 * returns only `{ exported_at, tables }`, so the two fields are added when missing. Missing tables become [].
 */
export function normalizeExport(data: unknown, now: Date = new Date()): BackupFile {
  const o = (typeof data === 'string' ? JSON.parse(data) : data) as { exported_at?: unknown; tables?: Record<string, unknown> } | null;
  if (!o || typeof o !== 'object' || !o.tables || typeof o.tables !== 'object') throw new Error('bad export response');
  const tables: Partial<Record<TableName, Row[]>> = {};
  for (const t of TABLES) { const v = o.tables[t]; if (Array.isArray(v)) tables[t] = v as Row[]; }
  const b = buildBackup(tables, now);
  if (typeof o.exported_at === 'string') b.exported_at = o.exported_at;
  // keep unknown tables too (nothing is lost); the importer will warn about them
  for (const k of Object.keys(o.tables)) if (!(TABLES as string[]).includes(k) && Array.isArray(o.tables[k])) b.tables[k] = o.tables[k] as Row[];
  return b;
}

const p2 = (n: number) => String(n).padStart(2, '0');
const ymd = (d: Date) => `${d.getFullYear()}${p2(d.getMonth() + 1)}${p2(d.getDate())}`;
/** yawmi-backup-YYYYMMDD-HHMM.json */
export const backupFileName = (d: Date = new Date()) => `yawmi-backup-${ymd(d)}-${p2(d.getHours())}${p2(d.getMinutes())}.json`;
/** yawmi-<table>-YYYYMMDD.csv */
export const csvFileName = (table: TableName, d: Date = new Date()) => `yawmi-${table}-${ymd(d)}.csv`;
