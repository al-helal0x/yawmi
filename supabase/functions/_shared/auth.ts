// استخراج المستخدم من JWT + عميل Supabase بصلاحيات المستخدم (RLS تعمل) + CORS.
// لا نستخدم service_role إطلاقاً: كل قراءة/كتابة تمرّ عبر RLS باسم المستخدم نفسه.
import { createClient, type SupabaseClient } from 'npm:@supabase/supabase-js@2';
import { errorResponse, type Authed } from './http.ts';

export { corsHeaders, errorResponse, json, preflight } from './http.ts';
export type { Authed, Authenticator } from './http.ts';

/** يتحقق من ترويسة Authorization: Bearer <jwt> ويعيد المستخدم وعميلاً يعمل بصلاحياته، أو استجابة خطأ 401/500. */
export async function authenticate(req: Request): Promise<Authed<SupabaseClient> | Response> {
  const url = Deno.env.get('SUPABASE_URL');
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY');
  if (!url || !anonKey) {
    return errorResponse(500, 'server_misconfigured', 'SUPABASE_URL / SUPABASE_ANON_KEY غير مضبوطين');
  }

  const header = req.headers.get('Authorization') ?? '';
  const match = header.match(/^Bearer\s+(.+)$/i);
  if (!match) return errorResponse(401, 'unauthorized', 'مطلوب Authorization: Bearer <jwt>');

  const client = createClient(url, anonKey, {
    global: { headers: { Authorization: header } },
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data, error } = await client.auth.getUser(match[1]);
  if (error || !data.user) return errorResponse(401, 'unauthorized', 'رمز الدخول غير صالح أو منتهٍ');

  return { userId: data.user.id, ctx: client };
}
