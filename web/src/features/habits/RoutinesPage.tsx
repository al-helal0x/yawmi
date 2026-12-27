// Member 3 (round M) — the routine lists (/habits/routines).
import { useState } from 'react';
import { Link } from 'react-router-dom';
import { Button, EmptyState, Spinner } from '@/shared/ui';
import { ErrorNote, cardClass } from '../ideas/ui';
import { useStepData } from './stepData';
import StepListForm from './StepListForm';
import { stepItems } from './stepLogic';
import { strings } from './strings';

const s = strings.routine;

export default function RoutinesPage() {
  const { lists, loading, error } = useStepData();
  const [adding, setAdding] = useState(false);

  return (
    <div className="mx-auto max-w-md space-y-2.5">
      <Link to="/habits" className="inline-flex min-h-11 items-center text-sm text-brand">← {strings.title}</Link>
      <div className="flex items-center justify-between">
        <h1 className="text-[22px] font-bold">{s.title}</h1>
        <Button className="min-h-11" onClick={() => setAdding(true)}>{s.add}</Button>
      </div>
      <ErrorNote error={error} />
      {loading ? <Spinner /> : lists.length === 0 ? (
        <div className={cardClass}><EmptyState title={s.empty} hint={s.emptyHint} /></div>
      ) : (
        <ul className="space-y-2.5">
          {lists.map((list) => (
            <li key={list.id}>
              <Link to={`/habits/routines/${list.id}`} className={`${cardClass} block p-3.5`}>
                <div className="text-[15px] font-bold">{list.title}</div>
                <div className="text-xs text-muted">{s.summary(list.start_time.slice(0, 5), stepItems(list).length)}</div>
              </Link>
            </li>
          ))}
        </ul>
      )}
      {adding && <StepListForm lists={lists} onClose={() => setAdding(false)} />}
    </div>
  );
}
