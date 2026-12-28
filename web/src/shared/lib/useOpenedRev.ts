// OWNER: Manager — the row version an edit form was opened on (contracts/sync_v2.md). Spread it into what the form saves:
// a change that reaches the screen while the form is open is then a conflict, not something silently replaced.
import { useState } from 'react';

export function useOpenedRev(row: { id?: string } | null | undefined): { rev?: number } {
  const read = () => ({ id: row?.id, rev: (row as { rev?: number } | null | undefined)?.rev });
  const [held, setHeld] = useState(read);
  if (held.id !== row?.id) setHeld(read());   // the same component now edits another row
  return held.rev === undefined ? {} : { rev: held.rev };
}
