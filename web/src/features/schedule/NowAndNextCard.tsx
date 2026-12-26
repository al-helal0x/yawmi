// OWNER: Member 2 — the now-and-next card at the top of «اليوم» (contract §8.1). All logic lives in the engine and nowAndNextView.
import type { ReactNode } from 'react';
import type { UserSettings } from '@/shared/types/entities';
import { nowAndNext } from './engine/nowAndNext';
import type { EngineBlock } from './engine/types';
import { nowAndNextView } from './nowAndNextView';
import { NOW_CARD } from './strings.prayer';

export default function NowAndNextCard({ day, now, settings, children }: {
  day: { blocks: EngineBlock[]; dayStart: Date; dayEnd: Date }; now: Date; settings: UserSettings; children?: ReactNode;
}) {
  const v = nowAndNextView(nowAndNext(day, now, settings));
  return (
    <section aria-label={NOW_CARD.label}>
      <div className="rounded-2xl bg-brand p-4 text-white">
        <div className="text-[22px] font-bold leading-8">{v.state}</div>
        {v.next && <div className="text-[13px]">{v.next}</div>}
        {v.suggestion && <div className="text-[13px]">{v.suggestion}</div>}
        <div className="mt-2 flex flex-wrap gap-2 empty:hidden">{children}</div>
      </div>
    </section>
  );
}
