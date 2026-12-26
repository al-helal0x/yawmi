// OWNER: Member 2 — Arabic strings of «تأخرت» (contracts/today_v2.md §3; button and messages use the contract's wording).
export const LATE = {
  open: 'تأخرت',
  durationTitle: 'بكم دقيقة؟',
  minutes: (n: number) => `${n} د`,
  other: 'غيرها (1 – 180 دقيقة)',
  previewTitle: 'المعاينة',
  fixed: 'ثابت',
  flexible: 'مرن',
  toggle: (title: string) => `تبديل ثابت أو مرن: ${title}`,
  noFit: 'لم يبق لها وقت',
  nothing: 'لا تتغير أي كتلة.',
  apply: 'طبّق',
  close: 'إغلاق',
  applied: 'طُبّقت الأوقات الجديدة على اليوم.',
  undo: 'تراجع',
  applyFailed: 'تعذّر الحفظ، حاول مرة أخرى.',
  undoFailed: 'تعذّر التراجع، حاول مرة أخرى.',
} as const;
