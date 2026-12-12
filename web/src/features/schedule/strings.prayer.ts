// OWNER: Member 2 — Arabic titles the Phase 4 engine puts on generated blocks and on «now and next».
import type { PrayerKey } from '@/shared/constants/phase4';

export const PRAYER_BLOCK_TITLES: Record<PrayerKey, string> = {
  fajr: 'صلاة الفجر', dhuhr: 'صلاة الظهر', asr: 'صلاة العصر', maghrib: 'صلاة المغرب', isha: 'صلاة العشاء',
};
export const MARGIN_TITLE = 'هامش';
