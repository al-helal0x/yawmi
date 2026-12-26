// OWNER: Member 2 — «يحتاجك اليوم»: the Quran ward; an empty one is not shown (navigation_ui.md §3).
import { useWard } from '@/features/quran/ward/useWard';
import QuranTodayCard from './QuranTodayCard';
import { strings } from './strings';

export default function NeedsYou({ todayISO, hidden }: { todayISO: string; hidden: boolean }) {
  const ward = useWard(todayISO);
  const showWard = !ward.isLoading && ward.enabled && ward.counts.done < ward.counts.total;

  // Round I: tasks live in DayTasksPanel; `hidden` = the full day is on screen (it has its own ward card).
  if (hidden || !showWard) return null;
  return (
    <section aria-label={strings.today.needsYou} className="space-y-2">
      <h2 className="font-bold">{strings.today.needsYou}</h2>
      <QuranTodayCard todayISO={todayISO} />
    </section>
  );
}
