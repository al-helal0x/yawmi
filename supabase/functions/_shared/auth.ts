// استخراج المستخدم من JWT + عميل Supabase بصلاحيات المستخدم (RLS تعمل) + CORS.
// لا نستخدم service_role إطلاقاً: كل قراءة/كتابة تمرّ عبر RLS باسم المستخدم نفسه.
import { createClient, type SupabaseClient } from 'npm:@supabase/supabase-js@2';
import { errorResponse, type Authed } from './http.ts';
import { resolveApiKey, type EnvGetter } from './keys.ts';

export { corsHeaders, errorResponse, json, preflight } from './http.ts';
export type { Authed, Authenticator } from './http.ts';
export { resolveApiKey } from './keys.ts';

/** اعتماديات قابلة للحقن لأغراض الاختبار؛ الافتراضي هو بيئة Deno وعميل supabase-js الحقيقي. */
export interface AuthDeps {
  getEnv?: EnvGetter;
  makeClient?: typeof createClient;
}

/** يتحقق من ترويسة Authorization: Bearer <jwt> ويعيد المستخدم وعميلاً يعمل بصلاحياته، أو استجابة خطأ 401/500. */
export async function authenticate(req: Request, deps: AuthDeps = {}): Promise<Authed<SupabaseClient> | Response> {
  const getEnv: EnvGetter = deps.getEnv ?? ((name) => Deno.env.get(name));
  const make = deps.makeClient ?? createClient;

  const url = getEnv('SUPABASE_URL');
  // SUPABASE_ANON_KEY (legacy) أولاً، وإلا مفتاح SUPABASE_PUBLISHABLE_KEYS للمشاريع الجديدة (انظر keys.ts)
  const apiKey = resolveApiKey(getEnv);
  if (!url || !apiKey) {
    return errorResponse(500, 'server_misconfigured', 'SUPABASE_URL / SUPABASE_ANON_KEY (أو SUPABASE_PUBLISHABLE_KEYS) غير مضبوطين');
  }

  const header = req.headers.get('Authorization') ?? '';
  const match = header.match(/^Bearer\s+(.+)$/i);
  if (!match) return errorResponse(401, 'unauthorized', 'مطلوب Authorization: Bearer <jwt>');

  const client = make(url, apiKey, {
    global: { headers: { Authorization: header } },
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data, error } = await client.auth.getUser(match[1]);
  if (error || !data.user) return errorResponse(401, 'unauthorized', 'رمز الدخول غير صالح أو منتهٍ');

  return { userId: data.user.id, ctx: client };
}
