// Member 3 (phase 4) — mosque mark of a place (`places.prayer_venue`). Independent of `places.kind`.
import type { Place } from '@/shared/types/entities';
import { strings as s } from './strings';

export const MOSQUE_VALUES = ['mosque_home', 'mosque_campus', 'mosque_travel'] as const;
export type MosqueMark = (typeof MOSQUE_VALUES)[number];

/** Select value of "no mark" (a select cannot hold null). */
export const NO_MARK = '';

export const MOSQUE_OPTIONS: { value: string; label: string }[] = [
  { value: NO_MARK, label: s.mosqueNone },
  { value: 'mosque_home', label: s.mosqueHome },
  { value: 'mosque_campus', label: s.mosqueCampus },
  { value: 'mosque_travel', label: s.mosqueTravel },
];

/** Stored value -> select value (unknown or null -> no mark). */
export function mosqueToSelect(v: Place['prayer_venue'] | undefined): string {
  return (MOSQUE_VALUES as readonly string[]).includes(v ?? '') ? (v as string) : NO_MARK;
}

/** Select value -> stored value (no mark -> null). */
export function mosqueFromSelect(v: string): MosqueMark | null {
  return (MOSQUE_VALUES as readonly string[]).includes(v) ? (v as MosqueMark) : null;
}
