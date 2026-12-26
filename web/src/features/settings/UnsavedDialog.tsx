// OWNER: Member 2 — asks before unsaved edits are left behind.
import { Button, Card } from '@/shared/ui';
import { strings } from './strings';

export default function UnsavedDialog({ onStay, onLeave }: { onStay: () => void; onLeave: () => void }) {
  const U = strings.unsaved;
  return (
    <div className="fixed inset-0 z-[60] flex items-center justify-center bg-black/30 p-4" role="alertdialog" aria-modal="true" aria-label={U.title}>
      <Card className="w-full max-w-sm space-y-3">
        <h2 className="font-bold">{U.title}</h2>
        <p className="text-sm text-muted">{U.body}</p>
        <div className="flex justify-end gap-2">
          <Button variant="ghost" className="min-h-11" onClick={onLeave}>{U.leave}</Button>
          <Button className="min-h-11" autoFocus onClick={onStay}>{U.stay}</Button>
        </div>
      </Card>
    </div>
  );
}
