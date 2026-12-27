// Member 3 (round M) — the routine card on the Today page: today's due lists, or one line with a link.
import { Link } from 'react-router-dom';
import { ErrorNote, cardClass } from '../ideas/ui';
import { useStepData } from './stepData';
import { strings } from './strings';
import { dueRows } from './todayCard';

const s = strings.routine;

export default function StepsTodayCard({ todayISO }: { todayISO: string }) {
  const { lists, logs, loading, error } = useStepData();
  if (loading) return null;
  if (error) return <ErrorNote error={error} />;

  const rows = dueRows(lists, logs, todayISO);
  if (rows.length === 0) {
    return (
      <p className="px-1 text-sm text-muted">
        {lists.length === 0 ? s.noLists : s.noneToday} <Link to="/habits/routines" className="inline-flex min-h-11 items-center text-brand">{s.openRoutines}</Link>
      </p>
    );
  }

  return (
    <section aria-label={s.title} className={`${cardClass} p-3.5`}>
      <h2 className="mb-1 text-[15px] font-bold">{s.title}</h2>
      <ul>
        {rows.map((row) => (
          <li key={row.id}>
            <Link to={`/habits/routines/${row.id}`} className="flex min-h-11 items-center justify-between gap-2">
              <span className="min-w-0">
                <span className="block truncate">{row.title}</span>
                <span className="block truncate text-xs text-muted">{row.current === null ? s.finished : s.cardNow(row.current)}</span>
              </span>
              <span className="shrink-0 text-xs text-muted">{s.cardCounter(row.done, row.total)}</span>
            </Link>
          </li>
        ))}
      </ul>
    </section>
  );
}
