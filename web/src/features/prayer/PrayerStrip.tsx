// OWNER: Member 2 — five daily prayers + the next one with the time remaining.
import { useEffect, useState } from 'react';
import { Card } from '@/shared/ui';
import { PrayerNameLabelAr } from '@/shared/types/enums';
import { toISODate } from '@/shared/lib/time';
import { formatDuration } from '@/features/schedule/format';
import { useUserSettings } from '@/features/settings/useSettings';
import { usePrayerTimes } from './usePrayerTimes';
import { FIVE_PRAYERS, nextPrayer } from './nextPrayer';
import { strings } from './strings';

export default function PrayerStrip({ dateISO }: { dateISO?: string }) {
  const [now, setNow] = useState(() => new Date());
  useEffect(() => {
    const t = setInterval(() => setNow(new Date()), 30_000);
    return () => clearInterval(t);
  }, []);

  const date = dateISO ?? toISODate(now);
  const { data, isLoading } = usePrayerTimes(date);
  const { settings } = useUserSettings();

  if (isLoading) return <Card className="text-sm text-muted">{strings.loading}</Card>;
  if (!data) return <Card className="text-sm text-amber-800 bg-amber-50 border-amber-100">{strings.unavailable}</Card>;

  const isToday = date === toISODate(now);
  const next = isToday ? nextPrayer(data, now) : null;

  return (
    <Card>
      <div className="mb-3 flex flex-wrap items-baseline justify-between gap-x-4 gap-y-1">
        <div className="text-sm font-medium">
          {next ? (
            <>
              <span className="text-muted">{strings.next}: </span>
              <span className="text-brand">{PrayerNameLabelAr[next.name]}{next.tomorrow ? ` ${strings.tomorrow}` : ''}</span>
              <span className="text-muted"> · {strings.inDuration(formatDuration(next.minutesLeft, { genitive: true }))}</span>
            </>
          ) : strings.title}
        </div>
        <div className="text-xs text-muted">
          {strings.sunrise} {data.sunrise}{settings.city ? ` · ${strings.location(settings.city)}` : ''}
        </div>
      </div>
      <ul className="grid grid-cols-5 gap-2 text-center">
        {FIVE_PRAYERS.map((p) => {
          const active = next?.name === p && !next.tomorrow;
          return (
            <li key={p} className={`rounded-xl px-1 py-2 ${active ? 'bg-brand text-white' : 'bg-canvas'}`} aria-current={active ? 'time' : undefined}>
              <div className={`text-xs ${active ? 'text-white/80' : 'text-muted'}`}>{PrayerNameLabelAr[p]}</div>
              <div className="font-bold tabular-nums" dir="ltr">{data[p]}</div>
            </li>
          );
        })}
      </ul>
    </Card>
  );
}
