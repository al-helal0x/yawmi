// OWNER: Member 2 — texts of the now-and-next card (contract §8.1). Pure.
import type { NowAndNext } from './engine/nowAndNext';
import { formatDuration } from './format';
import { NOW_CARD } from './strings.prayer';

export interface NowView { state: string; next: string | null; suggestion: string | null }

export function nowAndNextView({ current, next, suggestion }: NowAndNext): NowView {
  return {
    state: current.type === 'event' ? (current.title ?? '') : NOW_CARD.state[current.type],
    next: next ? NOW_CARD.next(next.title, formatDuration(next.minutes_left, { genitive: true })) : null,
    suggestion: suggestion ? NOW_CARD.free(formatDuration(suggestion.minutes), formatDuration(suggestion.usable_min)) : null,
  };
}
