// OWNER: Member 2 (half B2) — Arabic strings for execution recording (§4), one-off trips and per-date exceptions.
// Separate from strings.ts / strings.routinesP3.ts so the halves never conflict.
export const occ = {
  trip: {
    from: 'من مكان',
    to: 'إلى مكان',
    noPlace: 'غير محدد',
    same: 'المكانان متطابقان، اختر مكانين مختلفين',
  },
  actions: {
    finishNow: 'انتهيت الآن',
    editTimes: 'تعديل الأوقات',
    skipDay: 'إلغاء هذا اليوم',
    dayOnly: 'تعديل هذا اليوم فقط',
    working: 'جارٍ الحفظ…',
  },
  modal: {
    timesTitle: 'الأوقات الفعلية',
    dayOnlyTitle: 'تعديل هذا اليوم فقط',
    timesHint: 'سجّل متى بدأت وانتهيت فعلاً. تبقى خطتك المحفوظة كما هي، ويُحسب المتوسط من هذه الأوقات.',
    dayOnlyHint: 'يغيّر وقت هذا الروتين في هذا التاريخ فقط، وبقية الأيام تبقى كما هي.',
    start: 'من',
    end: 'إلى',
    startOptional: 'من (اختياري)',
    nextDay: 'تنتهي الكتلة في اليوم التالي.',
    save: 'حفظ',
    saving: 'جارٍ الحفظ…',
    cancel: 'إلغاء',
  },
  errors: {
    not_scheduled: 'هذا الروتين لا يعمل في هذا اليوم.',
    bad_times: 'تحقق من الوقتين: النهاية يجب أن تكون بعد البداية.',
    save_failed: 'تعذّر الحفظ، حاول مرة أخرى.',
  },
  block: {
    actual: 'فعلي',
    plannedAverage: (planned: string, avg: string) => `المخطط ${planned} · المتوسط ${avg}`,
  },
} as const;
