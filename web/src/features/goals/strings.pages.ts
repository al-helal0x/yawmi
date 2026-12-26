// Member 3 (phase 4, round E) — goals in pages: UI text. Neutral wording only (contract §10); scanned by the language test.
export const pagesStrings = {
  fUnit: 'الوحدة',
  unitMinutes: 'دقائق',
  unitPages: 'صفحات',
  unitBoth: 'الاثنان (دقائق وصفحات)',
  fTargetPages: 'الهدف الأسبوعي (صفحة)',
  targetPagesInvalid: 'أدخل عدداً صحيحاً غير سالب للصفحات',
  weekProgressPages: (done: number, target: number) => `هذا الأسبوع: ${done} من ${target} صفحة`,
  weekPagesNoTarget: (done: number) => `${done} صفحة هذا الأسبوع`,
  quickPages: 'صفحات (اختياري)',
  quickPagesInvalid: 'أدخل عدداً صحيحاً للصفحات أو اتركه فارغاً',
  quickSavedPages: (m: number, p: number) => `سُجّلت ${m} دقيقة و${p} صفحة`,
  aPages: 'الصفحات (اختياري)',
  pagesInvalid: 'الصفحات يجب أن تكون عدداً صحيحاً غير سالب',
  approxPages: (n: number) => `≈ ${n} صفحة`,
} as const;
