// Member 3 — data access for journal entries (+ audio upload to the private `journal-audio` bucket).
import { useRows, useSoftDelete, useUpsertRow } from '@/shared/lib/useTable';
import { supabase } from '@/shared/lib/supabase';
import { isDemo } from '@/shared/lib/env';
import type { JournalEntry } from '@/shared/types/entities';
import { pick } from '../ideas/ui';

export const JOURNAL_FIELDS = ['id', 'entry_date', 'body', 'mood', 'energy', 'audio_path'] as const;
export const journalPayload = (e: JournalEntry) => pick(e, JOURNAL_FIELDS);

export const useJournal = () => useRows('journal_entries');
export const useSaveJournal = () => useUpsertRow('journal_entries');
export const useDeleteJournal = () => useSoftDelete('journal_entries');

/** one entry per entry_date: the most recently updated live row for that date (if any) */
export function entryFor(entries: JournalEntry[], date: string): JournalEntry | undefined {
  return entries.filter((e) => !e.deleted_at && e.entry_date === date).sort((a, b) => b.updated_at.localeCompare(a.updated_at))[0];
}

export const AUDIO_MAX_BYTES = 25 * 1024 * 1024;
const BUCKET = 'journal-audio';
// Demo mode: Storage does not exist, keep the blob in memory for the session.
const demoAudio = new Map<string, string>();

/** Uploads to `{user_id}/{entry_id}.m4a` (contract: Storage). Returns the stored path. */
export async function uploadJournalAudio(entryId: string, file: Blob): Promise<string> {
  if (isDemo) {
    const path = `demo/${entryId}.m4a`;
    const old = demoAudio.get(path); if (old) URL.revokeObjectURL(old);
    demoAudio.set(path, URL.createObjectURL(file));
    return path;
  }
  const { data: u, error: ue } = await supabase.auth.getUser();
  if (ue || !u.user) throw ue ?? new Error('not signed in');
  const path = `${u.user.id}/${entryId}.m4a`;
  const { error } = await supabase.storage.from(BUCKET).upload(path, file, { upsert: true, contentType: file.type || 'audio/mp4' });
  if (error) throw error;
  return path;
}

export async function removeJournalAudio(path: string): Promise<void> {
  if (isDemo) { const u = demoAudio.get(path); if (u) URL.revokeObjectURL(u); demoAudio.delete(path); return; }
  const { error } = await supabase.storage.from(BUCKET).remove([path]);
  if (error) throw error;
}

/** URL playable by <audio> (signed URL in real mode, object URL in Demo). */
export async function journalAudioUrl(path: string): Promise<string> {
  if (isDemo) { const u = demoAudio.get(path); if (!u) throw new Error('missing'); return u; }
  const { data, error } = await supabase.storage.from(BUCKET).createSignedUrl(path, 3600);
  if (error || !data) throw error ?? new Error('no url');
  return data.signedUrl;
}
