// OWNER: Member 2 — inline (not a dialog) choice of how to start the timer for a suggested goal.
import { useState } from 'react';
import { Button } from '@/shared/ui';
import { formatDuration } from '../format';
import { TIMER as T } from '../strings.timer';
import type { StartInput } from './useTimer';

export default function StartPicker({ usableMin, running, onStart, onClose }: {
  usableMin: number; running: boolean; onStart: (i: StartInput) => void; onClose: () => void;
}) {
  const [custom, setCustom] = useState(false);
  const [text, setText] = useState('25');
  const n = Number(text.trim());
  const valid = /^\d+$/.test(text.trim()) && n >= 1 && n <= 600;
  const opt = 'border border-brand/30 !py-1 !text-xs';
  return (
    <div role="group" aria-label={T.start.title} className="mt-2 space-y-2 rounded-lg bg-canvas p-2">
      <div className="text-xs text-muted">{running ? T.start.running : T.start.title}</div>
      <div className="flex flex-wrap gap-1.5">
        <Button variant="ghost" className={opt} disabled={running || usableMin < 1} onClick={() => onStart({ mode: 'whole_gap', plannedMin: usableMin })}>{T.start.wholeGap(formatDuration(usableMin))}</Button>
        <Button variant="ghost" className={opt} disabled={running} onClick={() => setCustom(true)}>{T.start.minutes}</Button>
        <Button variant="ghost" className={opt} disabled={running} onClick={() => onStart({ mode: 'pomodoro' })}>{T.start.pomodoro}</Button>
        <Button variant="ghost" className={opt} disabled={running} onClick={() => onStart({ mode: 'free' })}>{T.start.free}</Button>
        <Button variant="ghost" className="!py-1 !text-xs" onClick={onClose}>{T.start.close}</Button>
      </div>
      {custom && !running && (
        <div className="flex items-end gap-2">
          <label className="block text-sm"><span className="mb-1 block text-muted">{T.start.minutesLabel}</span>
            <input inputMode="numeric" dir="ltr" value={text} onChange={(e) => setText(e.target.value)}
              className="w-24 rounded-xl border border-slate-200 bg-white px-3 py-2 text-sm" />
          </label>
          <Button disabled={!valid} onClick={() => onStart({ mode: 'minutes', plannedMin: n })}>{T.start.go}</Button>
          {!valid && <span className="text-xs text-muted">{T.start.minutesHint}</span>}
        </div>
      )}
    </div>
  );
}
