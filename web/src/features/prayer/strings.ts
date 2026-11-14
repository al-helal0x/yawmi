// OWNER: Member 2 — Arabic strings for prayer times.
import type { PrayerName } from '@/shared/types/enums';

export const strings = {
  title: 'أوقات الصلاة',
  next: 'الصلاة القادمة',
  inDuration: (d: string) => `بعد ${d}`,
  tomorrow: 'غداً',
  now: 'الآن',
  loading: 'جارٍ تحميل أوقات الصلاة…',
  unavailable: 'تعذّر جلب أوقات الصلاة. تحقق من الاتصال وموقعك في الإعدادات.',
  sunrise: 'الشروق',
  prayers: ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'] as PrayerName[],
  location: (city: string) => `حسب موقع: ${city}`,
} as const;
