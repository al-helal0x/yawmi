// OWNER: Manager — contracts/day_dial.md. Pure: where each block and free gap sits on the 12-hour dial.
export const DIAL_MIN = 720;
export const MAX_PAST_MIN = 180;

export interface DialItem { start: string; end: string; title: string; kind: string }
export interface DialSegment { title: string; kind: string; start: string; from: number; to: number } // degrees, clockwise from 12

const ms = (iso: string) => new Date(iso).getTime();
/** Degrees of a local clock time on a 12-hour face. */
export const clockAngle = (d: Date) => ((d.getHours() % 12) * 60 + d.getMinutes()) / 2;

/** Start of the 12-hour window. `now` is null for a day other than today. */
export function dialStart(items: DialItem[], now: Date | null, dayStart: Date): Date {
  if (!now) return dayStart;
  const n = now.getTime();
  const active = items.find((i) => ms(i.start) <= n && n < ms(i.end));
  return new Date(active ? Math.max(ms(active.start), n - MAX_PAST_MIN * 60000) : n);
}

export function dialSegments(items: DialItem[], from: Date): DialSegment[] {
  const a = from.getTime(), b = a + DIAL_MIN * 60000;
  return [...items]
    .sort((x, y) => ms(x.start) - ms(y.start))
    .flatMap((i) => {
      const s = Math.max(a, ms(i.start)), e = Math.min(b, ms(i.end));
      if (e <= s) return [];
      const deg = clockAngle(new Date(s));
      return [{ title: i.title, kind: i.kind, start: new Date(s).toISOString(), from: deg, to: deg + (e - s) / 120000 }];
    });
}
