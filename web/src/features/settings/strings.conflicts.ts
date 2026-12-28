export const CONFLICTS = {
  title: 'تعديلات تنتظر اختيارك',
  hint: 'تغيّر السجل على جهاز آخر قبل أن يصل تعديلك. لم يُحذف شيء؛ اختر ما يبقى.',
  banner: (n: number) => (n === 1 ? 'سجل واحد له نسختان' : `سجلات لها نسختان: ${n}`),
  open: 'اعرض',
  mine: 'نسختي',
  theirs: 'الأحدث',
  savedAt: (t: string) => `وقت الأحدث: ${t}`,
  failed: 'تعذّر الحفظ. تحقّق من الاتصال ثم أعد المحاولة.',
  empty: 'فارغ',
  deleted: 'محذوف',
  present: 'موجود',
  tables: {
    user_settings: 'الإعدادات', places: 'مكان', goals: 'هدف', routines: 'روتين', events: 'حدث', trips: 'رحلة', sleep_logs: 'نوم',
    activities: 'نشاط', journal_entries: 'يومية', ideas: 'فكرة أو مهمة', quran_segments: 'مقطع حفظ', quran_tests: 'اختبار حفظ',
    habits: 'عادة', habit_logs: 'سجل عادة', step_lists: 'خطوات روتين', step_logs: 'سجل خطوة',
  } as Record<string, string>,
  fields: {
    title: 'العنوان', name: 'الاسم', body: 'النص', note: 'ملاحظة', notes: 'ملاحظات', status: 'الحالة', priority: 'الأولوية',
    start_time: 'البداية', end_time: 'النهاية', starts_at: 'البداية', ends_at: 'النهاية', date: 'التاريخ', entry_date: 'التاريخ',
    duration_min: 'المدة (دقيقة)', value: 'القيمة', active: 'مفعّل', deleted_at: 'الحذف', mood: 'المزاج', energy: 'الطاقة',
  } as Record<string, string>,
};
