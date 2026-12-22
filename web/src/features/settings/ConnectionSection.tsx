// OWNER: Member 2 — «حالة الاتصال» in the settings (contract §9, web part).
import { useState } from 'react';
import { useQueryClient } from '@tanstack/react-query';
import { Button, Card } from '@/shared/ui';
import { diagnosticText, MAX_EVENTS } from './sync/syncDiag';
import { useSyncStatus } from './sync/useSyncStatus';
import { CONNECTION as C } from './strings.field';

const stamp = (iso: string) => new Date(iso).toLocaleString('ar-u-nu-latn', { dateStyle: 'short', timeStyle: 'medium' });

export default function ConnectionSection() {
  const qc = useQueryClient();
  const s = useSyncStatus();
  const [copied, setCopied] = useState(false);
  const online = typeof navigator === 'undefined' || navigator.onLine !== false;
  const state = !online ? C.status.offline : s.consecutive > 0 ? C.status.trouble : C.status.online;

  const copy = async () => {
    const text = diagnosticText(s, { platform: typeof navigator === 'undefined' ? 'unknown' : navigator.userAgent.slice(0, 120), online });
    try { await navigator.clipboard.writeText(text); setCopied(true); } catch { setCopied(false); window.prompt?.(C.copy, text); }
  };

  return (
    <Card className="space-y-2">
      <h2 className="font-bold">{C.title}</h2>
      <div className="text-sm" role="status">{state}</div>
      <div className="text-sm text-muted">{C.lastSuccess(s.lastSuccess ? stamp(s.lastSuccess) : C.none)}</div>
      <div className="text-sm font-medium">{s.events.length > 0 ? C.recent(Math.min(s.events.length, MAX_EVENTS)) : C.noEvents}</div>
      {s.events.length > 0 && (
        <ul className="max-h-48 space-y-0.5 overflow-y-auto text-xs text-muted" dir="ltr">
          {s.events.map((e, i) => <li key={`${e.at}-${i}`} className="tabular-nums">{stamp(e.at)} · {C.kind[e.kind]} · {e.table ?? '-'} · {e.code}</li>)}
        </ul>
      )}
      <div className="flex flex-wrap gap-2">
        <Button variant="ghost" className="border border-brand/30" onClick={() => void qc.invalidateQueries()}>{C.tryNow}</Button>
        <Button variant="ghost" className="border border-brand/30" onClick={() => void copy()}>{C.copy}</Button>
      </div>
      <p role="status" className="min-h-5 text-xs text-muted">{copied ? C.copied : C.copyHint}</p>
    </Card>
  );
}
