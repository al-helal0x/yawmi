// OWNER: Member 2 — sections, tabs and the (+) menu (contracts/navigation_ui.md §1–2).
import { CalendarDays, CalendarRange, Target, NotebookPen, Repeat, MapPin, BookMarked, BedDouble, ChartColumn, ListChecks, Lightbulb, BookOpenText, CalendarPlus, CircleCheck, type LucideIcon } from 'lucide-react';
import { strings as s } from './strings';

export type SectionId = 'today' | 'schedule' | 'goals' | 'notebook';
export interface NavTab { to: string; label: string; icon: LucideIcon }
/** `tabs` is empty for a section that is a single page. */
export interface Section { id: SectionId; to: string; label: string; icon: LucideIcon; tabs: NavTab[] }

export const SECTIONS: Section[] = [
  { id: 'today', to: '/today', label: s.sections.today, icon: CalendarDays, tabs: [] },
  { id: 'schedule', to: '/week', label: s.sections.schedule, icon: CalendarRange, tabs: [
    { to: '/week', label: s.tabs.week, icon: CalendarRange },
    { to: '/routines', label: s.tabs.routines, icon: Repeat },
    { to: '/places', label: s.tabs.places, icon: MapPin }, // trips is phone-only
  ] },
  { id: 'goals', to: '/goals', label: s.sections.goals, icon: Target, tabs: [
    { to: '/goals', label: s.tabs.goals, icon: Target },
    { to: '/quran', label: s.tabs.quran, icon: BookMarked }, // includes /quran/today
    { to: '/sleep', label: s.tabs.sleep, icon: BedDouble },
    { to: '/reports', label: s.tabs.stats, icon: ChartColumn },
  ] },
  { id: 'notebook', to: '/tasks', label: s.sections.notebook, icon: NotebookPen, tabs: [
    { to: '/tasks', label: s.tabs.tasks, icon: ListChecks },
    { to: '/ideas', label: s.tabs.ideas, icon: Lightbulb },
    { to: '/journal', label: s.tabs.journal, icon: BookOpenText },
  ] },
];

/** Longest match on whole path segments; null for paths outside the four sections (e.g. /settings). */
function matchPath(path: string): { section: Section; to: string } | null {
  const clean = path.split(/[?#]/)[0];
  let best: { section: Section; to: string } | null = null;
  for (const section of SECTIONS) {
    for (const to of [section.to, ...section.tabs.map((t) => t.to)]) {
      if ((clean === to || clean.startsWith(`${to}/`)) && (!best || to.length > best.to.length)) best = { section, to };
    }
  }
  return best;
}

export const sectionFor = (path: string): SectionId | null => matchPath(path)?.section.id ?? null;
/** The tab (or single page) that owns the path. */
export const tabFor = (path: string): string | null => matchPath(path)?.to ?? null;

// Last tab visited per section — in memory only.
const lastTab = new Map<SectionId, string>();
export function rememberTab(path: string): void {
  const match = matchPath(path);
  if (match) lastTab.set(match.section.id, match.to);
}
export const sectionTarget = (section: Section): string => lastTab.get(section.id) ?? section.to;
export const resetTabMemory = (): void => lastTab.clear();

export type AddId = 'task' | 'idea' | 'event' | 'done' | 'journal';
/** `to: null` means the shell opens quick capture instead of navigating. */
export interface AddItem { id: AddId; label: string; icon: LucideIcon; to: string | null }

export const ADD_ITEMS: AddItem[] = [
  { id: 'task', label: s.add.task, icon: ListChecks, to: '/tasks?new=1' },
  { id: 'idea', label: s.add.idea, icon: Lightbulb, to: null },
  { id: 'event', label: s.add.event, icon: CalendarPlus, to: '/today?new=1' },
  { id: 'done', label: s.add.done, icon: CircleCheck, to: '/goals?new=1' },
  { id: 'journal', label: s.add.journal, icon: BookOpenText, to: '/journal?new=1' },
];
