// Member 3 — journal editor for one date (one entry per entry_date: edits the existing one if present).
import { useOpenedRev } from '@/shared/lib/useOpenedRev';
import { useEffect, useState } from 'react';
import type { JournalEntry } from '@/shared/types/entities';
import { Button } from '@/shared/ui';
import { isDemo } from '@/shared/lib/env';
import { ErrorNote, Textarea, fmtDate } from '../ideas/ui';
import { AUDIO_MAX_BYTES, journalAudioUrl, journalPayload, removeJournalAudio, uploadJournalAudio, useDeleteJournal, useSaveJournal } from './hooks';
import { strings as s } from './strings';

function Scale({ label, names, value, onChange }: { label: string; names: readonly string[]; value: number | null; onChange: (v: number | null) => void }) {
  return (
    <div>
      <div className="mb-1 flex justify-between text-sm"><span className="text-muted">{label}</span><span>{value ? names[value] : s.unset}</span></div>
      <div className="flex gap-2" role="radiogroup" aria-label={label}>
        {[1, 2, 3, 4, 5].map((n) => (
          <button key={n} type="button" role="radio" aria-checked={value === n} title={names[n]} onClick={() => onChange(value === n ? null : n)}
            className={`h-11 flex-1 rounded-xl border text-sm transition ${value === n ? 'border-brand bg-brand text-white' : 'border-line bg-surface hover:bg-brand-light'}`}>{n}</button>
        ))}
      </div>
    </div>
  );
}

export default function JournalEditor({ date, entry, onClose }: { date: string; entry?: JournalEntry; onClose: () => void }) {
  const save = useSaveJournal();
  const del = useDeleteJournal();
  const opened = useOpenedRev(entry);
  const [body, setBody] = useState(entry?.body ?? '');
  const [mood, setMood] = useState<number | null>(entry?.mood ?? null);
  const [energy, setEnergy] = useState<number | null>(entry?.energy ?? null);
  const [audioPath, setAudioPath] = useState<string | null>(entry?.audio_path ?? null);
  const [newAudio, setNewAudio] = useState<File | null>(null);
  const [audioUrl, setAudioUrl] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState('');
  const [done, setDone] = useState(false);
  // the id must exist before the upload because the Storage path is {user_id}/{entry_id}.m4a
  const [entryId] = useState(() => entry?.id ?? crypto.randomUUID());

  // reset when switching day
  useEffect(() => {
    setBody(entry?.body ?? ''); setMood(entry?.mood ?? null); setEnergy(entry?.energy ?? null);
    setAudioPath(entry?.audio_path ?? null); setNewAudio(null); setErr(''); setDone(false);
  }, [entry?.id, date]); // eslint-disable-line react-hooks/exhaustive-deps

  // playback URL: local object URL for a freshly chosen file, signed URL for a stored one
  useEffect(() => {
    let cancelled = false; let objUrl: string | null = null;
    if (newAudio) { objUrl = URL.createObjectURL(newAudio); setAudioUrl(objUrl); }
    else if (audioPath) { journalAudioUrl(audioPath).then((u) => { if (!cancelled) setAudioUrl(u); }).catch(() => { if (!cancelled) { setAudioUrl(null); setErr(s.audioLoadError); } }); }
    else setAudioUrl(null);
    return () => { cancelled = true; if (objUrl) URL.revokeObjectURL(objUrl); };
  }, [newAudio, audioPath]);

  const pickFile = (f: File | undefined) => {
    setErr('');
    if (!f) return;
    if (!f.type.startsWith('audio/') && !/\.(m4a|mp3|wav|ogg|aac|webm)$/i.test(f.name)) return setErr(s.audioNotAudio);
    if (f.size > AUDIO_MAX_BYTES) return setErr(s.audioTooBig);
    setNewAudio(f);
  };

  const onSave = async () => {
    setErr(''); setBusy(true);
    try {
      let path = audioPath;
      if (newAudio) path = await uploadJournalAudio(entryId, newAudio);
      await save.mutateAsync({ ...opened, ...(entry ? journalPayload(entry) : {}), id: entryId, entry_date: date, body, mood, energy, audio_path: path });
      setAudioPath(path); setNewAudio(null); setDone(true); setTimeout(() => setDone(false), 1800);
    } catch (e) { setErr(e instanceof Error ? e.message : String(e)); } finally { setBusy(false); }
  };

  const onRemoveAudio = () => { setNewAudio(null); setAudioPath(null); if (audioPath && entry) void removeJournalAudio(audioPath).catch(() => {}); };
  const onDelete = () => { if (entry && window.confirm(s.confirmDelete)) del.mutate(entry.id, { onSuccess: onClose }); };

  return (
    <div className="space-y-4">
      <div className="flex items-center justify-between">
        <h2 className="text-[15px] font-bold">{s.entryOf(fmtDate(`${date}T12:00:00`))}</h2>
        <Button variant="ghost" className="min-h-11" onClick={onClose}>{s.cancel}</Button>
      </div>
      <Textarea label={s.body} rows={9} value={body} placeholder={s.bodyPlaceholder} onChange={(e) => setBody(e.target.value)} />
      <Scale label={s.mood} names={s.moodNames} value={mood} onChange={setMood} />
      <Scale label={s.energy} names={s.energyNames} value={energy} onChange={setEnergy} />
      <div className="space-y-2">
        <div className="text-sm text-muted">{s.audio}</div>
        {audioUrl && <audio controls src={audioUrl} className="w-full" />}
        <div className="flex flex-wrap items-center gap-2">
          <label className="flex min-h-11 cursor-pointer items-center rounded-xl border border-line bg-surface px-3 py-2 text-sm hover:bg-brand-light">
            {audioPath || newAudio ? s.audioReplace : s.audioAdd}
            <input type="file" accept="audio/*,.m4a" className="sr-only" onChange={(e) => { pickFile(e.target.files?.[0]); e.target.value = ''; }} />
          </label>
          {(audioPath || newAudio) && <Button variant="ghost" className="min-h-11" onClick={onRemoveAudio}>{s.audioRemove}</Button>}
          {busy && newAudio && <span className="text-sm text-muted">{s.audioUploading}</span>}
        </div>
        {isDemo && (audioPath || newAudio) && <div className="text-xs text-muted">{s.audioDemo}</div>}
      </div>
      <ErrorNote error={err || null} />
      <div className="flex items-center gap-2">
        <Button className="min-h-11" onClick={onSave} disabled={busy}>{s.save}</Button>
        {entry && <Button className="min-h-11" variant="danger" onClick={onDelete}>{s.delete}</Button>}
        {done && <span className="text-sm text-brand" aria-live="polite">✓ {s.saved}</span>}
      </div>
    </div>
  );
}
