// OWNER: Member 2 — pure logic of «ورد اليوم» (contract quran_ui.md §4): the adapter to the engine, the list that stays put during the day,
// the rows a recitation writes, and the labels. NUMBERS ONLY. The engine and `ranges` are used, never copied.
import type { QuranSegmentRow, QuranTestRow } from '@/shared/types/entities';
import { planDay, type DayPlan, type PausedReason, type QuranSettings, type QuranTest, type Segment, type StartResult } from '../engine/quranEngine';
import { WARD } from './strings';

const START_VALUES: StartResult[] = ['direct', 'cued', 'none'];

/** Live segments only. */
export function toEngineSegments(rows: QuranSegmentRow[]): Segment[] {
  return rows.filter((r) => !r.deleted_at).map((r) => ({
    id: r.id, surah: r.surah, page: r.page, ayah_from: r.ayah_from, halves: r.halves, rating10: r.rating10, memorized_on: r.memorized_on, is_new: r.is_new,
  }));
}

/** Live tests of a segment (`segment_id` not null). `at` is normalised because the engine compares it as text. */
export function toEngineTests(rows: QuranTestRow[]): QuranTest[] {
  const out: QuranTest[] = [];
  for (const r of rows) {
    if (r.deleted_at || !r.segment_id) continue;
    const t = new Date(r.at).getTime();
    if (!Number.isFinite(t)) continue;
    out.push({
      id: r.id, segment: r.segment_id, tested_on: r.tested_on, at: new Date(t).toISOString(), errors: r.errors,
      start: r.start !== null && (START_VALUES as string[]).includes(r.start) ? (r.start as StartResult) : null, other: !!r.other,
    });
  }
  return out;
}

export interface WardPlan {
  mode: DayPlan['mode']; near: string[]; block: string[]; prompts: string[];
  new_allowed: boolean; new_paused_reason: PausedReason | null;
}

/**
 * near / block / prompts / mode come from the tests dated BEFORE today, so the list does not change after each recording;
 * new_allowed / new_paused_reason come from ALL tests, so a stumble today pauses new memorisation at once.
 */
export function wardPlan(segments: Segment[], tests: QuranTest[], today: string, settings: Partial<QuranSettings> | null | undefined): WardPlan {
  const stable = planDay(segments, tests.filter((t) => t.tested_on < today), today, settings);
  const live = planDay(segments, tests, today, settings);
  return { mode: stable.mode, near: stable.near, block: stable.block, prompts: stable.prompts, new_allowed: live.new_allowed, new_paused_reason: live.new_paused_reason };
}

/** Segments that already have a test dated today: marked done, they keep their place. */
export const doneToday = (tests: QuranTest[], today: string): Set<string> => new Set(tests.filter((t) => t.tested_on === today).map((t) => t.segment));

export interface WardCounts { near: number; block: number; prompts: number; total: number; done: number }
export function wardCounts(plan: WardPlan, done: ReadonlySet<string>): WardCounts {
  const all = [...plan.near, ...plan.block, ...plan.prompts];
  return { near: plan.near.length, block: plan.block.length, prompts: plan.prompts.length, total: all.length, done: all.filter((id) => done.has(id)).length };
}

// ---- recitation input ----
/** 0..98 as typed; anything else (empty, decimal, negative, 99+) is not accepted here (99 has its own button). */
export function parseErrors(text: string): number | null {
  const t = text.trim();
  if (!/^\d{1,2}$/.test(t)) return null;
  const n = Number(t);
  return n >= 0 && n <= 98 ? n : null;
}

/** «5, 7» → [5, 7]: whole numbers inside the segment's ayat, unique, ascending. null when something is outside or unreadable. */
export function parseErrorAyat(text: string, from: number, to: number): number[] | null {
  const parts = text.split(/[,،\s]+/).filter(Boolean);
  const out = new Set<number>();
  for (const p of parts) {
    if (!/^\d{1,3}$/.test(p)) return null;
    const n = Number(p);
    if (n < from || n > to) return null;
    out.add(n);
  }
  return [...out].sort((a, b) => a - b);
}

export type TestPayload = Pick<QuranTestRow, 'segment_id' | 'tested_on' | 'at' | 'errors' | 'start' | 'other' | 'error_ayat'>;
/** Append-only: every recording is a NEW row. */
export function blockTest(segmentId: string, errors: number, today: string, now: Date, opt: { other?: boolean; errorAyat?: number[] } = {}): TestPayload {
  return { segment_id: segmentId, tested_on: today, at: now.toISOString(), errors, start: null, other: !!opt.other, error_ayat: opt.errorAyat ?? [] };
}
export function promptTest(segmentId: string, start: StartResult, today: string, now: Date, opt: { other?: boolean } = {}): TestPayload {
  return { segment_id: segmentId, tested_on: today, at: now.toISOString(), errors: null, start, other: !!opt.other, error_ayat: [] };
}
export const CANNOT_CONTINUE = 99;

// ---- labels ----
const surahName = (names: readonly string[], s: number) => names[s - 1] ?? String(s);
export const segmentLabel = (g: Pick<Segment, 'surah' | 'page' | 'halves'> & { ayah_to: number; ayah_from: number }, names: readonly string[]): string =>
  WARD.segment(surahName(names, g.surah), g.ayah_from, g.ayah_to, g.page, g.halves);
/** A prompt shows only the surah and the first ayah (and the page number). */
export const promptLabel = (g: Pick<Segment, 'surah' | 'page' | 'ayah_from'>, names: readonly string[]): string => WARD.prompt(surahName(names, g.surah), g.ayah_from, g.page);
