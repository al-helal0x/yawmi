// أدوات HTTP مشتركة (بلا اعتماديات خارجية كي تُختبر بسهولة): CORS + JSON + أخطاء موحّدة.

export const corsHeaders: Record<string, string> = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  'Access-Control-Expose-Headers': 'x-cache',
};

export function json(body: unknown, status = 200, extraHeaders: Record<string, string> = {}): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'content-type': 'application/json; charset=utf-8', ...extraHeaders },
  });
}

/** شكل الخطأ الموحّد: { error: "<code>", message: "..." } */
export function errorResponse(status: number, code: string, message: string): Response {
  return json({ error: code, message }, status);
}

/** يعيد استجابة لطلب OPTIONS (CORS preflight) أو null إن لم يكن كذلك. */
export function preflight(req: Request): Response | null {
  return req.method === 'OPTIONS' ? new Response('ok', { status: 200, headers: corsHeaders }) : null;
}

/** نتيجة المصادقة: معرّف المستخدم + سياق خاص بالتنفيذ (عميل Supabase بصلاحيات المستخدم). */
export interface Authed<C = unknown> {
  userId: string;
  ctx: C;
}

export type Authenticator<C = unknown> = (req: Request) => Promise<Authed<C> | Response>;
