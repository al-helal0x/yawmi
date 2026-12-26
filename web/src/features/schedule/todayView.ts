// OWNER: Member 2 — pure logic of the short «اليوم» view (contracts/navigation_ui.md §2–3).
import type { TimelineItem } from './engine/buildDay';

/** The current block or gap (or the next one) and the three after it. */
export const REST_COUNT = 4;

export function restOfDay(items: TimelineItem[], now: Date, count = REST_COUNT): TimelineItem[] {
  return items.filter((i) => new Date(i.type === 'block' ? i.block.end : i.gap.end).getTime() > now.getTime()).slice(0, count);
}

/** For `?new=1`: the parameters without `new`, or null when there is nothing to open. */
export function consumeNewParam(params: URLSearchParams): URLSearchParams | null {
  if (params.get('new') !== '1') return null;
  const next = new URLSearchParams(params);
  next.delete('new');
  return next;
}
