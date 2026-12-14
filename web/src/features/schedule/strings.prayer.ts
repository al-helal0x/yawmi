// OWNER: Member 2 — Arabic titles the Phase 4 engine puts on generated blocks and on «now and next».
import type { PrayerKey } from '@/shared/constants/phase4';

export const PRAYER_BLOCK_TITLES: Record<PrayerKey, string> = {
  fajr: 'صلاة الفجر', dhuhr: 'صلاة الظهر', asr: 'صلاة العصر', maghrib: 'صلاة المغرب', isha: 'صلاة العشاء',
};
export const MARGIN_TITLE = 'هامش';

/** Now-and-next card (contract §8.1). */
export const NOW_CARD = {
  label: 'الآن والتالي',
  state: {
    prayer: 'الصلاة', gap: 'وقت فراغ', commute: 'في الطريق', margin: 'هامش', sleep: 'وقت النوم',
    before_window: 'قبل بداية اليوم', after_window: 'بعد نهاية اليوم',
  },
  next: (title: string, left: string) => `التالي: ${title} بعد ${left}`,
  free: (total: string, usable: string) => `الوقت المتاح: ${total}، الصالح منه: ${usable}`,
};
