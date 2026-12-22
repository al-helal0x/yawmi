// Member 3 (phase 4, round E) — report strings for goals counted in pages. Neutral wording only (contract §10).
export const pagesStrings = {
  title: 'الصفحات هذا الأسبوع',
  desc: 'الصفحات المسجّلة لكل هدف بجانب الدقائق',
  pagesOf: (done: number, target: number) => `${done}/${target} صفحة`,
  pagesDone: (done: number) => `${done} صفحة`,
  noPagesTarget: 'بلا هدف صفحات',
} as const;
