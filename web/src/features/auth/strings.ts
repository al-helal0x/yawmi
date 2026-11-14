// OWNER: Member 2 — Arabic strings for login / sign-up.
export const strings = {
  appName: 'يومي',
  tagline: 'نظّم يومك حول الصلاة، واستثمر كل فراغ.',
  signInTitle: 'تسجيل الدخول',
  signUpTitle: 'إنشاء حساب',
  email: 'البريد الإلكتروني',
  password: 'كلمة المرور',
  passwordHint: '6 أحرف على الأقل',
  signIn: 'دخول',
  signUp: 'إنشاء الحساب',
  working: 'لحظة…',
  toSignUp: 'ليس لديك حساب؟ أنشئ حساباً',
  toSignIn: 'لديك حساب؟ سجّل الدخول',
  checkEmail: 'أرسلنا لك رسالة تأكيد. افتح بريدك ثم سجّل الدخول.',
  demoTitle: 'وضع العرض',
  demoBody: 'لا حاجة لتسجيل الدخول في وضع العرض، فالبيانات في الذاكرة فقط.',
  demoGo: 'ادخل إلى التطبيق',
  required: 'أدخل البريد وكلمة المرور',
  shortPassword: 'كلمة المرور يجب ألا تقل عن 6 أحرف',
  errors: {
    invalid: 'البريد أو كلمة المرور غير صحيحة',
    exists: 'هذا البريد مسجّل مسبقاً، سجّل الدخول بدلاً من ذلك',
    unconfirmed: 'لم يتم تأكيد بريدك بعد، افتح رسالة التأكيد',
    weak: 'كلمة المرور ضعيفة، اختر كلمة أقوى',
    network: 'تعذّر الاتصال بالخادم، تحقق من الإنترنت',
    rate: 'محاولات كثيرة، انتظر قليلاً ثم حاول مجدداً',
    unknown: 'حدث خطأ غير متوقع، حاول مرة أخرى',
  },
  loading: 'جارٍ التحميل…',
} as const;

/** Maps Supabase auth errors to Arabic. Never leaks raw English messages to the UI. */
export function authErrorMessage(e: unknown): string {
  const msg = (e instanceof Error ? e.message : String(e ?? '')).toLowerCase();
  const E = strings.errors;
  if (msg.includes('invalid login') || msg.includes('invalid credentials')) return E.invalid;
  if (msg.includes('already registered') || msg.includes('already been registered') || msg.includes('user already')) return E.exists;
  if (msg.includes('not confirmed') || msg.includes('email_not_confirmed')) return E.unconfirmed;
  if (msg.includes('password') && (msg.includes('weak') || msg.includes('at least') || msg.includes('short'))) return E.weak;
  if (msg.includes('rate limit') || msg.includes('too many')) return E.rate;
  if (msg.includes('fetch') || msg.includes('network') || msg.includes('failed to')) return E.network;
  return E.unknown;
}
