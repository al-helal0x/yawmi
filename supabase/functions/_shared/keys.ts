// قراءة مفتاح API العام للدوال (بلا اعتماديات خارجية كي يُختبر مباشرة).
//   1) SUPABASE_ANON_KEY — المفتاح القديم (legacy). إن وُجد يُستعمل كما هو: الحالة الحالية لا تتغير إطلاقاً.
//   2) وإلا SUPABASE_PUBLISHABLE_KEYS — قاموس JSON تحقنه Supabase في المشاريع الجديدة، مثل {"default":"sb_publishable_..."}.
//      يُفضَّل المفتاح "default"، وإلا أول قيمة نصية غير فارغة.
// أي شكل غير متوقع (JSON معطوب، مصفوفة، قيم غير نصية) يُعامل كغياب المفتاح ولا يرمي استثناءً.

export type EnvGetter = (name: string) => string | undefined;

export function resolveApiKey(getEnv: EnvGetter): string | undefined {
  const legacy = getEnv('SUPABASE_ANON_KEY');
  if (legacy) return legacy;

  const raw = getEnv('SUPABASE_PUBLISHABLE_KEYS');
  if (!raw) return undefined;

  let parsed: unknown;
  try {
    parsed = JSON.parse(raw);
  } catch {
    // احتياط: مفتاح مفرد غير مغلَّف بـ JSON
    return raw.startsWith('sb_publishable_') ? raw.trim() : undefined;
  }
  if (typeof parsed === 'string') return parsed.startsWith('sb_publishable_') ? parsed : undefined;
  if (typeof parsed !== 'object' || parsed === null || Array.isArray(parsed)) return undefined;

  const dict = parsed as Record<string, unknown>;
  const preferred = dict['default'];
  if (typeof preferred === 'string' && preferred !== '') return preferred;
  for (const value of Object.values(dict)) {
    if (typeof value === 'string' && value !== '') return value;
  }
  return undefined;
}
