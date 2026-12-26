// Member 3 (phase 4, round J) — how a later due date reads on a task card: the weekday inside the coming week, else the date. Display only.
const dayNumber = (iso: string): number => {
  const [y, m, d] = iso.split('-').map(Number);
  return Date.UTC(y, m - 1, d) / 86_400_000;
};

export function dayLabel(dateISO: string, todayISO: string): string {
  const ahead = dayNumber(dateISO) - dayNumber(todayISO);
  const format: Intl.DateTimeFormatOptions = ahead >= 1 && ahead <= 6
    ? { weekday: 'long' }
    : { day: 'numeric', month: 'long', ...(dateISO.slice(0, 4) === todayISO.slice(0, 4) ? {} : { year: 'numeric' }) };
  return new Date(dayNumber(dateISO) * 86_400_000).toLocaleDateString('ar', { ...format, timeZone: 'UTC' });
}
