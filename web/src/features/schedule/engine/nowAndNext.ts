// OWNER: Member 2 — rule N «now and next» (contracts/phase4_prayer.md §5, ported from tools/phase4_reference.py). Pure.
import { MIN_GAP_MIN } from '@/shared/constants/phase4';
import type { UserSettings } from '@/shared/types/entities';
import type { BlockKind } from '@/shared/types/enums';
import { MARGIN_TITLE } from '../strings.prayer';
import { marginSpans } from './margins';
import type { EngineBlock } from './types';

export type CurrentType = 'event' | 'prayer' | 'gap' | 'commute' | 'margin' | 'sleep' | 'before_window' | 'after_window';
/** Same shape as contracts/test_vectors/now_and_next.json; times are local 'HH:MM'. */
export interface NowAndNext {
  current: { type: CurrentType; title?: string; start?: string; end?: string };
  next: { title: string; start: string; minutes_left: number } | null;
  suggestion: { from: string; to: string; minutes: number; usable_min: number } | null;
}

type SegKind = BlockKind | 'margin';
interface Owner { key: string; kind: SegKind; title: string }
interface Run { owner: Owner | null; start: number; end: number }   // epoch minutes

const MIN_MS = 60000;
const toMin = (d: string | Date) => Math.round((d instanceof Date ? d.getTime() : Date.parse(d)) / MIN_MS);
const hhmm = (min: number) => {
  const d = new Date(min * MIN_MS);
  return `${String(d.getHours()).padStart(2, '0')}:${String(d.getMinutes()).padStart(2, '0')}`;
};
const typeOf = (k: SegKind): CurrentType => (k === 'prayer' || k === 'commute' || k === 'margin' || k === 'sleep' ? k : 'event');

/** `day` is the result of `buildDay` for the local day of `now`. */
export function nowAndNext(
  day: { blocks: EngineBlock[]; dayStart: Date; dayEnd: Date },
  now: Date,
  settings: Pick<UserSettings, 'safety_margin_pct'> & Partial<Pick<UserSettings, 'trip_margin_min'>>,
): NowAndNext {
  const ws = toMin(day.dayStart), we = Math.max(ws, toMin(day.dayEnd));
  const owner: (Owner | null)[] = new Array(we - ws).fill(null);
  const take = (from: number, to: number, o: Owner) => {
    for (let m = Math.max(from, ws); m < Math.min(to, we); m++) if (!owner[m - ws]) owner[m - ws] = o;
  };
  const ordered = [...day.blocks].sort((a, b) => toMin(a.start) - toMin(b.start));
  ordered.forEach((b, i) => {
    if (b.source !== 'generated') take(toMin(b.start), toMin(b.end), { key: `x${i}`, kind: b.kind, title: b.title });
  });
  // As in the reference, all generated blocks share one key: touching ones read as a single segment.
  for (const b of ordered) if (b.source === 'generated') take(toMin(b.start), toMin(b.end), { key: 'gen', kind: b.kind, title: b.title });
  for (const s of marginSpans(day.blocks, settings)) take(toMin(s.start), toMin(s.end), { key: 'margin', kind: 'margin', title: MARGIN_TITLE });

  const runs: Run[] = [];
  owner.forEach((o, i) => {
    const last = runs[runs.length - 1];
    if (last && last.owner?.key === o?.key) last.end = ws + i + 1;
    else runs.push({ owner: o, start: ws + i, end: ws + i + 1 });
  });

  const sec = Math.floor(now.getTime() / 1000);
  const here = runs.find((r) => r.start * 60 <= sec && sec < r.end * 60);

  let current: NowAndNext['current'];
  if (sec < ws * 60) current = { type: 'before_window' };
  else if (sec >= we * 60 || !here) current = { type: 'after_window' };
  else if (!here.owner) current = { type: 'gap' };
  else current = { type: typeOf(here.owner.kind), title: here.owner.title, start: hhmm(here.start), end: hhmm(here.end) };

  const upcoming = runs.find((r) => r.owner && r.owner.kind !== 'margin' && r.start * 60 > sec);
  const next = upcoming?.owner
    ? { title: upcoming.owner.title, start: hhmm(upcoming.start), minutes_left: Math.floor((upcoming.start * 60 - sec + 59) / 60) }
    : null;

  const suggest = (from: number, to: number, minutes: number) => ({
    from: hhmm(from), to: hhmm(to), minutes,
    usable_min: Math.floor((minutes * (100 - settings.safety_margin_pct)) / 100),
  });
  let suggestion: NowAndNext['suggestion'] = null;
  if (current.type !== 'commute') {
    if (current.type === 'gap' && here) {
      const rest = Math.floor((here.end * 60 - sec) / 60);
      if (rest >= MIN_GAP_MIN) suggestion = suggest(Math.floor(sec / 60), here.end, rest);
    }
    if (!suggestion) {
      const g = runs.find((r) => !r.owner && r.start * 60 > sec && r.end - r.start >= MIN_GAP_MIN);
      if (g) suggestion = suggest(g.start, g.end, g.end - g.start);
    }
  }
  return { current, next, suggestion };
}
