// OWNER: Member 2 — validates a backup file (contracts/backup_format.md, rule 1). Pure.
export const MAX_BACKUP_BYTES = 20 * 1024 * 1024;
export const SUPPORTED_VERSIONS = [1, 2] as const;

export type BackupErrorCode = 'too_large' | 'invalid_json' | 'bad_format' | 'too_new' | 'bad_version';
export class BackupError extends Error {
  constructor(public code: BackupErrorCode, message: string) { super(message); this.name = 'BackupError'; }
}

export interface ParsedBackup { version: number; exported_at: string | null; tables: Record<string, unknown> }

/** Arabic messages shown to the user. */
export const BACKUP_ERRORS: Record<BackupErrorCode, string> = {
  too_large: 'الملف أكبر من 20 ميغابايت، لا يمكن استيراده.',
  invalid_json: 'الملف ليس JSON صالحاً.',
  bad_format: 'هذا ليس ملف نسخة احتياطية من «يومي».',
  too_new: 'ملف من إصدار أحدث من تطبيقك، حدّث التطبيق ثم أعد المحاولة.',
  bad_version: 'إصدار الملف غير مدعوم.',
};
const fail = (c: BackupErrorCode) => new BackupError(c, BACKUP_ERRORS[c]);

/** `sizeBytes` defaults to the UTF-8 length of the text. Throws BackupError; nothing is ever written by this step. */
export function parseBackup(text: string, sizeBytes?: number): ParsedBackup {
  const size = sizeBytes ?? new TextEncoder().encode(text).length;
  if (size > MAX_BACKUP_BYTES) throw fail('too_large');
  let json: unknown;
  try { json = JSON.parse(text.replace(/^\uFEFF/, '')); } catch { throw fail('invalid_json'); }
  const o = json as { format?: unknown; version?: unknown; exported_at?: unknown; tables?: unknown } | null;
  if (!o || typeof o !== 'object' || Array.isArray(o) || o.format !== 'yawmi-backup') throw fail('bad_format');
  if (typeof o.version !== 'number' || !Number.isInteger(o.version) || o.version < 1) throw fail('bad_version');
  if (o.version > SUPPORTED_VERSIONS[SUPPORTED_VERSIONS.length - 1]) throw fail('too_new');
  if (!o.tables || typeof o.tables !== 'object' || Array.isArray(o.tables)) throw fail('bad_format');
  return { version: o.version, exported_at: typeof o.exported_at === 'string' ? o.exported_at : null, tables: o.tables as Record<string, unknown> };
}
