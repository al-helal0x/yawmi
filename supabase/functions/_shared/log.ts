// سجلات الدوال: اسم الدالة والنتيجة ورمز الحالة ورمز الخطأ فقط.
// لا يُمرَّر كائن الخطأ ولا رسالته إلى console إطلاقاً: رسالة fetch تحمل رابط Aladhan (وفيه الإحداثيات)،
// ورسائل القاعدة قد تحمل قيم الصف (معرّف المستخدم، البريد، الموقع).

/** رمز SQLSTATE (مثل 42501) أو رمز PostgREST (مثل PGRST204)؛ أي شيء آخر يُهمَل. */
const SAFE_CODE = /^(?:[0-9A-Z]{5}|PGRST[0-9X]{1,3})$/;

export function errorCode(e: unknown): string | null {
  const code = (e as { code?: unknown } | null | undefined)?.code;
  return typeof code === 'string' && SAFE_CODE.test(code) ? code : null;
}

/** مثال: `prayer-times: save_failed status=500 code=42501` */
export function logFailure(fn: string, outcome: string, status: number | null, error?: unknown): void {
  const parts = [`${fn}: ${outcome}`];
  if (status !== null) parts.push(`status=${status}`);
  const code = errorCode(error);
  if (code) parts.push(`code=${code}`);
  console.error(parts.join(' '));
}
