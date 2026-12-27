// export-data: GET → { format, version, exported_at, tables: { <table>: rows[] } } لكل الجداول الـ11 (بما فيها المحذوف ناعماً).
// الشكل هو ملف النسخ الاحتياطي نفسه (contracts/backup_format.md).
import { errorResponse, json, preflight, type Authenticator } from '../_shared/http.ts';
import { logFailure } from '../_shared/log.ts';

export const EXPORT_TABLES = [
  'user_settings', 'places', 'goals', 'routines', 'events', 'trips',
  'sleep_logs', 'activities', 'journal_entries', 'ideas', 'prayer_cache',
  'quran_segments', 'quran_tests',
  'habits', 'habit_logs',
  'step_lists', 'step_logs',
] as const;
export type ExportTable = (typeof EXPORT_TABLES)[number];

/** تعريف ملف النسخ الاحتياطي (backup_format.md): الاستيراد يقبل 1 و2 ويرفض الأحدث. */
export const BACKUP_FORMAT = 'yawmi-backup';
export const BACKUP_VERSION = 2;

export interface ExportStore {
  /** كل صفوف المستخدم في الجدول (بما فيها المحذوفة ناعماً)، مرتّبة ترتيباً ثابتاً. */
  fetchAll(userId: string, table: ExportTable): Promise<Record<string, unknown>[]>;
}

export interface ExportDeps<C> {
  authenticate: Authenticator<C>;
  storeFor: (ctx: C) => ExportStore;
  now?: () => Date;
}

/** أعمدة مولَّدة لا قيمة لتصديرها (tsvector للبحث). */
const DERIVED_COLUMNS: Partial<Record<ExportTable, string[]>> = { ideas: ['search'] };

export function createHandler<C>(deps: ExportDeps<C>): (req: Request) => Promise<Response> {
  return async (req: Request): Promise<Response> => {
    const pre = preflight(req);
    if (pre) return pre;
    if (req.method !== 'GET' && req.method !== 'POST') {
      return errorResponse(405, 'method_not_allowed', 'استخدم GET');
    }

    const auth = await deps.authenticate(req);
    if (auth instanceof Response) return auth;

    const now = (deps.now ?? (() => new Date()))();
    try {
      const store = deps.storeFor(auth.ctx);
      const entries = await Promise.all(
        EXPORT_TABLES.map(async (t) => {
          const drop = DERIVED_COLUMNS[t] ?? [];
          const rows = await store.fetchAll(auth.userId, t);
          const clean = drop.length
            ? rows.map((r) => Object.fromEntries(Object.entries(r).filter(([k]) => !drop.includes(k))))
            : rows;
          return [t, clean] as const;
        }),
      );
      const tables = Object.fromEntries(entries);
      return json({ format: BACKUP_FORMAT, version: BACKUP_VERSION, exported_at: now.toISOString(), tables }, 200, {
        'content-disposition': `attachment; filename="yawmi-export-${now.toISOString().slice(0, 10)}.json"`,
      });
    } catch (e) {
      logFailure('export-data', 'failed', 500, e);
      return errorResponse(500, 'internal', 'تعذّر تصدير البيانات');
    }
  };
}
