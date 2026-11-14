// GENERATED from build/spec.py. DO NOT EDIT. Owner: Manager.

export const BlockKindValues = ['university', 'course', 'commute', 'prayer', 'sleep', 'free', 'work', 'other'] as const;
export type BlockKind = (typeof BlockKindValues)[number];
export const BlockKindLabelAr: Record<BlockKind, string> = { university: 'جامعة', course: 'كورس', commute: 'مواصلات', prayer: 'صلاة', sleep: 'نوم', free: 'فراغ', work: 'عمل', other: 'أخرى' };

export const StartModeValues = ['fixed', 'prayer_relative', 'after_previous'] as const;
export type StartMode = (typeof StartModeValues)[number];

export const EndModeValues = ['fixed', 'prayer_relative', 'duration'] as const;
export type EndMode = (typeof EndModeValues)[number];

export const PrayerNameValues = ['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha'] as const;
export type PrayerName = (typeof PrayerNameValues)[number];
export const PrayerNameLabelAr: Record<PrayerName, string> = { fajr: 'الفجر', sunrise: 'الشروق', dhuhr: 'الظهر', asr: 'العصر', maghrib: 'المغرب', isha: 'العشاء' };

export const PlaceKindValues = ['home', 'university', 'institute', 'work', 'other'] as const;
export type PlaceKind = (typeof PlaceKindValues)[number];
export const PlaceKindLabelAr: Record<PlaceKind, string> = { home: 'البيت', university: 'الجامعة', institute: 'المعهد', work: 'العمل', other: 'أخرى' };

export const EventStatusValues = ['planned', 'done', 'skipped'] as const;
export type EventStatus = (typeof EventStatusValues)[number];
export const EventStatusLabelAr: Record<EventStatus, string> = { planned: 'مخطط', done: 'منجز', skipped: 'متخطى' };

export const GoalDomainValues = ['reading', 'skill', 'quran', 'study', 'course', 'other'] as const;
export type GoalDomain = (typeof GoalDomainValues)[number];
export const GoalDomainLabelAr: Record<GoalDomain, string> = { reading: 'قراءة', skill: 'مهارة', quran: 'قرآن', study: 'دراسة', course: 'كورس', other: 'أخرى' };

export const ActivityStatusValues = ['planned', 'done', 'postponed'] as const;
export type ActivityStatus = (typeof ActivityStatusValues)[number];
export const ActivityStatusLabelAr: Record<ActivityStatus, string> = { planned: 'مخطط', done: 'منجز', postponed: 'مؤجل' };

export const IdeaKindValues = ['project', 'book', 'plan', 'skill', 'task', 'other'] as const;
export type IdeaKind = (typeof IdeaKindValues)[number];
export const IdeaKindLabelAr: Record<IdeaKind, string> = { project: 'مشروع', book: 'كتاب', plan: 'خطة', skill: 'مهارة', task: 'مهمة', other: 'أخرى' };

export const IdeaStatusValues = ['inbox', 'active', 'done', 'archived'] as const;
export type IdeaStatus = (typeof IdeaStatusValues)[number];
export const IdeaStatusLabelAr: Record<IdeaStatus, string> = { inbox: 'وارد', active: 'قيد العمل', done: 'منجز', archived: 'مؤرشف' };

export const IdeaSourceValues = ['typed', 'voice', 'share'] as const;
export type IdeaSource = (typeof IdeaSourceValues)[number];

export const TripSourceValues = ['auto', 'manual'] as const;
export type TripSource = (typeof TripSourceValues)[number];

export const SleepSourceValues = ['watch', 'manual'] as const;
export type SleepSource = (typeof SleepSourceValues)[number];

export const ThemePrefValues = ['light', 'dark', 'system'] as const;
export type ThemePref = (typeof ThemePrefValues)[number];

export const BLOCK_KIND_COLORS: Record<BlockKind, string> = { university: '#2563eb', course: '#7c3aed', commute: '#64748b', prayer: '#0f766e', sleep: '#334155', free: '#16a34a', work: '#ea580c', other: '#94a3b8' };
