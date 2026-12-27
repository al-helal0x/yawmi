// Member 3 (round M) — whole day numbers since 1970-01-01, so no timezone or DST can shift a date.
const DAY_MS = 86_400_000;

export const dayNum = (iso: string): number => Date.parse(`${iso}T00:00:00Z`) / DAY_MS;
export const dayISO = (d: number): string => new Date(d * DAY_MS).toISOString().slice(0, 10);
/** 1 = Monday … 7 = Sunday. Day 0 (1970-01-01) was a Thursday. */
export const isoDow = (d: number): number => ((((d + 3) % 7) + 7) % 7) + 1;
export const weekStartOf = (d: number, weekStartIso: number): number => d - ((isoDow(d) - weekStartIso + 7) % 7);
