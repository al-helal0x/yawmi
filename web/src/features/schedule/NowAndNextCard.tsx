// OWNER: Member 2 — the now-and-next card at the top of «اليوم» (contract §8.1). All logic lives in the engine and nowAndNextView.
import type { ReactNode } from 'react';
import { Card } from '@/shared/ui';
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
      <Card className="space-y-1 !border-brand/30">
        <div className="text-lg font-bold text-brand">{v.state}</div>
        {v.next && <div className="text-sm">{v.next}</div>}
        {v.suggestion && <div className="text-sm text-muted">{v.suggestion}</div>}
        {children}
      </Card>
    </section>
  );
}
