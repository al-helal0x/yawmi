// Member 3 (round L) — type the value of one day (minutes; or a count from the details page).
import { useState } from 'react';
import type { Habit } from '@/shared/types/entities';
import { Button, Input } from '@/shared/ui';
import { ErrorNote, Modal } from '../ideas/ui';
import { strings as s } from './strings';

export default function ValueDialog({ habit, initial, onSave, onClose }: { habit: Habit; initial: number; onSave: (value: number) => void; onClose: () => void }) {
  const [text, setText] = useState(String(initial));
  const [err, setErr] = useState('');
  const minutes = habit.measure === 'minutes';
  const submit = () => {
    if (!/^\d+$/.test(text.trim())) return setErr(s.valueInvalid);
    onSave(Number(text.trim()));
    onClose();
  };
  return (
    <Modal title={minutes ? s.minutesTitle(habit.title) : s.countTitle(habit.title)} onClose={onClose}>
      <form className="space-y-3" noValidate onSubmit={(e) => { e.preventDefault(); submit(); }}>
        <Input label={minutes ? s.minutesField : s.countField(habit.unit)} type="number" min={0} inputMode="numeric" autoFocus value={text} onChange={(e) => setText(e.target.value)} />
        <ErrorNote error={err || null} />
        <Button type="submit" className="min-h-11 w-full">{s.save}</Button>
      </form>
    </Modal>
  );
}
