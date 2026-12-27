// Member 3 (round N) — what one pointer press on the page means (contracts/mushaf.md §3).

export type Gesture = 'next' | 'prev' | 'tap' | null;

const SWIPE_PX = 50;
const TAP_PX = 10;
/** a still press this long opens the ayah options */
export const TAP_MS = 500;

/** Swipe to the right = next page, as in a mushaf. A long or wandering press is nothing. */
export function classifyGesture(dx: number, dy: number, ms: number): Gesture {
  if (Math.abs(dx) >= SWIPE_PX && Math.abs(dx) > Math.abs(dy)) return dx > 0 ? 'next' : 'prev';
  if (Math.abs(dx) <= TAP_PX && Math.abs(dy) <= TAP_PX && ms < TAP_MS) return 'tap';
  return null;
}
