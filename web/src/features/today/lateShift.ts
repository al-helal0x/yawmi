// Member 3 (round I, 3-a) — «تأخرت» (contracts/today_v2.md §3 and §6). Pure; judged by contracts/test_vectors/late_shift.json.
// Mirrors tools/late_reference.py. All values are integer minutes of the day; the caller decides which blocks are fixed.

export interface LateBlock { id: string; start: number; end: number; fixed: boolean; status: string }
export interface LateChange { id: string; start: number; end: number }
export interface LateShiftResult { changes: LateChange[]; noFit: string[] }

const MIN_LEN = 10;
const DAY_END = 24 * 60;

export function lateShift(blocks: readonly LateBlock[], now: number, delay: number): LateShiftResult {
  // Only planned blocks that are running or still ahead take part.
  const live = blocks
    .filter((b) => b.status === 'planned' && b.end > now)
    .sort((a, b) => a.start - b.start || (a.id < b.id ? -1 : a.id > b.id ? 1 : 0));
  const walls = live.filter((b) => b.fixed).map((b) => b.start);
  const changes: LateChange[] = [];
  const noFit: string[] = [];
  let cursor = 0;
  let first = true;

  for (const b of live) {
    if (b.fixed) {
      cursor = Math.max(cursor, b.end);
      continue;
    }
    // Only the first flexible block takes the delay; later ones move only if pushed, so gaps absorb it.
    const start = Math.max(b.start + (first ? delay : 0), cursor);
    first = false;
    const wall = Math.min(DAY_END, ...walls.filter((w) => w >= b.start));
    const end = Math.min(start + b.end - b.start, wall);
    if (end - start < MIN_LEN) {
      noFit.push(b.id);
      continue;
    }
    if (start !== b.start || end !== b.end) changes.push({ id: b.id, start, end });
    cursor = end;
  }
  return { changes, noFit };
}
