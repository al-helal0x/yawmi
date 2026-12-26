// OWNER: Member 2 — pure logic of the recitation session (contracts/quran_reader.md §4). No Quran text here.
import type { WardPlan } from './wardLogic';

export type ItemKind = 'near' | 'block' | 'prompts';
export interface SessionItem { id: string; kind: ItemKind }

/** Today's ward in the order of quran_ui.md §4: near, block, prompts. */
export function planQueue(plan: Pick<WardPlan, ItemKind>): SessionItem[] {
  const out: SessionItem[] = [];
  const seen = new Set<string>();
  for (const kind of ['near', 'block', 'prompts'] as const) {
    for (const id of plan[kind]) {
      if (!seen.has(id)) out.push({ id, kind });
      seen.add(id);
    }
  }
  return out;
}

/** `?surah=N`: every live segment of the surah, by first ayah, each as a full recitation. */
export function surahQueue(rows: { id: string; surah: number; ayah_from: number; deleted_at: string | null }[], surah: number): SessionItem[] {
  return rows.filter((r) => !r.deleted_at && r.surah === surah).sort((a, b) => a.ayah_from - b.ayah_from).map((r) => ({ id: r.id, kind: 'block' }));
}

export function parseSurah(text: string | null): number | null {
  if (!text || !/^\d{1,3}$/.test(text)) return null;
  const n = Number(text);
  return n >= 1 && n <= 114 ? n : null;
}

/** «أجّل»: to the end of the session. Nothing is written. */
export const postpone = (postponed: string[], id: string): string[] => [...postponed.filter((x) => x !== id), id];

export function orderQueue(queue: SessionItem[], postponed: string[]): SessionItem[] {
  const later = postponed.map((id) => queue.find((i) => i.id === id)).filter((i): i is SessionItem => !!i);
  return [...queue.filter((i) => !postponed.includes(i.id)), ...later];
}

export const toggleAyah = (marked: number[], ayah: number): number[] =>
  marked.includes(ayah) ? marked.filter((a) => a !== ayah) : [...marked, ayah].sort((a, b) => a - b);
