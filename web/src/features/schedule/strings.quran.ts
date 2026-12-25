// OWNER: Member 2 — the Quran card of the day page (contract quran_ui.md §5). Numbers only, neutral wording.
export const QURAN_CARD = {
  title: 'ورد القرآن',
  addCta: 'أضف محفوظك',
  open: 'افتح ورد اليوم',
  counts: (near: number, block: number, prompts: number) => {
    const parts = [near > 0 ? `القريبة ${near}` : '', block > 0 ? `الكتلة ${block}` : '', prompts > 0 ? `مواضع ${prompts}` : ''].filter(Boolean);
    return parts.join(' · ');
  },
  progress: (done: number, total: number) => `أُنجز ${done} من ${total}`,
  nothing: 'لا شيء في ورد اليوم.',
};
