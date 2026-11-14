// Member 3 — QuickCaptureHost: floating button + Ctrl/Cmd+K capture dialog.
// Enter = save and stay open for the next idea; Ctrl/Cmd+Enter = save and close; Esc = close.
import { useCallback, useEffect, useRef, useState, type KeyboardEvent } from 'react';
import { Plus } from 'lucide-react';
import { IdeaKindValues, IdeaKindLabelAr, type IdeaKind } from '@/shared/types/enums';
import { Button } from '@/shared/ui';
import { newIdea, useSaveIdea } from './hooks';
import { parseTags } from './filter';
import { Modal, Select, fieldClass } from './ui';
import { strings as s } from './strings';

export const QUICK_CAPTURE_EVENT = 'yawmi:quick-capture';
/** Lets any page open the capture dialog (e.g. the "new idea" button on /ideas). */
export const openQuickCapture = () => window.dispatchEvent(new Event(QUICK_CAPTURE_EVENT));

export function QuickCaptureHost() {
  const [open, setOpen] = useState(false);
  const [title, setTitle] = useState('');
  const [kind, setKind] = useState<IdeaKind>('other');
  const [note, setNote] = useState('');
  const [tags, setTags] = useState('');
  const [savedCount, setSavedCount] = useState(0);
  const [status, setStatus] = useState<'idle' | 'saved' | 'error'>('idle');
  const [errorMsg, setErrorMsg] = useState('');
  const titleRef = useRef<HTMLInputElement>(null);
  const save = useSaveIdea();

  // global shortcut + external open event
  useEffect(() => {
    const onKey = (e: globalThis.KeyboardEvent) => {
      if ((e.ctrlKey || e.metaKey) && !e.shiftKey && !e.altKey && e.key.toLowerCase() === 'k') {
        e.preventDefault();
        setOpen((o) => !o);
      }
    };
    const onOpen = () => setOpen(true);
    window.addEventListener('keydown', onKey);
    window.addEventListener(QUICK_CAPTURE_EVENT, onOpen);
    return () => { window.removeEventListener('keydown', onKey); window.removeEventListener(QUICK_CAPTURE_EVENT, onOpen); };
  }, []);

  useEffect(() => { if (open) { setStatus('idle'); setTimeout(() => titleRef.current?.focus(), 0); } }, [open]);
  useEffect(() => {
    if (status !== 'saved') return;
    const t = setTimeout(() => setStatus('idle'), 1800);
    return () => clearTimeout(t);
  }, [status, savedCount]);

  const close = useCallback(() => setOpen(false), []);

  const submit = useCallback((andClose: boolean) => {
    const t = title.trim();
    if (!t) { if (andClose) close(); else titleRef.current?.focus(); return; }
    const draft = { title: t, kind, body: note, tags: parseTags(tags) };
    // optimistic: clear the form immediately so the next idea can be typed at once
    setTitle(''); setNote(''); setTags(''); setErrorMsg('');
    if (andClose) close(); else titleRef.current?.focus();
    save.mutate(newIdea(draft), {
      onSuccess: () => { setSavedCount((n) => n + 1); setStatus('saved'); },
      onError: (e) => {
        // restore what the user typed so nothing is lost
        setOpen(true); setTitle(draft.title); setNote(draft.body ?? ''); setTags(draft.tags.join(', '));
        setErrorMsg(e instanceof Error ? e.message : String(e)); setStatus('error');
      },
    });
  }, [title, kind, note, tags, save, close]);

  const onKeyDown = (e: KeyboardEvent) => {
    if (e.key !== 'Enter' || e.nativeEvent.isComposing) return;
    if (e.shiftKey && (e.target as HTMLElement).tagName === 'TEXTAREA') return; // newline in the note
    e.preventDefault();
    submit(e.ctrlKey || e.metaKey);
  };

  return (
    <>
      <button type="button" onClick={() => setOpen(true)} aria-label={s.captureFab} title={s.captureFab}
        className="fixed bottom-20 end-6 z-40 md:bottom-6 flex h-14 w-14 items-center justify-center rounded-full bg-accent text-white shadow-lg transition hover:scale-105 focus:outline-none focus:ring-2 focus:ring-brand">
        <Plus size={28} />
      </button>
      {open && (
        <Modal title={s.captureTitle} onClose={close}>
          <div className="space-y-3" onKeyDown={onKeyDown}>
            <input ref={titleRef} value={title} onChange={(e) => setTitle(e.target.value)} placeholder={s.capturePlaceholder}
              aria-label={s.fieldTitle} className={`${fieldClass} text-base`} autoComplete="off" />
            <Select label={s.kind} value={kind} onChange={(e) => setKind(e.target.value as IdeaKind)}>
              {IdeaKindValues.map((k) => <option key={k} value={k}>{IdeaKindLabelAr[k]}</option>)}
            </Select>
            <textarea value={note} onChange={(e) => setNote(e.target.value)} placeholder={s.captureNote} aria-label={s.captureNote} rows={3} className={fieldClass} />
            <input value={tags} onChange={(e) => setTags(e.target.value)} placeholder={s.captureTags} aria-label={s.tags} className={fieldClass} autoComplete="off" />
            <div className="flex items-center justify-between gap-2">
              <div className="min-h-5 text-sm" aria-live="polite">
                {status === 'saved' && <span className="text-brand">✓ {s.captureSaved} — {s.captureSavedCount(savedCount)}</span>}
                {status === 'error' && <span className="text-red-600">{s.captureError}: {errorMsg}</span>}
              </div>
              <div className="flex gap-2">
                <Button type="button" variant="ghost" onClick={close}>{s.cancel}</Button>
                <Button type="button" onClick={() => submit(false)} disabled={!title.trim()}>{s.save}</Button>
              </div>
            </div>
            <p className="text-xs text-muted">{s.captureHint}</p>
          </div>
        </Modal>
      )}
    </>
  );
}
