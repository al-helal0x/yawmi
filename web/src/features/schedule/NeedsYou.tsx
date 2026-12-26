// OWNER: Member 2 — «يحتاجك اليوم»: the Quran ward, then the open tasks. An empty part is not shown (navigation_ui.md §3).
import { useRef } from 'react';
import { useRows } from '@/shared/lib/useTable';
import { useWard } from '@/features/quran/ward/useWard';
import QuranTodayCard from './QuranTodayCard';
import TodayTasks from './TodayTasksPanel';
import { isOpenTask } from './todayTasks';
import { strings } from './strings';

export default function NeedsYou({ todayISO, hidden }: { todayISO: string; hidden: boolean }) {
  const ward = useWard(todayISO);
  const ideas = useRows('ideas');
  const showWard = !ward.isLoading && ward.enabled && ward.counts.done < ward.counts.total;
  // Once shown, the panel stays for this visit, so ticking the last task can still be undone.
  const hadTasks = useRef(false);
  if ((ideas.data ?? []).some(isOpenTask)) hadTasks.current = true;

  // `hidden` = the full day is on screen (it has its own cards); stay mounted to keep `hadTasks`.
  if (hidden || (!showWard && !hadTasks.current)) return null;
  return (
    <section aria-label={strings.today.needsYou} className="space-y-2">
      <h2 className="font-bold">{strings.today.needsYou}</h2>
      {showWard && <QuranTodayCard todayISO={todayISO} />}
      {hadTasks.current && <TodayTasks todayISO={todayISO} />}
    </section>
  );
}
