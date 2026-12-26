// Member 3 (round K) — `/tasks?date=D`: the date a new task is filled with (contracts/today_v2.md §4). Pure.

/** D when it is a real calendar date 'YYYY-MM-DD' and not before today; otherwise null. */
export function dateParam(params: URLSearchParams, todayISO: string): string | null {
  const raw = params.get('date');
  if (!raw || !/^\d{4}-\d{2}-\d{2}$/.test(raw) || raw < todayISO) return null;
  const [y, m, d] = raw.split('-').map(Number);
  // a day that does not exist (2027-02-30) rolls over into another one
  return new Date(Date.UTC(y, m - 1, d)).toISOString().slice(0, 10) === raw ? raw : null;
}
