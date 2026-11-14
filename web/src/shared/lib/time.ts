// OWNER: Manager. All engine math uses the DEVICE-LOCAL timezone (assumed = user's timezone).
export const toISODate = (d: Date) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
/** ISO day of week: 1=Mon … 7=Sun */
export const isoDow = (d: Date) => ((d.getDay() + 6) % 7) + 1;
/** '2026-11-15' + '05:30' -> local Date */
export const hhmmOn = (dateISO: string, hhmm: string) => {
  const [y, m, d] = dateISO.split('-').map(Number);
  const [h, mi] = hhmm.split(':').map(Number);
  return new Date(y, m - 1, d, h, mi, 0, 0);
};
export const addMinutes = (d: Date, min: number) => new Date(d.getTime() + min * 60000);
export const diffMinutes = (a: Date, b: Date) => Math.round((b.getTime() - a.getTime()) / 60000);
export const startOfWeek = (d: Date, weekStartIso: number) => {
  const diff = (isoDow(d) - weekStartIso + 7) % 7;
  return new Date(d.getFullYear(), d.getMonth(), d.getDate() - diff);
};
