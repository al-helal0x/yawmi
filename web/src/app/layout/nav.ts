// OWNER: Member 2 — navigation items, in the order of contracts/routes.md ("التنقل — الويب").
import { CalendarDays, CalendarRange, Lightbulb, ListChecks, Target, BookOpenText, ChartColumn, BookMarked, MapPin, BedDouble, Settings, type LucideIcon } from 'lucide-react';

export interface NavItem { to: string; label: string; icon: LucideIcon }

export const NAV_ITEMS: NavItem[] = [
  { to: '/today', label: 'اليوم', icon: CalendarDays },
  { to: '/week', label: 'الأسبوع', icon: CalendarRange },
  { to: '/ideas', label: 'الأفكار', icon: Lightbulb },
  { to: '/goals', label: 'الأهداف', icon: Target },
  { to: '/tasks', label: 'المهام', icon: ListChecks }, // built by Member 3 (features/ideas/routes.tsx)
  { to: '/quran', label: 'القرآن', icon: BookMarked },   // «محفوظي»; the daily part is /quran/today (features/quran/ward)
  { to: '/journal', label: 'اليوميات', icon: BookOpenText },
  { to: '/reports', label: 'التقارير', icon: ChartColumn },
  { to: '/places', label: 'الأماكن', icon: MapPin },
  { to: '/sleep', label: 'النوم', icon: BedDouble },
  { to: '/settings', label: 'الإعدادات', icon: Settings },
];

/** Bottom bar shows the first PRIMARY_COUNT items; the rest live under «المزيد». */
export const PRIMARY_COUNT = 4;
export const PRIMARY_ITEMS = NAV_ITEMS.slice(0, PRIMARY_COUNT);
export const MORE_ITEMS = NAV_ITEMS.slice(PRIMARY_COUNT);
