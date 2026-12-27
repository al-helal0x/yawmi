// Member 3 (round L) — one tap on a day of one habit, shared by the list and «اليوم»: check flips, count adds one, minutes are typed.
import { useState } from 'react';
import { useUpsertRow } from '@/shared/lib/useTable';
import type { Habit, HabitLog } from '@/shared/types/entities';
import { governingLogs } from './logic';
import ValueDialog from './ValueDialog';
import { logWrite, tapValue } from './week';

export function useHabitTap(habit: Habit, logs: readonly HabitLog[]) {
  // One writer per habit: its buttons wait while a write is in flight, so a second tap reads the new value.
  const save = useUpsertRow('habit_logs');
  const [typing, setTyping] = useState<string | null>(null);
  const rows = governingLogs(habit.id, logs);

  const write = (dateISO: string, value: number) => save.mutate(logWrite(habit.id, logs, dateISO, value));
  const tap = (dateISO: string) => {
    if (habit.measure === 'minutes') return setTyping(dateISO);
    write(dateISO, tapValue(habit, rows.get(dateISO)?.value ?? 0));
  };
  const dialog = typing && (
    <ValueDialog habit={habit} initial={rows.get(typing)?.value ?? habit.target} onSave={(v) => write(typing, v)} onClose={() => setTyping(null)} />
  );
  return { rows, tap, dialog, pending: save.isPending, error: save.error };
}
