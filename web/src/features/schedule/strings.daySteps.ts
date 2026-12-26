// OWNER: Member 2 — Arabic strings of the day's steps and progress (contracts/today_v2.md §2).
export const DAY_STEPS = {
  title: 'روتينك',
  all: 'اعرض الكل',
  progress: (done: number, total: number) => `أنجزت ${done} من ${total}`,
  empty: 'لا خطوات في هذا اليوم.',
  status: { done: 'تم', now: 'الآن', upcoming: 'قادم', skipped: 'تخطيته' },
} as const;
