// OWNER: Member 2 — the «الوضع الميداني» switch: writes `user_settings.field_mode` (reads the newest row first, then writes).
import { useState } from 'react';
import { Card } from '@/shared/ui';
import { Toggle } from '@/features/schedule/formControls';
import { useSaveSettingsPatch, useUserSettings } from './useSettings';
import { FIELD_SETTINGS as F } from './strings.field';

export default function FieldModeSection() {
  const { settings } = useUserSettings();
  const { save, isPending } = useSaveSettingsPatch();
  const [status, setStatus] = useState<'idle' | 'saved' | 'retry'>('idle');
  return (
    <Card className="space-y-2">
      <h2 className="font-bold">{F.title}</h2>
      <Toggle label={F.switchLabel} checked={!!settings.field_mode} onChange={(v) => {
        if (isPending) return;
        save({ field_mode: v }).then(() => setStatus('saved'), () => setStatus('retry'));
      }} />
      <p className="text-sm text-muted">{F.hint}</p>
      <p className="text-sm text-muted">{F.remindersNote}</p>
      <p role="status" className="min-h-5 text-sm text-muted">{status === 'saved' ? F.saved : status === 'retry' ? F.retry : ''}</p>
    </Card>
  );
}
