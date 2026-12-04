// OWNER: Member 2 — CSV export for every table, CSV import for `ideas` only (contracts/backup_format.md). No dependencies.
// Format: UTF-8 with BOM, comma separated, header = column names, CRLF line ends (opens cleanly in Excel / Sheets).
import type { TableName } from '@/shared/types/entities';
import { IdeaKindValues, IdeaStatusValues } from '@/shared/types/enums';
import { columnsOf } from './tableSpec';
import { UUID_RE, type Row } from './planImport';
import type { ParsedBackup } from './parseBackup';

const BOM = '\uFEFF';

/** Cells starting with these characters would run as formulas in Excel/Sheets: they are prefixed with an apostrophe on export. */
const FORMULA_START = /^[=+@\t\r]|^-(?![\d.]+$)/;
export const guardCell = (s: string) => (FORMULA_START.test(s) ? `'${s}` : s);
/** Inverse of guardCell for imported text (only when the apostrophe really guards a formula trigger). */
export const unguardCell = (s: string) => (s.startsWith("'") && FORMULA_START.test(s.slice(1)) ? s.slice(1) : s);

function cellText(v: unknown): string {
  if (v === null || v === undefined) return '';
  if (Array.isArray(v)) return v.map(String).join(';');
  if (typeof v === 'object') return JSON.stringify(v);
  return typeof v === 'string' ? guardCell(v) : String(v);
}
const quote = (s: string) => (/[",\r\n]/.test(s) || s !== s.trim() ? `"${s.replace(/"/g, '""')}"` : s);

/** Rows → CSV text (with BOM). Columns default to the table's column order. */
export function toCsv(columns: string[], rows: Row[]): string {
  const lines = [columns.join(',')];
  for (const r of rows) {
    const cells = columns.map((c) => quote(cellText(r[c])));
    if (cells.length === 1 && cells[0] === '') cells[0] = '""'; // a lone empty field would otherwise be a blank line
    lines.push(cells.join(','));
  }
  return BOM + lines.join('\r\n') + '\r\n';
}

/** One table → CSV. Soft-deleted rows are left out (a CSV is for reading; the JSON backup keeps everything). */
export const tableToCsv = (table: TableName, rows: Row[]): string => toCsv(columnsOf(table), rows.filter((r) => !r.deleted_at));

/** RFC 4180 parser: quoted fields, escaped quotes, embedded newlines, CRLF/LF/CR. Strips a BOM. */
export function parseCsv(text: string, delimiter = ','): string[][] {
  const s = text.replace(/^\uFEFF/, '');
  const rows: string[][] = [];
  let row: string[] = [], cur = '', inQ = false, any = false;
  for (let i = 0; i < s.length; i++) {
    const ch = s[i];
    if (inQ) {
      if (ch === '"') { if (s[i + 1] === '"') { cur += '"'; i++; } else inQ = false; }
      else cur += ch;
    } else if (ch === '"') { inQ = true; any = true; }
    else if (ch === delimiter) { row.push(cur); cur = ''; any = true; }
    else if (ch === '\n' || ch === '\r') {
      if (ch === '\r' && s[i + 1] === '\n') i++;
      if (any || cur !== '') { row.push(cur); rows.push(row); }
      row = []; cur = ''; any = false;
    } else { cur += ch; any = true; }
  }
  if (any || cur !== '') { row.push(cur); rows.push(row); }
  return rows;
}

/** Excel in many locales writes `;`: pick it when the header line has no comma. */
export function detectDelimiter(text: string): string {
  const first = text.replace(/^\uFEFF/, '').split(/\r?\n/, 1)[0] ?? '';
  return !first.includes(',') && first.includes(';') ? ';' : ',';
}

export interface CsvIdeasResult { backup: ParsedBackup; warnings: string[]; invalidRows: number }

const IDEA_COLS = ['title', 'body', 'kind', 'status', 'tags', 'link_url'] as const;

/** 128-bit FNV-style hash → UUID-shaped id, so the same note always maps to the same id (re-importing never duplicates). */
export function derivedId(seed: string): string {
  const parts: number[] = [];
  for (let k = 0; k < 4; k++) {
    let h = (0x811c9dc5 ^ (k * 0x9e3779b1)) >>> 0;
    for (let i = 0; i < seed.length; i++) { h ^= seed.charCodeAt(i); h = Math.imul(h, 0x01000193) >>> 0; }
    parts.push(h >>> 0);
  }
  const hex = parts.map((p) => p.toString(16).padStart(8, '0')).join('');
  return `${hex.slice(0, 8)}-${hex.slice(8, 12)}-4${hex.slice(13, 16)}-8${hex.slice(17, 20)}-${hex.slice(20, 32)}`;
}

/** Tags: a JSON array, or words separated by ; , ، | */
export function parseTags(s: string): string[] {
  const t = s.trim();
  if (!t) return [];
  if (t.startsWith('[')) { try { const v = JSON.parse(t); if (Array.isArray(v)) return v.map(String).map((x) => x.trim()).filter(Boolean); } catch { /* fall through */ } }
  return [...new Set(t.split(/[;,،|]/).map((x) => x.trim()).filter(Boolean))];
}

/**
 * CSV of old notes → a backup object holding `ideas` rows (same pipeline as a JSON import, so preview/merge rules are shared).
 * Columns: title (required), body, kind, status, tags, link_url. Extra columns of an exported ideas.csv (id, updated_at, …) are honoured.
 * An unknown kind/status makes that row invalid (it is counted by the preview, never written).
 */
export function csvToIdeasBackup(text: string, now: Date = new Date()): CsvIdeasResult {
  const rows = parseCsv(text, detectDelimiter(text));
  const warnings: string[] = [];
  if (rows.length === 0) return { backup: { version: 2, exported_at: null, tables: { ideas: [] } }, warnings: ['csv_empty'], invalidRows: 0 };
  const header = rows[0].map((h) => h.trim().toLowerCase());
  if (!header.includes('title')) return { backup: { version: 2, exported_at: null, tables: { ideas: [] } }, warnings: ['csv_no_title_column'], invalidRows: 0 };
  const known = new Set<string>([...IDEA_COLS, 'id', 'created_at', 'updated_at', 'deleted_at', 'priority', 'pinned']);
  for (const h of header) if (h && !known.has(h)) warnings.push(`csv_ignored_column:${h}`);

  const nowISO = now.toISOString();
  const out: Row[] = [];
  const idx = (n: string) => header.indexOf(n);
  for (const r of rows.slice(1)) {
    if (r.every((c) => c.trim() === '')) continue;
    const get = (n: string) => (idx(n) >= 0 ? (r[idx(n)] ?? '').trim() : '');
    const title = unguardCell(get('title'));
    const body = unguardCell(idx('body') >= 0 ? (r[idx('body')] ?? '') : '');
    const row: Row = {};
    if (title) row.title = title;                                  // a missing title stays missing → counted invalid
    row.body = body.trim() ? body : null;
    const kind = get('kind').toLowerCase(), status = get('status').toLowerCase();
    if (kind) row.kind = kind;
    if (status) row.status = status;
    row.tags = parseTags(get('tags'));
    row.link_url = get('link_url') || null;
    row.source = 'typed';
    const id = get('id');
    row.id = UUID_RE.test(id) ? id : derivedId(`${title}\u0000${body}`);
    row.created_at = get('created_at') || nowISO;
    row.updated_at = get('updated_at') || nowISO;
    if (get('deleted_at')) row.deleted_at = get('deleted_at');
    if (get('priority') !== '') row.priority = Number(get('priority'));
    if (get('pinned') !== '') row.pinned = get('pinned').toLowerCase() === 'true';
    out.push(row);
  }
  // quick count for the UI (full validation happens in planImport)
  const invalidRows = out.filter((r) => !r.title || (r.kind !== undefined && !(IdeaKindValues as readonly string[]).includes(r.kind as string)) || (r.status !== undefined && !(IdeaStatusValues as readonly string[]).includes(r.status as string))).length;
  return { backup: { version: 2, exported_at: null, tables: { ideas: out } }, warnings, invalidRows };
}
