// weekly-report: POST { week_start } → تقرير أسبوعي. العقد: contracts/edge_functions.md
import { errorResponse, json, preflight, type Authenticator } from '../_shared/http.ts';
import { logFailure } from '../_shared/log.ts';
import { buildReport, fetchWindow, isRealDate, type ReportData } from './report.ts';

export interface ReportStore {
  /** يجلب بيانات المستخدم (غير المحذوفة) ضمن النافذة المبسّطة ومنطقته الزمنية. */
  load(userId: string, window: { fromIso: string; toIso: string }, weekStart: string): Promise<ReportData>;
}

export interface ReportDeps<C> {
  authenticate: Authenticator<C>;
  storeFor: (ctx: C) => ReportStore;
}

export function createHandler<C>(deps: ReportDeps<C>): (req: Request) => Promise<Response> {
  return async (req: Request): Promise<Response> => {
    const pre = preflight(req);
    if (pre) return pre;
    if (req.method !== 'POST' && req.method !== 'GET') {
      return errorResponse(405, 'method_not_allowed', 'استخدم POST');
    }

    const auth = await deps.authenticate(req);
    if (auth instanceof Response) return auth;

    let weekStart: unknown;
    if (req.method === 'GET') {
      weekStart = new URL(req.url).searchParams.get('week_start');
    } else {
      try {
        weekStart = ((await req.json()) as { week_start?: unknown } | null)?.week_start;
      } catch {
        return errorResponse(400, 'bad_request', 'الجسم ليس JSON صالحاً');
      }
    }
    if (typeof weekStart !== 'string' || !isRealDate(weekStart)) {
      return errorResponse(400, 'bad_request', 'week_start مطلوب بصيغة YYYY-MM-DD');
    }

    try {
      const data = await deps.storeFor(auth.ctx).load(auth.userId, fetchWindow(weekStart), weekStart);
      return json(buildReport(weekStart, data));
    } catch (e) {
      logFailure('weekly-report', 'failed', 500, e);
      return errorResponse(500, 'internal', 'تعذّر إنشاء التقرير');
    }
  };
}
