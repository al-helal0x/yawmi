// OWNER: Member 2 — texts of the field-mode switch and of «حالة الاتصال» in the settings. Neutral wording only (checked by language.test.ts).
export const FIELD_SETTINGS = {
  title: 'الوضع الميداني',
  switchLabel: 'الوضع الميداني',
  hint: 'يسألك التطبيق في بطاقة «الآن والتالي» عمّا حدث فعلاً، فتتحدث الفراغات من الواقع. بلا إشعارات، وكل سؤال يمكن تخطّيه.',
  saved: 'حُفظ الإعداد',
  retry: 'لم يكتمل الحفظ، أعد المحاولة',
  remindersNote: 'على الويب لا تصل التنبيهات والمتصفح مغلق، فتظهر المهام ذات الموعد في قائمة «قادم» وفي بطاقة «الآن والتالي». التنبيهات على الهاتف.',
};

export const CONNECTION = {
  title: 'حالة الاتصال',
  status: { online: 'متصل', offline: 'غير متصل', trouble: 'يعيد المحاولة' },
  lastSuccess: (t: string) => `آخر اتصال ناجح: ${t}`,
  none: 'لا يوجد بعد',
  recent: (n: number) => `آخر ${n} طلبات تعذّرت`,
  noEvents: 'لا توجد طلبات متعذّرة',
  kind: { offline: 'غير متصل', auth: 'تسجيل الدخول', timeout: 'انتهت المهلة', remote_error: 'الخادم' },
  tryNow: 'جرّب الآن',
  copy: 'نسخ التشخيص',
  copied: 'نُسخ التشخيص',
  copyHint: 'النص لا يحوي بياناتك ولا رموز الدخول، فقط أنواع الطلبات وأسماء الجداول والرموز.',
  banner: 'تعذّر الاتصال، نعيد المحاولة',
};
