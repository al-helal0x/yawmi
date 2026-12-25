// OWNER: Member 2 — the Quran card of the day page (contract quran_ui.md §5): hidden when the feature is off.
import { Link } from 'react-router-dom';
import { Card } from '@/shared/ui';
import { useWard } from '@/features/quran/ward/useWard';
import { QURAN_CARD as T } from './strings.quran';

export default function QuranTodayCard({ todayISO }: { todayISO: string }) {
  const w = useWard(todayISO);
  if (w.isLoading || !w.enabled) return null;
  return (
    <section aria-label={T.title}>
      <Card className="space-y-1">
        <div className="font-bold">{T.title}</div>
        {!w.hasSegments ? (
          <Link to="/quran" className="text-sm font-medium text-brand hover:underline">{T.addCta}</Link>
        ) : (
          <>
            <div className="text-sm">{w.counts.total > 0 ? T.counts(w.counts.near, w.counts.block, w.counts.prompts) : T.nothing}</div>
            {w.counts.total > 0 && <div className="text-xs text-muted">{T.progress(w.counts.done, w.counts.total)}</div>}
            <Link to="/quran/today" className="text-sm font-medium text-brand hover:underline">{T.open}</Link>
          </>
        )}
      </Card>
    </section>
  );
}
