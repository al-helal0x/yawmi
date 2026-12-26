// OWNER: Member 2 — Arabic strings of the now-card actions (contracts/today_v2.md §1).
export const NOW_ACTIONS = {
  done: 'تم',
  skip: 'تخطَّ',
  undo: 'تراجع',
  doneMsg: (title: string) => `سُجّل «${title}» منجزاً.`,
  skippedMsg: (title: string) => `تخطّيت «${title}» لهذا اليوم.`,
  undoFailed: 'تعذّر التراجع، حاول مرة أخرى.',
} as const;
