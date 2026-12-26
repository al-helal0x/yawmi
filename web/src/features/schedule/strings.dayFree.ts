// OWNER: Member 2 — Arabic strings of the today/tomorrow tasks (§4) and «ماذا أفعل؟» (§5).
export const DAY_TASKS = {
  doneLabel: 'تم',
  earlyLabel: 'تم مسبقاً',
  title: 'المهام',
  today: 'اليوم',
  tomorrow: 'غداً',
  other: 'يوم آخر',
  pick: 'اختر يوماً',
  prev: 'اليوم السابق',
  next: 'اليوم التالي',
  add: '+ مهمة',
  empty: { today: 'لا مهام لليوم.', tomorrow: 'لا مهام لغد.', other: 'لا مهام لهذا اليوم.' },
  tick: (t: string) => `إنجاز: ${t}`,
  untick: (t: string) => `إلغاء إنجاز: ${t}`,
  failed: 'تعذّر الحفظ، حاول مرة أخرى.',
} as const;

export const WHAT_NOW = {
  open: (n: number) => `ماذا أفعل في ${n} دقيقة؟`,
  title: 'ماذا أفعل؟',
  quran: 'ورد القرآن المتبقي',
  rest: 'سأرتاح',
  running: 'المؤقت يعمل الآن.',
  close: 'إغلاق',
} as const;
